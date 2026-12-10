# ECHOES OF THE LOST（仮）

Godot 4.x / GDScript で作る、2Dドット絵ローグライトRPG（Android・iOS向け・縦画面）。

## コンセプト
死ぬたびに過去の自分が「エコー（残響）」として次のランに現れる。1ラン5〜8分、親指1本で遊べる。

## 構成
| パス | 役割 |
|---|---|
| `CLAUDE.md` | AIへのプロジェクト指針 |
| `.claude/agents/` | 専門AIエージェント6種 |
| `.claude/skills/` | `/create-character` `/create-stage` `/game-review` |
| `assets/` | ドット絵・音素材 |
| `scenes/` `scripts/` | Godotのシーンとコード |
| `data/` | JSON等のゲームデータ |
| `tests/` | テスト項目・レビュー記録 |
| `project.godot` | Godot設定（縦360x640、Nearest補間） |

## はじめに
[SETUP.md](SETUP.md) を上から順に実行してください。

## ライセンス
未定（素材・ライブラリは使用時に `LICENSES.md` へ記録）。
