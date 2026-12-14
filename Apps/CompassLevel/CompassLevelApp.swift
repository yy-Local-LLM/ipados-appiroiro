import SwiftUI
import CoreLocation
import CoreMotion

@main
struct CompassLevelApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                CompassView()
                    .tabItem { Label("コンパス", systemImage: "location.north.circle") }
                LevelView()
                    .tabItem { Label("水平器", systemImage: "level") }
            }
            .preferredColorScheme(.dark)
        }
    }
}

// MARK: - Compass

@Observable
final class HeadingProvider: NSObject, CLLocationManagerDelegate {
    var heading: Double = 0
    var accuracy: Double = -1
    var coordinate: CLLocationCoordinate2D?
    var altitude: Double?
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.headingFilter = 1
    }

    func start() {
        manager.requestWhenInUseAuthorization()
        if CLLocationManager.headingAvailable() { manager.startUpdatingHeading() }
        manager.startUpdatingLocation()
    }

    func stop() {
        manager.stopUpdatingHeading()
        manager.stopUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        heading = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        accuracy = newHeading.headingAccuracy
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        coordinate = locations.last?.coordinate
        altitude = locations.last?.altitude
    }
}

func directionName(_ deg: Double) -> String {
    let names = ["北", "北北東", "北東", "東北東", "東", "東南東", "南東", "南南東", "南", "南南西", "南西", "西南西", "西", "西北西", "北西", "北北西"]
    let i = Int((deg + 11.25).truncatingRemainder(dividingBy: 360) / 22.5)
    return names[min(max(i, 0), 15)]
}

struct CompassView: View {
    @State private var provider = HeadingProvider()
    @State private var lockedHeading: Double?

    var body: some View {
        VStack(spacing: 28) {
            VStack(spacing: 4) {
                Text("\(Int(provider.heading.rounded()))°")
                    .font(.system(size: 64, weight: .light, design: .rounded))
                    .monospacedDigit()
                Text(directionName(provider.heading)).font(.title2)
            }
            ZStack {
                CompassDial()
                    .rotationEffect(.degrees(-provider.heading))
                    .animation(.easeOut(duration: 0.2), value: provider.heading)
                if let lockedHeading {
                    Capsule()
                        .fill(.red)
                        .frame(width: 4, height: 30)
                        .offset(y: -150)
                        .rotationEffect(.degrees(lockedHeading - provider.heading))
                }
                Rectangle().fill(.white).frame(width: 3, height: 50).offset(y: -165)
                Image(systemName: "plus").font(.title).foregroundStyle(.secondary)
            }
            .frame(width: 320, height: 320)
            .onTapGesture {
                lockedHeading = lockedHeading == nil ? provider.heading : nil
            }
            VStack(spacing: 6) {
                if let c = provider.coordinate {
                    Text(String(format: "%.5f, %.5f", c.latitude, c.longitude)).font(.callout.monospaced())
                }
                if let alt = provider.altitude {
                    Text("標高 約\(Int(alt))m").font(.callout)
                }
                if provider.accuracy > 25 {
                    Text("⚠️ 精度が低いです。端末を8の字に動かして補正してね").font(.caption).foregroundStyle(.orange)
                }
                Text("タップで方位をロック").font(.caption).foregroundStyle(.secondary)
            }
        }
        .onAppear { provider.start() }
        .onDisappear { provider.stop() }
    }
}

struct CompassDial: View {
    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = min(size.width, size.height) / 2
            for deg in stride(from: 0, to: 360, by: 2) {
                let a = Double(deg) * .pi / 180
                let major = deg % 30 == 0
                let len: Double = major ? 18 : (deg % 10 == 0 ? 12 : 6)
                var p = Path()
                p.move(to: CGPoint(x: c.x + (r - len) * sin(a), y: c.y - (r - len) * cos(a)))
                p.addLine(to: CGPoint(x: c.x + r * sin(a), y: c.y - r * cos(a)))
                ctx.stroke(p, with: .color(deg == 0 ? .red : .white.opacity(major ? 1 : 0.5)), lineWidth: major ? 2 : 1)
                if major {
                    let labelR = r - 36
                    let text: String
                    switch deg {
                    case 0: text = "N"
                    case 90: text = "E"
                    case 180: text = "S"
                    case 270: text = "W"
                    default: text = "\(deg)"
                    }
                    var t = ctx
                    t.translateBy(x: c.x + labelR * sin(a), y: c.y - labelR * cos(a))
                    t.rotate(by: .radians(a))
                    t.draw(Text(text)
                        .font(deg % 90 == 0 ? .title2.bold() : .caption)
                        .foregroundStyle(deg == 0 ? Color.red : Color.white), at: .zero)
                }
            }
        }
    }
}

// MARK: - Level

@Observable
final class MotionProvider {
    var pitch: Double = 0
    var roll: Double = 0
    var gravity: (x: Double, y: Double, z: Double) = (0, 0, -1)
    private let manager = CMMotionManager()

    func start() {
        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1 / 30
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let m = motion else { return }
            self.pitch = m.attitude.pitch * 180 / .pi
            self.roll = m.attitude.roll * 180 / .pi
            self.gravity = (m.gravity.x, m.gravity.y, m.gravity.z)
        }
    }

    func stop() { manager.stopDeviceMotionUpdates() }
}

struct LevelView: View {
    @State private var motion = MotionProvider()
    @State private var calibration: (x: Double, y: Double) = (0, 0)

    /// 平置き時の傾き (度)
    private var tilt: (x: Double, y: Double) {
        let g = motion.gravity
        let x = atan2(g.x, -g.z) * 180 / .pi - calibration.x
        let y = atan2(g.y, -g.z) * 180 / .pi - calibration.y
        return (x, y)
    }

    private var isLevel: Bool { abs(tilt.x) < 1 && abs(tilt.y) < 1 }

    var body: some View {
        VStack(spacing: 32) {
            Text(String(format: "%.1f°  /  %.1f°", tilt.x, tilt.y))
                .font(.system(size: 36, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(isLevel ? Color.green : Color.white)
            ZStack {
                Circle().stroke(Color.white.opacity(0.3), lineWidth: 2)
                Circle().stroke(Color.white.opacity(0.3), lineWidth: 1).frame(width: 100)
                Rectangle().fill(Color.white.opacity(0.2)).frame(width: 1)
                Rectangle().fill(Color.white.opacity(0.2)).frame(height: 1)
                Circle()
                    .fill(isLevel ? Color.green : Color.yellow)
                    .frame(width: 60, height: 60)
                    .shadow(color: (isLevel ? Color.green : Color.yellow).opacity(0.6), radius: 12)
                    .offset(x: CGFloat(max(-130, min(130, -tilt.x * 6))),
                            y: CGFloat(max(-130, min(130, tilt.y * 6))))
                    .animation(.interactiveSpring(), value: tilt.x)
            }
            .frame(width: 320, height: 320)
            HStack {
                Button("ゼロ点補正") {
                    let g = motion.gravity
                    calibration = (atan2(g.x, -g.z) * 180 / .pi, atan2(g.y, -g.z) * 180 / .pi)
                }
                Button("リセット") { calibration = (0, 0) }
            }
            .buttonStyle(.bordered)
            Text("端末を平らな面に置いてね").font(.caption).foregroundStyle(.secondary)
        }
        .sensoryFeedback(.success, trigger: isLevel) { _, new in new }
        .onAppear { motion.start() }
        .onDisappear { motion.stop() }
    }
}
