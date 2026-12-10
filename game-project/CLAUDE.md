# ECHOES OF THE LOST（仮） — プロジェクト指針

2Dドット絵ローグライトRPG。Godot 4.x / GDScript。Android・iOS向け（縦画面・親指1本操作）。開発者は**初心者**：作業内容・操作手順・テスト方法を具体的に説明すること。

## 基本ルール
- 日本語で回答・記述する。
- 大規模実装を一度に行わない。1機能ずつ実装 → テスト → 既存機能の回帰確認。
- 実装前に仕様を確認する。仕様未確定なら `docs/` の仕様書または開発者に確認。
- 無断で課金・外部サービス契約・公開をしない。有料ツール/API/素材は導入前に必ず確認。
- 外部素材・ライブラリはライセンスを確認し、`LICENSES.md` に名前・URL・ライセンスを記録。
- 既存ファイルを上書きする前に必ず内容を確認し、開発者の承認を得る。
- モバイルでの操作性を最優先（タップ領域は最低48px相当、片手操作）。

## 技術規約
- Godot 4.x（`project.godot` の `config/features` を参照）。GDScript は静的型付けを使用（`var hp: int = 10`）。
- 論理解像度 360x640（縦）。テクスチャフィルタは Nearest（ドット絵をぼかさない）。
- ファイル名・フォルダは `snake_case`、クラス名は `PascalCase`。
- データ（敵・アイテム等）は `data/` のJSONに分離し、コードに直書きしない。

## フォルダ
`assets/`（characters, monsters, backgrounds, effects, sounds）/ `scenes/` / `scripts/` / `data/` / `tests/`

## AIエージェント（`.claude/agents/`）
| 名前 | 担当 |
|---|---|
| game-director | 企画・仕様決定・進行・品質最終判断 |
| scenario-writer | 世界観・物語・会話・伏線 |
| pixel-artist | ドット絵の画風・素材仕様 |
| game-programmer | Godot/GDScript実装・バグ修正 |
| level-designer | ダンジョン・敵配置・難易度 |
| qa-tester | 動作確認・回帰テスト・バランス検証 |

## Skills（`.claude/skills/`）
`/create-character` `/create-stage` `/game-review`

## 成果物統合の流れ
各担当の成果物 → game-director が整合性確認 → 開発者が承認 → 実装 → qa-tester が検証。

## 画風規定
キャラ 32x32 / タイル 16x16 / 32色以内の統一パレット / アウトラインは暗色1px / 光源は左上。
