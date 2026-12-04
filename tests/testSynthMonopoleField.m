function testSynthMonopoleField()
% testSynthMonopoleField  合成モノポール音場の値・勾配・Helmholtz 残差・
%                         インテンシティの向きを検証（決定的・乱数なし）

    soundSpeed = 343.0;
    freq = 800;
    waveNumber = 2 * pi * freq / soundSpeed;
    rho = 1.2041;
    angFreq = 2 * pi * freq;

    % --- 1) 単一モノポール: 既知の解析値と一致する
    srcPos = [0; 0; 0];
    srcAmp = 2.5;
    evalPos = [0.8; 0.6; 0];    % 距離 1.0 m
    pressure = synthMonopoleField(evalPos, srcPos, srcAmp, waveNumber);
    expected = srcAmp * exp(-1i * waveNumber * 1.0) / (4 * pi * 1.0);
    assert(abs(pressure - expected) < 1e-12 * abs(expected), ...
        'testSynthMonopoleField: 単一モノポールの値が解析値と一致しない');

    % --- 2) 解析勾配と中心差分の一致（複数音源）
    srcPos = [ 1.2 -0.8  0.2
               0.3  1.0 -1.5
              -0.4  0.5  0.9 ];
    srcAmp = [1.0, 0.6 * exp(1i * 1.1), 0.35 * exp(-1i * 2.0)];
    evalPos = [0.11; -0.07; 0.05];
    [~, gradAnalytic] = synthMonopoleField(evalPos, srcPos, srcAmp, waveNumber);
    delta = 1e-6;
    gradNumeric = zeros(3, 1);
    for axis = 1:3
        stepVec = zeros(3, 1);
        stepVec(axis) = delta;
        plusVal = synthMonopoleField(evalPos + stepVec, srcPos, srcAmp, waveNumber);
        minusVal = synthMonopoleField(evalPos - stepVec, srcPos, srcAmp, waveNumber);
        gradNumeric(axis) = (plusVal - minusVal) / (2 * delta);
    end
    relErr = norm(gradAnalytic - gradNumeric) / norm(gradNumeric);
    assert(relErr < 1e-6, ...
        sprintf('testSynthMonopoleField: 勾配の相対誤差が大きい (%.3e)', relErr));

    % --- 3) Helmholtz 残差（音源外で 0）
    hStep = 1e-4;
    centerVal = synthMonopoleField(evalPos, srcPos, srcAmp, waveNumber);
    laplacian = 0;
    for axis = 1:3
        stepVec = zeros(3, 1);
        stepVec(axis) = hStep;
        plusVal = synthMonopoleField(evalPos + stepVec, srcPos, srcAmp, waveNumber);
        minusVal = synthMonopoleField(evalPos - stepVec, srcPos, srcAmp, waveNumber);
        laplacian = laplacian + (plusVal - 2 * centerVal + minusVal) / hStep ^ 2;
    end
    residual = abs(laplacian + waveNumber ^ 2 * centerVal);
    assert(residual / (waveNumber ^ 2 * abs(centerVal)) < 1e-4, ...
        'testSynthMonopoleField: Helmholtz 残差が大きい');

    % --- 4) 単一モノポールのインテンシティは音源から外向き（符号規約の確認）
    srcPosSingle = [0; 0; 0];
    evalDir = [0.6; -0.8; 0];     % 距離 1.0 m の方向
    [pSingle, gSingle] = synthMonopoleField(evalDir, srcPosSingle, 1.0, waveNumber);
    intensityVec = calcIntensityFromField(pSingle, gSingle, angFreq, rho);
    radialComp = sum(intensityVec .* evalDir) / norm(evalDir);
    assert(radialComp > 0, ...
        'testSynthMonopoleField: モノポールのインテンシティが外向きでない');
    % 遠方場では接線成分がほぼゼロ
    tangential = norm(intensityVec - radialComp * evalDir / norm(evalDir));
    assert(tangential < 1e-9 * abs(radialComp), ...
        'testSynthMonopoleField: モノポールのインテンシティに接線成分がある');

    % --- 5) 球面上の強度が 1/r^2 で減衰する（放射パワー保存）
    farPos = [2.0; 0; 0];
    nearPos = [1.0; 0; 0];
    [pFar, gFar] = synthMonopoleField(farPos, srcPosSingle, 1.0, waveNumber);
    [pNear, gNear] = synthMonopoleField(nearPos, srcPosSingle, 1.0, waveNumber);
    iFar = norm(calcIntensityFromField(pFar, gFar, angFreq, rho));
    iNear = norm(calcIntensityFromField(pNear, gNear, angFreq, rho));
    ratio = iNear / iFar;
    assert(abs(ratio - 4) < 1e-6 * 4, ...
        sprintf('testSynthMonopoleField: 1/r^2 減衰が成り立たない (比 %.6f)', ratio));
end
