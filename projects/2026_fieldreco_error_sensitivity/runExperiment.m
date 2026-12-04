function results = runExperiment()
% runExperiment  ポーズ推定誤差・個体校正誤差に対する感度（判断 Issue #34 の前提）
%
%   results = runExperiment()
%
%   実行方法（リポジトリルートで）:
%       run('startup.m');
%       addpath('projects/2026_fieldreco_error_sensitivity');
%       runExperiment
%
%   出力:
%       results - 結果の構造体配列。results/error_sensitivity.csv にも書き出す
%
%   誤差の入れ方（この実験の中心）:
%       再構成は**公称位置**（誤差ゼロの設計上の位置）で解く。
%       一方、音場は**真の位置**（誤差を加えた実際の位置）で標本化する。
%       これが「自分がどこに居るかを間違える」というポーズ推定誤差の正しいモデルである。
%       校正誤差は、標本化した複素音圧にカプセルごとの利得と位相を掛けることで入れる。
%       再構成側は利得 1・位相 0 を仮定する（校正されていると思って解く）。
%
%   誤差の相関構造:
%       ポーズ誤差はスナップショットごとに独立（トラッキングのジッタ）。
%       校正誤差はカプセルごとに1回だけ引き、全スナップショットで同じ値を使う
%       （同じ物理カプセルなので誤差も同じ）。config.m の該当箇所を参照。
%
%   これは合成データでの数値結果であり、実測ではない。

    cfg = config();

    if ~exist(cfg.outputDir, 'dir')
        mkdir(cfg.outputDir);
    end

    if exist('rng', 'builtin') || exist('rng', 'file')
        rng(cfg.randSeed);
    else
        rand('state', cfg.randSeed);  %#ok<RAND>
        randn('state', cfg.randSeed); %#ok<RAND>
    end

    % 掃引の定義: {誤差の種類, 値の列}
    sweeps = { ...
        'posSigmaM',   cfg.posSigmaList
        'angSigmaDeg', cfg.angSigmaList
        'gainSigmaDb', cfg.gainSigmaList
        'phaseSigmaDeg', cfg.phaseSigmaList };

    results = struct('sweep', {}, 'sigma', {}, 'regionSide', {}, 'freq', {}, ...
        'configKind', {}, 'nCapsule', {}, 'nSnapshot', {}, 'nSample', {}, ...
        'nmseDb', {}, 'angleErrDeg', {});

    nDone = 0;

    for iRegion = 1:numel(cfg.regionSideList)
        regionSide = cfg.regionSideList(iRegion);
        evalPos = cubeGrid(regionSide, cfg.gridPerAxis);
        trajAmplitude = cfg.trajAmplitudeRatio * regionSide;

        % 構成の一覧（公称の幾何。誤差は後で足す）
        configs = buildConfigList(cfg, trajAmplitude);

        for freq = cfg.freqList
            waveNumber = 2 * pi * freq / cfg.soundSpeed;
            angFreq = 2 * pi * freq;

            [truePressure, trueGradient] = synthMonopoleField(evalPos, cfg.srcPos, ...
                cfg.srcAmp, waveNumber);
            trueIntensity = calcIntensityFromField(truePressure, trueGradient, angFreq, cfg.rho);

            for iCfg = 1:numel(configs)
                thisCfg = configs(iCfg);

                for iSweep = 1:size(sweeps, 1)
                    sweepName = sweeps{iSweep, 1};
                    for sigma = sweeps{iSweep, 2}
                        errorSpec = struct('posSigmaM', 0, 'angSigmaDeg', 0, ...
                            'gainSigmaDb', 0, 'phaseSigmaDeg', 0);
                        errorSpec.(sweepName) = sigma;

                        metrics = evaluateWithError(cfg, thisCfg, errorSpec, ...
                            waveNumber, angFreq, evalPos, truePressure, trueIntensity);

                        row = struct();
                        row.sweep = sweepName;
                        row.sigma = sigma;
                        row.regionSide = regionSide;
                        row.freq = freq;
                        row.configKind = thisCfg.kind;
                        row.nCapsule = thisCfg.nCapsule;
                        row.nSnapshot = thisCfg.nSnapshot;
                        row.nSample = thisCfg.nCapsule * thisCfg.nSnapshot;
                        row.nmseDb = metrics.nmseDb;
                        row.angleErrDeg = metrics.angleErrDeg;
                        results(end + 1) = row; %#ok<AGROW>
                        nDone = nDone + 1;
                    end
                end
            end
        end
    end

    fprintf('runExperiment: %d 条件を評価しました\n', nDone);
    writeCsv(fullfile(cfg.outputDir, 'error_sensitivity.csv'), results);
    printSummary(cfg, results);
