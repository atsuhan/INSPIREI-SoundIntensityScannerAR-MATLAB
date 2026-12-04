function testKernelHelmholtz3d()
% testKernelHelmholtz3d  Helmholtz 再生核の値・対称性・勾配・波動方程式を検証
%
%   乱数を使わず決定的に検証する（Octave/MATLAB 共通）。

    waveNumber = 2 * pi * 1000 / 343.0;   % f=1kHz, c=343 m/s

    % --- 1) kappa(r,r) = 1（距離0での値）
    origin = [0; 0; 0];
    kSelf = kernelHelmholtz3d(origin, origin, waveNumber);
    assert(abs(kSelf - 1) < 1e-12, ...
        sprintf('testKernelHelmholtz3d: kappa(r,r) が 1 でない (%.3e)', kSelf));

    % --- 2) 既知の値との一致: j0(x) = sin(x)/x
    dist = 0.137;
    posA = [dist; 0; 0];
    expected = sin(waveNumber * dist) / (waveNumber * dist);
    actual = kernelHelmholtz3d(posA, origin, waveNumber);
    assert(abs(actual - expected) < 1e-12, ...
        sprintf('testKernelHelmholtz3d: j0 の値が一致しない (%.3e vs %.3e)', actual, expected));

    % --- 3) 対称性と回転不変性（距離だけに依存する）
    dirs = [1 0 0; 0 1 0; 0 0 1; 1 1 1]';
    for i = 1:size(dirs, 2)
        unitDir = dirs(:, i) / norm(dirs(:, i));
        val = kernelHelmholtz3d(dist * unitDir, origin, waveNumber);
        assert(abs(val - expected) < 1e-12, ...
            'testKernelHelmholtz3d: 核が方向に依存している（等方でない）');
    end
    matAB = kernelHelmholtz3d(dirs * 0.1, dirs * 0.1, waveNumber);
    assert(max(max(abs(matAB - matAB.'))) < 1e-12, ...
        'testKernelHelmholtz3d: 核行列が対称でない');

    % --- 4) 解析勾配と中心差分の一致
    basePos = [0.03; -0.07; 0.11];
    evalPos = [0.21; 0.13; -0.05];
    [~, gradAnalytic] = kernelHelmholtz3d(evalPos, basePos, waveNumber);
    gradAnalytic = gradAnalytic(:, 1, 1);
    delta = 1e-6;
    gradNumeric = zeros(3, 1);
    for axis = 1:3
        stepVec = zeros(3, 1);
        stepVec(axis) = delta;
        plusVal = kernelHelmholtz3d(evalPos + stepVec, basePos, waveNumber);
        minusVal = kernelHelmholtz3d(evalPos - stepVec, basePos, waveNumber);
        gradNumeric(axis) = (plusVal - minusVal) / (2 * delta);
    end
    relErr = norm(gradAnalytic - gradNumeric) / norm(gradNumeric);
    assert(relErr < 1e-6, ...
        sprintf('testKernelHelmholtz3d: 勾配の相対誤差が大きい (%.3e)', relErr));

    % --- 5) 距離0での勾配は0
    [~, gradAtZero] = kernelHelmholtz3d(basePos, basePos, waveNumber);
    assert(norm(gradAtZero(:)) < 1e-12, ...
        'testKernelHelmholtz3d: 距離0での勾配が0でない');

    % --- 6) Helmholtz 方程式 (lap + k^2) kappa = 0 を数値ラプラシアンで確認
    hStep = 1e-4;
    centerVal = kernelHelmholtz3d(evalPos, basePos, waveNumber);
    laplacian = 0;
    for axis = 1:3
        stepVec = zeros(3, 1);
        stepVec(axis) = hStep;
        plusVal = kernelHelmholtz3d(evalPos + stepVec, basePos, waveNumber);
        minusVal = kernelHelmholtz3d(evalPos - stepVec, basePos, waveNumber);
        laplacian = laplacian + (plusVal - 2 * centerVal + minusVal) / hStep ^ 2;
    end
    residual = abs(laplacian + waveNumber ^ 2 * centerVal);
    reference = waveNumber ^ 2 * abs(centerVal);
    assert(residual / reference < 1e-4, ...
        sprintf('testKernelHelmholtz3d: Helmholtz 残差が大きい (相対 %.3e)', residual / reference));
end
