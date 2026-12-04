# 次世代（p-u・アンビソニックス）の入力インタフェース設計メモ

作成日: 2026-12-05
対象 Issue: #30（優先: 高）
**状態: 設計メモ。実装はしない。** 実装はマイク配置と次数が確定してから
（配置は `INSPIREI-SISAR-Hardware` が決める。次数は判断 Issue #34）。

> **この文書は旧系統 P1（p-p 法）の計画を置き換えない。** V4 凍結の方針どおり、
> `docs/roadmap/MILESTONES.md` の P1 と `functions/acoustic/calcIntensityPair.m` は残す。
> 次世代は**別の層**として起こす。

## 0. なぜ今決めるのか

**手戻りがゼロの今が、形式を決める正しいタイミング。**

現在の実装は完全に点サンプル前提である（根拠は §1）。井上さんの要求は
「連続的な音声とマイクの空間に対する位置と角度（つまり軌道）を保存して、
条件にあわせて可視化できるようにしたい」（製品 spec §3.3）なので、
**次世代は最初から連続時系列を入力に取る前提で起こす。**

製品 spec §5.8 の 3 層（正本 / 解析 / 表示）のうち、この文書が決めるのは
**「正本 → 解析」の境界**、つまり MATLAB が受け取る入力の形である。

## 1. 現状の確認（コードを読んだ根拠）

| 事実 | 根拠（パス:行） |
|---|---|
| 1ファイル = 1計測点。音声 4ch × sampleLength ＋ メタデータ 7 値（位置3＋クォータニオン4）の `double` 列 | `functions/io/loadBytes.m:47-61` |
| **時刻列が存在しない。** 位置・姿勢は 1 計測点に 1 組だけ | `functions/io/loadBytes.m:55-61` |
| CSV 出力も行＝計測点。時刻列なし | `functions/io/exportCsv.m:26-39` |
| `calcIntensityPair` は音圧 2 本＋定数（fs, micInterval, rho）しか受けず、帯域積算した**スカラー 1 値**を返す | `functions/acoustic/calcIntensityPair.m:1`, `:147-157` |
| 時間方向の出力が無い。「時間推移を見る」には呼び出し側で区間を切るしかない | `calcIntensityPair.m:147`（`inBand` で周波数を切るだけ） |
| `calcCrossSpectrum` は 1 次元の 2 信号を受けて片側クロススペクトルを返す（ペア単位） | `functions/acoustic/calcCrossSpectrum.m:1`, `:56-58` |
| `loadWav4ch` は 4ch 固定でエラーにする | `functions/io/loadWav4ch.m:20-23` |
| 座標変換・可視化は `data(i).posX/posY/posZ` の構造体配列前提 | `functions/transform/applyTranslation.m:18-20`, `functions/vis/plotVectorField.m:17-19` |
| 可視化は Z 反転（左手系→右手系）を表示側で行っている | `functions/vis/plotVectorField.m:19`, `:26` |

**結論: 現状の入力契約は「点サンプル」に強く結合しており、時系列を表現できない。**
次世代の入力はこの契約の拡張では作れない。別の層として起こす必要がある。

## 2. 入力の形

### 2.1 正本の 3 本

次世代の入力は **3 本の時系列＋1 個の凍結済み計測条件**とする。

```matlab
recording = struct( ...
    'audio',     [],  ...   % [nChannel x nSample] double。行=ch、列=サンプル
    'fs',        [],  ...   % スカラー [Hz]。audio のサンプリングレート
    'pose',      [],  ...   % struct。時変ポーズ（§2.2）
    'arrayGeom', [],  ...   % struct。アレイ幾何と ch 規約（§3）
    'condition', []);       % struct。凍結済み計測条件（§2.4）
```

**`audio` の行=ch 契約は既存と同じ**（`loadWav4ch.m:26` の `[4 x N]`、
`loadBytes.m:53` の `[4 x sampleLength]`）。**この向きは変えない。**
変えるのは「チャンネル数が 4 固定でなくなる」ことと「位置・姿勢が時系列になる」ことだけである。

### 2.2 時変ポーズ

```matlab
pose = struct( ...
    'time',      [],  ...   % [1 x nPose] double [s]。audio の先頭を 0 とする単調増加
    'position',  [],  ...   % [3 x nPose] double [m]。アレイ中心のワールド座標
    'quat',      [],  ...   % [4 x nPose] double。行は [w; x; y; z]（§2.3）
    'quality',   []);       % [1 x nPose] 区間の品質（§2.5）。省略可
```