end

% ---------------------------------------------------------------- helpers

function configs = buildConfigList(cfg, trajAmplitude)
% 公称の計測幾何（カプセルのローカル座標・アレイ中心・姿勢）を作る
    configs = struct('kind', {}, 'nCapsule', {}, 'nSnapshot', {}, ...
        'capsulePos', {}, 'centerPos', {}, 'rotMat', {});

    for nCapsule = cfg.staticCapsuleList
        entry = struct();
        entry.kind = 'static';
        entry.nCapsule = nCapsule;
        entry.nSnapshot = 1;
        entry.capsulePos = sphericalArrayLayout(nCapsule, cfg.arrayRadius);
        entry.centerPos = [0; 0; 0];
        entry.rotMat = eye(3);
        configs(end + 1) = entry; %#ok<AGROW>
    end

    for nSnapshot = cfg.snapshotList
        [centerPos, rotMat] = trajectoryLissajous(nSnapshot, trajAmplitude, ...
            cfg.trajFreqRatio, false);
        entry = struct();
        entry.kind = 'moving';
        entry.nCapsule = cfg.movingCapsule;
        entry.nSnapshot = nSnapshot;
        entry.capsulePos = sphericalArrayLayout(cfg.movingCapsule, cfg.arrayRadius);
        entry.centerPos = centerPos;
        entry.rotMat = rotMat;
        configs(end + 1) = entry; %#ok<AGROW>
    end
end

function metrics = evaluateWithError(cfg, thisCfg, errorSpec, waveNumber, angFreq, ...
        evalPos, truePressure, trueIntensity)
% 1つの構成・1つの誤差条件について、試行を平均した NMSE と角度誤差を返す
    nCapsule = thisCfg.nCapsule;
    nSnapshot = thisCfg.nSnapshot;

    % 公称のマイク位置（再構成が使う位置）。誤差条件に依存しないので1回だけ作る
    nominalMicPos = buildMicPositions(thisCfg.capsulePos, thisCfg.centerPos, thisCfg.rotMat);

    nmseLin = zeros(1, cfg.nTrial);
    angleErr = zeros(1, cfg.nTrial);

    for trial = 1:cfg.nTrial
        % --- 真のアレイ中心・姿勢（ポーズ誤差を加える）
        trueCenter = thisCfg.centerPos;
        trueRot = thisCfg.rotMat;

        if errorSpec.posSigmaM > 0
            trueCenter = trueCenter + errorSpec.posSigmaM * randn(3, nSnapshot);
        end
        if errorSpec.angSigmaDeg > 0
            for t = 1:nSnapshot
                axisVec = randn(3, 1);
                if norm(axisVec) == 0
                    axisVec = [0; 0; 1];
                end
                angleRad = (errorSpec.angSigmaDeg * pi / 180) * randn();
                trueRot(:, :, t) = rotationFromAxisAngle(axisVec, angleRad) * trueRot(:, :, t);
            end
        end

        trueMicPos = buildMicPositions(thisCfg.capsulePos, trueCenter, trueRot);

        % --- 真の位置で音場を標本化
        micTrue = synthMonopoleField(trueMicPos, cfg.srcPos, cfg.srcAmp, waveNumber);

        % --- 校正誤差（カプセルごとに1回引き、全スナップショットで使い回す）
        capsuleGainDb = zeros(nCapsule, 1);
        capsulePhaseRad = zeros(nCapsule, 1);
        if errorSpec.gainSigmaDb > 0
            capsuleGainDb = errorSpec.gainSigmaDb * randn(nCapsule, 1);
        end
        if errorSpec.phaseSigmaDeg > 0
            capsulePhaseRad = (errorSpec.phaseSigmaDeg * pi / 180) * randn(nCapsule, 1);
        end
        capsuleFactor = (10 .^ (capsuleGainDb / 20)) .* exp(1i * capsulePhaseRad); % [nCapsule x 1]
        micMeasured = micTrue .* repmat(capsuleFactor, nSnapshot, 1);

        % --- 計測ノイズ
        signalPower = mean(abs(micMeasured) .^ 2);
        noiseStd = sqrt(signalPower / (10 ^ (cfg.snrDb / 10)) / 2);
        nMic = numel(micMeasured);
        micMeasured = micMeasured + noiseStd * (randn(nMic, 1) + 1i * randn(nMic, 1));

        % --- 公称位置で再構成する（＝自分の居場所と校正を信じて解く）
        model = estimateFieldKrr(nominalMicPos, micMeasured, waveNumber, cfg.regSelector);
        [estPressure, estGradient] = predictFieldKrr(model, evalPos);
        estIntensity = calcIntensityFromField(estPressure, estGradient, angFreq, cfg.rho);

        m = calcReconstructionError(truePressure, estPressure, trueIntensity, estIntensity);
        nmseLin(trial) = m.nmseLinear;
        angleErr(trial) = m.angleErrorDeg;
    end

    metrics = struct();
    metrics.nmseDb = 10 * log10(mean(nmseLin));
    metrics.angleErrDeg = mean(angleErr);
