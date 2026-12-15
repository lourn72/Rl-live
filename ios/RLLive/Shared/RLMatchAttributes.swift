import ActivityKit
import Foundation

struct RLMatchAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var homeScore: Int
        var awayScore: Int
        var status: String
        var gameClock: String?
        var updatedAt: Date
    }

    var matchID: String
    var tournament: String
    var homeTeam: String
    var awayTeam: String
    var homeTeamShort: String
    var awayTeamShort: String
}
