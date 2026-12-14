import Foundation

struct Prefecture {
    let name: String
    let capital: String
    let region: String
}

let prefectures: [Prefecture] = [
    .init(name: "北海道", capital: "札幌市", region: "北海道"),
    .init(name: "青森県", capital: "青森市", region: "東北"),
    .init(name: "岩手県", capital: "盛岡市", region: "東北"),
    .init(name: "宮城県", capital: "仙台市", region: "東北"),
    .init(name: "秋田県", capital: "秋田市", region: "東北"),
    .init(name: "山形県", capital: "山形市", region: "東北"),
    .init(name: "福島県", capital: "福島市", region: "東北"),
    .init(name: "茨城県", capital: "水戸市", region: "関東"),
    .init(name: "栃木県", capital: "宇都宮市", region: "関東"),
    .init(name: "群馬県", capital: "前橋市", region: "関東"),
    .init(name: "埼玉県", capital: "さいたま市", region: "関東"),
    .init(name: "千葉県", capital: "千葉市", region: "関東"),
    .init(name: "東京都", capital: "東京 (新宿区)", region: "関東"),
    .init(name: "神奈川県", capital: "横浜市", region: "関東"),
    .init(name: "新潟県", capital: "新潟市", region: "中部"),
    .init(name: "富山県", capital: "富山市", region: "中部"),
    .init(name: "石川県", capital: "金沢市", region: "中部"),
    .init(name: "福井県", capital: "福井市", region: "中部"),
    .init(name: "山梨県", capital: "甲府市", region: "中部"),
    .init(name: "長野県", capital: "長野市", region: "中部"),
    .init(name: "岐阜県", capital: "岐阜市", region: "中部"),
    .init(name: "静岡県", capital: "静岡市", region: "中部"),
    .init(name: "愛知県", capital: "名古屋市", region: "中部"),
    .init(name: "三重県", capital: "津市", region: "近畿"),
    .init(name: "滋賀県", capital: "大津市", region: "近畿"),
    .init(name: "京都府", capital: "京都市", region: "近畿"),
    .init(name: "大阪府", capital: "大阪市", region: "近畿"),
    .init(name: "兵庫県", capital: "神戸市", region: "近畿"),
    .init(name: "奈良県", capital: "奈良市", region: "近畿"),
    .init(name: "和歌山県", capital: "和歌山市", region: "近畿"),
    .init(name: "鳥取県", capital: "鳥取市", region: "中国"),
    .init(name: "島根県", capital: "松江市", region: "中国"),
    .init(name: "岡山県", capital: "岡山市", region: "中国"),
    .init(name: "広島県", capital: "広島市", region: "中国"),
    .init(name: "山口県", capital: "山口市", region: "中国"),
    .init(name: "徳島県", capital: "徳島市", region: "四国"),
    .init(name: "香川県", capital: "高松市", region: "四国"),
    .init(name: "愛媛県", capital: "松山市", region: "四国"),
    .init(name: "高知県", capital: "高知市", region: "四国"),
    .init(name: "福岡県", capital: "福岡市", region: "九州・沖縄"),
    .init(name: "佐賀県", capital: "佐賀市", region: "九州・沖縄"),
    .init(name: "長崎県", capital: "長崎市", region: "九州・沖縄"),
    .init(name: "熊本県", capital: "熊本市", region: "九州・沖縄"),
    .init(name: "大分県", capital: "大分市", region: "九州・沖縄"),
    .init(name: "宮崎県", capital: "宮崎市", region: "九州・沖縄"),
    .init(name: "鹿児島県", capital: "鹿児島市", region: "九州・沖縄"),
    .init(name: "沖縄県", capital: "那覇市", region: "九州・沖縄"),
]

struct Country {
    let flag: String
    let name: String
    let capital: String
}

