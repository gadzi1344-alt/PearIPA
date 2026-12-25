import SwiftUI
import UIKit
import Combine
import AudioToolbox

@main struct PearClickerApp: App {
    var body: some Scene { WindowGroup { ContentView().preferredColorScheme(.dark) } }
}
struct Particle: Identifiable { let id = UUID(); let amount: Int; let x: CGFloat; let critical: Bool }
struct CoinParticle: View {
    let particle: Particle
    @State private var flying = false
    var body: some View {
        Text(particle.critical ? "КРИТ! +\(particle.amount)" : "+\(particle.amount)")
            .font(.system(size: 25, weight: .black, design: .rounded))
            .foregroundStyle(particle.critical ? Color.yellow : Color.green)
            .offset(x: particle.x, y: flying ? -145 : -20)
            .opacity(flying ? 0 : 1)
            .onAppear { withAnimation(.easeOut(duration: 0.8)) { flying = true } }
    }
}
struct ContentView: View {
    @AppStorage("coins") private var coins = 0
    @AppStorage("power") private var power = 1
    @AppStorage("auto") private var auto = 0
    @AppStorage("clicks") private var clicks = 0
    @AppStorage("lastSeen") private var lastSeen = 0.0
    @Environment(\.scenePhase) private var phase
    @AppStorage("sound") private var sound = true
    @AppStorage("skin") private var skin = "classic"
    @AppStorage("goldOwned") private var goldOwned = false
    @AppStorage("pinkOwned") private var pinkOwned = false
    @AppStorage("best") private var best = 0
    @State private var tab = 0
    @State private var pulse = false
    @State private var flash = false
    @State private var scale = 1.0
    private var tint: Color { skin == "gold" ? .yellow : skin == "pink" ? .pink : .green }
    @State private var particles: [Particle] = []
    @State private var offline = 0
    @State private var showOffline = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.07, green: 0.19, blue: 0.11), .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 20) {
                    HStack {
                        Label("PEAR", systemImage: "leaf.fill").font(.system(size: 23, weight: .black, design: .rounded)).tracking(3)
                        Spacer()
                        Button { sound.toggle() } label: { Image(systemName: sound ? "speaker.wave.2.fill" : "speaker.slash.fill").font(.title2) }.tint(tint)
                    }
                    if tab == 0 {
                    Text("ТВОЙ БАЛАНС").font(.caption).foregroundStyle(.secondary)
                    Text("\(coins.formatted())").font(.system(size: 44, weight: .black, design: .rounded)).foregroundStyle(.green).contentTransition(.numericText())
                    Text("+\(power) за клик  •  +\(auto)/сек").foregroundStyle(.secondary)
                    ZStack {
                        Circle().fill(tint.opacity(0.10)).frame(width: 250, height: 250)
                        Circle().stroke(tint.opacity(pulse ? 0.05 : 0.35), lineWidth: 2).frame(width: 240, height: 240).scaleEffect(pulse ? 1.17 : 0.9)
                        Circle().fill(tint.opacity(flash ? 0.22 : 0)).frame(width: 230, height: 230)
                        Circle().stroke(.green.opacity(0.25), lineWidth: 2).frame(width: 235, height: 235).scaleEffect(scale)
                        Button(action: tap) { PearArt(tint: tint).frame(width: 180, height: 200).scaleEffect(scale).shadow(color: .green.opacity(0.4), radius: 25) }.buttonStyle(.plain).accessibilityLabel("Нажать на грушу")
                        ForEach(particles) { CoinParticle(particle: $0).allowsHitTesting(false) }
                    }.frame(height: 280)
                    Text("Нажимай и зарабатывай!").foregroundStyle(.secondary)
                    upgrade("bolt.fill", "Сила клика", "Уровень \(power)", 25 * power * power) { power += 1 }
                    upgrade("cursorarrow.rays", "Автокликер", "+\(auto)/сек", 100 * (auto + 1) * (auto + 1)) { auto += 1 }
                    Text("Всего кликов: \(clicks)").font(.caption).foregroundStyle(.secondary)
                    } else if tab == 1 {
                        Text("Магазин").font(.largeTitle.bold())
                        Text("Баланс: \(coins.formatted())").foregroundStyle(tint)
                        skinCard("classic", "Классика", .green, 0, true)
                        skinCard("gold", "Золотая груша", .yellow, 500, goldOwned)
                        skinCard("pink", "Розовая груша", .pink, 1500, pinkOwned)
                    } else {
                        Text("Рекорды").font(.largeTitle.bold())
                        Text("Личные результаты • офлайн").foregroundStyle(.secondary)
                        stat("trophy.fill", "Лучший баланс", best)
                        stat("hand.tap.fill", "Всего кликов", clicks)
                        stat("bolt.fill", "Сила клика", power)
                        stat("clock.fill", "Доход в секунду", auto)
                    }
                }.padding(24)
            }
        }
        .safeAreaInset(edge: .top) {
            HStack(spacing: 8) { Image(systemName: "leaf.fill").foregroundStyle(tint); Text("+\(auto)/сек").font(.caption.bold()); Spacer(); Text("\(coins.formatted())").font(.caption.monospacedDigit()) }.padding(.horizontal, 18).padding(.vertical, 9).background(.black, in: Capsule()).padding(.horizontal, 30)
        }
        .safeAreaInset(edge: .bottom) {
            HStack { nav(0, "hand.tap.fill", "Игра"); nav(1, "bag.fill", "Магазин"); nav(2, "trophy.fill", "Топ") }.padding(12).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 25)).padding(.horizontal, 16)
        }
        .onChange(of: coins) { _, value in best = max(best, value) }
        .onReceive(timer) { _ in if phase == .active { coins += auto; lastSeen = Date().timeIntervalSince1970 } }
        .onChange(of: phase) { _, value in if value == .active { collectOffline() } else { lastSeen = Date().timeIntervalSince1970 } }
        .onAppear { collectOffline(); best = max(best, coins); withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { pulse = true } }
        .alert("Офлайн-доход", isPresented: $showOffline) { Button("Отлично!", role: .cancel) {} } message: { Text("Ты заработал \(offline) 🍐") }
    }
    func nav(_ index: Int, _ icon: String, _ label: String) -> some View {
        Button { withAnimation(.easeInOut(duration: 0.2)) { tab = index } } label: {
            VStack(spacing: 5) { Image(systemName: icon).font(.title2); Text(label).font(.caption.bold()) }.frame(maxWidth: .infinity).foregroundStyle(tab == index ? tint : Color.gray)
        }.buttonStyle(.plain)
    }
    func stat(_ icon: String, _ title: String, _ value: Int) -> some View {
        HStack { Image(systemName: icon).foregroundStyle(tint); Text(title); Spacer(); Text(value.formatted()).bold() }.padding(18).background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 18))
    }
    func skinCard(_ id: String, _ title: String, _ color: Color, _ price: Int, _ owned: Bool) -> some View {
        Button {
            guard owned || coins >= price else { return }
            withAnimation(.spring()) {
                if !owned { coins -= price; if id == "gold" { goldOwned = true }; if id == "pink" { pinkOwned = true } }
                skin = id
            }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } label: {
            HStack { PearArt(tint: color).frame(width: 55, height: 65); Text(title).bold(); Spacer(); Text(skin == id ? "Выбран" : owned ? "Выбрать" : "\(price) 🍐").font(.caption.bold()).padding(10).background(color.opacity(0.18), in: Capsule()) }.padding(14).background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(.plain).disabled(!owned && coins < price)
    }
    func collectOffline() {
        let now = Date().timeIntervalSince1970
        if lastSeen > 0 { offline = max(0, min(28800, Int(now - lastSeen))) * auto; if offline > 0 { coins += offline; showOffline = true } }
        lastSeen = now
    }
    func tap() {
        let critical = Int.random(in: 1...20) == 1
        let amount = power * (critical ? 5 : 1)
        withAnimation(.easeOut(duration: 0.15)) { coins += amount; clicks += 1 }
        if sound { AudioServicesPlaySystemSound(1104) }
        flash = true
        withAnimation(.easeOut(duration: 0.35)) { flash = false }
        UIImpactFeedbackGenerator(style: critical ? .heavy : .light).impactOccurred()
        scale = 0.85
        withAnimation(.spring(response: 0.28, dampingFraction: 0.45)) { scale = 1 }
        let p = Particle(amount: amount, x: CGFloat.random(in: -65...65), critical: critical)
        particles.append(p)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) { particles.removeAll { $0.id == p.id } }
    }
    func upgrade(_ icon: String, _ title: String, _ subtitle: String, _ price: Int, action: @escaping () -> Void) -> some View {
        Button { guard coins >= price else { return }; withAnimation(.spring()) { coins -= price; action() }; UINotificationFeedbackGenerator().notificationOccurred(.success) } label: {
            HStack { Image(systemName: icon).font(.title).foregroundStyle(tint); VStack(alignment: .leading) { Text(title).bold(); Text(subtitle).font(.caption).foregroundStyle(.secondary) }; Spacer(); Text("\(price) 🍐").bold().padding(10).background(.green.opacity(0.2), in: RoundedRectangle(cornerRadius: 12)) }.padding(14).background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(.plain).disabled(coins < price).opacity(coins < price ? 0.55 : 1)
    }
}

