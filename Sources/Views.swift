import SwiftUI

// MARK: - Helpers

extension Outcome {
    var label: String {
        switch self {
        case .win: "WYGRANA"
        case .blackjack: "BLACKJACK"
        case .lose: "PRZEGRANA"
        case .push: "REMIS"
        }
    }

    var color: Color {
        switch self {
        case .win, .blackjack: .green
        case .lose: .red
        case .push: .yellow
        }
    }
}

// MARK: - Background

struct BackgroundView: View {
    @State private var drift = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.02, green: 0.1, blue: 0.07), Color(red: 0.03, green: 0.24, blue: 0.15)],
                startPoint: .top, endPoint: .bottom
            )
            Circle()
                .fill(.purple.opacity(0.35))
                .frame(width: 340, height: 340)
                .blur(radius: 90)
                .offset(x: drift ? -120 : 120, y: -220)
            Circle()
                .fill(.teal.opacity(0.35))
                .frame(width: 320, height: 320)
                .blur(radius: 90)
                .offset(x: drift ? 140 : -100, y: 260)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 8).repeatForever(autoreverses: true)) {
                drift.toggle()
            }
        }
    }
}

// MARK: - Cards

struct CardView: View {
    let card: Card
    var faceDown = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LinearGradient(colors: [.white, Color(white: 0.92)], startPoint: .topLeading, endPoint: .bottomTrailing))

            if faceDown {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(
                        colors: [Color(red: 0.12, green: 0.25, blue: 0.62), Color(red: 0.04, green: 0.1, blue: 0.33)],
                        startPoint: .top, endPoint: .bottom))
                    .padding(5)
                Text("◆")
                    .font(.title)
                    .foregroundStyle(.yellow.opacity(0.85))
            } else {
                VStack {
                    corner
                    Spacer()
                    Text(card.suit.symbol)
                        .font(.system(size: 34))
                    Spacer()
                    corner.rotationEffect(.degrees(180))
                }
                .padding(6)
                .foregroundStyle(card.suit.isRed ? Color(red: 0.82, green: 0.12, blue: 0.22) : .black)
            }
        }
        .frame(width: 72, height: 104)
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(.white.opacity(0.5)))
        .shadow(color: .black.opacity(0.4), radius: 8, y: 6)
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    private var corner: some View {
        VStack(spacing: 0) {
            Text(card.rank.label).font(.system(size: 16, weight: .heavy))
            Text(card.suit.symbol).font(.system(size: 13))
        }
    }
}

struct HandView: View {
    let cards: [Card]
    var hideIndex: Int? = nil

    var body: some View {
        HStack(spacing: -22) {
            ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                CardView(card: card, faceDown: index == hideIndex)
            }
        }
        .frame(minHeight: 110)
        .animation(.spring(response: 0.45, dampingFraction: 0.75), value: cards.count)
    }
}

// MARK: - Main screen

struct ContentView: View {
    @Environment(GameModel.self) private var game
    @State private var showSettings = false
    @State private var showAchievements = false

