# 意思決定ログ（ADR）— INSPIREI-SoundIntensityScannerAR-MATLAB

> **このファイルが判断の正本**（git 同期され、両PC・全エージェントが参照する）。
> claude-mem はセッション内リコール用 — 後々効く決定はここに書く（二層方式）。
>
> **追記専用ルール:** 既存エントリは書き換えない。決定が覆ったら**新しいエントリを足し**、
> 旧エントリの末尾に `- **差し替え:** YYYY-MM-DD の決定で更新` を1行付けて辿れるようにする。
>
> フォーマット:
> ```
> ### YYYY-MM-DD: [判断の要約]  ［状態: ✅反映済 / ⏳要確認 / ❌却下］
> - **前提:** / **決定:** / **却下案:** / **根拠:** / **反映先:**
> ```

---

### 2026-07-17: 基盤環境を標準チーム構成へ移行（milestones.json・旧looper 廃止） ［状態: ✅反映済］
- **前提:** 本リポは旧世代の自走環境（milestones.json ＋ looper/prompts の Planner→Builder→Verifier→Professor）のままで、全リポ共通の基盤環境（MILESTONES.md v2・コア4エージェント・PROMPT.md）から取り残されていた。井上の指示 2026-07-17「sisarmatlabもやっといて。otomiruのmatlabも参考にしながら、エージェントやルール決めを」
- **決定:** ① INSPIREI-OTOMIRU-MATLAB を雛形にコア4体（planner=fable / builder=sonnet / reviewer=fable / clerk=sonnet）を `.claude/agents/` に設置 ② SISAR 固有文化の **professor（音響工学の教授・招集制・fable）** を5体目として維持 — 物理量・単位・座標系・信号処理に触るタスクは professor 審査を通過しないと完了しない（旧 looper/prompts/professor.md の審査基準を継承）③ milestones.json を MILESTONES.md（書式規約v2）へ移行 — 旧M1は完了アーカイブ、旧M2/M3/M4 は P1/P2/P3 として引き継ぎ ④ 自走ループの掟は PROMPT.md（4本柱＋professor条項）⑤ json前提の `.claude/commands/gen-milestones.md` と `looper/` は廃止（`plan.md` は汎用なので存置）
- **却下案:** 旧 Verifier の名称維持（全リポ共通の reviewer に統一。挙動検証=reviewer / 物理審査=professor と役割を分離）／professor の廃止（自社完結開発で研究品質を担保する仕組みは SISAR の強み。残す）
- **根拠:** 実運用で回っている OTOMIRU-MATLAB 形が MATLAB リポの標準。SISAR は理論検証の比重が高く、旧環境の professor 審査は品質ゲートとして機能していたため標準構成に組み込んで継承する
- **反映先:** `.claude/agents/{planner,builder,reviewer,professor,clerk}.md`／`MILESTONES.md`（新設・書式規約v2）／`PROMPT.md`（新設）／`CLAUDE.md`（チーム・タスク運用・メモリ方針の節を刷新）／`docs/decisions/decisions.md`（本ファイル新設）／削除: `milestones.json`・`looper/`・`.claude/commands/gen-milestones.md`

