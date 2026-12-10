# SETUP — 開発開始手順（Windows 11・初心者向け）

すべて**無料**で行えます。課金・アカウント登録が必要な作業には明記します。

## 1. 必要なソフトを入れる
| ソフト | 入手先 | 備考 |
|---|---|---|
| Godot 4.x（標準版・.NETではない方） | https://godotengine.org/download/windows/ | zipを展開し `Godot_v4.x_win64.exe` を実行（インストール不要） |
| Git for Windows | https://git-scm.com/download/win | 全て既定設定でOK |
| Claude Code | 公式ドキュメントの手順に従う | Claudeアカウントが必要 |

## 2. プロジェクトを開く
1. Godotを起動 → **インポート** → このフォルダの `project.godot` を選択 → 開く。
2. 初回は「アセットのインポート」が走る。終わるまで待つ。
3. **F5** を押す。縦長ウィンドウに「ECHOES OF THE LOST」と表示され、下部の「出力」に `Godot環境OK` が出れば成功。

   ※ 警告「メインシーン未設定」が出たら `scenes/main.tscn` を選んで設定。

## 3. Claude Codeを起動する
1. エクスプローラーでこのフォルダを開き、アドレスバーに `powershell` と入力してEnter。
2. `claude` と入力して起動。`CLAUDE.md` と `.claude/` が自動で読み込まれる。

## 4. エージェントの使い方
会話中に名前を指定して依頼します。
```
game-director エージェントで、最初の試作品の仕様書を作って
qa-tester エージェントで、今の起動確認テストを実施して
```
`/agents` と入力すると一覧・確認ができます。迷ったらClaudeに自動で選ばせても構いません。

| 目的 | エージェント |
|---|---|
| 企画・仕様・優先順位 | game-director |
| 世界観・会話・伏線 | scenario-writer |
| ドット絵の仕様・画風 | pixel-artist |
| 実装・バグ修正 | game-programmer |
| マップ・敵配置・難易度 | level-designer |
| テスト・不具合報告 | qa-tester |

## 5. Skillsの使い方
Claude Code内で `/` から呼び出します。
```
/create-character 主人公ルミ 記憶を失った灯守見習い
/create-stage 沈んだ灯台 序盤
/game-review 起動確認ビルド
```

## 6. 開発の基本サイクル
1. 仕様を決める（game-director） → 2. 小さく実装（game-programmer） → 3. F5で動作確認 → 4. `tests/` に結果記録（qa-tester） → 5. コミット。

## 7. GitHubに接続する場合（任意・無料）
**GitHubアカウント作成は開発者ご自身で行ってください（私は登録しません）。**
1. https://github.com でアカウント作成 → **New repository** → 名前 `game-project`、**Private** を推奨、READMEなしで作成。
2. このフォルダのPowerShellで（初回のみ）：
```
git config --global user.name "あなたの名前"
git config --global user.email "あなたのメール"
git init
git add .
git commit -m "初期環境構築"
git branch -M main
git remote add origin https://github.com/<ユーザー名>/game-project.git
git push -u origin main
```
3. 初回pushでブラウザ認証が出たらGitHubでログイン。
4. 以降：`git add .` → `git commit -m "内容"` → `git push`。
5. `.gitignore` により `.godot/`・署名鍵・ビルド成果物は送信されません。**キーストア等は絶対にコミットしない**でください。

## 8. 書き出し（スマホ）の注意
- Android：Godotのエクスポートテンプレートと Android SDK/JDK が必要（無料）。Google Play公開には約25ドルの登録料（要公式確認）。
- iOS：**Macと Xcode が必須**、Apple Developer Programは年額99ドル。Windowsのみでは作れません。
- 費用が発生する作業は、必ず事前に判断してください。

## 9. トラブル
| 症状 | 対処 |
|---|---|
| ドット絵がぼやける | プロジェクト設定 > レンダリング > テクスチャ > 既定のフィルターが Nearest か確認 |
| `claude` が見つからない | PowerShellを開き直す |
| 日本語が文字化け | ファイルをUTF-8で保存 |