    var body: some View {
        @Bindable var g = game

        ZStack {
            BackgroundView()

            ScrollView {
                VStack(spacing: 18) {
                    topBar
                    statsBar
                    table
                    if g.devUnlocked, g.devShowOdds, let prediction = g.devPrediction {
                        DevPanel(prediction: prediction)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom) {
            BetBar()
        }
        .sensoryFeedback(.success, trigger: g.feedbackToken)
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showAchievements) { AchievementsView() }
        .sheet(isPresented: $g.rewardPending) { RewardView() }
    }

    private var topBar: some View {
        HStack {
            Button { showAchievements = true } label: {
                Image(systemName: "crown.fill").foregroundStyle(.yellow)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)

            Spacer()

            VStack(spacing: 2) {
                Text("OCZKO")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .tracking(4)
                Text("Dojdź do 21 i pokonaj krupiera")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button { showSettings = true } label: {
                Image(systemName: "gearshape.fill")
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
        }
    }

    private var statsBar: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                statPill("Konto", game.balanceText)
                statPill("Zakład", game.bet.formatted(.number))
                statPill("Seria", "\(game.streak)")
            }
        }
    }

    private func statPill(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.headline.monospacedDigit())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: Capsule())
    }

    private var table: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Text("KRUPIER").font(.caption.bold()).tracking(2)
                scoreBadge(game.dealerShownValue)
            }
            HandView(cards: game.dealer, hideIndex: game.holeHidden ? 1 : nil)

            Text(game.message)
                .font(.title3.weight(.heavy))
                .multilineTextAlignment(.center)
                .foregroundStyle(messageColor)
                .contentTransition(.numericText())
                .frame(minHeight: 44)

            HandView(cards: game.player)
            HStack(spacing: 8) {
                Text("TY").font(.caption.bold()).tracking(2)
                scoreBadge(game.playerValue)
            }
        }
        .frame(maxWidth: 760)
    }

    private var messageColor: Color {
        switch game.messageGood {
        case true: .green
        case false: .red
        default: .yellow
        }
    }

    private func scoreBadge(_ value: Int?) -> some View {
        let bust = (value ?? 0) > 21
        return Text(value.map(String.init) ?? "")
            .font(.subheadline.bold().monospacedDigit())
            .foregroundStyle(bust ? .white : .primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(bust ? Color.red : Color.black.opacity(0.35), in: Capsule())
    }
}

// MARK: - Bottom bar with chips and actions

struct BetBar: View {
    @Environment(GameModel.self) private var game

    private let chipColors: [Color] = [.gray, .red, .blue, .green, .purple, .orange]

    var body: some View {
        GlassEffectContainer {
            VStack(spacing: 12) {
                if game.canEditBet {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Array(game.denominations.enumerated()), id: \.offset) { index, value in
                                ChipControl(value: value, color: chipColors[index])
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                }

                HStack(spacing: 10) {
                    Button("Wyczyść") { game.clearBet() }
                        .buttonStyle(.glass)
                        .disabled(!game.canEditBet)

                    Text("Zakład \(game.bet.formatted(.number))")
                        .font(.headline.monospacedDigit())
                        .frame(minWidth: 110)

                    Button("ALL IN") { game.allIn() }
                        .buttonStyle(.glassProminent)
                        .tint(.red)
                        .disabled(!game.canEditBet || (game.balance < 1 && !game.devInfinite))
                }

                HStack(spacing: 10) {
                    actionButtons
                }
            }
            .padding(14)
            .frame(maxWidth: 760)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        switch game.phase {
        case .idle, .roundOver:
            Button("Postaw") { game.placeBet() }
                .buttonStyle(.glassProminent)
                .disabled(game.bet < 1)
        case .bet:
            Button("Rozdaj") { game.deal() }
                .buttonStyle(.glassProminent)
        case .playing:
            Button("Dobieraj") { game.hit() }
                .buttonStyle(.glassProminent)
            Button("Pass") { game.stand() }
                .buttonStyle(.glass)
            Button("Podwój") { game.double() }
                .buttonStyle(.glass)
                .disabled(game.player.count != 2)
        case .dealing:
            ProgressView()
                .frame(maxWidth: .infinity)
        }
    }
}

struct ChipControl: View {
    @Environment(GameModel.self) private var game
    let value: Int
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            Button { game.removeChip(value) } label: {
                Image(systemName: "minus").font(.body.bold())
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)

            Button { game.addChip(value) } label: {
                Text(shortLabel)
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .frame(width: 50, height: 50)
                    .background(Circle().fill(color.gradient))
                    .overlay(
                        Circle().strokeBorder(.white.opacity(0.8), style: StrokeStyle(lineWidth: 2.5, dash: [5, 4]))
                    )
                    .shadow(color: .black.opacity(0.4), radius: 6, y: 4)
            }
            .buttonStyle(.plain)
        }
        .disabled(!game.canEditBet)
    }

    private var shortLabel: String {
        value >= 10_000 ? "\(value / 1_000)k" : value.formatted(.number)
    }
}

