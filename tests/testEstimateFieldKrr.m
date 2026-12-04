function testEstimateFieldKrr()
% testEstimateFieldKrr  カーネル補間の補間性・外挿の振る舞い・LOOCV 選択を検証
%
%   乱数を使わず決定的に検証する（Octave/MATLAB 共通）。

    soundSpeed = 343.0;
    freq = 500;
    waveNumber = 2 * pi * freq / soundSpeed;

    srcPos = [ 1.2 -0.8
               0.3  1.0
              -0.4  0.5 ];
    srcAmp = [1.0, 0.6 * exp(1i * 1.1)];

    % 計測点: 0.3m 立方の 4x4x4 グリッド（64点）
    micPos = cubeGrid(0.3, 4);
    micPressure = synthMonopoleField(micPos, srcPos, srcAmp, waveNumber);

    % --- 1) 計測点そのものはほぼ厳密に再現される（小さな lambda）
    model = estimateFieldKrr(micPos, micPressure, waveNumber, 1e-10);
    fitted = predictFieldKrr(model, micPos);
    fitErr = calcReconstructionError(micPressure, fitted);
    assert(fitErr.nmseDb < -60, ...
        sprintf('testEstimateFieldKrr: 計測点の当てはめ NMSE が悪い (%.2f dB)', fitErr.nmseDb));

    % --- 2) 計測点の内側の未知点も再現される（補間）
    evalPos = cubeGrid(0.2, 3);
    truthInner = synthMonopoleField(evalPos, srcPos, srcAmp, waveNumber);
    estInner = predictFieldKrr(model, evalPos);
    innerErr = calcReconstructionError(truthInner, estInner);
    assert(innerErr.nmseDb < -20, ...
        sprintf('testEstimateFieldKrr: 内側の補間 NMSE が悪い (%.2f dB)', innerErr.nmseDb));

    % --- 3) 推定音場も Helmholtz 方程式を満たす（核が解析解なので構造的に満たす）
    probePos = [0.04; -0.02; 0.06];
    hStep = 1e-4;
    centerVal = predictFieldKrr(model, probePos);
    laplacian = 0;
    for axis = 1:3
        stepVec = zeros(3, 1);
        stepVec(axis) = hStep;
        plusVal = predictFieldKrr(model, probePos + stepVec);
        minusVal = predictFieldKrr(model, probePos - stepVec);
        laplacian = laplacian + (plusVal - 2 * centerVal + minusVal) / hStep ^ 2;
    end
    residual = abs(laplacian + waveNumber ^ 2 * centerVal);
    assert(residual / (waveNumber ^ 2 * abs(centerVal)) < 1e-4, ...
        'testEstimateFieldKrr: 推定音場の Helmholtz 残差が大きい');

    % --- 4) 解析勾配と中心差分の一致
    [~, gradAnalytic] = predictFieldKrr(model, probePos);
    delta = 1e-6;
    gradNumeric = zeros(3, 1);
    for axis = 1:3
        stepVec = zeros(3, 1);
        stepVec(axis) = delta;
        plusVal = predictFieldKrr(model, probePos + stepVec);
        minusVal = predictFieldKrr(model, probePos - stepVec);
        gradNumeric(axis) = (plusVal - minusVal) / (2 * delta);
    end
    relErr = norm(gradAnalytic - gradNumeric) / norm(gradNumeric);
    assert(relErr < 1e-5, ...
        sprintf('testEstimateFieldKrr: 推定勾配の相対誤差が大きい (%.3e)', relErr));

    % --- 5) 計測点が狭い領域にしか無い場合、遠い点の推定は悪化する（外挿の限界）
    narrowPos = cubeGrid(0.05, 3);
    narrowPressure = synthMonopoleField(narrowPos, srcPos, srcAmp, waveNumber);
    narrowModel = estimateFieldKrr(narrowPos, narrowPressure, waveNumber, 1e-10);
    farPos = cubeGrid(0.6, 3);
    truthFar = synthMonopoleField(farPos, srcPos, srcAmp, waveNumber);
    estFar = predictFieldKrr(narrowModel, farPos);
    farErr = calcReconstructionError(truthFar, estFar);
    assert(farErr.nmseDb > innerErr.nmseDb, ...
        '狭い開口からの外挿が、広い開口からの補間より良くなっている（想定外）');

    % --- 6) LOOCV による lambda 選択が動き、候補列から選ばれている
    loocvModel = estimateFieldKrr(micPos, micPressure, waveNumber, 'loocv');
    assert(isfield(loocvModel, 'loocvError') && numel(loocvModel.loocvError) == numel(loocvModel.regCandidates), ...
        'testEstimateFieldKrr: LOOCV の誤差列が返っていない');
    assert(any(abs(loocvModel.regCandidates - loocvModel.regParam) < eps), ...
        'testEstimateFieldKrr: 選ばれた lambda が候補列に含まれていない');
    loocvEst = predictFieldKrr(loocvModel, evalPos);
    loocvErr = calcReconstructionError(truthInner, loocvEst);
    assert(loocvErr.nmseDb < -20, ...
        sprintf('testEstimateFieldKrr: LOOCV 選択時の補間 NMSE が悪い (%.2f dB)', loocvErr.nmseDb));

    % --- 7) 不正入力の検出
    caughtCount = 0;
    try
        estimateFieldKrr(micPos(1:2, :), micPressure, waveNumber, 1e-6);
    catch
        caughtCount = caughtCount + 1;
    end
    try
        estimateFieldKrr(micPos, micPressure(1:10), waveNumber, 1e-6);
    catch
        caughtCount = caughtCount + 1;
    end
    try
        estimateFieldKrr(micPos, micPressure, waveNumber, -1);
    catch
        caughtCount = caughtCount + 1;
    end
    assert(caughtCount == 3, ...
        sprintf('testEstimateFieldKrr: 不正入力の検出が %d/3 件しかない', caughtCount));
end