- **音声とポーズは独立なレートを持てる。** 音声 48 kHz、ポーズ 60〜120 Hz が現実的。
  **リサンプルは解析側の責務**とし、入力では両方を生のレートで受ける。
  勝手に揃えると、どちらの時刻が正しいかが後から追えなくなる。
- **時刻の対応は `pose.time` だけで表す。** `audio` の第 n サンプルの時刻は `(n-1)/fs`。
  オフセットが必要なら `condition.audioStartTime` で与える（§2.4）。
  **サンプル番号とポーズ番号を暗黙に対応づけない。**
- 許容時刻ずれの上限は製品 spec §5.6 が **100 ms**（研究用途なら 60 ms 以下）としている。
  解析側はこれを超えるずれを検出したら警告を出す（§5）。
- `nPose = 1` は静止計測を表す。**静止は移動の特別な場合として同じ入口に入る**
  （Issue #28 で T=1 が静止条件と厳密に一致したのと同じ構造）。

### 2.3 クォータニオンの行の順

**`[w; x; y; z]` の順とする。** 根拠:

- `loadBytes.m:58-61` が `rotW, rotX, rotY, rotZ` の順で読む（既存の bytes 契約）。
- `functions/transform/applyRotation.m:49` が `[rotW, rotX, rotY, rotZ]` で組み立て、
  Aerospace Toolbox の `quatrotate` / `quatmultiply` に渡している（MATLAB の慣習も w 先頭）。
- **Unity は `(x, y, z, w)` の順である。** 変換は呼び出し側（I/O 層）の責務とし、
  MATLAB の内部表現は w 先頭に固定する。I/O 層で必ず並べ替えること。

**正規化**: 入力は単位クォータニオンであることを要求し、解析側で `assert` する
（ノルムの許容誤差 1e-6）。正規化を黙って行わない。

### 2.4 凍結済み計測条件

```matlab
condition = struct( ...
    'audioStartTime', 0,    ...  % [s] audio 先頭の時刻（pose.time と同じ基準）
    'sensitivity',    [],   ...  % [nChannel x 1] [Pa/FS] 各 ch の感度
    'rho',            [],   ...  % [kg/m^3]
    'soundSpeed',     [],   ...  % [m/s]
    'temperature',    [],   ...  % [degC]（rho, c の算出元。記録のため残す）
    'pressure',       [],   ...  % [hPa]
    'coordSystem',    'rhs');    % 'rhs' 固定（§3.4）
```

- **`rho` と `soundSpeed` は引数で受ける。ハードコードしない。**
  既存の受入条件「`rho`, `c`, `micInterval`, 帯域は引数（ハードコード禁止）」を継承する。
  温度・気圧から算出する場合は `calcAirProperties`（MILESTONES P1-3。未実装だが式は方式非依存）を使う。
- **`sensitivity` は ch ごと。** `loadWav4ch` は `audioread` の正規化値をそのまま返す
  （`loadWav4ch.m:17`、Pa 換算なし）ので、Pa への換算は呼び出し側の責務という既存の約束を継承する。
  次世代では**感度を ch ごとに持つ**（個体校正が支配項という既存結論に対応するため）。
- **ch ごとの位相補正**も入れる場所が必要になる見込み。
  ただし形式は校正の実測が無いと決められないので、**この文書では場所だけ予約し、形は決めない**
  （`condition.phaseCorrection` を将来の拡張点として空けておく）。

### 2.5 品質メタデータ

製品 spec §5.8 は「品質メタデータが層をつなぐ鍵」とし、
旧系統 V9 が既に持っている `TrackingState` / `GapReason` / `MissingSamples` /
`Disposition`（`Gap / GateClosed / Stopped / NoSignal / PoseUnavailable / PartialAtRecordingStop`）を、
**次世代では「補間してよい区間かどうかの判定材料」として明示的に使う**と書いている。

MATLAB 側の最小形:

```matlab
pose.quality = [];   % [1 x nPose] 0..1 の実数、または区間フラグの数値コード
```