let countries: [Country] = [
    .init(flag: "🇯🇵", name: "日本", capital: "東京"),
    .init(flag: "🇺🇸", name: "アメリカ", capital: "ワシントンD.C."),
    .init(flag: "🇬🇧", name: "イギリス", capital: "ロンドン"),
    .init(flag: "🇫🇷", name: "フランス", capital: "パリ"),
    .init(flag: "🇩🇪", name: "ドイツ", capital: "ベルリン"),
    .init(flag: "🇮🇹", name: "イタリア", capital: "ローマ"),
    .init(flag: "🇪🇸", name: "スペイン", capital: "マドリード"),
    .init(flag: "🇵🇹", name: "ポルトガル", capital: "リスボン"),
    .init(flag: "🇳🇱", name: "オランダ", capital: "アムステルダム"),
    .init(flag: "🇧🇪", name: "ベルギー", capital: "ブリュッセル"),
    .init(flag: "🇨🇭", name: "スイス", capital: "ベルン"),
    .init(flag: "🇦🇹", name: "オーストリア", capital: "ウィーン"),
    .init(flag: "🇸🇪", name: "スウェーデン", capital: "ストックホルム"),
    .init(flag: "🇳🇴", name: "ノルウェー", capital: "オスロ"),
    .init(flag: "🇫🇮", name: "フィンランド", capital: "ヘルシンキ"),
    .init(flag: "🇩🇰", name: "デンマーク", capital: "コペンハーゲン"),
    .init(flag: "🇮🇪", name: "アイルランド", capital: "ダブリン"),
    .init(flag: "🇵🇱", name: "ポーランド", capital: "ワルシャワ"),
    .init(flag: "🇨🇿", name: "チェコ", capital: "プラハ"),
    .init(flag: "🇭🇺", name: "ハンガリー", capital: "ブダペスト"),
    .init(flag: "🇬🇷", name: "ギリシャ", capital: "アテネ"),
    .init(flag: "🇹🇷", name: "トルコ", capital: "アンカラ"),
    .init(flag: "🇺🇦", name: "ウクライナ", capital: "キーウ"),
    .init(flag: "🇷🇺", name: "ロシア", capital: "モスクワ"),
    .init(flag: "🇨🇳", name: "中国", capital: "北京"),
    .init(flag: "🇰🇷", name: "韓国", capital: "ソウル"),
    .init(flag: "🇲🇳", name: "モンゴル", capital: "ウランバートル"),
    .init(flag: "🇮🇳", name: "インド", capital: "ニューデリー"),
    .init(flag: "🇳🇵", name: "ネパール", capital: "カトマンズ"),
    .init(flag: "🇹🇭", name: "タイ", capital: "バンコク"),
    .init(flag: "🇻🇳", name: "ベトナム", capital: "ハノイ"),
    .init(flag: "🇵🇭", name: "フィリピン", capital: "マニラ"),
    .init(flag: "🇲🇾", name: "マレーシア", capital: "クアラルンプール"),
    .init(flag: "🇸🇬", name: "シンガポール", capital: "シンガポール"),
    .init(flag: "🇦🇺", name: "オーストラリア", capital: "キャンベラ"),
    .init(flag: "🇳🇿", name: "ニュージーランド", capital: "ウェリントン"),
    .init(flag: "🇨🇦", name: "カナダ", capital: "オタワ"),
    .init(flag: "🇲🇽", name: "メキシコ", capital: "メキシコシティ"),
    .init(flag: "🇧🇷", name: "ブラジル", capital: "ブラジリア"),
    .init(flag: "🇦🇷", name: "アルゼンチン", capital: "ブエノスアイレス"),
    .init(flag: "🇨🇱", name: "チリ", capital: "サンティアゴ"),
    .init(flag: "🇵🇪", name: "ペルー", capital: "リマ"),
    .init(flag: "🇪🇬", name: "エジプト", capital: "カイロ"),
    .init(flag: "🇰🇪", name: "ケニア", capital: "ナイロビ"),
    .init(flag: "🇳🇬", name: "ナイジェリア", capital: "アブジャ"),
    .init(flag: "🇸🇦", name: "サウジアラビア", capital: "リヤド"),
    .init(flag: "🇦🇪", name: "アラブ首長国連邦", capital: "アブダビ"),
    .init(flag: "🇮🇷", name: "イラン", capital: "テヘラン"),
]

enum QuizMode: String, CaseIterable, Identifiable {
    case prefToCapital = "県庁所在地"
    case capitalToPref = "どこの県？"
    case region = "何地方？"
    case flag = "国旗"
    case worldCapital = "世界の首都"
    var id: String { rawValue }

    var icon: String {
        switch self {
        case .prefToCapital: "building.columns"
        case .capitalToPref: "map"
        case .region: "square.split.2x2"
        case .flag: "flag"
        case .worldCapital: "globe.asia.australia"
        }
    }
}

struct Question: Identifiable {
    let id = UUID()
    let prompt: String
    let big: String?
    let answer: String
    let choices: [String]
}

enum QuizFactory {
    static func make(mode: QuizMode, count: Int, onlyTricky: Bool) -> [Question] {
        switch mode {
        case .prefToCapital:
            let pool = onlyTricky ? prefectures.filter { !$0.capital.hasPrefix(String($0.name.dropLast())) } : prefectures
            return pool.shuffled().prefix(count).map { p in
                Question(prompt: "\(p.name)の県庁所在地は？", big: nil, answer: p.capital,
                         choices: choices(answer: p.capital, pool: prefectures.map(\.capital)))
            }
        case .capitalToPref:
            let pool = onlyTricky ? prefectures.filter { !$0.capital.hasPrefix(String($0.name.dropLast())) } : prefectures
            return pool.shuffled().prefix(count).map { p in
                Question(prompt: "「\(p.capital)」があるのは？", big: nil, answer: p.name,
                         choices: choices(answer: p.name, pool: prefectures.map(\.name)))
            }
        case .region:
            let regions = Array(Set(prefectures.map(\.region)))
            return prefectures.shuffled().prefix(count).map { p in
                Question(prompt: "\(p.name)は何地方？", big: nil, answer: p.region,
                         choices: choices(answer: p.region, pool: regions))
            }
        case .flag:
            return countries.shuffled().prefix(count).map { c in
                Question(prompt: "この国旗の国は？", big: c.flag, answer: c.name,
                         choices: choices(answer: c.name, pool: countries.map(\.name)))
            }
        case .worldCapital:
            return countries.shuffled().prefix(count).map { c in
                Question(prompt: "\(c.name)の首都は？", big: c.flag, answer: c.capital,
                         choices: choices(answer: c.capital, pool: countries.map(\.capital)))
            }
        }
    }

    private static func choices(answer: String, pool: [String]) -> [String] {
        let wrong = Array(Set(pool.filter { $0 != answer })).shuffled().prefix(3)
        return (Array(wrong) + [answer]).shuffled()
    }
}
