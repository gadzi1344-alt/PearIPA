import SwiftUI
import UIKit
import Combine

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
    @State private var scale = 1.0
    @State private var particles: [Particle] = []
    @State private var offline = 0
    @State private var showOffline = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.07, green: 0.19, blue: 0.11), .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 20) {
                    Text("PEAR CLICKER").font(.system(size: 25, weight: .black, design: .rounded)).tracking(3)
                    Text("ТВОЙ БАЛАНС").font(.caption).foregroundStyle(.secondary)
                    Text("🍐 \(coins)").font(.system(size: 44, weight: .black, design: .rounded)).foregroundStyle(.green).contentTransition(.numericText())
                    Text("+\(power) за клик  •  +\(auto)/сек").foregroundStyle(.secondary)
                    ZStack {
                        Circle().fill(.green.opacity(0.10)).frame(width: 250, height: 250)
                        Circle().stroke(.green.opacity(0.25), lineWidth: 2).frame(width: 235, height: 235).scaleEffect(scale)
                        Button(action: tap) { Text("🍐").font(.system(size: 155)).scaleEffect(scale).shadow(color: .green.opacity(0.4), radius: 25) }.buttonStyle(.plain).accessibilityLabel("Нажать на грушу")
                        ForEach(particles) { CoinParticle(particle: $0).allowsHitTesting(false) }
                    }.frame(height: 280)
                    Text("Нажимай и зарабатывай!").foregroundStyle(.secondary)
                    upgrade("⚡️", "Сила клика", "Уровень \(power)", 25 * power * power) { power += 1 }
                    upgrade("🤖", "Автокликер", "+\(auto)/сек", 100 * (auto + 1) * (auto + 1)) { auto += 1 }
                    Text("Всего кликов: \(clicks)").font(.caption).foregroundStyle(.secondary)
                }.padding(24)
            }
        }
        .onReceive(timer) { _ in if phase == .active { coins += auto; lastSeen = Date().timeIntervalSince1970 } }
        .onChange(of: phase) { _, value in if value == .active { collectOffline() } else { lastSeen = Date().timeIntervalSince1970 } }
        .onAppear { collectOffline() }
        .alert("Офлайн-доход", isPresented: $showOffline) { Button("Отлично!", role: .cancel) {} } message: { Text("Ты заработал \(offline) 🍐") }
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
        UIImpactFeedbackGenerator(style: critical ? .heavy : .light).impactOccurred()
        scale = 0.85
        withAnimation(.spring(response: 0.28, dampingFraction: 0.45)) { scale = 1 }
        let p = Particle(amount: amount, x: CGFloat.random(in: -65...65), critical: critical)
        particles.append(p)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) { particles.removeAll { $0.id == p.id } }
    }
    func upgrade(_ icon: String, _ title: String, _ subtitle: String, _ price: Int, action: @escaping () -> Void) -> some View {
        Button { guard coins >= price else { return }; withAnimation(.spring()) { coins -= price; action() }; UINotificationFeedbackGenerator().notificationOccurred(.success) } label: {
            HStack { Text(icon).font(.largeTitle); VStack(alignment: .leading) { Text(title).bold(); Text(subtitle).font(.caption).foregroundStyle(.secondary) }; Spacer(); Text("\(price) 🍐").bold().padding(10).background(.green.opacity(0.2), in: RoundedRectangle(cornerRadius: 12)) }.padding(14).background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(.plain).disabled(coins < price).opacity(coins < price ? 0.55 : 1)
    }
}