- **0 は「このポーズは信用できない」を意味し、解析側はその区間を計測点として採用しない。**
- 数値コードの対応表は Unity 側の `Disposition` に合わせる必要があるので、
  **この文書では値域（0..1 または列挙コード）だけを決め、コード表は決めない。**
  決めるのは新 Unity repo が `Disposition` を確定したとき。
- **欠損を黙って成功にしない**という旧系統の規律（製品 spec §4.7）を継承する。
  `quality` が無い入力は「品質不明」として扱い、**「品質良好」とは解釈しない**。

## 3. チャンネル規約とアレイ幾何

### 3.1 次数を固定しない引数設計

**チャンネル数と次数を引数で受け、関数側で固定しない。**
製品レベル未決 §7.6（1次か 2次以上か）が決まっていないため、
**1次（4ch）と 2次（9ch）のどちらでも成立する形**にしておく必要がある。

```matlab
arrayGeom = struct( ...
    'format',       '',  ...  % 'raw' | 'aformat' | 'bformat'（§3.2）
    'capsulePos',   [],  ...  % [3 x nCapsule] [m] アレイ中心を原点とするローカル座標
    'channelMap',   [],  ...  % [1 x nChannel] 物理ch → 論理ch の対応（既定 1:nChannel）
    'order',        [],  ...  % 展開次数 N（'bformat' のときのみ意味を持つ）
    'normalization','',  ...  % 'sn3d' | 'n3d' | 'fuma'（'bformat' のときのみ）
    'channelOrder', '',  ...  % 'acn' | 'fuma'（'bformat' のときのみ）
    'radius',       []);      % [m] アレイ半径（capsulePos から導けるが記録として持つ）

% 次数とチャンネル数の関係（アサートとしてだけ使う。固定しない）
%   'bformat': nChannel == (order + 1)^2
%   'raw' / 'aformat': nChannel == size(capsulePos, 2)
```

**設計の要点:**

- **`capsulePos` を引数で受ける**ので、配置が未確定でもインタフェースは決まる
  （Issue #30 の「配置が決まる前でも設計はできる」の実装形）。
- **次数は `order` を引数で受け、`(order+1)^2` との整合を `assert` するだけ**にする。
  1次なら 4、2次なら 9 が入るだけで、関数の構造は変わらない。
- `channelMap` は旧系統 V4 の `measurement.vector.channelMap`（既定 `[0,1,2,3]`、
  `INSPIREI-SISAR/docs/contracts/README.md`）に対応する。
  **MATLAB は 1 始まりなので既定は `1:nChannel`。** 0 始まり / 1 始まりの変換は I/O 層の責務。

### 3.2 `format` を 3 つに分ける理由

| `format` | 中身 | 使う場面 |
|---|---|---|
| `'raw'` | 各 ch が 1 カプセルの生音圧。`capsulePos` が必須 | **推奨。** 音場再構成の入力はこれ |
| `'aformat'` | 四面体等のカプセル配置（`'raw'` と実質同じだが、A→B 変換行列を適用する前という意味を持つ） | 旧系統 V4 の互換 |
| `'bformat'` | 球面調和係数（W, X, Y, Z, …）。`capsulePos` は意味を持たない | 既製のアンビソニックスマイクが B-format しか出さない場合 |

**`'raw'` を推奨する根拠（Issue #28 の結果）**:
球面調和符号化は情報を落とす操作なので、再構成の入力としては
**生カプセル音圧の方が原理的に上限が高い**。さらに
**生カプセル音圧を直接カーネル補間に与える定式化では、アレイの回転が未知量にならない**
（`docs/specs/2026-12-05-moving-foa-vs-static-higher-order.md` §4.4。回転の有無で NMSE の差は ±2 dB、
小さい T では回転が有利に働く）。
**B-format では符号化の時点で向きが埋め込まれるので、この利点が失われる。**

**→ センサー設計への申し送り: 生カプセル音圧を取り出せること。**
これは Hardware repo（`INSPIREI-SISAR-Hardware`）への要求として記録する。

### 3.3 B-format の規約は両方を受ける

旧系統は **FuMa WXYZ と ACN WYZX の両方**を持ち、FuMa / SN3D / N3D の正規化を持っていた
（`INSPIREI-SISAR/docs/contracts/README.md:25`）。
前/左/上 → Unity プローブ軸は `(-Y, Z, X)`。

**判定: `channelOrder` と `normalization` を引数で受け、既定を `'acn'` / `'sn3d'` とする。**
根拠:

