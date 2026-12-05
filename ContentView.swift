import SwiftUI

struct FallingItem: Identifiable {
    let id = UUID()
    var x: CGFloat
    var y: CGFloat
    let isHazard: Bool
}

enum GameState {
    case menu, shop, playing, paused, gameOver
}

struct Skin: Identifiable {
    let id: String
    let name: String
    let cost: Int
    let colors: [Color]

    var fill: LinearGradient {
        LinearGradient(
            colors: colors.count > 1 ? colors : [colors[0], colors[0]],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}

let allSkins: [Skin] = [
    Skin(id: "classic", name: "Classic", cost: 0, colors: [.cyan]),
    Skin(id: "lime", name: "Lime", cost: 10, colors: [Color(red: 0.64, green: 0.90, blue: 0.21)]),
    Skin(id: "pink", name: "Bubblegum", cost: 15, colors: [Color(red: 0.96, green: 0.45, blue: 0.71)]),
    Skin(id: "sunset", name: "Sunset", cost: 30, colors: [.orange, Color(red: 0.96, green: 0.45, blue: 0.71)]),
    Skin(id: "gold", name: "Gold", cost: 50, colors: [Color(red: 0.99, green: 0.88, blue: 0.28), Color(red: 0.96, green: 0.62, blue: 0.04)]),
    Skin(id: "rainbow", name: "Rainbow", cost: 100, colors: [.red, .orange, .yellow, .green, .blue, .purple])
]

struct ContentView: View {
    @AppStorage("highScore") private var highScore: Int = 0
    @AppStorage("coins") private var coins: Int = 0
    @AppStorage("ownedSkins") private var ownedSkins: String = "classic"
    @AppStorage("selectedSkin") private var selectedSkin: String = "classic"
    @Environment(\.scenePhase) private var scenePhase

    @State private var state: GameState = .menu
    @State private var playerX: CGFloat = 200
    @State private var items: [FallingItem] = []
    @State private var score: Int = 0
    @State private var isNewBest: Bool = false
    @State private var screenSize: CGSize = CGSize(width: 390, height: 844)
    @State private var spawnTimer: TimeInterval = 0
    @State private var lastTick: Date = .now

    let playerWidth: CGFloat = 80
    let playerHeight: CGFloat = 20
    let itemRadius: CGFloat = 14

    private var currentSkin: Skin {
        allSkins.first { $0.id == selectedSkin } ?? allSkins[0]
    }

    private var ownedSet: Set<String> {
        var set = Set(ownedSkins.split(separator: ",").map(String.init))
        set.insert("classic")
        return set
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(red: 0.08, green: 0.09, blue: 0.16)
                    .ignoresSafeArea()

                // Falling Stars & Hazards
                ForEach(items) { item in
                    Circle()
                        .fill(item.isHazard ? Color.red : Color.yellow)
                        .overlay(
                            Circle()
                                .stroke(item.isHazard ? Color.orange : Color.white, lineWidth: 2)
                        )
                        .frame(width: itemRadius * 2, height: itemRadius * 2)
                        .position(x: item.x, y: item.y)
                }

                // Player Paddle
                if state != .menu {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(currentSkin.fill)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.white, lineWidth: 2)
                        )
                        .frame(width: playerWidth, height: playerHeight)
                        .position(x: playerX, y: geo.size.height - 110)
                }

                // Top HUD: Current Score + Pause + Saved Best Score
                if state != .menu {
                    VStack {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("SCORE")
                                    .font(.caption.bold())
                                    .foregroundStyle(.white.opacity(0.7))
                                Text("\(score)")
                                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                                    .foregroundStyle(.white)
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text("BEST")
                                    .font(.caption.bold())
                                    .foregroundStyle(.yellow.opacity(0.85))
                                Text("\(highScore)")
                                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                                    .foregroundStyle(.yellow)
                            }
                        }
                        .overlay {
                            if state == .playing {
                                Button {
                                    state = .paused
                                } label: {
                                    Image(systemName: "pause.fill")
                                        .font(.headline)
                                        .foregroundStyle(.white)
                                        .padding(12)
                                        .background(Circle().fill(Color.white.opacity(0.15)))
                                }
                            }
                        }
                        .padding(.horizontal, 28)
                        .padding(.top, 16)

                        Spacer()
                    }
                }

                // Start Menu
                if state == .menu {
                    MenuView(
                        highScore: highScore,
                        coins: coins,
                        onPlay: { startGame(width: geo.size.width) },
                        onShop: { state = .shop }
                    )
                }

                // Skin Shop
                if state == .shop {
                    ShopView(
                        coins: coins,
                        owned: ownedSet,
                        selected: selectedSkin,
                        onSelect: { select($0) },
                        onBack: { state = .menu }
                    )
                }

                // Pause Menu
                if state == .paused {
                    VStack(spacing: 14) {
                        Text("PAUSED")
                            .font(.system(size: 38, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)

                        menuButton("Resume", primary: true) {
                            lastTick = .now
                            state = .playing
                        }
                        menuButton("Restart", primary: false) {
                            startGame(width: geo.size.width)
                        }
                        menuButton("Main Menu", primary: false) {
                            goToMenu()
                        }
                    }
                    .padding(32)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 22))
                }

                // Game Over Overlay
                if state == .gameOver {
                    VStack(spacing: 14) {
                        Text("GAME OVER")
                            .font(.system(size: 38, weight: .heavy, design: .rounded))
                            .foregroundStyle(.red)

                        if isNewBest {
                            Text("★ NEW HIGH SCORE! ★")
                                .font(.subheadline.bold())
                                .foregroundStyle(.yellow)
                        }

                        Text("Score: \(score)")
                            .font(.title2.bold())
                            .foregroundStyle(.white)

                        Text("Best: \(highScore)")
                            .font(.headline)
                            .foregroundStyle(.yellow)

                        menuButton("Play Again", primary: true) {
                            startGame(width: geo.size.width)
                        }
                        menuButton("Main Menu", primary: false) {
                            goToMenu()
                        }
                    }
                    .padding(32)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 22))
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard state == .playing else { return }
                        let halfWidth = playerWidth / 2
                        playerX = min(max(value.location.x, halfWidth + 10), geo.size.width - halfWidth - 10)
                    }
            )
            .onAppear {
                screenSize = geo.size
                playerX = geo.size.width / 2
            }
            .onChange(of: geo.size) { _, newSize in
                screenSize = newSize
            }
        }
        // Auto-pause when the app leaves the foreground
        .onChange(of: scenePhase) { _, phase in
            if phase != .active && state == .playing {
                state = .paused
            }
        }
        // Game loop (delta-time based, so speed doesn't depend on frame rate)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                let now = Date.now
                let dt = min(now.timeIntervalSince(lastTick), 0.05)
                lastTick = now
                updateGame(dt: dt)
            }
        }
    }

    // MARK: - UI helpers

    private func menuButton(_ title: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.headline)
            .padding(.horizontal, 32)
            .padding(.vertical, 12)
            .frame(minWidth: 180)
            .background(primary ? Color.cyan : Color.white.opacity(0.18))
            .foregroundStyle(primary ? Color.black : Color.white)
            .clipShape(Capsule())
    }

    // MARK: - Game logic

    private func updateGame(dt: TimeInterval) {
        guard state == .playing else { return }

        // Spawn new item every 0.65 seconds
        spawnTimer += dt
        if spawnTimer >= 0.65 {
            spawnTimer -= 0.65
            let randomX = CGFloat.random(in: 30...max(40, screenSize.width - 30))
            let isHazard = Int.random(in: 1...10) <= 3
            items.append(FallingItem(x: randomX, y: -20, isHazard: isHazard))
        }

        // Move items & check collisions
        // Original speed was points per 16 ms tick; scale by real elapsed time.
        let speed: CGFloat = (5.0 + CGFloat(score) * 0.15) * CGFloat(dt / 0.016)
        let playerY = screenSize.height - 110

        var updatedItems: [FallingItem] = []

        for var item in items {
            item.y += speed

            let hitX = abs(item.x - playerX) < (playerWidth / 2 + itemRadius)
            let hitY = abs(item.y - playerY) < (playerHeight / 2 + itemRadius)

            if hitX && hitY {
                if item.isHazard {
                    state = .gameOver
                    return
                } else {
                    score += 1
                    coins += 1
                    if score > highScore {
                        highScore = score
                        isNewBest = true
                    }
                    continue
                }
            }

            if item.y < screenSize.height + 40 {
                updatedItems.append(item)
            }
        }

        items = updatedItems
    }

    private func select(_ skin: Skin) {
        var owned = ownedSet
        if !owned.contains(skin.id) {
            guard coins >= skin.cost else { return }
            coins -= skin.cost
            owned.insert(skin.id)
            ownedSkins = owned.sorted().joined(separator: ",")
        }
        selectedSkin = skin.id
    }

    private func startGame(width: CGFloat) {
        score = 0
        isNewBest = false
        items.removeAll()
        playerX = width / 2
        spawnTimer = 0
        lastTick = .now
        state = .playing
    }

    private func goToMenu() {
        items.removeAll()
        score = 0
        isNewBest = false
        state = .menu
    }
}

