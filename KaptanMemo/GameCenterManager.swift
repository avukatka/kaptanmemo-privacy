import UIKit
import GameKit

struct HallOfFameEntry {
    let rank: Int
    let name: String
    let score: Int
}

struct HallOfFameSnapshot {
    let entries: [HallOfFameEntry]
    let localRank: Int?
    let localPlayerName: String?
    let localPlayerScore: Int?
    let isAuthenticated: Bool
    let statusText: String
}

final class GameCenterManager {
    static let shared = GameCenterManager()

    static let hallOfFameDidUpdate = Notification.Name("GameCenterHallOfFameDidUpdate")
    private(set) static var leaderboardID = "kaptanmemo.global.halloffame"

    private(set) var latestSnapshot = HallOfFameSnapshot(
        entries: [],
        localRank: nil,
        localPlayerName: nil,
        localPlayerScore: nil,
        isAuthenticated: false,
        statusText: "Connecting to Game Center..."
    )

    private var authenticationConfigured = false

    private init() {}

    func authenticateIfNeeded(presenter: UIViewController?) {
        guard !authenticationConfigured else { return }
        authenticationConfigured = true

        let localPlayer = GKLocalPlayer.local
        localPlayer.authenticateHandler = { [weak self, weak presenter] viewController, error in
            if let viewController, let presenter {
                presenter.present(viewController, animated: true)
                return
            }

            DispatchQueue.main.async {
                GKAccessPoint.shared.isActive = localPlayer.isAuthenticated
                GKAccessPoint.shared.location = .topLeading

                if let error {
                    self?.latestSnapshot = HallOfFameSnapshot(
                        entries: [],
                        localRank: nil,
                        localPlayerName: nil,
                        localPlayerScore: nil,
                        isAuthenticated: false,
                        statusText: "Game Center error: \(error.localizedDescription)"
                    )
                    self?.broadcastSnapshot()
                    return
                }

                if localPlayer.isAuthenticated {
                    self?.loadHallOfFame()
                } else {
                    self?.latestSnapshot = HallOfFameSnapshot(
                        entries: [],
                        localRank: nil,
                        localPlayerName: localPlayer.displayName,
                        localPlayerScore: nil,
                        isAuthenticated: false,
                        statusText: "Game Center sign-in required for global ranking"
                    )
                    self?.broadcastSnapshot()
                }
            }
        }
    }

    func reportScore(_ score: Int) {
        HighScoreManager.save(score)

        guard GKLocalPlayer.local.isAuthenticated else {
            latestSnapshot = HallOfFameSnapshot(
                entries: [],
                localRank: nil,
                localPlayerName: nil,
                localPlayerScore: nil,
                isAuthenticated: false,
                statusText: "Local score saved"
            )
            broadcastSnapshot()
            return
        }

        GKLeaderboard.submitScore(
            score,
            context: 0,
            player: GKLocalPlayer.local,
            leaderboardIDs: [Self.leaderboardID]
        ) { [weak self] error in
            DispatchQueue.main.async {
                if let error {
                    self?.latestSnapshot = HallOfFameSnapshot(
                        entries: self?.latestSnapshot.entries ?? [],
                        localRank: self?.latestSnapshot.localRank,
                        localPlayerName: GKLocalPlayer.local.displayName,
                        localPlayerScore: self?.latestSnapshot.localPlayerScore,
                        isAuthenticated: true,
                        statusText: "Score upload failed: \(error.localizedDescription)"
                    )
                    self?.broadcastSnapshot()
                    return
                }
                self?.loadHallOfFame()
            }
        }
    }

    func loadHallOfFame() {
        guard GKLocalPlayer.local.isAuthenticated else {
            latestSnapshot = HallOfFameSnapshot(
                entries: [],
                localRank: nil,
                localPlayerName: nil,
                localPlayerScore: nil,
                isAuthenticated: false,
                statusText: "Game Center sign-in required for global ranking"
            )
            broadcastSnapshot()
            return
        }

        GKLeaderboard.loadLeaderboards(IDs: [Self.leaderboardID]) { [weak self] leaderboards, error in
            guard let self else { return }

            DispatchQueue.main.async {
                if let error {
                    self.latestSnapshot = HallOfFameSnapshot(
                        entries: [],
                        localRank: nil,
                        localPlayerName: GKLocalPlayer.local.displayName,
                        localPlayerScore: nil,
                        isAuthenticated: true,
                        statusText: "Hall of Fame şu an erişilemiyor"
                    )
                    self.broadcastSnapshot()
                    return
                }

                guard let leaderboard = leaderboards?.first else {
                    self.latestSnapshot = HallOfFameSnapshot(
                        entries: [],
                        localRank: nil,
                        localPlayerName: GKLocalPlayer.local.displayName,
                        localPlayerScore: nil,
                        isAuthenticated: true,
                        statusText: "Hall of Fame yakında açılıyor!"
                    )
                    self.broadcastSnapshot()
                    return
                }

                leaderboard.loadEntries(
                    for: .global,
                    timeScope: .allTime,
                    range: NSRange(location: 1, length: 10)
                ) { localEntry, entries, totalPlayerCount, error in
                    DispatchQueue.main.async {
                        if let error {
                            self.latestSnapshot = HallOfFameSnapshot(
                                entries: [],
                                localRank: localEntry?.rank,
                                localPlayerName: GKLocalPlayer.local.displayName,
                                localPlayerScore: Int(localEntry?.score ?? 0),
                                isAuthenticated: true,
                                statusText: "Hall of Fame failed to load: \(error.localizedDescription)"
                            )
                            self.broadcastSnapshot()
                            return
                        }

                        let mappedEntries = (entries ?? []).map {
                            HallOfFameEntry(rank: $0.rank, name: $0.player.displayName, score: $0.score)
                        }

                        let rankText: String
                        if let localEntry {
                            rankText = "Global rank: \(localEntry.rank) / \(max(totalPlayerCount, localEntry.rank))"
                        } else {
                            rankText = "No global rank yet"
                        }

                        self.latestSnapshot = HallOfFameSnapshot(
                            entries: mappedEntries,
                            localRank: localEntry?.rank,
                            localPlayerName: GKLocalPlayer.local.displayName,
                            localPlayerScore: Int(localEntry?.score ?? 0),
                            isAuthenticated: true,
                            statusText: rankText
                        )
                        self.broadcastSnapshot()
                    }
                }
            }
        }
    }

    private func broadcastSnapshot() {
        NotificationCenter.default.post(name: Self.hallOfFameDidUpdate, object: latestSnapshot)
    }
}
