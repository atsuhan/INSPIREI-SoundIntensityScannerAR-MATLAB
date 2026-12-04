function metrics = calcReconstructionError(trueP, estP, trueIntensity, estIntensity)
% calcReconstructionError  音場再構成の誤差指標（NMSE・インテンシティ角度誤差）
%
%   metrics = calcReconstructionError(trueP, estP)
%   metrics = calcReconstructionError(trueP, estP, trueIntensity, estIntensity)
%
%   入力:
%       trueP         - 真の複素音圧 [M x 1]
%       estP          - 推定複素音圧 [M x 1]
%       trueIntensity - 真のインテンシティベクトル [3 x M]（省略可）
%       estIntensity  - 推定インテンシティベクトル [3 x M]（省略可）
%
%   出力: metrics struct
%       .nmseDb         - 音圧の NMSE [dB]（低いほど良い）
%       .nmseLinear     - 同じものの線形値
%       .angleErrorDeg      - インテンシティベクトルの角度誤差の平均 [deg]
%       .angleErrorMedianDeg- 同じものの中央値 [deg]
%       .angleErrorDeg が定義できない場合（引数省略時）は NaN
%
%   指標の定義:
%       NMSE は文献（Miotello 2024, Chen 2026 等）と比較できる形に合わせる:
%           NMSE = 10*log10( sum_m |estP_m - trueP_m|^2 / sum_m |trueP_m|^2 )
%       全評価点をまとめて1つの比にする（点ごとの平均ではない）。
%       振幅・位相の両方を含む複素誤差で、スケール補正は行わない。
%
%       インテンシティ角度誤差は、SISAR が実際に表示するのがベクトル場の
%       向きであることから加えた製品固有の指標:
%           theta_m = acos( <I_true, I_est> / (|I_true| * |I_est|) )
%       大きさがほぼゼロの点（|I_true| が最大値の 1e-6 未満）は
%       向きが定義できないため除外する。
%
%   注記: どちらも合成音場に対する数値評価であり、実測の精度ではない。

    trueP = trueP(:);
    estP = estP(:);
    assert(numel(trueP) == numel(estP), ...
        'calcReconstructionError: trueP と estP の要素数が一致しません');

    numerator = sum(abs(estP - trueP) .^ 2);
    denominator = sum(abs(trueP) .^ 2);
    assert(denominator > 0, 'calcReconstructionError: trueP が全てゼロです');

    metrics = struct();
    metrics.nmseLinear = numerator / denominator;
    metrics.nmseDb = 10 * log10(metrics.nmseLinear);
    metrics.angleErrorDeg = NaN;
    metrics.angleErrorMedianDeg = NaN;

    if nargin < 4 || isempty(trueIntensity) || isempty(estIntensity)
        return;
    end

    assert(size(trueIntensity, 1) == 3 && size(estIntensity, 1) == 3, ...
        'calcReconstructionError: インテンシティは [3 x M] で指定してください');
    assert(size(trueIntensity, 2) == size(estIntensity, 2), ...
        'calcReconstructionError: インテンシティの点数が一致しません');

    trueNorm = sqrt(sum(trueIntensity .^ 2, 1));
    estNorm = sqrt(sum(estIntensity .^ 2, 1));
    valid = trueNorm > 1e-6 * max(trueNorm) & estNorm > 0;

    if ~any(valid)
        return;
    end

    cosAngle = sum(trueIntensity(:, valid) .* estIntensity(:, valid), 1) ...
        ./ (trueNorm(valid) .* estNorm(valid));
    cosAngle = max(-1, min(1, cosAngle));
    angleDeg = acos(cosAngle) * 180 / pi;

    metrics.angleErrorDeg = mean(angleDeg);
    metrics.angleErrorMedianDeg = median(angleDeg);
end
