---
name: notion
description: Notionの「タスク」DBの既存タスクを更新・完了する、Claude担当のタスクを拾う。ユーザーが明示的に頼んだときだけタスクを作る。「Notionにタスク追加」「Notionに入れて」「やることに入れて」「Claude担当のタスクを拾って」で使用する。
---

# Notion（手元のタスクとメモだけ）

Notionは無料プランで、井上さんの手元タスク（事務・案件・個人）とメモ（議事録DB）だけに使う（2026-12-01 井上さん指示）。構成の正本は INSPIREI-Manager の `.claude/notion-structure.md`、タスクDBの欄と運用は同 `.claude/commands/add-task.md`。食い違ったら Notion を `notion-fetch` で読み直し、実際のスキーマを正とする。

## 守ること（MUST）

- **タスクを作るのは、ユーザーが明示的に頼んだときだけ。** 調査資料・計画・決定記録・補助金や申請の記述などからAIの判断でタスクを起票しない。「やるべきそうなこと」を見つけたら、起票せず会話で提案する（頼まれていない申請タスクを5件起票した事故の再発防止）。
- **開発タスクはNotionに置かない。** 開発タスクは各repoのGitHub Issueだけで管理する。「常時対応」カードは廃止した。開発タスクを「Notionに入れて」と言われたら、Issueへ誘導する（`issue-triage`）。
- **「資料」DBは廃止した（アーカイブ済み）。** 文書の共有は正本のrepo／Driveで行い、Notionへ資料化しない。
- 他者へ届くコメント・mention・共有・公開・招待は `docs/rules/common.md`「人間への送信前確認」に従い、内容と宛先を提示して承認を待つ。
- 秘密情報（鍵・トークン・パスワード）は書かない。顧客の個人情報・見積金額は、ユーザーが明示した場合だけ載せる。

## 使うDB

| 用途 | data source | DB URL |
|---|---|---|
| タスク（事務・案件・個人） | `collection://19da52d4-b90d-8165-a614-000b53fbca8b` | https://app.notion.com/p/19da52d4b90d80448296cc957b0f1991 |
| 議事録（参照のみ） | `collection://eb0066b1-4c1c-43cd-bc57-94abb4fffc3c` | https://app.notion.com/p/bff06017eab74f32aa4e9b0f3cd854e8 |

「Claude担当」ビュー: `view://41aa52d4-b90d-8135-82e5-000c036dee4c`（担当=Claude かつ未完了）。

## 前提

- Notion MCP（`notion-search`、`notion-fetch`、`notion-create-pages`、`notion-update-page`、`notion-query-data-sources`）を使う。接続されていなければ、その事実を伝えて止める。URLを推測して別手段で書き込まない。
- 無料プランの制約: MCPのSQLクエリは回数上限があるので、読むときはビュー（`mode: "view"`）を優先する。添付は1ファイル5MBまで。大きいファイルはDriveに置いてリンクする。

## A. ユーザーに頼まれたタスクを登録する

1. 内容を「動詞で終わる1行」のタイトルにする。期限・担当が分からなければ1回だけ聞く。
2. 重複確認: `notion-search` に `data_source_url`（タスクDB）を付けて探す。あれば新規作成せず更新する。
3. `notion-create-pages`（parent はタスクDBの data source）で作る。欄の詳細は `.claude/commands/add-task.md` に従う（`Name`、`ステータス`、`date:期限:start`、`担当`、`プロジェクト`、`重要度`、`完了条件`、`関連`）。
4. 報告: タイトル・期限・担当・NotionのURLを1行ずつ。

## B. 既存タスクを拾う・閉じる

- 「Claude担当のタスクを拾って」と言われたら、「Claude担当」ビューを `notion-query-data-sources`（view モード）で読み、依頼の範囲に当たるものを示す。
- 完了時（頼まれた範囲のみ）: `ステータス` を「完了」にし、本文末尾に `YYYY-MM-DD 完了: 何をしたか・成果物のパス／PR` を1行追記する。人の工程が残るなら「待ち」にして担当を井上へ。

## やらないこと

- 資料DB・「常時対応」カードの作成・更新（廃止済み）。
- 議事録DBへの書き込み（議事録は Manager の運用）。
- Notionとrepoの自動同期（廃止済みの `/notion-sync` を復活させない）。
- 依頼なしのタスク起票。