### 2026-12-05: 次世代で引き継ぐもの・捨てるものの仕分け（Issue #32） ［状態: ✅反映済（削除は行っていない）］
- **前提:** 井上さんの方針（製品フォルダ `../INSPIREI-SISAR/docs/decisions.md`）は「旧系統に引っ張られず、使えるものだけ引いて作る」。**いまは何も消さないが、最後に消せる状態にしておく。** 仕分けの初版は製品レベルの spec から起こしたもので、コードの精査をしていなかった。本エントリはその初版を**実コードで検証して確定した版**である。検証は 2026-12-05、MATLAB R2025b（Windows 11）。
- **決定:** 下表のとおり仕分ける。**ファイルは1つも削除・移動していない。** 隔離は「物理的に動かす」のではなく「**新層が旧層を呼ばないことをテストで強制する**」方式を採る（`tests/testNextGenLayerIsolation.m`。`runAllTests` に自動で入る）。理由は、旧系統 V4 は凍結しただけで参照用に残す方針であり、`projects/2022_*` が旧層を使い続けている（`projects/2022_impreza_engine/runAnalysis.m:26` 等）ため、ディレクトリを動かすと既存プロジェクトが壊れること。次世代は `functions/field/`（実装済み）と `functions/stream/`（未実装。設計は `docs/specs/2026-12-05-next-gen-input-interface.md`）に置く。

  **引き継ぐ**

  | ファイル | 判定の根拠（コードを読んだ結果） | 引き継ぎ方 |
  |---|---|---|
  | `functions/acoustic/calcCrossSpectrum.m` | **方式非依存を確認。** 1次元の2信号と fs/nfft/overlap だけを受け（`:1`, `:56-58`）、マイク幾何も p-p 法の式も含まない。周期 Hann を自前生成し（`:69`）Toolbox 非依存。`cpsd` との照合を 2026-12-05 に再実行し、相対誤差は spectrum 3.33e-16 / intensity 1.82e-16（nfft 128・127 の両方） | **そのまま使う。署名を変えない。** 既存テストが署名と規約を検証しているため。nChannel が増えると呼び出しが `nChannel^2` 回になるので、**別名のラッパ `calcCrossSpectrumMatrix` を足す**（`[nFreqBin x nChannel x nChannel]` を返す）。ラッパが既存関数と一致することをテストする |
  | `tests/runAllTests.m` | **方式非依存を確認。** `test*.m` を列挙して try/catch で集計するだけ（`:16-32`）。音響の知識を持たない | **そのまま使う。** 2026-12-05 時点で 8 PASS / 0 FAIL（旧3件＋Issue #28 の4件＋隔離テスト1件） |
  | `functions/transform/eulerToQuat.m` | **初版の表に無かったが、方式非依存。** オイラー角（度）→ クォータニオン `[w,x,y,z]` の純粋な数学で、データ構造にも計測方式にも依存しない（`:14-30`）。Toolbox 非依存。回転順序 ZYX（Unity 準拠）が明記されている（`:12`） | **そのまま使う。** 次世代の `pose.quat` も `[w;x;y;z]` 順にするので規約が一致する（設計メモ §2.3） |
  | `functions/transform/applyRotation.m` の**ローカル関数の数学だけ** | `applyRotationQuatSimple`（`:70-86`、クォータニオン→回転行列）と `applyQuatMultiplySimple`（`:88-101`、クォータニオン乗算）は Toolbox 非依存で方式非依存。ただし**ローカル関数なので外から呼べず**、本体は点サンプルの構造体配列に結合している（`:35-61`） | **数学だけを `functions/stream/` の公開関数として書き直す**（ポーズの slerp 補間に必要。設計メモ §5.3）。`applyRotation.m` 自体は引き継がない。**⚠️ 下の「検証で見つけた不整合」を解消してから移すこと** |
  | `calcAirProperties` の rho・c の式（MILESTONES P1-3） | **初版の表を訂正する。** 「未実装だが式は方式非依存」とあったが、**ファイルが存在しない**（`functions/acoustic/` にあるのは `calcCrossSpectrum.m` と `calcIntensityPair.m` の2本だけ）。引き継ぐ実体は無く、MILESTONES P1-3 に書かれた式（`rho = p/(R_s T)`, `c = 331.3*sqrt(1+T/273.15)`）だけである | **式を次世代で使う。** 実装するときは次世代の `condition.rho` / `condition.soundSpeed` の算出に使う。方式非依存なので旧系統・次世代で共用できる |
  | `functions/io/loadWav4ch.m` | `[4 x N]` 行=ch 契約（`:26`）は次世代も継承する。ただし **4ch 以外をエラーにする**（`:20-23`）ので次数が増えたら使えない。`audioread` の正規化値をそのまま返し Pa 換算しない（`:17`）点も次世代の約束と一致する | **既存は変更しない**（`tests/testLoadWav4ch.m` が「非4chで error」を検証している）。**`loadWavMultiCh(path, expectedChannels)` を別に足す。** `loadWav4ch` を置き換えない |
  | `calcIntensityPair.m` の**符号規約・帯域積算・上限周波数の警告の作り** | 式そのものは p-p 法固有だが、(a) 時間規約 e^{+jωt} と符号の導出（`:41-68`）、(b) ビンごと＋帯域積算の二本立て出力（`:33-34`, `:147-148`）、(c) 上限周波数を超えたら警告する作り（`:141-145`、識別子 `calcIntensityPair:bandAboveNull`）は p-u でも同じ論点になる | **規約と作りを継承する。** 上限周波数の中身は変わる（p-u に `sin(kΔr)/(kΔr)` のバイアスは無い）。次世代の上限は `kr ≤ N` と出力グリッドの空間ナイキストの2つ（設計メモ §4.2） |

  **捨てる（ただし今は消さない）**

  | ファイル | 判定の根拠（コードを読んだ結果） |
  |---|---|
  | `functions/io/loadBytes.m` | **点サンプル専用を確認。** 1ファイル=1計測点、音声 4ch × sampleLength ＋ メタ7値（位置3＋クォータニオン4）の `double` 列（`:47-61`）。**時刻列が存在しない**（`:55-61`）ので軌道を表現できない |
  | `functions/io/exportBytes.m` | 同じバイナリ契約への書き戻し（`:32-38`）。`loadBytes` と対 |
  | `functions/io/exportCsv.m` | 行＝計測点、時刻列なし（`:26-39`）。`scalar`/`vector` の列契約も点サンプル前提 |
  | `functions/io/loadSetting.m` | Setting.txt の点サンプル計測条件。`'sixteen'→16` という収録機器固有のハック（`:50`）を含む。**概念（温度・気圧・マイク間隔）は次世代の `condition` struct が引き継ぐが、ファイル形式は引き継がない** |
  | `functions/io/generateTestData.m` | `measurepoint_*.bytes` を生成する（`:65-71`）。点サンプル形式のテスト治具 |
  | `functions/acoustic/calcIntensityPair.m` の **p-p 法の式そのもの** | `intensityPerBin = -imag(g12)/(rho*omega*micInterval)`（`:116`）は2マイク有限差分に固有。出力が帯域積算した**スカラー1値**（`:148`, `:153`）で、時間方向もベクトルも表現できない。`sign` は「mic1→mic2 が正」というペア軸の符号（`:37`）で、次世代の3成分ベクトルにマップできない |
  | `functions/transform/applyTranslation.m` / `filterPoints.m` / `applyRotation.m`（本体） | すべて `data(i).posX/posY/posZ` の構造体配列前提（`applyTranslation.m:18-20`, `filterPoints.m:18`, `applyRotation.m:35-46`）。1計測点に1ポーズという構造に結合している |
  | `functions/vis/plotScatter3d.m` / `plotIntensityMap.m` / `plotVectorField.m` | `[data.posX]` の構造体配列前提かつ表示側で Z 反転（`plotVectorField.m:19`, `:26`、`plotScatter3d.m:22`, `plotIntensityMap.m:18`）。次世代の表示は Unity 側が担うので MATLAB には引き継がない。**ただし「左手系↔右手系の変換をどこで行うか」という規約の知識は設計メモ §3.4 へ移した** |
  | 旧系統の四点／A-format／B-format への照合作業 | 2026-11-26 決定5 で実施しないと決定済み。変更なし |