struct PearArt: View {
    let tint: Color
    var body: some View {
        ZStack {
            PearShape().fill(LinearGradient(colors: [tint.opacity(0.65), tint, tint.opacity(0.45)], startPoint: .topLeading, endPoint: .bottomTrailing))
            PearShape().strokeBorderEquivalent(tint)
            Ellipse().fill(.white.opacity(0.28)).frame(width: 18, height: 40).rotationEffect(.degrees(25)).offset(x: -38, y: 18)
        }.shadow(color: tint.opacity(0.35), radius: 18)
    }
}
struct PearShape: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height
        var p = Path()
        p.move(to: CGPoint(x: w*0.5, y: h*0.15))
        p.addCurve(to: CGPoint(x: w*0.08, y: h*0.75), control1: CGPoint(x: w*0.20,y: h*0.08), control2: CGPoint(x: w*0.32,y: h*0.43))
        p.addCurve(to: CGPoint(x: w*0.92,y: h*0.75), control1: CGPoint(x: w*0.02,y: h*1.05), control2: CGPoint(x: w*0.98,y: h*1.05))
        p.addCurve(to: CGPoint(x: w*0.5,y: h*0.15), control1: CGPoint(x: w*0.68,y: h*0.43), control2: CGPoint(x: w*0.80,y: h*0.08))
        p.closeSubpath()
        return p
    }
    func strokeBorderEquivalent(_ tint: Color) -> some View {
        GeometryReader { g in
            Path { p in
                p.move(to: CGPoint(x: g.size.width*0.5,y: g.size.height*0.18))
                p.addQuadCurve(to: CGPoint(x: g.size.width*0.56,y: g.size.height*0.02), control: CGPoint(x: g.size.width*0.45,y: g.size.height*0.07))
            }.stroke(Color.brown, style: StrokeStyle(lineWidth: max(2,g.size.width*0.045),lineCap: .round))
            Ellipse().fill(Color.green).frame(width: g.size.width*0.27,height: g.size.height*0.09).rotationEffect(.degrees(-30)).position(x: g.size.width*0.65,y: g.size.height*0.07)
        }
    }
}
