import Foundation

struct HighScoreEntry: Codable {
    var initials: String   // 1–3 characters; A–Z, 0–9, and basic specials
    var score: Int
    var wave: Int          // 0-indexed wave the player died on (value of k)
}

@Observable
final class HighScoreStore {

    private static let defaultsKey = "megaroids.highscores"

    private(set) var highScores: [HighScoreEntry] = []

    // Index of the most recently inserted entry (for table highlight); nil after one full display cycle.
    var recentlyInsertedIndex: Int? = nil

    init() {
        load()
    }

    // MARK: - Persistence

    private func load() {
        if let data = UserDefaults.standard.data(forKey: Self.defaultsKey),
           let decoded = try? JSONDecoder().decode([HighScoreEntry].self, from: data),
           decoded.count == 8 {
            highScores = decoded
        } else {
            highScores = Self.defaultTable
            save()
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(highScores) {
            UserDefaults.standard.set(data, forKey: Self.defaultsKey)
        }
    }

    // MARK: - Query

    /// Rank the player would occupy if their score were inserted now (1-based).
    func provisionalRank(wave: Int, score: Int) -> Int {
        let betterCount = highScores.filter {
            if $0.wave != wave { return $0.wave > wave }
            return $0.score > score
        }.count
        return betterCount + 1
    }

    func qualifiesForHighScore(wave: Int, score: Int) -> Bool {
        guard highScores.count == 8 else { return true }
        let last = highScores[7]
        if wave != last.wave { return wave > last.wave }
        return score > last.score
    }

    // MARK: - Mutation

    func insertScore(_ entry: HighScoreEntry) {
        highScores.append(entry)
        highScores.sort {
            if $0.wave != $1.wave { return $0.wave > $1.wave }
            return $0.score > $1.score
        }
        if highScores.count > 8 { highScores = Array(highScores.prefix(8)) }
        recentlyInsertedIndex = highScores.firstIndex {
            $0.initials == entry.initials && $0.score == entry.score && $0.wave == entry.wave
        }
        save()
    }

    func clearRecentHighlight() {
        recentlyInsertedIndex = nil
    }

    // MARK: - Clear

    func resetToDefaults() {
        highScores = Self.defaultTable
        recentlyInsertedIndex = nil
        save()
    }

    // MARK: - Default seeded table

    static let defaultTable: [HighScoreEntry] = [
        HighScoreEntry(initials: "ACE", score: 54000, wave:  4),
        HighScoreEntry(initials: "BBB", score: 98700, wave:  3),
        HighScoreEntry(initials: "ZAP", score: 87200, wave:  3),
        HighScoreEntry(initials: "MKB", score: 76500, wave:  2),
        HighScoreEntry(initials: "MTB", score: 65000, wave:  2),
        HighScoreEntry(initials: "AAA", score:  3000, wave:  1),
        HighScoreEntry(initials: "CPU", score:  2000, wave:  1),
        HighScoreEntry(initials: "???", score:  1000, wave:  1),
    ]
}
