import Foundation
import Observation

// MARK: - Cards

enum Suit: CaseIterable {
    case spades, hearts, diamonds, clubs

    var symbol: String {
        switch self {
        case .spades: "♠"
        case .hearts: "♥"
        case .diamonds: "♦"
        case .clubs: "♣"
        }
    }

    var isRed: Bool { self == .hearts || self == .diamonds }
}

enum Rank: Int, CaseIterable {
    case ace = 1, two, three, four, five, six, seven, eight, nine, ten, jack, queen, king

    var label: String {
        switch self {
        case .ace: "A"
        case .jack: "J"
        case .queen: "Q"
        case .king: "K"
        default: "\(rawValue)"
        }
    }

    var value: Int {
        switch self {
        case .ace: 11
        case .jack, .queen, .king: 10
        default: rawValue
        }
    }
}

struct Card: Identifiable, Hashable {
    let id = UUID()
    let rank: Rank
    let suit: Suit
}

func handValue(_ cards: [Card]) -> Int {
    var total = cards.reduce(0) { $0 + $1.rank.value }
    var aces = cards.filter { $0.rank == .ace }.count
    while total > 21 && aces > 0 {
        total -= 10
        aces -= 1
    }
    return total
}

// MARK: - Deck

struct Deck {
    private(set) var cards: [Card] = []
    private(set) var reshuffles = 0

    init() { reset() }

    mutating func reset() {
        cards = []
        for _ in 0..<4 {
            for suit in Suit.allCases {
                for rank in Rank.allCases {
                    cards.append(Card(rank: rank, suit: suit))
                }
            }
        }
        cards.shuffle()
    }

    mutating func draw() -> Card {
        if cards.count < 15 {
            reset()
            reshuffles += 1
        }
        return cards.removeLast()
    }

    /// The exact order in which the next cards will be drawn.
    var upcoming: [Card] { Array(cards.reversed()) }
}

// MARK: - Developer prediction

enum Outcome {
    case win, lose, push, blackjack
}

struct Prediction {
    let outcome: Outcome
    let player: Int
    let dealer: Int
    let dealerDraws: [Card]
}

/// Plays a round forward using the real upcoming card order.
func simulate(player: [Card], dealer: [Card], seq: [Card], firstHit: Bool) -> Prediction {
    var idx = 0
    var ph = player
    var dh = dealer
    var draws: [Card] = []

    if firstHit, idx < seq.count {
        ph.append(seq[idx])
        idx += 1
    }
    if handValue(ph) > 21 {
        return Prediction(outcome: .lose, player: handValue(ph), dealer: handValue(dh), dealerDraws: [])
    }
    while handValue(dh) < 17, idx < seq.count {
        let c = seq[idx]
        idx += 1
        dh.append(c)
        draws.append(c)
    }
    let p = handValue(ph)
    let d = handValue(dh)
    let outcome: Outcome = (d > 21 || p > d) ? .win : (p < d ? .lose : .push)
    return Prediction(outcome: outcome, player: p, dealer: d, dealerDraws: draws)
}

// MARK: - Milestones

struct Milestone: Identifiable {
    let value: Int
    let label: String
    var id: Int { value }
    var isReward: Bool { value == GameModel.rewardValue }
}

// MARK: - Game

enum Phase {
    case idle       // choosing chips
    case bet        // bet placed, ready to deal
    case dealing    // cards are moving
    case playing    // player decides
    case roundOver  // result shown
}

@MainActor
@Observable
final class GameModel {
    static let rewardValue = 1_000_000
    static let milestones: [Milestone] = [
        Milestone(value: 10, label: "Pierwsze 10"),
        Milestone(value: 100, label: "Setka"),
        Milestone(value: 1_000, label: "Tysiąc"),
        Milestone(value: 10_000, label: "10 tysięcy"),
        Milestone(value: 100_000, label: "Sto tysięcy"),
        Milestone(value: 1_000_000, label: "Milion"),
    ]
    static let devCode = "2028"