// MARK: - Main Menu Screen

struct MenuView: View {
    let highScore: Int
    let coins: Int
    let onPlay: () -> Void
    let onShop: () -> Void

    var body: some View {
        ZStack {
            Color(red: 0.08, green: 0.09, blue: 0.16)
                .ignoresSafeArea()

            // Credit, top right
            VStack {
                HStack {
                    Spacer()
                    Text("Made by justavmguy on GitHub")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                Spacer()
            }

            // Title, best score and Play button
            VStack(spacing: 20) {
                Text("STARCATCHER")
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                    .foregroundStyle(.cyan)

                Text("Drag to move the paddle.\nCatch the stars, dodge the red hazards.")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.75))

                Text("Best: \(highScore)")
                    .font(.title3.bold())
                    .foregroundStyle(.yellow)
                    .padding(.top, 4)

                Text("★ \(coins) stars")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.85))

                Button("Play", action: onPlay)
                    .font(.title3.bold())
                    .padding(.horizontal, 48)
                    .padding(.vertical, 14)
                    .background(Color.cyan)
                    .foregroundStyle(.black)
                    .clipShape(Capsule())
                    .padding(.top, 8)

                Button("Skin Shop", action: onShop)
                    .font(.headline)
                    .padding(.horizontal, 40)
                    .padding(.vertical, 12)
                    .background(Color.white.opacity(0.18))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 32)
        }
    }
}

