# アプリいろいろ (ipados-appiroiro)

iPhone / iPad 両対応の SwiftUI アプリを **50本** 詰め込んだリポジトリです。
すべて外部ライブラリなし・Apple 標準フレームワークのみ (SwiftUI / SwiftData / Swift Charts / PencilKit / AVFoundation / CoreLocation / CoreMotion / CoreImage など) で書いています。

> ⚠️ このリポジトリのコードは **ビルドせずに** 書かれています。Xcode で初めてビルドするときに細かいコンパイルエラーが出る可能性があります。

## 動作環境

- iOS / iPadOS 17.0 以上
- Xcode 15 以上 (Swift 5.9+)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (プロジェクト生成用)

## はじめかた

```bash
brew install xcodegen          # 未インストールなら
xcodegen generate              # project.yml から AppIroiro.xcodeproj を生成
open AppIroiro.xcodeproj
```

Xcode でスキーム (アプリ名) を選び、Signing & Capabilities で自分の Team を設定して実行してください。
1つのプロジェクトに 50 個のアプリターゲットが入っています。

アプリを追加・名前変更したときは `tools/generate.py` の一覧を編集して

```bash
python3 tools/generate.py      # project.yml と下の一覧表を再生成
```

## アプリ一覧

<!-- APPS:START -->
| # | アプリ | 表示名 | カテゴリ | 内容 |
|---|---|---|---|---|
| 1 | [`TodoFlow`](Apps/TodoFlow) | タスク | 生産性 | 優先度・期限・検索・フィルター付きのタスク管理 |
| 2 | [`HabitGrid`](Apps/HabitGrid) | 習慣 | 生産性 | 習慣トラッカー。連続記録と草(ヒートマップ)表示 |
| 3 | [`FocusTimer`](Apps/FocusTimer) | 集中 | 生産性 | ポモドーロタイマー。通知と1週間の集中グラフ |
| 4 | [`MemoPad`](Apps/MemoPad) | メモ | 生産性 | Markdownプレビュー・ピン留め付きメモ (iPadは2カラム) |
| 5 | [`Kanban`](Apps/Kanban) | かんばん | 生産性 | ドラッグ&ドロップで動かせるかんばんボード |
| 6 | [`Kakeibo`](Apps/Kakeibo) | 家計簿 | お金 | 収支の記録とカテゴリ別ドーナツグラフ・日別グラフ |
| 7 | [`Warikan`](Apps/Warikan) | 割り勘 | お金 | 傾斜割り勘・丸め単位・端数は幹事調整、結果を共有 |
| 8 | [`LoanCalc`](Apps/LoanCalc) | ローン計算 | お金 | 住宅ローン(元利/元金均等)と積立投資シミュレーター |
| 9 | [`SubsTracker`](Apps/SubsTracker) | サブスク | お金 | サブスクの月額/年額集計と請求前日の通知 |
| 10 | [`WaterLog`](Apps/WaterLog) | 水分記録 | 健康 | 水分摂取の記録。波アニメーションと週間グラフ |
| 11 | [`BodyCalc`](Apps/BodyCalc) | からだ計算 | 健康 | BMI・標準体重・基礎代謝と体重記録グラフ |
| 12 | [`Breathe`](Apps/Breathe) | ブリーズ | 健康 | ボックス呼吸・4-7-8呼吸などのガイド付き呼吸 |
| 13 | [`MoodDiary`](Apps/MoodDiary) | きもち日記 | ライフ | 気分カレンダー・タグ・感謝ログ付きの日記 |
| 14 | [`Countdown`](Apps/Countdown) | あと何日 | ライフ | イベントまでのカウントダウン(毎年繰り返し対応) |
| 15 | [`RecipeBox`](Apps/RecipeBox) | レシピ帳 | ライフ | 人数で分量を自動換算、画面が消えない調理モード |
| 16 | [`ShoppingList`](Apps/ShoppingList) | 買い物 | ライフ | 売り場を自動分類、よく買う物をサジェスト |
| 17 | [`BookLog`](Apps/BookLog) | 読書記録 | ライフ | 読書の進捗・評価・年間目標・月別グラフ |
| 18 | [`PlantCare`](Apps/PlantCare) | 水やり帳 | ライフ | 植物ごとの水やり間隔管理と通知 |
| 19 | [`Tango`](Apps/Tango) | 単語帳 | 学習 | ライトナー方式の暗記カード。めくり&スワイプ、一括インポート |
| 20 | [`QuizJapan`](Apps/QuizJapan) | ご当地クイズ | 学習 | 都道府県・県庁所在地・地方・国旗・首都の4択クイズ |
| 21 | [`SciCalc`](Apps/SciCalc) | 関数電卓 | ツール | 自作パーサの関数電卓。暗黙の掛け算や履歴に対応 |
| 22 | [`UnitConverter`](Apps/UnitConverter) | 単位変換 | ツール | 12カテゴリ + 尺・坪・合など日本の伝統単位 |
| 23 | [`LapWatch`](Apps/LapWatch) | ストップウォッチ | ツール | ラップ計測(ベスト/ワースト表示)とアナログ文字盤 |
| 24 | [`QRMaker`](Apps/QRMaker) | QRメーカー | ツール | URL/Wi-Fi/メール/連絡先のQRコード生成・色変更 |
| 25 | [`PassGen`](Apps/PassGen) | パスワード生成 | ツール | パスワード/パスフレーズ/PIN生成と強度メーター |
| 26 | [`WorldClock`](Apps/WorldClock) | 世界時計 | ツール | アナログ時計付き世界時計と会議時間プランナー |
| 27 | [`Morse`](Apps/Morse) | モールス | ツール | モールス変換、音・画面フラッシュ・ライト再生、電鍵入力 |
| 28 | [`Roulette`](Apps/Roulette) | ルーレット | ツール | 重み付き項目のルーレット。当たりを除外するモードも |
| 29 | [`TallyCounter`](Apps/TallyCounter) | カウンター | ツール | 複数カウンター・ステップ・目標・タップログ |
| 30 | [`CompassLevel`](Apps/CompassLevel) | コンパス | ツール | コンパス(方位ロック・座標)と水平器 |
| 31 | [`TextCounter`](Apps/TextCounter) | 文字数カウント | ツール | 文字数・原稿用紙枚数・漢字率・全角半角/かな変換 |
| 32 | [`BaseConverter`](Apps/BaseConverter) | 進数変換 | 開発 | 2/8/10/16進変換、ビット反転グリッド、Unicode表示 |
| 33 | [`ColorLab`](Apps/ColorLab) | ColorLab | クリエイティブ | 配色ジェネレーターとWCAGコントラストチェック |
| 34 | [`Sketchbook`](Apps/Sketchbook) | スケッチブック | クリエイティブ | PencilKitのお絵描き帳。Apple Pencil対応 |
| 35 | [`PixelArt`](Apps/PixelArt) | ドット絵 | クリエイティブ | ミラー描画・塗りつぶし・スポイト・PNG書き出し |
| 36 | [`Spirograph`](Apps/Spirograph) | スピログラフ | クリエイティブ | トロコイド・バラ曲線・リサージュを描く |
| 37 | [`Metronome`](Apps/Metronome) | メトロノーム | 音楽 | AVAudioEngineの正確なクリック・拍子・タップテンポ |
| 38 | [`PianoPad`](Apps/PianoPad) | ピアノ | 音楽 | 自作ポリフォニックシンセ(5音色)の鍵盤と録音/再生 |
| 39 | [`LifeGame`](Apps/LifeGame) | ライフゲーム | サイエンス | コンウェイのライフゲーム。グライダー銃などのパターン |
| 40 | [`Fractal`](Apps/Fractal) | フラクタル | サイエンス | マンデルブロ/ジュリア/バーニングシップをズーム探索 |
| 41 | [`Reversi`](Apps/Reversi) | リバーシ | ゲーム | αβ探索CPU(3段階)と対戦できるリバーシ |
| 42 | [`Gomoku`](Apps/Gomoku) | 五目並べ | ゲーム | 15路盤の五目並べ。CPU対戦・待った |
| 43 | [`Sudoku`](Apps/Sudoku) | 数独 | ゲーム | 唯一解を保証する自動生成・メモ・ヒント・4段階難易度 |
| 44 | [`MemoryMatch`](Apps/MemoryMatch) | 神経衰弱 | ゲーム | 絵文字カードの神経衰弱。テーマと枚数を選べる |
| 45 | [`SlidePuzzle`](Apps/SlidePuzzle) | スライドパズル | ゲーム | 3×3〜6×6、自分の写真でも遊べるスライドパズル |
| 46 | [`SnakeGame`](Apps/SnakeGame) | ヘビゲーム | ゲーム | スワイプ/十字キーで遊ぶスネーク。障害物とボーナス |
| 47 | [`BrickBash`](Apps/BrickBash) | ブロック崩し | ゲーム | パワーアップ(ワイド/マルチ/スロー)付きブロック崩し |
| 48 | [`ReflexLab`](Apps/ReflexLab) | 反射神経ラボ | ゲーム | 反応速度・10秒連打・数字さがし・色と文字 |
| 49 | [`DiceBox`](Apps/DiceBox) | ダイス | ゲーム | TRPG用ダイス。2d6+3などの記法とクリティカル判定 |
| 50 | [`ScoreBoard`](Apps/ScoreBoard) | スコアボード | ゲーム | ボードゲーム用の得点板。ランキングと取り消し |
<!-- APPS:END -->

