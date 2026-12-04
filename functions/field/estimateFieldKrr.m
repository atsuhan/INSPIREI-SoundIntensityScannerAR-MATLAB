function model = estimateFieldKrr(micPos, micPressure, waveNumber, regParam)
% estimateFieldKrr  物理拘束つきカーネル補間（カーネルリッジ回帰）で音場を推定
%
%   model = estimateFieldKrr(micPos, micPressure, waveNumber, regParam)
%
%   入力:
%       micPos      - 計測点 [3 x N] [m]
%       micPressure - 計測した複素音圧 [N x 1]（単一周波数）
%       waveNumber  - 波数 k = omega/c [rad/m]
%       regParam    - 正則化パラメータ lambda（無次元・> 0）。
%                     'loocv' を渡すと、下記の閉形式 LOOCV で
%                     既定の候補列から自動選択する
%
%   出力: model struct
%       .micPos        - 計測点（predictFieldKrr 用に保持）
%       .waveNumber    - 波数
%       .coeff         - 係数 alpha [N x 1]（正規化後のスケール）
%       .scale         - 正規化に使った計測音圧の RMS（実数、> 0）
%       .regParam      - 実際に使用した lambda
%       .eigVec        - 核行列の固有ベクトル [N x N]（refitFieldKrr 用）
%       .eigVal        - 核行列の固有値 [N x 1]（非負にクランプ済み）
%       .target        - 正規化した計測音圧 [N x 1]
%       .loocvError    - regParam='loocv' のときの各候補の LOOCV 誤差 [1 x L]
%       .regCandidates - LOOCV の候補列 [1 x L]（'loocv' のときのみ）
%
%   定式化:
%       核 kappa（kernelHelmholtz3d）で張られる RKHS の中で
%           min_p  sum_n |p(r_n) - y_n|^2 + lambda * ||p||^2_H
%       を解くと、表現定理から p(r) = sum_n alpha_n kappa(r, r_n) であり
%           alpha = (K + lambda * I)^{-1} y
%       となる。K は計測点間の核行列 [N x N]。
%       kappa は Helmholtz 方程式を厳密に満たすので、推定された p も
%       （計測点の位置・数・向きに関係なく）Helmholtz 方程式を厳密に満たす。
%       学習（反復最適化）は不要で、閉形式に解ける。
%
%   実装: 固有分解で lambda 掃引を安くする
%       K は実対称なので K = V*diag(d)*V' と分解できる。すると
%           alpha(lambda) = V * ( (V' * y) ./ (d + lambda) )
%           diag(H(lambda)) = (V.^2) * ( d ./ (d + lambda) ),  H = K(K+lambda I)^{-1}
%       となり、1回の固有分解で任意個の lambda を評価できる。
%       数値誤差で d がわずかに負になることがあるため 0 にクランプする
%       （核行列は理論上半正定値）。
%
%   正則化パラメータの無次元化:
%       kappa(r, r) = 1 なので K の対角は 1 で、K のスケールは無次元。
%       一方 y は [Pa] の物理量なので、y をその RMS で正規化してから解き、
%       推定時に RMS を掛け戻す。これにより lambda を
%       「おおよそ (ノイズ電力 / 信号電力) に相当する無次元量」として
%       扱える（SNR 30dB なら lambda ~ 1e-3 が目安）。
%
%   LOOCV（regParam = 'loocv'）:
%       リッジ回帰の leave-one-out 残差は閉形式で
%           e_n = (y_n - yhat_n) / (1 - H_nn)
%       となる。計測値だけを使う選択なので真値を参照しない
%       （実機で実装できる選択法）。真値を見て選ぶ oracle とは区別する。
%
%   出典:
%       - N. Ueno and S. Koyama, "Kernel Interpolation of Sound Fields",
%         Foundations and Trends in Signal Processing, 2025.
%         https://arxiv.org/abs/2503.10016
%       - G.H. Golub, M. Heath, G. Wahba, "Generalized Cross-Validation as a
%         Method for Choosing a Good Ridge Parameter", Technometrics,
%         vol. 21, no. 2, pp. 215-223, 1979（LOOCV/GCV の閉形式）。

    assert(size(micPos, 1) == 3, 'estimateFieldKrr: micPos は [3 x N] で指定してください');
    micPressure = micPressure(:);
    assert(numel(micPressure) == size(micPos, 2), ...
        'estimateFieldKrr: micPressure の要素数が micPos の列数と一致しません');

    kernelMat = kernelHelmholtz3d(micPos, micPos, waveNumber);
    kernelMat = (kernelMat + kernelMat.') / 2;   % 数値的対称化

    scale = sqrt(mean(abs(micPressure) .^ 2));
    assert(scale > 0, 'estimateFieldKrr: micPressure が全てゼロです');

    [eigVec, eigValMat] = eig(kernelMat);
    eigVal = real(diag(eigValMat));
    eigVal(eigVal < 0) = 0;           % 理論上半正定値。数値誤差の負値をクランプ
    eigVec = real(eigVec);

    model = struct();
    model.micPos = micPos;
    model.waveNumber = waveNumber;
    model.scale = scale;
    model.eigVec = eigVec;
    model.eigVal = eigVal;
    model.target = micPressure / scale;

    isAuto = ischar(regParam);
    if ~isAuto && exist('isstring', 'builtin')
        isAuto = isstring(regParam);
    end

    if isAuto
        assert(strcmpi(char(regParam), 'loocv'), ...
            'estimateFieldKrr: regParam は正の数値か ''loocv'' を指定してください');
        candidates = 10 .^ (-8:0.5:0);
        projected = eigVec.' * model.target;         % [N x 1]
        eigVecSq = eigVec .^ 2;                      % [N x N]
        loocvError = zeros(1, numel(candidates));
        for i = 1:numel(candidates)
            shrink = eigVal ./ (eigVal + candidates(i));     % [N x 1]
            fitted = eigVec * (shrink .* projected);
            hatDiag = eigVecSq * shrink;
            denom = 1 - hatDiag;
            denom(denom < 1e-12) = 1e-12;
            residual = (model.target - fitted) ./ denom;
            loocvError(i) = mean(abs(residual) .^ 2);
        end
        [~, bestIdx] = min(loocvError);
        model.regParam = candidates(bestIdx);
        model.loocvError = loocvError;
        model.regCandidates = candidates;
    else
        assert(isscalar(regParam) && regParam > 0, ...
            'estimateFieldKrr: regParam は正のスカラーで指定してください');
        model.regParam = regParam;
    end

    model.coeff = eigVec * ((eigVec.' * model.target) ./ (eigVal + model.regParam));
end