// MARK: - Skin Shop Screen

struct ShopView: View {
    let coins: Int
    let owned: Set<String>
    let selected: String
    let onSelect: (Skin) -> Void
    let onBack: () -> Void

    private let columns = [GridItem(.adaptive(minimum: 140), spacing: 12)]

    var body: some View {
        ZStack {
            Color(red: 0.08, green: 0.09, blue: 0.16)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Button(action: onBack) {
                        Label("Back", systemImage: "chevron.left")
                            .font(.headline)
                            .foregroundStyle(.white)
                    }

                    Spacer()

                    Text("★ \(coins)")
                        .font(.title3.bold())
                        .foregroundStyle(.yellow)
                }

                Text("Skin Shop")
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)

                ScrollView {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(allSkins) { skin in
                            skinCard(skin)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
    }

    private func skinCard(_ skin: Skin) -> some View {
        let isOwned = owned.contains(skin.id)
        let isSelected = selected == skin.id
        let canAfford = coins >= skin.cost

        return VStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 10)
                .fill(skin.fill)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white, lineWidth: 2))
                .frame(width: 80, height: 20)
                .padding(.top, 10)

            Text(skin.name)
                .font(.subheadline.bold())
                .foregroundStyle(.white)

            Button {
                onSelect(skin)
            } label: {
                Text(isSelected ? "Equipped" : isOwned ? "Equip" : "Buy · ★ \(skin.cost)")
                    .font(.footnote.bold())
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.cyan)
                    .foregroundStyle(.black)
                    .clipShape(Capsule())
            }
            .disabled(isSelected || (!isOwned && !canAfford))
            .opacity(isSelected || (!isOwned && !canAfford) ? 0.5 : 1)
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(Color.white.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isSelected ? Color.cyan : Color.clear, lineWidth: 2)
        )
    }
}

#Preview {
    ContentView()
}