## 構成

```
Apps/
  <AppName>/          # 1フォルダ = 1アプリ (ターゲット)。@main を含む
project.yml           # XcodeGen 定義 (tools/generate.py が生成)
tools/generate.py     # project.yml と README の表を生成
```

- 各アプリは独立したターゲットなので、型名 (`ContentView` など) が他のアプリと重なっても問題ありません。
- データ保存は SwiftData (`@Model`) か `@AppStorage` / `UserDefaults` を使っています。
- iPad では `NavigationSplitView` や横並びレイアウト、`horizontalSizeClass` による切り替えで広い画面を活かしています。

## 主な技術ポイント

| 技術 | 使っているアプリ |
|---|---|
| SwiftData | TodoFlow, HabitGrid, Kakeibo, WaterLog, MemoPad, Tango, Sketchbook, BodyCalc, Countdown, MoodDiary, RecipeBox, ShoppingList, Kanban, BookLog, SubsTracker, PlantCare |
| Swift Charts | FocusTimer, Kakeibo, WaterLog, BodyCalc, MoodDiary, BookLog, LoanCalc, SubsTracker |
| Canvas / 自前描画 | LapWatch, LifeGame, WorldClock, CompassLevel, PixelArt, Spirograph, SnakeGame, BrickBash |
| AVAudioEngine (音生成) | Metronome, Morse, PianoPad |
| PencilKit | Sketchbook |
| CoreImage | QRMaker |
| CoreLocation / CoreMotion | CompassLevel |
| ローカル通知 | FocusTimer, SubsTracker, PlantCare |
| ドラッグ&ドロップ (Transferable) | Kanban |
| PhotosPicker | SlidePuzzle, RecipeBox, PlantCare |
| ゲームAI / アルゴリズム | Reversi (αβ探索), Gomoku (評価関数), Sudoku (唯一解生成), Fractal (並列計算) |