- **⚠️ 検証で見つけた不整合（修正はしていない）:** `applyRotation.m` は Aerospace Toolbox があれば `quatrotate`（`:38`）、無ければ `applyRotationQuatSimple`（`:41`）を使うが、**この2つは逆向きの回転を適用する。** MathWorks の文書によると `quatrotate(q,r)` は受動回転 `v' = q^{-1} ⊗ [0 v] ⊗ q` で、方向余弦行列は `applyRotationQuatSimple` の `R`（`:80-84`）の**転置**である。したがって同じ入力に対して Toolbox の有無で結果が逆回転になる。あわせて、**このPCには Aerospace Toolbox が入っていない**（2026-12-05 に `quatrotate` の呼び出しが「Aerospace Toolbox が必要です」で失敗することを確認）ため、実際には常に簡易実装の側が動いており、2つの経路の一致は一度も検証されていない。README の「必要なToolbox: Aerospace Toolbox」も、この環境では満たされていない。**旧系統は凍結中で既存の `projects/2022_*` の挙動を変えたくないため、本エントリでは修正しない。** **`バグ` ラベルの Issue #36 として起票した。** 次世代へクォータニオン数学を移すときに正しい向きを確定させる。
- **却下案:** ① **`archive/` や `legacy/` へ物理的に移す** → `projects/2022_impreza_engine/runAnalysis.m:26` 等が旧層を使っており、`startup.m:9` が `functions/` を `genpath` で一括追加している構造も変わるため、既存プロジェクトが壊れる。井上さんの指示は「**最後に作り切れたら**古いのは消せるように」なので、作り切る前に動かす必要がない。② **旧層を今すぐ削除** → 禁止事項。③ **新層が旧層を参照しないことを目視レビューで担保** → 回帰を検出できない。テストにした。④ **`loadWav4ch` を多ch対応に改修** → 既存テストの受入条件（非4chで error）を壊すため、別関数を足す形にした。
- **根拠:** 初版の仕分け（製品レベル spec 由来）を実コードで検証した結果、**3件を訂正する必要があった**。(1) `calcAirProperties` は未実装でファイルが存在しない、(2) `eulerToQuat.m` は初版の表に無いが方式非依存で引き継げる、(3) `applyRotation.m` のローカル関数の数学は引き継ぎ価値があるが本体は引き継げない（かつ上記の不整合がある）。残りの判定は初版どおりで、コードを読んで裏付けが取れた。
- **反映先:** `docs/specs/2026-12-05-next-gen-input-interface.md`（Issue #30。次世代の入力契約。本仕分けの「引き継ぎ方」の具体形）／`tests/testNextGenLayerIsolation.m`（新規。新層→旧層・旧層→新層の双方向の参照をコード行で検査し、`runAllTests` で強制）／`README.md`（Toolbox の注記）／**削除・移動したファイルは無い**
