# 01 市場・競合分析

作成：ゲームディレクター ／ 調査日：2026-12-10

> **信頼度の注意**
> - 🟢 = Web検索で確認した情報（出典あり）
> - 🟡 = 私の一般知識による記述。**最新状況は未確認**。企画確定前にストアで実機確認が必要。
> - 検索では「ローグライク単体の市場規模」「ローグライクのリテンション指標」は見つかりませんでした。数字を捏造せず、空欄として扱います。

## 1. 市場概況

| 項目 | 内容 | 信頼度 |
|---|---|---|
| ローグライクの成長 | 2025年のモバイルでローグライクは前年比 **+26.2%** 成長。他のRPGサブジャンルの多くが減少する中での成長（AppMagic） | 🟢 |
| モバイルRPG全体 | 2025年に約 **98億ドル**を生み出したとの報告 | 🟢 |
| モバイルゲーム全体 | 約571億ドル（AppMagic、前年比+3.4%）。Appfiguresは2024年657億ドルと別集計（範囲が違うため比較不可） | 🟢 |
| 課金単価の低下 | 平均課金額（ARPPU）が最大29%低下。Google Playの方がApp Storeより低下が大きい（-20〜28%） | 🟢 |
| D1リテンション | ゲームアプリ全体平均 **27%**（2025、AppLovin）。ローグライク単体の値は未入手 | 🟢 |
| ハイブリッドカジュアル型 | *Archero 2* は累計課金 約1.76億ドル（ソフトローンチ含め2億ドル超）。Habby社作品が成功 | 🟢 |
| 上位RPGの継続施策 | IPコラボ、デイリー/ウィークリータスク等で継続率・セッション長を伸ばしている（Sensor Tower） | 🟢 |

**読み取れること**
1. ローグライクは「伸びている数少ない領域」。市場は存在する。
2. ただし課金単価は下がっており、**重課金前提の設計はリスクが高い**。
3. 上位は資本力のある企業（Habby等）。**同じ土俵（放置寄り・重課金・大量運営）で戦わず、「体験の独自性」で勝つ**必要がある。
4. 個人/小規模開発の現実的な収益化は「買い切り or 広告（任意視聴）＋小額IAP」。→ 後述の方針で確認を取る。

## 2. 競合分析（🟡 要実機確認）

| タイトル | 特徴 | 強み | 弱み・隙 |
|---|---|---|---|
| **Soul Knight** | ドット絵・トップダウンSTG型ローグライク。協力プレイ | 武器の多様さ、軽快さ | 物語性が薄い、長期の目標が弱い |
| **Archero / Archero 2** | 立ち止まって撃つ・移動で避ける1本指操作 | 操作の簡単さ、大規模運営 | ドット絵ではない、広告/課金が前面、世界観が薄い |
| **Vampire Survivors系** | 自動攻撃＋ビルド構築 | 爽快感、中毒性 | 「操作の駆け引き」が少ない、物語が薄い |
| **Dead Cells（モバイル版）** | 高品質ドット絵、アクション | 完成度・手触り | 操作が複雑でモバイルは敷居が高い、有料 |
| **Hades系（PC/Switch）** | 死ぬほど物語が進む構造 | 「死が物語を前進させる」設計 | モバイル非対応/重い |
| **Slay the Spire系（カード型）** | 短時間・戦略 | 戦略性 | アクション性なし |

**市場の空白（仮説）**
- 「**片手・縦持ち・短時間**」で遊べる「**ドット絵・物語重視**」のアクションローグライクは意外に少ない。
- 「死が物語を進める」(Hades型) 体験を、**モバイルのスキマ時間（1ラン5〜8分）**に最適化した作品が少ない。

## 3. 技術・コスト面の調査（Godot）

| 項目 | 内容 | 信頼度 |
|---|---|---|
| iOS書き出し | **macOS + Xcode が必須**（Godot公式）。Windows/LinuxだけではiOS版は作れない | 🟢 |
| iOSシミュレータ | Godot 4.5ではシミュレータ書き出し非対応 → **実機のiPhoneが必要** | 🟢 |
| Apple Developer Program | ストア公開に年額 **99ドル**（実機テストは無料アカウントでも可） | 🟢 |
| Google Play 登録料 | 一回きり約25ドル（一般知識。**要公式確認**） | 🟡 |
| Android | Windows/Mac/Linuxで開発可能 | 🟡 |

⚠️ **開発者への重要な確認事項**：Mac と iPhone をお持ちですか？ 無い場合は「Androidを先行リリース → iOSは後から」を推奨します。

## 4. 結論・戦略方針

1. **独自性の軸**：「あなたの過去のランが、次のランの世界に“エコー（残響）”として残る」（詳細は02）。
2. **操作**：縦画面・親指1本。
3. **収益化**：最初は設計に組み込まず、**試作品→面白さ検証が先**。方式は開発者と相談して決定。
4. **スコープ**：まず「1つのエリア＋1ボス」の縦切り試作品（08で仕様化）。

## 出典
- [AppMagic Mobile Games Monetization Report 2025](https://gamedevreports.substack.com/p/appmagic-mobile-games-monetization)
- [Why Mobile RPGs Still Dominate Gaming After Generating $9.8 Billion in 2025](https://www.spieltimes.io/gaming/why-mobile-rpgs-still-dominate-gaming-after-generating-usd9-8-billion-in-2025/)
- [PocketGamer.biz H1 2026 genre analysis](https://www.pocketgamer.biz/h1-2026-genre-analysis-strategy-stumbles-rpgs-fall-and-puzzle-revenue-ramps-up/)
- [AppLovin Gaming App Insights Report 2026](https://a.storyblok.com/f/47007/x/20551740ee/gaming-app-insights-report-2026.pdf)
- [Godot 公式：Exporting for iOS](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html)