// MARK: - Developer panel

struct DevPanel: View {
    let prediction: GameModel.DevPrediction

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("⚡ ZNANA TALIA")
                .font(.caption.bold())
                .tracking(1)
                .foregroundStyle(.mint)

            predictionRow("Pass teraz", prediction.stand)
            predictionRow("Dobierz, potem pass", prediction.hit)

            HStack(spacing: 6) {
                Text("Następne:").font(.caption).foregroundStyle(.secondary)
                ForEach(prediction.queue) { card in
                    Text("\(card.rank.label)\(card.suit.symbol)")
                        .font(.caption.bold())
                        .foregroundStyle(card.suit.isRed ? .red : .black)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.white, in: RoundedRectangle(cornerRadius: 6))
                }
            }

            if !prediction.exact {
                Text("Talia przetasowała się w trakcie rundy, wynik jest przybliżony.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(14)
        .frame(maxWidth: 760, alignment: .leading)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func predictionRow(_ title: String, _ p: Prediction) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(p.outcome.label)
                .font(.subheadline.bold())
                .foregroundStyle(p.outcome.color)
            Text("\(p.player) vs \(p.dealer)")
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .font(.subheadline)
    }
}

// MARK: - Sheets

struct SettingsView: View {
    @Environment(GameModel.self) private var game
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var wrongCode = false

    var body: some View {
        @Bindable var g = game

        NavigationStack {
            Form {
                if g.devUnlocked {
                    Section("Tryb dewelopera") {
                        Toggle("Panel przewidywania", isOn: $g.devShowOdds)
                        Toggle("Odkryj kartę krupiera od razu", isOn: $g.devShowHole)
                        Toggle("Nieskończone żetony", isOn: $g.devInfinite)
                    }
                    Section {
                        Button("Przetasuj talię") { game.reshuffle() }
                        Button("Wyłącz tryb dewelopera", role: .destructive) { game.lockDev() }
                    }
                } else {
                    Section("Kod dostępu") {
                        SecureField("Kod", text: $code)
                            .keyboardType(.numberPad)
                        Button("Odblokuj") {
                            if game.unlockDev(code: code) {
                                code = ""
                                wrongCode = false
                            } else {
                                wrongCode = true
                            }
                        }
                        if wrongCode {
                            Text("Zły kod").foregroundStyle(.red)
                        }
                    }
                }

                Section {
                    Button("Zacznij od nowa (1 żeton)", role: .destructive) { game.resetProgress() }
                }
            }
            .navigationTitle("Ustawienia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gotowe") { dismiss() }
                }
            }
        }
    }
}

struct AchievementsView: View {
    @Environment(GameModel.self) private var game
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Najwyższe konto") {
                    Text(game.bestBalance.formatted(.number))
                        .font(.title2.bold().monospacedDigit())
                }
                Section("Odznaki") {
                    ForEach(GameModel.milestones) { milestone in
                        let earned = game.reached.contains(milestone.value)
                        HStack {
                            Image(systemName: earned ? "checkmark.seal.fill" : "seal")
                                .foregroundStyle(earned ? .yellow : .secondary)
                            Text(milestone.label)
                            if milestone.isReward {
                                Image(systemName: "crown.fill").foregroundStyle(.yellow)
                            }
                            Spacer()
                            Text(milestone.value.formatted(.number))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                }
            }
            .navigationTitle("Osiągnięcia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zamknij") { dismiss() }
                }
            }
        }
    }
}

struct RewardView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "crown.fill")
                .font(.system(size: 70))
                .foregroundStyle(.yellow.gradient)
                .symbolEffect(.bounce, options: .repeating)
            Text("MILION ŻETONÓW!")
                .font(.title.bold())
            Text("Odznaka Mistrz Stołu jest Twoja. Gra dalej działa, możesz grać po milion i więcej.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Świetnie!") { dismiss() }
                .buttonStyle(.glassProminent)
        }
        .padding(30)
        .presentationDetents([.medium])
    }
}
