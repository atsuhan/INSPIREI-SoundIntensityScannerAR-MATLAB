# SISAR MATLAB解析ツール群

SISAR（Sound Intensity Scanner AR）で取得した計測データから音響インテンシティを計算・可視化するMATLABツール群。

## セットアップ

1. このリポジトリをクローン
2. MATLABでプロジェクトルートを開く
3. `startup.m` を実行（パス設定）

```matlab
run('startup.m')
```

## 使い方

各計測キャンペーンは `projects/` 以下にフォルダとして管理されています。

```matlab
% 1. プロジェクトフォルダに移動
cd projects/2022_impreza_engine

% 2. 計測データを data/ に配置

% 3. 解析スクリプトを実行
runAnalysis
```

サンプルは `projects/example/` を参照してください。

## ディレクトリ構成

```
SISAR/
├── startup.m              # パス設定（最初に1回実行）
├── functions/             # 共通関数
│   ├── io/                # データ読み書き（loadBytes, loadWav4ch, exportCsv 等）
│   ├── transform/         # 座標変換（applyTranslation, applyRotation 等）
│   ├── acoustic/          # 音響計算（calcIntensity 等）
│   ├── field/             # 音場再構成（合成音場・カーネル補間・評価指標）
│   └── vis/               # 可視化（plotScatter3d, plotVectorField 等）
├── projects/              # 計測キャンペーンごとの解析
│   ├── example/           # 使い方サンプル
│   ├── 2022_impreza_engine/
│   ├── 2022_speaker_honjo/
│   ├── 2026_fieldreco_order_vs_motion/  # 数値実験（計測データなし）
│   └── 2026_fieldreco_error_sensitivity/ # 同（誤差感度）
└── archives/              # 旧コード保管
```

各プロジェクトは同じ構造を持ちます:

```
projects/{計測名}/
├── data/              # 計測データ（.gitignore対象）
├── config.m           # パラメータ設定
└── runAnalysis.m      # 解析実行スクリプト
```

## 音場再構成の数値実験

`functions/field/` は次世代（連続音声＋軌道を正本にする方式）の音場再構成を扱う。
合成音場の生成、物理拘束つきカーネル補間（Helmholtz 再生核のカーネルリッジ回帰）、
NMSE とインテンシティ角度誤差の評価指標が入っている。base MATLAB のみで動き、Toolbox に依存しない。

```matlab
run('startup.m');
addpath('projects/2026_fieldreco_order_vs_motion');
runExperiment     % results/ に CSV を書き出す
```

設計と結果は `docs/specs/` を参照。計測データは使わない（合成データのみ）。

## 新しい計測を追加するには

1. `projects/` に新しいフォルダを作成
2. `config.m` にパラメータを記述（座標変換、フィルタ条件等）
3. `runAnalysis.m` を作成（config読み込み→functions呼び出し→結果出力）
4. `data/` に計測データを配置

`projects/example/` をコピーして編集するのが最も簡単です。

## テストの実行

`tests/` 以下に `test*.m` という名前のテスト関数を置き、`runAllTests` で一括実行する。

```matlab
addpath('tests');
runAllTests
```

Octaveからコマンドラインで実行する場合（`startup.m` は起動時に自動実行される）:

```bash
octave --no-gui --eval "addpath('tests'); runAllTests"
```

1件でもFAILがあれば `runAllTests` は非0の終了コードで終わる。

Signal Processing Toolbox がある MATLAB では、p-p 法の複素スペクトルと帯域積算を `cpsd` で照合できる。

```matlab
startup
addpath('tests');
verifyCrossSpectrumWithCpsd
```

照合では窓とセグメントごとの平均除去をそろえ、`cpsd` にはチャンネル2、1の順に渡す。
片側 PSD に周波数刻み `fs/nfft` を掛けると、SISAR の `conj(P1).*P2` 規約によるビン当たりパワーになる。
[MathWorks の `cpsd` の定義](https://www.mathworks.com/help/signal/ug/nonparametric-methods.html)

## 必要なToolbox

- Aerospace Toolbox（quatrotate, quatmultiply）— `functions/transform/applyRotation.m` のみが使う。
  無い場合は同ファイル内の簡易実装にフォールバックする（警告を出す）。
  **⚠️ この2つの経路は逆向きの回転を適用する（`quatrotate` は受動回転で、簡易実装の回転行列の転置に相当）。**
  旧系統は凍結中のため修正していない。詳細は `docs/decisions/decisions.md` の 2026-12-05 エントリ。

`functions/acoustic/`・`functions/field/` と `tests/` は Toolbox に依存しない（base MATLAB のみ）。
`tests/verifyCrossSpectrumWithCpsd.m` だけは Signal Processing Toolbox の `cpsd` を使う（照合用）。

## 関連リポジトリ

- [INSPIREI-SoundIntensityScannerAR-Unity](https://github.com/atsuhan/INSPIREI-SoundIntensityScannerAR-Unity) — 計測用XRアプリケーション
