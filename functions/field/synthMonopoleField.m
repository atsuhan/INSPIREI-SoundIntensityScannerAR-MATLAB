function [pressure, gradient] = synthMonopoleField(evalPos, srcPos, srcAmp, waveNumber)
% synthMonopoleField  単一周波数の点音源（モノポール）合成音場の複素音圧と勾配
%
%   pressure = synthMonopoleField(evalPos, srcPos, srcAmp, waveNumber)
%   [pressure, gradient] = synthMonopoleField(evalPos, srcPos, srcAmp, waveNumber)
%
%   入力:
%       evalPos    - 評価点 [3 x M]（行=x,y,z [m]、列=点）
%       srcPos     - 音源位置 [3 x S] [m]
%       srcAmp     - 音源の複素振幅 [1 x S] または [S x 1]（任意単位、以降 [Pa*m]）
%       waveNumber - 波数 k = omega/c [rad/m]（> 0）
%
%   出力:
%       pressure - 複素音圧 [M x 1]（単位は srcAmp の単位 / m）
%       gradient - 複素音圧勾配 [3 x M]（d p / d r、単位は pressure の単位 / m）
%
%   物理式・規約:
%       時間規約は e^{+j*omega*t}（calcIntensityPair.m と同じ。進行波の遅延は
%       位相因子 e^{-j*k*d} で表す）。自由空間グリーン関数を用いて
%           p(r) = sum_s A_s * exp(-j*k*d_s) / (4*pi*d_s),   d_s = |r - r_s|
%       勾配は解析的に
%           grad p(r) = sum_s A_s * exp(-j*k*d_s)/(4*pi*d_s)
%                       * (-j*k - 1/d_s) * (r - r_s)/d_s
%       この p は自由空間で Helmholtz 方程式 (lap + k^2) p = 0 を
%       音源位置を除いて厳密に満たす。
%
%       粒子速度は線形化 Euler 方程式から
%           u(r) = -1/(j*omega*rho) * grad p(r)
%       で得られる（calcIntensityFromField.m を参照）。
%
%   前提:
%       - 定常（単一周波数・時不変）。移動計測の準静的仮定の下で、
%         軌道上の各スナップショットはこの同一音場の瞬時標本として扱える。
%       - 評価点が音源位置と一致する場合は特異になるため、
%         音源は評価領域の外に置くこと（距離 0 はエラーにする）。
%
%   出典:
%       - P.M. Morse and K.U. Ingard, "Theoretical Acoustics", McGraw-Hill,
%         1968, Ch. 7（自由空間グリーン関数）。
%       - F.J. Fahy, "Sound Intensity", 2nd ed., E & FN Spon, 1995
%         （インテンシティと Euler 方程式の関係）。

    assert(size(evalPos, 1) == 3, 'synthMonopoleField: evalPos は [3 x M] で指定してください');
    assert(size(srcPos, 1) == 3, 'synthMonopoleField: srcPos は [3 x S] で指定してください');
    srcAmp = srcAmp(:).';
    assert(numel(srcAmp) == size(srcPos, 2), ...
        'synthMonopoleField: srcAmp の要素数が srcPos の列数と一致しません');
    assert(isscalar(waveNumber) && waveNumber > 0, ...
        'synthMonopoleField: waveNumber は正のスカラーで指定してください');

    nEval = size(evalPos, 2);
    nSrc = size(srcPos, 2);

    pressure = zeros(nEval, 1);
    needGradient = nargout > 1;
    if needGradient
        gradient = zeros(3, nEval);
    end

    for s = 1:nSrc
        diffVec = evalPos - repmat(srcPos(:, s), 1, nEval);   % [3 x M]
        dist = sqrt(sum(diffVec .^ 2, 1)).';                   % [M x 1]
        assert(all(dist > 0), ...
            'synthMonopoleField: 評価点が音源位置と一致しています（音源は領域外に置いてください）');

        green = srcAmp(s) * exp(-1i * waveNumber * dist) ./ (4 * pi * dist); % [M x 1]
        pressure = pressure + green;

        if needGradient
            radialFactor = green .* (-1i * waveNumber - 1 ./ dist) ./ dist;  % [M x 1]
            gradient = gradient + diffVec .* repmat(radialFactor.', 3, 1);
        end
    end
end
