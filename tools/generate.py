#!/usr/bin/env python3
"""project.yml (XcodeGen) と README のアプリ一覧を生成するスクリプト。

使い方:
    python3 tools/generate.py
    xcodegen generate
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUNDLE_PREFIX = "com.example.appiroiro"

PHOTO_ADD = ("NSPhotoLibraryAddUsageDescription", "作品を写真ライブラリに保存するために使用します")

# (ターゲット名, 表示名, カテゴリ, 説明, 追加のInfo.plistキー)
APPS = [
    ("TodoFlow", "タスク", "生産性", "優先度・期限・検索・フィルター付きのタスク管理", []),
    ("HabitGrid", "習慣", "生産性", "習慣トラッカー。連続記録と草(ヒートマップ)表示", []),
    ("FocusTimer", "集中", "生産性", "ポモドーロタイマー。通知と1週間の集中グラフ", []),
    ("MemoPad", "メモ", "生産性", "Markdownプレビュー・ピン留め付きメモ (iPadは2カラム)", []),
    ("Kanban", "かんばん", "生産性", "ドラッグ&ドロップで動かせるかんばんボード", []),
    ("Kakeibo", "家計簿", "お金", "収支の記録とカテゴリ別ドーナツグラフ・日別グラフ", []),
    ("Warikan", "割り勘", "お金", "傾斜割り勘・丸め単位・端数は幹事調整、結果を共有", []),
    ("LoanCalc", "ローン計算", "お金", "住宅ローン(元利/元金均等)と積立投資シミュレーター", []),
    ("SubsTracker", "サブスク", "お金", "サブスクの月額/年額集計と請求前日の通知", []),
    ("WaterLog", "水分記録", "健康", "水分摂取の記録。波アニメーションと週間グラフ", []),
    ("BodyCalc", "からだ計算", "健康", "BMI・標準体重・基礎代謝と体重記録グラフ", []),
    ("Breathe", "ブリーズ", "健康", "ボックス呼吸・4-7-8呼吸などのガイド付き呼吸", []),
    ("MoodDiary", "きもち日記", "ライフ", "気分カレンダー・タグ・感謝ログ付きの日記", []),
    ("Countdown", "あと何日", "ライフ", "イベントまでのカウントダウン(毎年繰り返し対応)", []),
    ("RecipeBox", "レシピ帳", "ライフ", "人数で分量を自動換算、画面が消えない調理モード", []),
    ("ShoppingList", "買い物", "ライフ", "売り場を自動分類、よく買う物をサジェスト", []),
    ("BookLog", "読書記録", "ライフ", "読書の進捗・評価・年間目標・月別グラフ", []),
    ("PlantCare", "水やり帳", "ライフ", "植物ごとの水やり間隔管理と通知", []),
    ("Tango", "単語帳", "学習", "ライトナー方式の暗記カード。めくり&スワイプ、一括インポート", []),
    ("QuizJapan", "ご当地クイズ", "学習", "都道府県・県庁所在地・地方・国旗・首都の4択クイズ", []),
    ("SciCalc", "関数電卓", "ツール", "自作パーサの関数電卓。暗黙の掛け算や履歴に対応", []),
    ("UnitConverter", "単位変換", "ツール", "12カテゴリ + 尺・坪・合など日本の伝統単位", []),
    ("LapWatch", "ストップウォッチ", "ツール", "ラップ計測(ベスト/ワースト表示)とアナログ文字盤", []),
    ("QRMaker", "QRメーカー", "ツール", "URL/Wi-Fi/メール/連絡先のQRコード生成・色変更", [PHOTO_ADD]),
    ("PassGen", "パスワード生成", "ツール", "パスワード/パスフレーズ/PIN生成と強度メーター", []),
    ("WorldClock", "世界時計", "ツール", "アナログ時計付き世界時計と会議時間プランナー", []),
    ("Morse", "モールス", "ツール", "モールス変換、音・画面フラッシュ・ライト再生、電鍵入力", [
        ("NSCameraUsageDescription", "モールス信号をライトで点滅させるために使用します"),
    ]),
    ("Roulette", "ルーレット", "ツール", "重み付き項目のルーレット。当たりを除外するモードも", []),
    ("TallyCounter", "カウンター", "ツール", "複数カウンター・ステップ・目標・タップログ", []),
    ("CompassLevel", "コンパス", "ツール", "コンパス(方位ロック・座標)と水平器", [
        ("NSLocationWhenInUseUsageDescription", "真北の方位と現在地の座標を表示するために使用します"),
    ]),
    ("TextCounter", "文字数カウント", "ツール", "文字数・原稿用紙枚数・漢字率・全角半角/かな変換", []),
    ("BaseConverter", "進数変換", "開発", "2/8/10/16進変換、ビット反転グリッド、Unicode表示", []),
    ("ColorLab", "ColorLab", "クリエイティブ", "配色ジェネレーターとWCAGコントラストチェック", []),
    ("Sketchbook", "スケッチブック", "クリエイティブ", "PencilKitのお絵描き帳。Apple Pencil対応", [PHOTO_ADD]),
    ("PixelArt", "ドット絵", "クリエイティブ", "ミラー描画・塗りつぶし・スポイト・PNG書き出し", [PHOTO_ADD]),
    ("Spirograph", "スピログラフ", "クリエイティブ", "トロコイド・バラ曲線・リサージュを描く", [PHOTO_ADD]),
    ("Metronome", "メトロノーム", "音楽", "AVAudioEngineの正確なクリック・拍子・タップテンポ", []),
    ("PianoPad", "ピアノ", "音楽", "自作ポリフォニックシンセ(5音色)の鍵盤と録音/再生", []),
    ("LifeGame", "ライフゲーム", "サイエンス", "コンウェイのライフゲーム。グライダー銃などのパターン", []),
    ("Fractal", "フラクタル", "サイエンス", "マンデルブロ/ジュリア/バーニングシップをズーム探索", [PHOTO_ADD]),
    ("Reversi", "リバーシ", "ゲーム", "αβ探索CPU(3段階)と対戦できるリバーシ", []),
    ("Gomoku", "五目並べ", "ゲーム", "15路盤の五目並べ。CPU対戦・待った", []),
    ("Sudoku", "数独", "ゲーム", "唯一解を保証する自動生成・メモ・ヒント・4段階難易度", []),
    ("MemoryMatch", "神経衰弱", "ゲーム", "絵文字カードの神経衰弱。テーマと枚数を選べる", []),
    ("SlidePuzzle", "スライドパズル", "ゲーム", "3×3〜6×6、自分の写真でも遊べるスライドパズル", []),
    ("SnakeGame", "ヘビゲーム", "ゲーム", "スワイプ/十字キーで遊ぶスネーク。障害物とボーナス", []),
    ("BrickBash", "ブロック崩し", "ゲーム", "パワーアップ(ワイド/マルチ/スロー)付きブロック崩し", []),
    ("ReflexLab", "反射神経ラボ", "ゲーム", "反応速度・10秒連打・数字さがし・色と文字", []),
    ("DiceBox", "ダイス", "ゲーム", "TRPG用ダイス。2d6+3などの記法とクリティカル判定", []),
    ("ScoreBoard", "スコアボード", "ゲーム", "ボードゲーム用の得点板。ランキングと取り消し", []),
]

# Info.plist ファイルが必要な追加設定 (GENERATE_INFOPLIST_FILE では表現できないもの)
EXTRA_INFO = {
    "Metronome": {"UIBackgroundModes": ["audio"]},
}


def yaml_str(s: str) -> str:
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def generate_project() -> str:
    lines = [
        "# このファイルは tools/generate.py で生成されています",
        "name: AppIroiro",
        "options:",
        f"  bundleIdPrefix: {BUNDLE_PREFIX}",
        "  deploymentTarget:",
        '    iOS: "17.0"',
        "  createIntermediateGroups: true",
        "  developmentLanguage: ja",
        "settings:",
        "  base:",
        '    SWIFT_VERSION: "5.0"',
        '    TARGETED_DEVICE_FAMILY: "1,2"',
        "    GENERATE_INFOPLIST_FILE: YES",
        '    MARKETING_VERSION: "1.0"',
        '    CURRENT_PROJECT_VERSION: "1"',
        "    CODE_SIGN_STYLE: Automatic",
        "    ENABLE_PREVIEWS: YES",
        "    INFOPLIST_KEY_UILaunchScreen_Generation: YES",
        "    INFOPLIST_KEY_UIApplicationSceneManifest_Generation: YES",
        "    INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents: YES",
        '    INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone: "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight"',
        '    INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad: "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight"',
        "targets:",
    ]
    for target, display, _category, _desc, keys in APPS:
        lines += [
            f"  {target}:",
            "    type: application",
            "    platform: iOS",
            "    sources:",
            f"      - path: Apps/{target}",
        ]
        if target in EXTRA_INFO:
            lines += [
                "    info:",
                f"      path: Apps/{target}/Info.plist",
                "      properties:",
            ]
            for k, v in EXTRA_INFO[target].items():
                if isinstance(v, list):
                    lines.append(f"        {k}: [{', '.join(v)}]")
                else:
                    lines.append(f"        {k}: {yaml_str(v)}")
        lines += [
            "    settings:",
            "      base:",
            f"        PRODUCT_BUNDLE_IDENTIFIER: {BUNDLE_PREFIX}.{target.lower()}",
            f"        INFOPLIST_KEY_CFBundleDisplayName: {yaml_str(display)}",
        ]
        for k, v in keys:
            lines.append(f"        INFOPLIST_KEY_{k}: {yaml_str(v)}")
    return "\n".join(lines) + "\n"


def generate_table() -> str:
    rows = ["| # | アプリ | 表示名 | カテゴリ | 内容 |", "|---|---|---|---|---|"]
    for i, (target, display, category, desc, _keys) in enumerate(APPS, 1):
        rows.append(f"| {i} | [`{target}`](Apps/{target}) | {display} | {category} | {desc} |")
    return "\n".join(rows)


def main() -> None:
    missing = [t for t, *_ in APPS if not (ROOT / "Apps" / t).is_dir()]
    extra = sorted(p.name for p in (ROOT / "Apps").iterdir() if p.is_dir() and p.name not in {a[0] for a in APPS})
    if missing or extra:
        raise SystemExit(f"Apps/ と一覧が一致しません: missing={missing} extra={extra}")

    (ROOT / "project.yml").write_text(generate_project(), encoding="utf-8")

    readme = ROOT / "README.md"
    text = readme.read_text(encoding="utf-8")
    start, end = "<!-- APPS:START -->", "<!-- APPS:END -->"
    before, rest = text.split(start, 1)
    _, after = rest.split(end, 1)
    readme.write_text(f"{before}{start}\n{generate_table()}\n{end}{after}", encoding="utf-8")
    print(f"generated project.yml and README table for {len(APPS)} apps")


if __name__ == "__main__":
    main()
