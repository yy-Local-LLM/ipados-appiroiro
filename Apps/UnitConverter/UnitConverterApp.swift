import SwiftUI

@main
struct UnitConverterApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct UnitOption: Hashable, Identifiable {
    let name: String
    let unit: Dimension
    var id: String { name }
}

struct UnitCategory: Hashable, Identifiable {
    let name: String
    let icon: String
    let color: Color
    let units: [UnitOption]
    var id: String { name }

    static let all: [UnitCategory] = [
        UnitCategory(name: "長さ", icon: "ruler", color: .blue, units: [
            .init(name: "ミリメートル", unit: UnitLength.millimeters),
            .init(name: "センチメートル", unit: UnitLength.centimeters),
            .init(name: "メートル", unit: UnitLength.meters),
            .init(name: "キロメートル", unit: UnitLength.kilometers),
            .init(name: "インチ", unit: UnitLength.inches),
            .init(name: "フィート", unit: UnitLength.feet),
            .init(name: "ヤード", unit: UnitLength.yards),
            .init(name: "マイル", unit: UnitLength.miles),
            .init(name: "海里", unit: UnitLength.nauticalMiles),
            .init(name: "寸", unit: UnitLength(symbol: "寸", converter: UnitConverterLinear(coefficient: 1.0 / 33.0))),
            .init(name: "尺", unit: UnitLength(symbol: "尺", converter: UnitConverterLinear(coefficient: 10.0 / 33.0))),
            .init(name: "間", unit: UnitLength(symbol: "間", converter: UnitConverterLinear(coefficient: 60.0 / 33.0))),
            .init(name: "里", unit: UnitLength(symbol: "里", converter: UnitConverterLinear(coefficient: 129_600.0 / 33.0))),
        ]),
        UnitCategory(name: "重さ", icon: "scalemass", color: .orange, units: [
            .init(name: "ミリグラム", unit: UnitMass.milligrams),
            .init(name: "グラム", unit: UnitMass.grams),
            .init(name: "キログラム", unit: UnitMass.kilograms),
            .init(name: "トン", unit: UnitMass.metricTons),
            .init(name: "オンス", unit: UnitMass.ounces),
            .init(name: "ポンド", unit: UnitMass.pounds),
            .init(name: "カラット", unit: UnitMass.carats),
            .init(name: "匁", unit: UnitMass(symbol: "匁", converter: UnitConverterLinear(coefficient: 0.00375))),
            .init(name: "貫", unit: UnitMass(symbol: "貫", converter: UnitConverterLinear(coefficient: 3.75))),
        ]),
        UnitCategory(name: "温度", icon: "thermometer.medium", color: .red, units: [
            .init(name: "摂氏 ℃", unit: UnitTemperature.celsius),
            .init(name: "華氏 ℉", unit: UnitTemperature.fahrenheit),
            .init(name: "ケルビン K", unit: UnitTemperature.kelvin),
        ]),
        UnitCategory(name: "面積", icon: "square.dashed", color: .green, units: [
            .init(name: "平方メートル", unit: UnitArea.squareMeters),
            .init(name: "平方キロメートル", unit: UnitArea.squareKilometers),
            .init(name: "アール", unit: UnitArea.ares),
            .init(name: "ヘクタール", unit: UnitArea.hectares),
            .init(name: "平方フィート", unit: UnitArea.squareFeet),
            .init(name: "エーカー", unit: UnitArea.acres),
            .init(name: "坪", unit: UnitArea(symbol: "坪", converter: UnitConverterLinear(coefficient: 400.0 / 121.0))),
            .init(name: "畳 (中京間)", unit: UnitArea(symbol: "畳", converter: UnitConverterLinear(coefficient: 1.6562))),
        ]),
        UnitCategory(name: "体積", icon: "drop", color: .cyan, units: [
            .init(name: "ミリリットル", unit: UnitVolume.milliliters),
            .init(name: "リットル", unit: UnitVolume.liters),
            .init(name: "立方メートル", unit: UnitVolume.cubicMeters),
            .init(name: "小さじ", unit: UnitVolume(symbol: "小さじ", converter: UnitConverterLinear(coefficient: 0.005))),
            .init(name: "大さじ", unit: UnitVolume(symbol: "大さじ", converter: UnitConverterLinear(coefficient: 0.015))),
            .init(name: "カップ (200ml)", unit: UnitVolume(symbol: "カップ", converter: UnitConverterLinear(coefficient: 0.2))),
            .init(name: "合", unit: UnitVolume(symbol: "合", converter: UnitConverterLinear(coefficient: 0.180391))),
            .init(name: "升", unit: UnitVolume(symbol: "升", converter: UnitConverterLinear(coefficient: 1.80391))),
            .init(name: "米ガロン", unit: UnitVolume.gallons),
            .init(name: "米液量オンス", unit: UnitVolume.fluidOunces),
        ]),
        UnitCategory(name: "速度", icon: "speedometer", color: .purple, units: [
            .init(name: "メートル毎秒", unit: UnitSpeed.metersPerSecond),
            .init(name: "キロメートル毎時", unit: UnitSpeed.kilometersPerHour),
            .init(name: "マイル毎時", unit: UnitSpeed.milesPerHour),
            .init(name: "ノット", unit: UnitSpeed.knots),
        ]),
        UnitCategory(name: "時間", icon: "clock", color: .indigo, units: [
            .init(name: "ミリ秒", unit: UnitDuration.milliseconds),
            .init(name: "秒", unit: UnitDuration.seconds),
            .init(name: "分", unit: UnitDuration.minutes),
            .init(name: "時間", unit: UnitDuration.hours),
            .init(name: "日", unit: UnitDuration(symbol: "日", converter: UnitConverterLinear(coefficient: 86_400))),
            .init(name: "週", unit: UnitDuration(symbol: "週", converter: UnitConverterLinear(coefficient: 604_800))),
            .init(name: "年 (365日)", unit: UnitDuration(symbol: "年", converter: UnitConverterLinear(coefficient: 31_536_000))),
        ]),
        UnitCategory(name: "データ", icon: "internaldrive", color: .gray, units: [
            .init(name: "ビット", unit: UnitInformationStorage.bits),
            .init(name: "バイト", unit: UnitInformationStorage.bytes),
            .init(name: "キロバイト (KB)", unit: UnitInformationStorage.kilobytes),
            .init(name: "メガバイト (MB)", unit: UnitInformationStorage.megabytes),
            .init(name: "ギガバイト (GB)", unit: UnitInformationStorage.gigabytes),
            .init(name: "テラバイト (TB)", unit: UnitInformationStorage.terabytes),
            .init(name: "キビバイト (KiB)", unit: UnitInformationStorage.kibibytes),
            .init(name: "メビバイト (MiB)", unit: UnitInformationStorage.mebibytes),
            .init(name: "ギビバイト (GiB)", unit: UnitInformationStorage.gibibytes),
        ]),
        UnitCategory(name: "圧力", icon: "gauge.with.dots.needle.50percent", color: .teal, units: [
            .init(name: "ヘクトパスカル", unit: UnitPressure.hectopascals),
            .init(name: "キロパスカル", unit: UnitPressure.kilopascals),
            .init(name: "バール", unit: UnitPressure.bars),
            .init(name: "水銀柱ミリメートル", unit: UnitPressure.millimetersOfMercury),
            .init(name: "psi", unit: UnitPressure.poundsForcePerSquareInch),
            .init(name: "気圧 (atm)", unit: UnitPressure(symbol: "atm", converter: UnitConverterLinear(coefficient: 101_325))),
        ]),
        UnitCategory(name: "エネルギー", icon: "bolt", color: .yellow, units: [
            .init(name: "ジュール", unit: UnitEnergy.joules),
            .init(name: "キロジュール", unit: UnitEnergy.kilojoules),
            .init(name: "カロリー", unit: UnitEnergy.calories),
            .init(name: "キロカロリー", unit: UnitEnergy.kilocalories),
            .init(name: "キロワット時", unit: UnitEnergy.kilowattHours),
        ]),
        UnitCategory(name: "角度", icon: "angle", color: .pink, units: [
            .init(name: "度", unit: UnitAngle.degrees),
            .init(name: "ラジアン", unit: UnitAngle.radians),
            .init(name: "グラード", unit: UnitAngle.gradians),
            .init(name: "回転", unit: UnitAngle.revolutions),
            .init(name: "分 (′)", unit: UnitAngle.arcMinutes),
            .init(name: "秒 (″)", unit: UnitAngle.arcSeconds),
        ]),
        UnitCategory(name: "燃費", icon: "fuelpump", color: .brown, units: [
            .init(name: "km/L", unit: UnitFuelEfficiency(symbol: "km/L", converter: UnitConverterReciprocal100(scale: 100))),
            .init(name: "L/100km", unit: UnitFuelEfficiency.litersPer100Kilometers),
            .init(name: "mpg (米)", unit: UnitFuelEfficiency.milesPerGallon),
        ]),
    ]
}

/// km/L ⇄ L/100km のための逆数コンバータ (基準単位は L/100km)
final class UnitConverterReciprocal100: UnitConverter {
    let scale: Double
    init(scale: Double) { self.scale = scale }
    override func baseUnitValue(fromValue value: Double) -> Double { value == 0 ? 0 : scale / value }
    override func value(fromBaseUnitValue baseUnitValue: Double) -> Double { baseUnitValue == 0 ? 0 : scale / baseUnitValue }
}

func convert(_ value: Double, from: Dimension, to: Dimension) -> Double {
    Measurement(value: value, unit: from).converted(to: to).value
}

func format(_ v: Double) -> String {
    if v == 0 { return "0" }
    if abs(v) >= 1e-4 && abs(v) < 1e12 {
        return v.formatted(.number.precision(.significantDigits(1...10)))
    }
    return String(format: "%.6e", v)
}
