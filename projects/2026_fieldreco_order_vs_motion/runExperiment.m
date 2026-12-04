function results = runExperiment()
% runExperiment  「移動1次 FOA」vs「静止高次」の音場再構成 NMSE 比較（Issue #28）
%
%   results = runExperiment()
%
%   実行方法（リポジトリルートで）:
%       run('startup.m');
%       addpath('projects/2026_fieldreco_order_vs_motion');
%       runExperiment
%
%   出力:
%       results - 結果の構造体配列。results/reconstruction_metrics.csv と
%                 results/quasistatic_conditions.csv にも書き出す
%
%   比較の設計（公平性のために明示する）:
%       - 条件 (A) 移動1次: 4カプセル（正四面体＝実機 FOA と同じ配置）の
%         アレイを3次元リサージュ軌道上の T 点に置く。計測値は 4*T 個。
%       - 条件 (B) 静止高次: 同じ半径の球面上に Q = {4,9,16,25} カプセルを
%         置いた静止アレイ（1〜4次アンビソニックスに必要な最小点数に対応）。
%         計測値は Q 個。
%       - **どちらもカプセルの生音圧をそのままカーネル補間に与える。**
%         球面調和（アンビソニックス）符号化を経由しない。符号化は
%         情報を落とす操作なので、生音圧を使うのは「その次数のマイクが
%         原理的に取れる情報の上限」を与える扱いになる。したがって
%         本比較は静止高次側にとって有利（甘い）方向の近似である。
%       - 再構成手法・評価領域・評価グリッド・音源・周波数・ノイズ・
%         正則化の選び方は両条件で完全に同一。
%       - T=1 の軌道点は原点なので、(A) T=1 は (B) Q=4 と厳密に同一条件。
%         表の中でこの2行が一致することが実装の検算になる。
%
%   前提（準静的仮定と LTI）:
%       - 音場は単一周波数の定常音場で、時不変（LTI）。
%       - 軌道上の各スナップショットを同一音場の瞬時標本として扱う
%         （Katzberg et al., JASA 141(5), 2017 の準静的仮定）。
%       - ドップラー効果・音源の時間変化・マイクの有限開口時間は
%         モデルに含めない。成立条件の数値は
%         results/quasistatic_conditions.csv に出す。
%
%   これは合成データでの数値結果であり、実測ではない。

    cfg = config();

    if ~exist(cfg.outputDir, 'dir')
        mkdir(cfg.outputDir);
    end

    % 乱数の再現性（MATLAB / Octave の両方で動く形）
    if exist('rng', 'builtin') || exist('rng', 'file')
        rng(cfg.randSeed);
    else
        rand('state', cfg.randSeed);  %#ok<RAND>
        randn('state', cfg.randSeed); %#ok<RAND>
    end

    results = struct('fieldType', {}, 'regionSide', {}, 'freq', {}, 'kr', {}, ...
        'configKind', {}, 'nCapsule', {}, 'nSnapshot', {}, 'rotateArray', {}, ...
        'nSample', {}, 'nmseDbLoocv', {}, 'nmseDbOracle', {}, ...
        'angleErrDegLoocv', {}, 'regParamLoocv', {}, 'regParamOracle', {});

    totalConfigs = 0;
    for iField = 1:numel(cfg.fieldTypeList)
        for iRegion = 1:numel(cfg.regionSideList)
            fieldType = cfg.fieldTypeList{iField};
            regionSide = cfg.regionSideList(iRegion);

            [srcPos, srcAmp] = buildSources(cfg, fieldType);
            evalPos = cubeGrid(regionSide, cfg.gridPerAxis);
            trajAmplitude = cfg.trajAmplitudeRatio * regionSide;

            for freq = cfg.freqList
                waveNumber = 2 * pi * freq / cfg.soundSpeed;
                angFreq = 2 * pi * freq;

                [truePressure, trueGradient] = synthMonopoleField(evalPos, srcPos, srcAmp, waveNumber);
                trueIntensity = calcIntensityFromField(truePressure, trueGradient, angFreq, cfg.rho);

                % --- 条件 (B) 静止高次（回転は無関係なので1回だけ）
                for nCapsule = cfg.staticCapsuleList
                    micPos = buildMicPositions(sphericalArrayLayout(nCapsule, cfg.arrayRadius), ...
                        [0; 0; 0]);
                    row = evaluateConfig(cfg, micPos, srcPos, srcAmp, waveNumber, angFreq, ...
                        evalPos, truePressure, trueIntensity);
                    row.fieldType = fieldType;
                    row.regionSide = regionSide;
                    row.freq = freq;
                    row.kr = waveNumber * cfg.arrayRadius;
                    row.configKind = 'static';
                    row.nCapsule = nCapsule;
                    row.nSnapshot = 1;
                    row.rotateArray = false;
                    results(end + 1) = row; %#ok<AGROW>
                    totalConfigs = totalConfigs + 1;
                end

                % --- 条件 (A) 移動1次（回転あり / なし）
                for iRot = 1:numel(cfg.rotateArrayList)
                    rotateArray = cfg.rotateArrayList(iRot);
                    for nSnapshot = cfg.snapshotList
                        [centerPos, rotMat] = trajectoryLissajous(nSnapshot, trajAmplitude, ...
                            cfg.trajFreqRatio, rotateArray);
                        micPos = buildMicPositions( ...
                            sphericalArrayLayout(cfg.movingCapsule, cfg.arrayRadius), ...
                            centerPos, rotMat);
                        row = evaluateConfig(cfg, micPos, srcPos, srcAmp, waveNumber, angFreq, ...
                            evalPos, truePressure, trueIntensity);
                        row.fieldType = fieldType;
                        row.regionSide = regionSide;
                        row.freq = freq;
                        row.kr = waveNumber * cfg.arrayRadius;
                        row.configKind = 'moving';
                        row.nCapsule = cfg.movingCapsule;
                        row.nSnapshot = nSnapshot;
                        row.rotateArray = rotateArray;
                        results(end + 1) = row; %#ok<AGROW>
                        totalConfigs = totalConfigs + 1;
                    end
                end
            end
        end
    end

    fprintf('runExperiment: %d 条件を評価しました\n', totalConfigs);

    writeMetricsCsv(fullfile(cfg.outputDir, 'reconstruction_metrics.csv'), results);
    writeQuasiStaticCsv(fullfile(cfg.outputDir, 'quasistatic_conditions.csv'), cfg);
    printSummary(cfg, results);