- ACN/SN3D は AmbiX の規約で、現在の事実上の標準。新規は ACN/SN3D で起こすのが素直。
- FuMa は旧系統の互換のためだけに必要。**既定にしない。**
- **変換行列を関数に埋め込まず、`arrayGeom` から導出する。** 旧系統は A-format→WXYZ の行列を
  `CreateLegacyTetrahedralAFormatTransform` に埋め込んでいたが、
  これは「互換用の約束で、メーカー固有の校正ではない」と明記されている（contracts README:24）。
  次世代は `capsulePos` から計算する。

### 3.4 座標系・単位・符号

**既存の契約をすべて継承する。変えない。**

| 項目 | 規約 | 根拠 |
|---|---|---|
| 時間規約 | **e^{+jωt}**（進行波の遅延は e^{-jkd}） | `calcIntensityPair.m:42-43`。`functions/field/` も同じ |
| 座標系 | **右手系**。MATLAB 内部は一貫して右手系 | `exportCsv.m:26` が `IsRightHand=1` を出す |
| Unity との変換 | **I/O 層と表示層の責務。** 解析層では行わない | 旧系統は表示層で Z 反転していた（`plotVectorField.m:19`） |
| 単位 | m / Hz / Pa / kg/m³ / m/s / W/m² / rad/m / s | 既存のとおり |
| dB 基準 | `re 1e-12 W/m²` | `calcIntensityPair.m:35` |
| インテンシティの正方向 | エネルギー伝搬方向（音源から外向きが正） | `calcIntensityFromField.m`。p-p 法の「mic1→mic2 が正」はペア固有の定義なので継承しない |

**⚠️ 旧系統との非互換を 1 点だけ明記する。**
`calcIntensityPair` の `sign` は「mic1→mic2 方向が正」というペア軸の符号で、
ベクトルではない（`calcIntensityPair.m:37`）。
次世代は**3 成分のベクトルを返す**ので、`sign` という出力は存在しない。
**旧系統の `sign` を次世代の出力にマップしない。**

## 4. p-u 法の式・単位・符号

旧 P1-6 の `docs/specs/intensity_pp_method.md` と同じ粒度で、p-u 版を書く
（P1-6 は未着手で、そのファイルは存在しない。本節がその p-u 版に相当する）。

### 4.1 式

粒子速度を直接測る（p-u プローブ）か、音圧勾配から得る（アンビソニックス／p-p）かで
入口は違うが、インテンシティの式は同じである。

時間規約 e^{+jωt}、ピーク振幅フェーザ `p(t) = Re{P e^{jωt}}` とする。

**(a) 線形化 Euler 方程式から粒子速度を得る場合（勾配経由）**

```
ρ ∂u/∂t = -grad p
  → フェーザで   u(r, ω) = -1/(jωρ) · grad p(r, ω)
```

**(b) 時間平均（能動）インテンシティ**

```
I(r, ω) = (1/2) Re{ P(r, ω) · conj(U(r, ω)) }        [W/m^2]   ... ピーク振幅フェーザ表記
```

実装: `functions/field/calcIntensityFromField.m`（Issue #28 で導入。解析勾配を使う）。

**(c) クロススペクトル表記（計測値から求める場合）**

`calcCrossSpectrum` が返す片側パワー表記の `G_pu(f) = mean(conj(P)·U)` を使うと、
係数 1/2 が `G` のスケールに吸収されて

```
I_i(f) = Re{ G_{p,u_i}(f) }                           [W/m^2]
```

となる。`calcIntensityPair.m:52-59` が p-p 法について同じ吸収を説明しており、
**スケールの扱いは完全に同じ**である。

**(d) FOA（1次アンビソニックス）からの対応**

SN3D 正規化の FOA では、W channel が音圧、(X, Y, Z) channel が粒子速度に対応する。
MERL の PI-DANF（arXiv:2507.06826）が使っている関係は

```
u = -v / (ρ0 c0)         （v は SN3D 正規化下の (X,Y,Z) channel）
```

**この対応は正規化規約（SN3D / N3D / FuMa）に依存するので、
`arrayGeom.normalization` を見て係数を切り替える。** ハードコードしない。
正規化を間違えると**インテンシティの絶対値が定数倍ずれる**（向きは合うので気づきにくい）。