end

function writeCsv(outPath, results)
    fid = fopen(outPath, 'w');
    if fid == -1
        error('runExperiment: CSV を作成できません: %s', outPath);
    end
    fprintf(fid, ['sweep,sigma,regionSideM,freqHz,configKind,nCapsule,nSnapshot,', ...
        'nSample,nmseDb,angleErrDeg\n']);
    for i = 1:numel(results)
        r = results(i);
        fprintf(fid, '%s,%.6g,%.3f,%g,%s,%d,%d,%d,%.3f,%.3f\n', ...
            r.sweep, r.sigma, r.regionSide, r.freq, r.configKind, ...
            r.nCapsule, r.nSnapshot, r.nSample, r.nmseDb, r.angleErrDeg);
    end
    fclose(fid);
    fprintf('runExperiment: %d 行を書き出しました (%s)\n', numel(results), outPath);
end

function printSummary(cfg, results)
% 評価領域 0.10 m・1 kHz の表をコンソールへ出す
    regionSide = min(cfg.regionSideList);
    freq = 1000;
    fprintf('\n=== 自由音場 / 評価領域 %.2f m 立方 / %g Hz / SNR %d dB / 試行 %d 回 ===\n', ...
        regionSide, freq, cfg.snrDb, cfg.nTrial);
    fprintf('NMSE [dB]（低いほど良い）\n');

    sel = abs([results.regionSide] - regionSide) < 1e-9 & abs([results.freq] - freq) < 1e-9;
    rows = results(sel);

    sweepNames = {'posSigmaM', 'angSigmaDeg', 'gainSigmaDb', 'phaseSigmaDeg'};
    sweepLabels = {'位置誤差 [mm]', '角度誤差 [deg]', '感度誤差 [dB]', '位相誤差 [deg]'};
    sweepScale = [1000, 1, 1, 1];

    for s = 1:numel(sweepNames)
        sweepRows = rows(strcmp({rows.sweep}, sweepNames{s}));
        sigmas = unique([sweepRows.sigma]);
        fprintf('\n-- %s\n', sweepLabels{s});
        header = sprintf('%-22s', '構成');
        for sg = sigmas
            header = [header, sprintf('%9.3g', sg * sweepScale(s))]; %#ok<AGROW>
        end
        fprintf('%s\n', header);

        labels = {};
        masks = {};
        for nCapsule = cfg.staticCapsuleList
            labels{end + 1} = sprintf('静止 Q=%d (%dsample)', nCapsule, nCapsule); %#ok<AGROW>
            masks{end + 1} = strcmp({sweepRows.configKind}, 'static') ...
                & [sweepRows.nCapsule] == nCapsule; %#ok<AGROW>
        end
        for nSnapshot = cfg.snapshotList
            labels{end + 1} = sprintf('移動 T=%d (%dsample)', nSnapshot, 4 * nSnapshot); %#ok<AGROW>
            masks{end + 1} = strcmp({sweepRows.configKind}, 'moving') ...
                & [sweepRows.nSnapshot] == nSnapshot; %#ok<AGROW>
        end

        for i = 1:numel(labels)
            line = sprintf('%-22s', labels{i});
            for sg = sigmas
                pick = masks{i} & abs([sweepRows.sigma] - sg) < 1e-12;
                idx = find(pick, 1);
                if isempty(idx)
                    line = [line, sprintf('%9s', '-')]; %#ok<AGROW>
                else
                    line = [line, sprintf('%9.2f', sweepRows(idx).nmseDb)]; %#ok<AGROW>
                end
            end
            fprintf('%s\n', line);
        end
    end
    fprintf('\n');
end