end

% ---------------------------------------------------------------- helpers

function [srcPos, srcAmp] = buildSources(cfg, fieldType)
% 自由音場なら実音源のみ、室条件なら鏡像音源を展開する
    switch fieldType
        case 'free'
            srcPos = cfg.srcPos;
            srcAmp = cfg.srcAmp;
        case 'room'
            [srcPos, srcAmp] = imageSourceMonopoles(cfg.srcPos, cfg.srcAmp, ...
                cfg.roomSize, cfg.roomOrigin, cfg.roomReflCoef, cfg.roomMaxOrder);
        otherwise
            error('runExperiment: 不明な fieldType: %s', fieldType);
    end
end

function row = evaluateConfig(cfg, micPos, srcPos, srcAmp, waveNumber, angFreq, ...
        evalPos, truePressure, trueIntensity)
% 1つの計測配置について、ノイズ実現を平均した NMSE と角度誤差を返す
    micTrue = synthMonopoleField(micPos, srcPos, srcAmp, waveNumber);
    nMic = numel(micTrue);

    signalPower = mean(abs(micTrue) .^ 2);
    noiseStd = sqrt(signalPower / (10 ^ (cfg.snrDb / 10)) / 2);  % 実部・虚部それぞれ

    nmseLinLoocv = zeros(1, cfg.nNoiseTrial);
    nmseLinOracle = zeros(1, cfg.nNoiseTrial);
    angleErr = zeros(1, cfg.nNoiseTrial);
    regLoocv = zeros(1, cfg.nNoiseTrial);
    regOracle = zeros(1, cfg.nNoiseTrial);

    for trial = 1:cfg.nNoiseTrial
        noise = noiseStd * (randn(nMic, 1) + 1i * randn(nMic, 1));
        micMeasured = micTrue + noise;

        model = estimateFieldKrr(micPos, micMeasured, waveNumber, cfg.regSelector);
        regLoocv(trial) = model.regParam;
        [estPressure, estGradient] = predictFieldKrr(model, evalPos);
        estIntensity = calcIntensityFromField(estPressure, estGradient, angFreq, cfg.rho);
        metrics = calcReconstructionError(truePressure, estPressure, trueIntensity, estIntensity);
        nmseLinLoocv(trial) = metrics.nmseLinear;
        angleErr(trial) = metrics.angleErrorDeg;

        % oracle（真値を見て最良の lambda を選ぶ。実装不可能な参考値）
        bestLin = Inf;
        bestLambda = NaN;
        for lambda = cfg.oracleRegCandidates
            oracleModel = refitFieldKrr(model, lambda);
            oracleP = predictFieldKrr(oracleModel, evalPos);
            oracleMetrics = calcReconstructionError(truePressure, oracleP);
            if oracleMetrics.nmseLinear < bestLin
                bestLin = oracleMetrics.nmseLinear;
                bestLambda = lambda;
            end
        end
        nmseLinOracle(trial) = bestLin;
        regOracle(trial) = bestLambda;
    end

    row = struct();
    row.fieldType = '';
    row.regionSide = NaN;
    row.freq = NaN;
    row.kr = NaN;
    row.configKind = '';
    row.nCapsule = NaN;
    row.nSnapshot = NaN;
    row.rotateArray = false;
    row.nSample = nMic;
    row.nmseDbLoocv = 10 * log10(mean(nmseLinLoocv));
    row.nmseDbOracle = 10 * log10(mean(nmseLinOracle));
    row.angleErrDegLoocv = mean(angleErr);
    row.regParamLoocv = median(regLoocv);
    row.regParamOracle = median(regOracle);
