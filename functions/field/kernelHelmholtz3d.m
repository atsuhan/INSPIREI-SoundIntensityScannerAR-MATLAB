function [kernelMat, kernelGrad] = kernelHelmholtz3d(posA, posB, waveNumber)
% kernelHelmholtz3d  3次元等方平面波事前分布に対応する Helmholtz 再生核
%
%   kernelMat = kernelHelmholtz3d(posA, posB, waveNumber)
%   [kernelMat, kernelGrad] = kernelHelmholtz3d(posA, posB, waveNumber)
%
%   入力:
%       posA       - 評価点 [3 x M] [m]
%       posB       - 基底点（計測点）[3 x N] [m]
%       waveNumber - 波数 k = omega/c [rad/m]（> 0）
%
%   出力:
%       kernelMat  - 核行列 [M x N]（実数）
%                    kernelMat(m,n) = j0(k * |posA(:,m) - posB(:,n)|)
%       kernelGrad - 核の posA についての勾配 [3 x M x N]（実数）
%
%   定義と物理的根拠:
%       3次元の全方向に等方な平面波分布を事前分布として仮定したときの
%       音場のカーネル（Ueno-Koyama 系の物理拘束つきカーネル補間）は
%           kappa(r, r') = j0(k*|r - r'|) = sin(k*d)/(k*d),   d = |r - r'|
%       となる。j0 は0次球ベッセル関数で、これは原点対称な
%       Helmholtz 方程式の解そのものなので、
%           (lap_r + k^2) kappa(r, r') = 0
%       を厳密に満たす。したがってこの核で張られた補間結果は
%       「必ず波動方程式（Helmholtz 方程式）を満たす音場」になる。
%       ニューラルネットのように損失項で近似的に物理を課すのではなく、
%       関数空間の側で厳密に課す点が物理拘束つきカーネル補間の利点である。
%
%       勾配（d = |r - r'| > 0）:
%           kappa = g(x),  x = k*d,  g(x) = sin(x)/x
%           d kappa / d r = k * g'(x) * (r - r')/d
%           g'(x) = (x*cos(x) - sin(x)) / x^2
%       d -> 0 では g(x) = 1 - x^2/6 + x^4/120 - ...,
%       g'(x) = -x/3 + x^3/30 - ... を用いる（0除算を避ける）。
%       x = 0 では勾配は 0。
%
%   実装上の注意:
%       - Signal Processing Toolbox 等の Toolbox に依存しない
%         （sin / cos のみ）。besselj も使わない。
%       - 核は実数対称。x が小さい領域では Taylor 展開に切り替える。
%
%   出典:
%       - N. Ueno, S. Koyama, H. Saruwatari, "Sound Field Recording Using
%         Distributed Microphones Based on Harmonic Analysis of Infinite
%         Order", IEEE SPL, vol. 25, no. 1, pp. 135-139, 2018.
%       - N. Ueno and S. Koyama, "Kernel Interpolation of Sound Fields",
%         Foundations and Trends in Signal Processing, 2025.
%         https://arxiv.org/abs/2503.10016
%       - S. Koyama et al., "Physics-Informed Machine Learning for Sound
%         Field Estimation", IEEE Signal Processing Magazine, vol. 41,
%         no. 6, pp. 60-71, 2024. DOI: 10.1109/MSP.2024.3465896

    assert(size(posA, 1) == 3, 'kernelHelmholtz3d: posA は [3 x M] で指定してください');
    assert(size(posB, 1) == 3, 'kernelHelmholtz3d: posB は [3 x N] で指定してください');
    assert(isscalar(waveNumber) && waveNumber > 0, ...
        'kernelHelmholtz3d: waveNumber は正のスカラーで指定してください');

    nA = size(posA, 2);
    nB = size(posB, 2);

    % 差分ベクトル（posA - posB）を [3 x M x N] で持つ
    diffVec = zeros(3, nA, nB);
    for axis = 1:3
        diffVec(axis, :, :) = repmat(posA(axis, :).', 1, nB) - repmat(posB(axis, :), nA, 1);
    end

    dist = reshape(sqrt(sum(diffVec .^ 2, 1)), nA, nB);   % [M x N]
    arg = waveNumber * dist;                               % x = k*d

    % 小引数の閾値。x < smallArg では Taylor 展開を使う
    smallArg = 1e-6;
    isSmall = arg < smallArg;

    kernelMat = zeros(nA, nB);
    kernelMat(~isSmall) = sin(arg(~isSmall)) ./ arg(~isSmall);
    kernelMat(isSmall) = 1 - arg(isSmall) .^ 2 / 6 + arg(isSmall) .^ 4 / 120;

    if nargout < 2
        return;
    end

    % g'(x)
    gPrime = zeros(nA, nB);
    gPrime(~isSmall) = (arg(~isSmall) .* cos(arg(~isSmall)) - sin(arg(~isSmall))) ...
        ./ (arg(~isSmall) .^ 2);
    gPrime(isSmall) = -arg(isSmall) / 3 + arg(isSmall) .^ 3 / 30;

    % d kappa / d r = k * g'(x) * (r - r')/d
    % d = 0 では勾配 0（unitVec を 0 にする）
    radialScale = zeros(nA, nB);
    nonZero = dist > 0;
    radialScale(nonZero) = waveNumber * gPrime(nonZero) ./ dist(nonZero);

    kernelGrad = diffVec .* repmat(reshape(radialScale, 1, nA, nB), 3, 1, 1);
end