### 4.2 上限周波数

**p-u 法には p-p 法の `sin(kΔr)/(kΔr)` バイアスと符号反転が無い**
（有限差分を使わないため）。したがって `calcIntensityPair` の
`fNull = c/(2·micInterval)` という上限は**そのままでは継承しない。**

**しかし「上限周波数の警告を出す作り」は継承する。** p-u / アンビソニックスでの上限は次の 2 つ。

1. **空間エイリアシング（球面調和の次数打ち切り）**: `kr ≤ N`
   （Miotello arXiv:2407.18732 が明記）。
   → `f_max_aliasing = N·c / (2π·radius)`。
   1次・半径 42 mm なら **f ≤ 1300 Hz**。4次なら 5.2 kHz。
   **これは次数の判断（#34）に直結する重い制約である。**
2. **出力グリッドの空間ナイキスト**: `f ≤ c/(2Δ)`。
   5 cm グリッドなら 3430 Hz
   （`2026-12-05-field-reconstruction-evaluation-framework.md` §3.3）。

**警告の作りは `calcIntensityPair.m:141-145` の `bandAboveNull` と同じにする。**
識別子は `calcIntensityVectorAmbisonic:bandAboveAliasing` 等とし、
帯域上限が上の制約を超えたら警告を出す。**エラーにはしない**
（既存と同じく、意図的に超える解析を許す）。

### 4.3 `kr ≤ N` と Issue #28 の結果の関係（重要）

`kr ≤ N` を素直に読むと「1次・半径 42 mm では 1300 Hz が上限」になる。
しかし **Issue #28 は 1 kHz で移動 FOA が −30 dB を出し、4 kHz でも T=64 で −31.9 dB を出した**。
矛盾ではない。

- `kr ≤ N` は「**1 点の球面アレイで球面調和展開する**場合」の条件である。
- 移動して多数の位置で測り、**球面調和展開を経由せずカーネル補間する**場合、
  制約は「次数」ではなく「**空間サンプリング密度**」に移る（Issue #28 §0-3）。
- **したがって `format = 'bformat'`（符号化済み）では `kr ≤ N` が効き、
  `format = 'raw'`（生カプセル）＋移動では効かない。**
  **警告の出し方を `format` で分ける必要がある。**

これは §3.2 で `'raw'` を推奨する 3 つめの根拠になる。

## 5. 時間方向の出力をどうするか

### 5.1 現状の問題

`calcIntensityPair` は帯域積算した**スカラー 1 値**しか返さない（`:148`, `:153`）。
「時間窓を短くして時間推移を見る」には呼び出し側で区間を切って何度も呼ぶしかない。
**次世代の正本は連続時系列なので、この形では使えない。**

### 5.2 判定: フレーム列を返す設計にする

**解析関数は「フレーム列」を返す。** 根拠:

1. **移動計測では 1 フレーム = 1 空間サンプルである。** フレームを返さないと
   「どのポーズのときの値か」が失われる。Issue #28 の T（スナップショット数）は
   そのままフレーム数に対応する。
2. **製品の要求が「条件にあわせて後から可視化」である。** 帯域・時間窓・表示範囲を
   変えて何度も計算し直すので、中間表現（フレーム列）を持つのが自然。
3. **品質メタデータがフレーム単位で効く。** §2.5 の `quality` は区間ごとなので、
   出力もフレーム単位でないと対応づけられない。

```matlab
frames = struct( ...
    'time',        [],  ...  % [1 x nFrame] [s] 各フレームの中心時刻
    'position',    [],  ...  % [3 x nFrame] [m] その時刻に補間したアレイ中心位置
    'quat',        [],  ...  % [4 x nFrame]     同じく姿勢（[w;x;y;z]）
    'quality',     [],  ...  % [1 x nFrame]     ポーズ品質（§2.5）
    'freq',        [],  ...  % [nFreqBin x 1] [Hz] 周波数軸（全フレーム共通）
    'pressure',    [],  ...  % [nFreqBin x nFrame] 複素音圧（基準 ch または W）
    'intensity',   [],  ...  % [3 x nFreqBin x nFrame] [W/m^2] ビンごとのベクトル
    'intensityBand', [], ...  % [3 x nFrame] [W/m^2] 帯域積算したベクトル
    'band',        []);       % [fLow fHigh] 実際に使った帯域
```