    // persisted
    var balance: Int = 1 {
        didSet {
            bestBalance = max(bestBalance, balance)
            persist()
        }
    }
    var bestBalance: Int = 1 { didSet { persist() } }
    var streak: Int = 0 { didSet { persist() } }
    var reached: [Int] = [] { didSet { persist() } }
    var devUnlocked: Bool { didSet { persist() } }

    // round state
    var bet: Int = 0
    var phase: Phase = .idle
    var player: [Card] = []
    var dealer: [Card] = []
    var holeHidden = false
    var message = "Postaw pierwszy żeton"
    var messageGood: Bool? = nil
    var feedbackToken = 0
    var rewardPending = false

    // developer options
    var devShowOdds = true
    var devShowHole = false
    var devInfinite = false

    private var deck = Deck()
    private var startReshuffles = 0

    init() {
        let d = UserDefaults.standard
        let savedBalance = d.object(forKey: "oczko.balance") as? Int ?? 1
        let startBalance = savedBalance > 0 ? savedBalance : 1
        devUnlocked = d.bool(forKey: "oczko.dev")
        balance = startBalance
        bestBalance = max(d.integer(forKey: "oczko.best"), startBalance)
        streak = d.integer(forKey: "oczko.streak")
        reached = d.array(forKey: "oczko.reached") as? [Int] ?? []
    }

    private func persist() {
        let d = UserDefaults.standard
        d.set(balance, forKey: "oczko.balance")
        d.set(bestBalance, forKey: "oczko.best")
        d.set(streak, forKey: "oczko.streak")
        d.set(reached, forKey: "oczko.reached")
        d.set(devUnlocked, forKey: "oczko.dev")
    }

    // MARK: derived values

    var balanceText: String { devInfinite ? "∞" : balance.formatted(.number) }
    var canEditBet: Bool { phase == .idle || phase == .roundOver }
    var maxBet: Int { devInfinite ? Int.max : balance }

    /// Chip values follow the size of the balance: small balance, small chips.
    var denominations: [Int] {
        let b = max(1, devInfinite ? 1_000_000 : balance)
        let power = Int(floor(log10(Double(b)))) - 1
        let base = power <= 0 ? 1 : Int(pow(10.0, Double(power)))
        return [base, base * 5, base * 10, base * 50, base * 100, base * 500]
    }

    var playerValue: Int? { player.isEmpty ? nil : handValue(player) }
    var dealerShownValue: Int? { dealer.isEmpty || holeHidden ? nil : handValue(dealer) }

    struct DevPrediction {
        let stand: Prediction
        let hit: Prediction
        let exact: Bool
        let queue: [Card]
    }

    var devPrediction: DevPrediction? {
        guard phase == .playing, player.count >= 2, dealer.count >= 2 else { return nil }
        let seq = deck.upcoming
        return DevPrediction(
            stand: simulate(player: player, dealer: dealer, seq: seq, firstHit: false),
            hit: simulate(player: player, dealer: dealer, seq: seq, firstHit: true),
            exact: deck.reshuffles == startReshuffles,
            queue: Array(seq.prefix(10))
        )
    }

    // MARK: chips and bet

    private func say(_ text: String, _ good: Bool?) {
        message = text
        messageGood = good
    }

    private func resetForNewBet() {
        phase = .idle
        bet = 0
        player = []
        dealer = []
        holeHidden = false
    }

    func addChip(_ value: Int) {
        guard canEditBet else { return }
        if phase == .roundOver { resetForNewBet() }
        bet = min(bet + value, maxBet)
    }

    func removeChip(_ value: Int) {
        guard canEditBet else { return }
        if phase == .roundOver { resetForNewBet() }
        bet = max(0, bet - value)
    }

    func clearBet() {
        guard canEditBet else { return }
        if phase == .roundOver { resetForNewBet() }
        bet = 0
    }

    func allIn() {
        guard canEditBet else { return }
        if phase == .roundOver { resetForNewBet() }
        guard devInfinite || balance > 0 else {
            say("Nie masz żetonów", false)
            return
        }
        bet = devInfinite ? 1 : balance
        placeBet()
        say("ALL IN! \(bet.formatted(.number)) żetonów na stole", false)
    }