end

function writeMetricsCsv(outPath, results)
    fid = fopen(outPath, 'w');
    if fid == -1
        error('runExperiment: CSV を作成できません: %s', outPath);
    end
    fprintf(fid, ['fieldType,regionSideM,freqHz,kr,configKind,nCapsule,nSnapshot,', ...
        'rotateArray,nSample,nmseDbLoocv,nmseDbOracle,angleErrDegLoocv,', ...
        'regParamLoocv,regParamOracle\n']);
    for i = 1:numel(results)
        r = results(i);
        fprintf(fid, '%s,%.3f,%g,%.4f,%s,%d,%d,%d,%d,%.3f,%.3f,%.3f,%.3e,%.3e\n', ...
            r.fieldType, r.regionSide, r.freq, r.kr, r.configKind, ...
            r.nCapsule, r.nSnapshot, double(r.rotateArray), r.nSample, ...
            r.nmseDbLoocv, r.nmseDbOracle, r.angleErrDegLoocv, ...
            r.regParamLoocv, r.regParamOracle);
    end
    fclose(fid);
    fprintf('runExperiment: %d 行を書き出しました (%s)\n', numel(results), outPath);
end

function writeQuasiStaticCsv(outPath, cfg)
% 準静的仮定の成立条件を数値で出す。
%   走査速度 v を手持ち走査の参照値として与え、
%   1解析窓の間にアレイが進む距離が波長に対して何割かを出す。
    windowSec = cfg.assumedNfft / cfg.assumedFs;
    scanSpeedList = [0.2 0.5 1.0];   % [m/s] 手持ち走査の参照値

    fid = fopen(outPath, 'w');
    if fid == -1
        error('runExperiment: CSV を作成できません: %s', outPath);
    end
    fprintf(fid, ['regionSideM,trajLengthM,scanSpeedMps,machNumber,', ...
        'scanDurationSec,windowSec,displacementPerWindowM,freqHz,wavelengthM,', ...
        'displacementPerWavelength\n']);

    for regionSide = cfg.regionSideList
        trajAmplitude = cfg.trajAmplitudeRatio * regionSide;
        trajLength = lissajousLength(trajAmplitude, cfg.trajFreqRatio);
        for scanSpeed = scanSpeedList
            machNumber = scanSpeed / cfg.soundSpeed;
            scanDuration = trajLength / scanSpeed;
            displacement = scanSpeed * windowSec;
            for freq = cfg.freqList
                wavelength = cfg.soundSpeed / freq;
                fprintf(fid, '%.3f,%.4f,%.3f,%.5f,%.3f,%.6f,%.5f,%g,%.4f,%.4f\n', ...
                    regionSide, trajLength, scanSpeed, machNumber, scanDuration, ...
                    windowSec, displacement, freq, wavelength, displacement / wavelength);
            end
        end
    end
    fclose(fid);
    fprintf('runExperiment: 準静的仮定の条件を書き出しました (%s)\n', outPath);
