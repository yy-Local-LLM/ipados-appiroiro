import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins

@main
struct QRMakerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

enum QRKind: String, CaseIterable, Identifiable {
    case text = "テキスト"
    case url = "URL"
    case wifi = "Wi-Fi"
    case mail = "メール"
    case phone = "電話"
    case contact = "連絡先"
    var id: String { rawValue }

    var icon: String {
        switch self {
        case .text: "text.alignleft"
        case .url: "link"
        case .wifi: "wifi"
        case .mail: "envelope"
        case .phone: "phone"
        case .contact: "person.crop.rectangle"
        }
    }
}

enum Correction: String, CaseIterable, Identifiable {
    case L, M, Q, H
    var id: String { rawValue }
}

struct QRGenerator {
    private static let context = CIContext()

    static func make(_ message: String, correction: Correction, foreground: UIColor, background: UIColor) -> UIImage? {
        guard !message.isEmpty else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(message.utf8)
        filter.correctionLevel = correction.rawValue
        guard var output = filter.outputImage else { return nil }

        let colored = CIFilter.falseColor()
        colored.inputImage = output
        colored.color0 = CIColor(color: foreground)
        colored.color1 = CIColor(color: background)
        if let c = colored.outputImage { output = c }

        let scaled = output.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        guard let cg = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

struct ContentView: View {
    @State private var kind: QRKind = .url
    @State private var text = "https://www.apple.com/jp/"
    @State private var ssid = ""
    @State private var password = ""
    @State private var security = "WPA"
    @State private var hidden = false
    @State private var email = ""
    @State private var subject = ""
    @State private var phone = ""
    @State private var name = ""
    @State private var org = ""
    @State private var correction: Correction = .M
    @State private var foreground = Color.black
    @State private var background = Color.white
    @AppStorage("recent") private var recentData = Data()

    private var recent: [String] { (try? JSONDecoder().decode([String].self, from: recentData)) ?? [] }

    private var payload: String {
        switch kind {
        case .text, .url:
            return text
        case .wifi:
            guard !ssid.isEmpty else { return "" }
            func esc(_ s: String) -> String {
                s.replacingOccurrences(of: "\\", with: "\\\\")
                    .replacingOccurrences(of: ";", with: "\\;")
                    .replacingOccurrences(of: ",", with: "\\,")
                    .replacingOccurrences(of: ":", with: "\\:")
            }
            return "WIFI:T:\(security);S:\(esc(ssid));P:\(esc(password));H:\(hidden ? "true" : "false");;"
        case .mail:
            guard !email.isEmpty else { return "" }
            let s = subject.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            return "mailto:\(email)" + (subject.isEmpty ? "" : "?subject=\(s)")
        case .phone:
            return phone.isEmpty ? "" : "tel:\(phone)"
        case .contact:
            guard !name.isEmpty else { return "" }
            return "MECARD:N:\(name);ORG:\(org);TEL:\(phone);EMAIL:\(email);;"
        }
    }

    private var image: UIImage? {
        QRGenerator.make(payload, correction: correction, foreground: UIColor(foreground), background: UIColor(background))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("種類", selection: $kind) {
                        ForEach(QRKind.allCases) { Label($0.rawValue, systemImage: $0.icon).tag($0) }
                    }
                    .pickerStyle(.menu)
                    inputFields
                }

                Section {
                    HStack {
                        Spacer()
                        if let image {
                            Image(uiImage: image)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 280, maxHeight: 280)
                                .padding()
                                .contextMenu {
                                    Button("画像をコピー", systemImage: "doc.on.doc") { UIPasteboard.general.image = image }
                                }
                        } else {
                            ContentUnavailableView("内容を入力してね", systemImage: "qrcode")
                                .frame(height: 280)
                        }
                        Spacer()
                    }
                    if let image {
                        ShareLink(item: Image(uiImage: image), preview: SharePreview("QRコード", image: Image(uiImage: image))) {
                            Label("共有・保存", systemImage: "square.and.arrow.up")
                        }
                        .simultaneousGesture(TapGesture().onEnded { remember() })
                    }
                }

                Section("デザイン") {
                    ColorPicker("前景色", selection: $foreground, supportsOpacity: false)
                    ColorPicker("背景色", selection: $background, supportsOpacity: false)
                    Picker("誤り訂正レベル", selection: $correction) {
                        ForEach(Correction.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                if !recent.isEmpty {
                    Section("最近作ったもの") {
                        ForEach(recent, id: \.self) { item in
                            Button(item) {
                                kind = .text
                                text = item
                            }
                            .lineLimit(1)
                        }
                    }
                }
            }
            .navigationTitle("QRメーカー")
        }
    }

    @ViewBuilder
    private var inputFields: some View {
        switch kind {
        case .text:
            TextField("テキスト", text: $text, axis: .vertical).lineLimit(2...6)
        case .url:
            TextField("https://", text: $text)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        case .wifi:
            TextField("ネットワーク名 (SSID)", text: $ssid)
            SecureField("パスワード", text: $password)
            Picker("セキュリティ", selection: $security) {
                Text("WPA/WPA2/WPA3").tag("WPA")
                Text("WEP").tag("WEP")
                Text("なし").tag("nopass")
            }
            Toggle("ステルスSSID", isOn: $hidden)
        case .mail:
            TextField("メールアドレス", text: $email).keyboardType(.emailAddress).textInputAutocapitalization(.never)
            TextField("件名", text: $subject)
        case .phone:
            TextField("電話番号", text: $phone).keyboardType(.phonePad)
        case .contact:
            TextField("名前", text: $name)
            TextField("会社", text: $org)
            TextField("電話番号", text: $phone).keyboardType(.phonePad)
            TextField("メール", text: $email).keyboardType(.emailAddress).textInputAutocapitalization(.never)
        }
    }

    private func remember() {
        guard !payload.isEmpty else { return }
        var list = recent.filter { $0 != payload }
        list.insert(payload, at: 0)
        recentData = (try? JSONEncoder().encode(Array(list.prefix(10)))) ?? Data()
    }
}