- **ビンごと（`intensity`）と帯域積算（`intensityBand`）の両方を返す。**
  `calcIntensityPair` も `intensityPerBin` と `intensity` の両方を返している（`:33-34`）ので、
  **既存の作りと同じ考え方**である。
- **`freq` は全フレームで共通**にする（窓長を固定する）。
  フレームごとに窓長を変える設計は、比較不能な値が混ざるので採らない。
- **フレームの切り方（窓長・ホップ）は引数**にする。
  `calcCrossSpectrum` の `nfft` / `overlapRatio` をそのまま使えるようにする。

### 5.3 窓長とポーズの対応

フレーム中心時刻 `t_f` に対するポーズは、`pose.time` から**線形補間**で求める
（位置は線形、姿勢は球面線形補間 slerp）。

- **補間したポーズは「補間した」と分かる形で持つ。** `pose.time` の最近傍から
  窓長の半分以上離れている場合は `quality = 0` にする（外挿を信用しない）。
- **窓の間にアレイが動く**ので、`frames.position` は「窓の中心時刻の位置」という近似である。
  この近似の妥当性は **1 窓あたりの移動距離 / 波長**で測る
  （`2026-12-05-field-reconstruction-evaluation-framework.md` §4）。
  0.5 m/s・1024@48 kHz で 4 kHz では波長の 12% になるので、**高周波では窓を短くする必要がある。**
- **窓長は周波数分解能とのトレードオフ**である。窓を短くすると周波数分解能が落ちる。
  この選択は解析のパラメータとして呼び出し側に出す（ハードコードしない）。

## 6. 引き継ぐ既存関数と、必要な署名変更

仕分けの詳細は `docs/decisions/decisions.md`「2026-12-05 次世代で引き継ぐもの・捨てるもの」（Issue #32）。
ここではインタフェースに関わる点だけ書く。

### 6.1 `calcCrossSpectrum` — そのまま使えるが、行列版が欲しくなる

- 現状は 1 次元の 2 信号を受けてペアのクロススペクトルを返す（`calcCrossSpectrum.m:1`, `:56-58`）。
  **方式に依存しない**（p-p でも p-u でもアンビソニックスでも同じ）。**そのまま引き継ぐ。**
- **ただし nChannel が増えると呼び出し回数が `nChannel^2` になる。**
  4ch なら 16 回、9ch なら 81 回、25ch なら 625 回。FFT が重複するので無駄が大きい。
- **提案: フルのクロススペクトル行列を返すラッパを足す。**

```matlab
% [gMat, freq] = calcCrossSpectrumMatrix(x, fs, nfft, overlapRatio)
%   x    : [nChannel x nSample]
%   gMat : [nFreqBin x nChannel x nChannel]  （gMat(k,i,j) = conj(Xi_k) * Xj_k の平均）
```

**既存の `calcCrossSpectrum` は変更しない。** 既存のテスト
（`tests/testCalcCrossSpectrum.m`、`tests/verifyCrossSpectrumWithCpsd.m`）が
その署名と規約を検証しているので、**ラッパを足して、ラッパが既存関数と一致することをテストする**。
これが「引き継ぎ方＝そのまま使い、別名のラッパを足す」の内容である。

### 6.2 `loadWav4ch` — 4ch 固定を外す必要がある

- `loadWav4ch.m:20-23` が 4ch 以外をエラーにする。**次数が増えたら使えない。**
- **既存関数は変更しない**（旧系統の P1-1 のテスト `tests/testLoadWav4ch.m` が
  「非4ch で error」を検証している）。
- **提案: `loadWavMultiCh(wavPath, expectedChannels)` を別に足す。**
  `expectedChannels` を省略したら ch 数チェックをしない。
  `loadWav4ch` は将来 `loadWavMultiCh(path, 4)` の薄いラッパにできるが、
  **いま置き換えない**（旧系統のテストを壊さない）。

### 6.3 `calcAirProperties`（未実装・MILESTONES P1-3）— 方式非依存なのでそのまま使える

`rho = p/(R_s T)`、`c = 331.3·sqrt(1+T/273.15)` は方式に依存しない。
**次世代でも同じものを使う。** 実装されたら `condition.rho` / `condition.soundSpeed` の算出に使う。

## 7. 層の構成（提案）

