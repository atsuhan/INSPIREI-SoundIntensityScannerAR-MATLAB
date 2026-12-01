# INSPIREI-SoundIntensityScannerAR-MATLAB Status

<!-- generated-by: tools/agent-harness/Update-Status.ps1 -->

最終更新: 2026-12-01 13:29 +09:00

## 現在の状況

- 完了チェック: 2
- 未完了チェック: 6
- 記載マイルストーン: 1
- 次世代の p-u・1次アンビソニックスの数値正本は、Hardware の検証着手に合わせて作業を起こす。
- P1-2 の既存 p-p 法を MATLAB R2025b の `cpsd` と照合済み。既存テストは 3 PASS / 0 FAIL。偶数・奇数 FFT 長の照合で、複素スペクトルと帯域積算の相対誤差は最大 3.33e-16。professor 審査と Octave 実行は未実施。

## マイルストーン

| マイルストーン | 状態 | 完了 | 残り |
|---|---|---:|---:|
| P1: WAV対応 — 4ch WAVファイルからインテンシティ計算 〔未定〕 | 旧系統の計画 | 1 | 6 |

## 残項目の条件

- **P1-2** は professor 審査と Octave 実行が残る。**P1-3** は P1-2 の完了待ち。
- **P1-4〜P1-6** は配置・チャンネル順・校正の確定や先行項目の完了が必要。旧 Unity V4 は凍結中。
- **P1-7** は `Sample Rate : sixteen` の値を収録機器や収録記録で確定する必要がある。

## 最近完了

- **P1-1** Octave/MATLAB 両対応のテスト基盤と loadWav4ch の往復テスト ｜優先:高｜複雑度:2｜依存:-｜並行:可 — P1: WAV対応 — 4ch WAVファイルからインテンシティ計算 〔未定〕
- **M1** 基盤: 関数分離とプロジェクト構成 — startup.m実行後、projects/2022_impreza_engine/runAnalysis.m でbytesデータの読み込み→座標変換→フィルタリング→3Dプロットが動作 — Backlog

## 読み方

- チェック件数は `Update-Status.ps1` で集計し、検証結果と作業条件を追記しています。
- 作業状態の正本は `docs/roadmap/MILESTONES.md`、Git、PR、検証結果です。
- 実装済みと検証済みを区別する必要がある場合は、Milestone本文の証拠と注記を確認します。
