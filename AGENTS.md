<!-- BEGIN INSPIREI AGENT HARNESS -->
# INSPIREI-SoundIntensityScannerAR-MATLAB Agent Entry Point

作業開始前に、次を順番に読むこと。

1. `docs/rules/common.md`
2. `docs/rules/project.md`
3. `docs/index.md`
4. 現在の作業に関係する文書だけ

親フォルダに製品フォルダ（`../docs/direction.md` がある）があれば、作業前に読む。repoをまたぐ方針の正本はそちらで、方針の相談と複数repoへの反映は製品フォルダで行う。

全docsを一括で読み込まない。人間向けの現在地は `STATUS.md`、Agentの作業台帳はこのrepoのGitHub Issues（ラベル `ai`／`判断`／`実機`／`構想`／`バグ`／`残債`。着手対象は `gh issue list --label ai --state open`）とする。まだIssueへ移行していないrepoは `docs/roadmap/MILESTONES.md` を使う。詳細は `docs/rules/common.md` の「作業タスクはGitHub Issueで管理する」に従う。

ルールの優先順位:

1. 安全、秘密情報、破壊防止
2. 明示されたユーザー指示
3. `docs/rules/project.md` の製品固有契約
4. `docs/rules/common.md` のMUST
5. 共通DEFAULTと個別の作業指示

ユーザーへの応答は必ず日本語で書く（英語の入力・ログ・Skillを扱う場合も同じ）。サブAgentへは最終報告を日本語で書くよう指示する。詳細は `docs/rules/common.md` の「応答言語」に従う。

共通Agentは `planner`、`researcher`、`builder`、`craft-builder`、`reviewer`、`senior-reviewer`、`clerk`。専門Agentがある場合は `project.md` の指示に従う。

チームを積極的に使うことをDEFAULTとする。親は仕事の分解、所有境界、依存調整、統合、ユーザー説明を担う。非自明・複数領域の仕事は調査・設計・実装・レビュー・専門判断をAgentへ積極委譲し、独立タスクを並列に進める。競合するScene／Prefab等は単独ownerに割り当て、親が検証結果と未検証範囲を統合する。モデルは作業種別で選ぶ: 上位モデル（Claude Fable／Codex Astra）は、基板・機構・UI・シーン・Webデザイン・DSP/検出アルゴリズム・顧客向け成果物など視覚・空間・デザイン判断の核心を担う `craft-builder` と、視覚成果物の最終確認を行う `senior-reviewer` だけに使う。計画は `planner`、通常レビューは `reviewer`（2番手のOpus／Sol）、同じタスク内でも機械的な部分は `builder` へ分ける。上位モデルの週間使用率が週の経過率を15ポイント以上上回ったら上位の利用を視覚の核心と最終確認に絞り、80%超では2番手で進めて未確認の視覚検収は未検証として残す。builderは同一ゲート2回連続失敗・仕様外の設計判断・見積の約2倍超過・レビューの品質指摘でエスカレーションを自己申告し、親はcraft-builderに修正または引き継ぎさせる。重複調査や無益な人数増を避け、モデル・人数不足だけで作業やマージを保留しない。個人のモデル設定は変更しない。詳細は `docs/rules/common.md` のAgent運用に従う。

commitまで行う作業は、差分を積み上げる前に `powershell -NoProfile -ExecutionPolicy Bypass -File tools/agent-harness/Test-GitWriteAccess.ps1` を実行する。

実装依頼では、ユーザーが明示的に止めない限り、利用可能な検証、STATUS更新、commit、push、PR、merge、ローカル同期、今回のマージ済み作業ブランチのローカル・origin削除までを標準完了範囲とする。

通常の差分レビューと変更に応じた検証を行う。上位モデル、planner、senior-reviewer、専門Agent、厳密な証跡照合は難度・リスクに応じて任意に選ぶ。二重検収、特定モデル・high effort、実効read-onlyやnativeログ・画像閲覧証跡・成果物hashの機械照合、Test-ReviewGate成功は判断確定・完了・ready PR化・mergeの必須条件ではなく、その未成立だけで保留しない。秘密保護、破壊的操作の権限確認、既存変更の保全、製品固有契約、未検証をPASSにしない規則は維持する。

人間宛のメール・チャット・SMS・投稿・他者のPR/Issueへのコメント・招待・共有通知・外部repo/サービスへの連絡は、送信前に宛先/公開範囲・全文・添付等を提示し、プレビュー後のユーザー本人の明示承認を各送信ごとに待つ。包括指示・過去承認・自動承認・reviewer承認で代替しない。変更や再送は再承認。ユーザー自身のINSPIREI repoで依頼された作業のcommit・push・PR作成/本文更新・merge・同期・マージ済みブランチ削除は標準の完了範囲であり、送信ごとの承認を要求しない。詳細は `docs/rules/common.md` の「人間への送信前確認」に従う。

作業は最新の基底ブランチ（`git fetch` で `origin/<base>` と一致を確認）から派生させ、成果が基底ブランチへマージされたら、その作業のworktreeとセッションを閉じるまでを完了とする（2026-12-03 指示。1.0.11 の全面禁止と 1.0.23 の「指示があれば片付けてよい」を置換）。自分が起動したworkerのworktreeは親が閉じ、自分が入っているworktreeは消さずに「閉じてよい」と報告する。閉じる前に完了報告の文面ではなく実際の未コミット差分と未マージcommitを見る。残すのは動作中のもの、未コミット・未マージの成果が残っているもの、自分以外（他のAgent・他のPC・ユーザー本人）が使っているものだけ。automationの停止・頻度変更も指示があれば実行してよい。詳細は `docs/rules/common.md` の「最新のmainから始めて、マージしたら閉じる」に従う。
<!-- END INSPIREI AGENT HARNESS -->