    func placeBet() {
        guard phase == .idle else { return }
        guard bet >= 1 else {
            say("Postaw przynajmniej 1 żeton", false)
            return
        }
        guard devInfinite || bet <= balance else {
            say("Za mało żetonów", false)
            return
        }
        if !devInfinite { balance -= bet }
        phase = .bet
        say("Zakład przyjęty. Rozdaj karty!", nil)
    }

    // MARK: round flow

    private func take(player isPlayer: Bool) async {
        let card = deck.draw()
        if isPlayer { player.append(card) } else { dealer.append(card) }
        try? await Task.sleep(for: .milliseconds(280))
    }

    func deal() {
        guard phase == .bet else { return }
        phase = .dealing
        player = []
        dealer = []
        holeHidden = !devShowHole
        startReshuffles = deck.reshuffles
        say("Rozdajemy…", nil)

        Task {
            await take(player: true)
            await take(player: false)
            await take(player: true)
            await take(player: false)
            if handValue(player) == 21 {
                await finish(natural: true)
            } else {
                phase = .playing
                say("Dobierasz czy pasujesz?", nil)
            }
        }
    }

    func hit() {
        guard phase == .playing else { return }
        phase = .dealing
        Task {
            await take(player: true)
            if handValue(player) >= 21 {
                await finish(natural: false)
            } else {
                phase = .playing
                say("Dobierasz czy pasujesz?", nil)
            }
        }
    }

    func stand() {
        guard phase == .playing else { return }
        phase = .dealing
        Task { await finish(natural: false) }
    }

    func double() {
        guard phase == .playing, player.count == 2 else { return }
        guard devInfinite || balance >= bet else {
            say("Za mało żetonów, żeby podwoić", false)
            return
        }
        if !devInfinite { balance -= bet }
        bet *= 2
        phase = .dealing
        Task {
            await take(player: true)
            await finish(natural: false)
        }
    }

    private func finish(natural: Bool) async {
        phase = .dealing
        holeHidden = false
        try? await Task.sleep(for: .milliseconds(400))
        while handValue(dealer) < 17 {
            await take(player: false)
        }

        let p = handValue(player)
        let d = handValue(dealer)
        var outcome: Outcome
        if p > 21 { outcome = .lose }
        else if d > 21 || p > d { outcome = .win }
        else if p < d { outcome = .lose }
        else { outcome = .push }
        if natural && player.count == 2 && p == 21 && outcome != .lose {
            outcome = .blackjack
        }
        settle(outcome)
    }

    private func settle(_ outcome: Outcome) {
        let p = handValue(player)

        switch outcome {
        case .win:
            if !devInfinite { balance += bet * 2 }
            streak += 1
            say("Wygrywasz! +\(bet.formatted(.number))", true)
        case .blackjack:
            let profit = bet * 3 / 2
            if !devInfinite { balance += bet + profit }
            streak += 1
            say("BLACKJACK! +\(profit.formatted(.number))", true)
        case .push:
            if !devInfinite { balance += bet }
            say("Remis, zakład wraca", nil)
        case .lose:
            streak = 0
            say(p > 21 ? "Przekroczyłeś 21" : "Krupier wygrywa", false)
        }

        if !devInfinite && balance <= 0 {
            balance = 1
            say("Bankrut! Zaczynasz od 1 żetonu", false)
        }
        if !devInfinite { checkMilestones() }

        bet = 0
        phase = .roundOver
        feedbackToken += 1
    }

    private func checkMilestones() {
        for m in Self.milestones where balance >= m.value && !reached.contains(m.value) {
            reached.append(m.value)
            if m.isReward { rewardPending = true }
        }
    }

    // MARK: settings

    func unlockDev(code: String) -> Bool {
        guard code == Self.devCode else { return false }
        devUnlocked = true
        return true
    }

    func lockDev() {
        devUnlocked = false
        devInfinite = false
        devShowHole = false
    }

    func reshuffle() {
        guard canEditBet else { return }
        deck.reset()
        say("Nowa talia", nil)
    }

    func resetProgress() {
        guard canEditBet else { return }
        balance = 1
        bestBalance = 1
        streak = 0
        reached = []
        bet = 0
        player = []
        dealer = []
        phase = .idle
        say("Zaczynasz od 1 żetonu", nil)
    }
}