end

function len = lissajousLength(amplitude, freqRatio)
% リサージュ閉曲線の全長を細かいサンプルで数値積分する
    nDense = 20000;
    dense = trajectoryLissajous(nDense, amplitude, freqRatio, false);
    closed = [dense, dense(:, 1)];
    len = sum(sqrt(sum(diff(closed, 1, 2) .^ 2, 1)));
end

function printSummary(cfg, results)
% 主条件（自由音場・大きい評価領域・回転なし）の表をコンソールへ出す
    regionSide = max(cfg.regionSideList);
    fprintf('\n=== 主条件: 自由音場 / 評価領域 %.2f m 立方 / 回転なし / SNR %d dB ===\n', ...
        regionSide, cfg.snrDb);
    fprintf('NMSE [dB]（LOOCV で lambda 選択、低いほど良い）\n');

    isMain = strcmp({results.fieldType}, 'free') ...
        & abs([results.regionSide] - regionSide) < 1e-9 ...
        & ~[results.rotateArray];
    mainRows = results(isMain);

    header = sprintf('%-28s', '条件');
    for freq = cfg.freqList
        header = [header, sprintf('%10s', sprintf('%gHz', freq))]; %#ok<AGROW>
    end
    fprintf('%s\n', header);

    for nCapsule = cfg.staticCapsuleList
        label = sprintf('静止 Q=%d (%d次相当, %dsample)', nCapsule, ...
            round(sqrt(nCapsule)) - 1, nCapsule);
        printRow(mainRows, label, cfg.freqList, ...
            strcmp({mainRows.configKind}, 'static') & [mainRows.nCapsule] == nCapsule);
    end
    for nSnapshot = cfg.snapshotList
        label = sprintf('移動 FOA T=%d (%dsample)', nSnapshot, 4 * nSnapshot);
        printRow(mainRows, label, cfg.freqList, ...
            strcmp({mainRows.configKind}, 'moving') & [mainRows.nSnapshot] == nSnapshot);
    end
    fprintf('\n');
end

function printRow(rows, label, freqList, mask)
    line = sprintf('%-28s', label);
    for freq = freqList
        sel = mask & abs([rows.freq] - freq) < 1e-9;
        idx = find(sel, 1);
        if isempty(idx)
            line = [line, sprintf('%10s', '-')]; %#ok<AGROW>
        else
            line = [line, sprintf('%10.2f', rows(idx).nmseDbLoocv)]; %#ok<AGROW>
        end
    end
    fprintf('%s\n', line);
end
