function cfg = config()
% config  ポーズ推定誤差・個体校正誤差に対する感度の実験設定
%
%   cfg = config()
%
%   この実験の問い（判断 Issue #34 が判断の前提として挙げた2件）:
%       1. ポーズ推定誤差が入ったとき、移動1次 FOA はどこまで持つか。
%          悪ければ移動方式そのものが成立しない。
%       2. 個体校正誤差に対して、静止高次と移動1次のどちらが弱いか。
%          既存決定「支配項は次数でなく個体校正」の検証になる。
%
%   前提の実験は projects/2026_fieldreco_order_vs_motion（Issue #28）。
%   合成音場の仕様・評価指標・比較条件はそちらと同一にして、誤差だけを足す。
%   すべての条件はここに集約し、runExperiment.m にハードコードしない。

    cfg = struct();

    % --- 媒質（Issue #28 と同一）
    cfg.soundSpeed = 343.0;      % [m/s]
    cfg.rho = 1.2041;            % [kg/m^3]

    % --- 周波数（#28 の 200 Hz は誤差に鈍いので外し、4点に絞る）
    cfg.freqList = [500 1000 2000 4000];   % [Hz]

    % --- アレイ（#28 と同一）
    cfg.arrayRadius = 0.042;     % [m]

    % --- 比較する構成（#28 の主要な行だけに絞る）
    %     configKind: 'static' は静止 Q カプセル、'moving' は 4 カプセル × T
    cfg.staticCapsuleList = [9 25];          % 2次・4次相当
    cfg.movingCapsule = 4;
    cfg.snapshotList = [8 16 64];

    % --- 評価領域（#28 と同一）
    cfg.regionSideList = [0.10 0.40];   % [m]
    cfg.gridPerAxis = 5;                 % 5^3 = 125 点

    % --- 軌道（#28 と同一）
    cfg.trajAmplitudeRatio = 0.45;
    cfg.trajFreqRatio = [2 3 5];

    % --- 音源（#28 と同一）。自由音場のみ（室条件は #28 で結論が変わらないと確認済み）
    cfg.srcPos = [ 1.20 -0.80  0.20
                   0.30  1.00 -1.50
                  -0.40  0.50  0.90 ];
    cfg.srcAmp = [1.0, 0.6 * exp(1i * 1.1), 0.35 * exp(-1i * 2.0)];

    % --- 計測ノイズ（#28 と同一。誤差ゼロの行が #28 と一致することの検算になる）
    cfg.snrDb = 30;

    % --- 誤差の掃引（1種類ずつ独立に振る。他の誤差は 0 にする）
    %     posSigma   : ポーズの位置誤差の標準偏差 [m]（各軸独立）
    %     angSigma   : ポーズの角度誤差の標準偏差 [deg]（ランダム軸まわり）
    %     gainSigma  : カプセルごとの感度誤差の標準偏差 [dB]
    %     phaseSigma : カプセルごとの位相誤差の標準偏差 [deg]
    cfg.posSigmaList = [0 0.001 0.002 0.005 0.010 0.020];   % [m] = 0..20 mm
    cfg.angSigmaList = [0 1 2 5 10];                         % [deg]
    cfg.gainSigmaList = [0 0.25 0.5 1.0 2.0];                % [dB]
    cfg.phaseSigmaList = [0 1 2 5 10];                       % [deg]

    % --- 誤差の相関構造（この実験の最も重要な設計）
    %     ポーズ誤差: スナップショットごとに独立に引く（トラッキングのジッタ・ドリフト）。
    %       静止アレイは T=1 なので 1 回しか引かない（＝トラッキングをほぼ要求しない）。
    %     校正誤差: カプセルごとに1回引き、全スナップショットで同じ値を使い回す。
    %       **同じ物理カプセルなので誤差も同じ**という現実に合わせる。
    %       静止 Q は Q 個の独立な誤差、移動 4ch は 4 個の誤差が T 回繰り返される。
    %       この非対称性が静止高次と移動1次の比較の核心になる。
    cfg.poseErrorPerSnapshot = true;
    cfg.calibErrorPerCapsule = true;

    % --- ノイズ・誤差の実現数（誤差が支配的なので #28 より増やす）
    cfg.nTrial = 16;
    cfg.randSeed = 20261205;

    % --- 正則化（#28 と同一。実装可能な選択法だけを使い、oracle は出さない）
    cfg.regSelector = 'loocv';

    % --- 出力
    thisDir = fileparts(mfilename('fullpath'));
    cfg.outputDir = fullfile(thisDir, 'results');
end