```
functions/
├── acoustic/     # 旧系統（p-p 法）。凍結。変更しない
├── io/           # 旧系統（点サンプル bytes / CSV）。凍結。変更しない
├── transform/    # 旧系統（構造体配列の座標変換）。凍結。変更しない
├── vis/          # 旧系統（点サンプルの可視化）。凍結。変更しない
├── field/        # 次世代: 音場再構成（Issue #28 で導入。実装済み）
└── stream/       # 次世代: 連続時系列の入出力と解析（★この文書が設計するもの。未実装）
```

`functions/stream/` に置く予定のもの（**いずれも未実装**）:

| 関数 | 役割 |
|---|---|
| `loadRecording` | 音声 WAV ＋ポーズ CSV/JSON → §2.1 の `recording` struct |
| `validateRecording` | 時刻の単調性、クォータニオンのノルム、時刻ずれ（§2.2 の 100 ms）、ch 数と次数の整合を `assert` |
| `resamplePose` | `pose` をフレーム時刻へ補間（位置=線形、姿勢=slerp、外挿は `quality=0`） |
| `frameRecording` | `recording` → フレーム列（§5.2） |
| `calcCrossSpectrumMatrix` | §6.1 のラッパ |
| `calcIntensityVectorAmbisonic` | `arrayGeom` を見てフレームごとの 3 成分インテンシティを返す |
| `exportFrames` | フレーム列 → 時刻列を持つ CSV / MAT（**旧 `exportCsv` の契約は変えない**） |

**`functions/field/` と `functions/stream/` の境界**: `stream` が
「連続時系列 → フレーム列（位置つきの空間サンプル）」まで作り、
`field` が「空間サンプル → 領域の音場」を作る。
Issue #28 の `buildMicPositions` / `estimateFieldKrr` はこの `field` 側である。

## 8. 決めていないこと（実装前に確定が必要）

| 項目 | 誰が決めるか |
|---|---|
| マイク配置（`capsulePos` の具体値） | `INSPIREI-SISAR-Hardware` |
| 次数（1次か 2次以上か） | **判断 Issue #34**（井上さん） |
| `format` が `'raw'` を取れるか（生カプセル音圧を取り出せるか） | Hardware。**§3.2 の根拠から `'raw'` を要求する** |
| `quality` の数値コード表 | 新 Unity repo（`Disposition` の確定後） |
| ポーズのファイル形式（CSV / JSON / バイナリ） | 新 Unity repo と合わせて決める |
| `condition.phaseCorrection` の形 | 個体校正の実測が出てから |
| 学習（PINN / 適応カーネル）コードの置き場所 | 製品 spec §10.8 が未決 |

## 9. この文書で実装していないこと

**設計メモのみ。コードは 1 行も書いていない**（Issue #30 の受入条件）。
`functions/stream/` は作っていない。
既存の `functions/acoustic/` `io/` `transform/` `vis/` と
`docs/roadmap/MILESTONES.md` の P1 は**一切変更していない**。

## 10. 参照

- `docs/specs/2026-12-05-moving-foa-vs-static-higher-order.md`（Issue #28。`'raw'` 推奨と回転の根拠）
- `docs/specs/2026-12-05-field-reconstruction-evaluation-framework.md`（Issue #29。評価と 5 cm グリッド）
- `docs/specs/2026-12-05-prior-art-field-reconstruction.md`（Issue #31。先行研究）
- `docs/decisions/decisions.md`「2026-12-05 次世代で引き継ぐもの・捨てるもの」（Issue #32）
- `INSPIREI-SISAR/docs/contracts/README.md`（旧系統 V4 の ch 順・A-format・B-format 規約）
- `INSPIREI-SISAR/docs/specs/2026-12-04-sisar-next-gen-concept.md` §3.3・§5.6・§5.8・§7.6
  （**Master の `main` に未マージ。** ブランチ `atsuhan/sisar-next-gen-concept`、commit 8d902f1）
- Masuyama et al., PI-DANF, **arXiv:2507.06826**（FOA の W/XYZ ↔ 音圧/粒子速度、SN3D 下で `u = -v/(ρ0 c0)`）
- Miotello et al., **arXiv:2407.18732**（`kr ≤ N`）
- F.J. Fahy, "Sound Intensity", 2nd ed., E & FN Spon, 1995（インテンシティと Euler 方程式）
