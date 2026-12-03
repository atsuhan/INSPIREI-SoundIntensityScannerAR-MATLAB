---
name: development-loop
description: GitHub Issueから関連作業を選び、調査、計画、実装、検証、STATUS更新、PRマージまで自律的に進める。自走、ループ、残タスクを進める依頼で使用する。
---

# Development Loop

人間宛のメール・チャット・SMS・投稿・他者のPR/Issueへのコメント・招待・共有通知・外部repo/サービスへの連絡は、送信前に宛先/公開範囲・全文・添付等を提示し、プレビュー後のユーザー本人の明示承認を各送信ごとに待つ。包括指示・過去承認・自動承認・reviewer承認で代替しない。変更や再送は再承認。ユーザー自身のINSPIREI repoで依頼された作業のcommit・push・PR作成/本文更新・merge・同期・マージ済みブランチ削除は標準の完了範囲であり、送信ごとの承認を要求しない。詳細は `docs/rules/common.md` の「人間への送信前確認」に従う。

ユーザー自身のINSPIREI repoでは、依頼された作業のpush・PR・mergeを標準完了範囲として進める。他者へ届く通知（他者PRへのコメント、外部repo、メール・チャット等）は承認まで行わない。

1. `git status`、`STATUS.md`、作業台帳を確認する。作業台帳はそのrepoのGitHub Issuesで、着手対象は `gh issue list --label ai --state open`（`判断`・`構想` はループ対象外、`実機` は手順を用意するところまで）。まだ移行していないrepoは `docs/roadmap/MILESTONES.md` を使う。あわせて `pwsh -NoProfile -File tools/workspace/Close-WorkBranches.ps1 -Repository <repo> -Fetch`（read-only）でこのrepoのブランチ残債を見て、先に一本化できるものがあれば今回のバッチへ入れる。新しいブランチを切って残債を積み増さない。作業ブランチ・worktreeは最新の基底ブランチから作る: `git fetch origin --prune` の後 `git rev-list --left-right --count <base>...origin/<base>` が `0 0` であることを確認し、古いローカル`main`や進行中の別ブランチから派生しない。commitまで行う依頼では、実装前に `powershell -NoProfile -ExecutionPolicy Bypass -File tools/agent-harness/Test-GitWriteAccess.ps1` を実行する。
2. 依存関係と変更領域が近い項目を、説明・検証・ロールバック可能な作業バッチへまとめる。親は担当範囲、所有境界、依存関係、固有契約、受入条件、禁止事項を定め、チームを積極的に使う。独立タスクは並列に進め、Scene／Prefab等の競合する成果物は単独ownerに割り当てる。
3. 非自明・複数領域の仕事では設計と受入条件をplanner、調査をresearcher、領域固有の判断を専門Agentへ積極的に委譲する。最新性や外部仕様が関係すれば現在の事実を調査する。親は結果を固有契約と照合し、採否を根拠とリスクに応じて判断する。
4. 実装と利用可能な検証をbuilderへ積極的に委譲し、検証証拠を生のまま返してもらう。視覚・空間・デザイン判断に品質が依存する作業の核心部分はcraft-builder（上位モデル）へ委譲し、同じタスク内の機械的な部分はbuilderへ分ける。builderのエスカレーション自己申告を受けたらcraft-builderに修正または引き継ぎさせる。他者の変更を戻さないよう伝える。
5. 固有契約、diff、回帰、検証結果の確認をreviewerへ積極的に委譲する。親は指摘、修正、検証結果、未検証範囲を統合する。視覚・空間の成果物はsenior-reviewer（上位モデル）がrender・画像で最終確認する。上位モデルは `docs/rules/common.md` の消費ペースの範囲で使う。
6. 実装できる範囲は作り切る。別AI、実機、外部権限が必要な調整だけ、具体的な後続項目にする。
7. Issue（未移行repoはMilestone）とSTATUSを更新する。調査・設計を伴うIssueは、結果をそのIssueのコメントへ追記してから実装に入る。未検証を完了扱いしない。
8. 関連変更を意図的にstageし、commit、push、ready PR、merge、ローカル同期、今回のマージ済み作業ブランチのローカル・origin削除まで行う。ここまでで「成果が基底ブランチへ一本化されている」状態にする。Orca worktreeで作業していたら、マージ後にそのworktreeを閉じる（自分が入っているものは消さず「閉じてよい」と報告する。`docs/rules/common.md` の「最新のmainから始めて、マージしたら閉じる」）。PR本文に `closes #<番号>` を書いて対象Issueをmergeで閉じる（受入条件を満たさない項目が残るならIssueは開けたままにし、未検証として本文に書く）。一本化できないときは、ブランチ名・SHA・残作業・再開条件・方針をラベル `残債` のIssueとして起票する（未移行repoはMILESTONESへ書く。`docs/rules/common.md` の「作業ブランチを残さない」）。
9. 次の着手可能な作業バッチがあり、ユーザーが継続を求めている場合は続ける。

同一エラーを繰り返すだけのループを避け、原因・試行・次の仮説を残す。
Git write preflightが失敗した場合は差分を増やさず、Codexのproject Permission Profile、OS read-only属性／ACL、`index.lock` の順に切り分ける。`index.lock` はactiveなGitプロセスがなくstaleと確認できた場合だけ除去する。

チーム運用はDEFAULTとし、親は分解・依存調整・統合・ユーザー説明に集中する。モデルは作業種別で選び、上位モデル（Claude Fable／Codex Astra）は視覚・空間判断の核心（craft-builder）と視覚成果物の最終確認（senior-reviewer）に絞る。計画と通常レビューは2番手で行い、上位モデルの消費ペースを守る。小さく単純な変更は親が処理してよく、重複調査や無益な人数増は避ける。モデルやAgent数の不足だけで作業やマージを保留せず、通常レビューと変更に応じた検証を行う。個人のモデル設定は変更しない。

## レビューと検証

通常の差分レビューと変更に応じた検証を行う。上位モデル、planner、senior-reviewer、専門Agent、厳密な証跡照合は難度・リスクに応じて任意に選ぶ。二重検収、特定モデル・high effort、実効read-onlyやnativeログ・画像閲覧証跡・成果物hashの機械照合、Test-ReviewGate成功は判断確定・完了・ready PR化・mergeの必須条件ではなく、その未成立だけで保留しない。秘密保護、破壊的操作の権限確認、既存変更の保全、製品固有契約、未検証をPASSにしない規則は維持する。
