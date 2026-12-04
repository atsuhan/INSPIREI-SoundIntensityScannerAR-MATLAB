function cfg = config()
% config  「移動1次 vs 静止高次」比較実験の設定（Issue #28）
%
%   cfg = config()
%
%   この実験の問い:
%       「移動して多数の位置で測る」ことが「高次で1点で測る」ことを
%       どこまで代替できるか。合成音場での数値比較であり、実測ではない。
%
%   すべての条件はここに集約し、runExperiment.m にはハードコードしない。

    cfg = struct();

    % --- 媒質（calcAirProperties 未実装のため 20degC, 1atm, 乾燥空気の標準値を直接置く）
    cfg.soundSpeed = 343.0;      % [m/s]
    cfg.rho = 1.2041;            % [kg/m^3]

    % --- 周波数（単一周波数ごとに独立に解く。定常・狭帯域の仮定）
    cfg.freqList = [200 500 1000 2000 4000];   % [Hz]

    % --- アレイ（全条件で同一半径。違いは「カプセル数」と「移動するか」だけ）
    cfg.arrayRadius = 0.042;     % [m]（Eigenmike em32 と同じ 42mm を参照値に採用）

    % --- 条件 (B): 静止・高次相当。カプセル数 Q = (N+1)^2
    %     Miotello et al. arXiv:2407.18732 の Q={4,9,16,25}（1〜4次）に対応
    cfg.staticCapsuleList = [4 9 16 25];

    % --- 条件 (A): 移動・1次（FOA、4カプセル）。スナップショット数 T
    cfg.movingCapsule = 4;
    cfg.snapshotList = [1 2 4 8 16 32 64];

    % --- 評価領域（立方体）。L が小さいほど静止高次アレイに有利な条件
    cfg.regionSideList = [0.10 0.40];   % [m]
    cfg.gridPerAxis = 5;                 % 5^3 = 125 点

    % --- 軌道（評価領域の内側に収める）
    cfg.trajAmplitudeRatio = 0.45;   % 振幅 = regionSide * この比（=> 軌道は領域内）
    cfg.trajFreqRatio = [2 3 5];     % 互いに素
    cfg.rotateArrayList = [false true];  % 回転の有無を比較する

    % --- 音源（評価領域の外に置く。定常点音源）
    cfg.srcPos = [ 1.20 -0.80  0.20
                   0.30  1.00 -1.50
                  -0.40  0.50  0.90 ];      % [3 x 3] [m]
    cfg.srcAmp = [1.0, 0.6 * exp(1i * 1.1), 0.35 * exp(-1i * 2.0)];

    % --- 室の反射（主条件は自由音場。'room' はロバスト性確認用）
    cfg.fieldTypeList = {'free', 'room'};
    cfg.roomSize = [4.0 3.2 2.6];       % [m]
    cfg.roomOrigin = [-1.6; -1.4; -1.2]; % [m]（評価領域が室の内側に入る）
    cfg.roomReflCoef = 0.6;              % 周波数独立の実数反射係数（単純化）
    cfg.roomMaxOrder = 1;                % 鏡像の最大次数

    % --- 計測ノイズ
    cfg.snrDb = 30;              % 計測点ごとの複素白色雑音 SNR [dB]
    cfg.nNoiseTrial = 8;         % ノイズ実現数（結果は平均）
    cfg.randSeed = 20261205;     % 乱数シード（再現性のため固定）

    % --- 正則化
    %     'loocv' = 計測値だけから閉形式 LOOCV で選ぶ（実装可能な選択法）
    %     あわせて真値を見て最良の lambda も出す（oracle、参考値）
    cfg.regSelector = 'loocv';
    cfg.oracleRegCandidates = 10 .^ (-8:0.5:0);

    % --- 準静的仮定の確認に使う計測条件（軌道上の移動速度を算出するため）
    %     calcCrossSpectrum の既定 nfft=1024、fs=48kHz を想定した1窓の長さ
    cfg.assumedFs = 48000;       % [Hz]
    cfg.assumedNfft = 1024;      % 1窓 = 1024/48000 = 21.3 ms

    % --- 出力
    thisDir = fileparts(mfilename('fullpath'));
    cfg.outputDir = fullfile(thisDir, 'results');
end
