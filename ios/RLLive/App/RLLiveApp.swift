import ActivityKit
import SwiftUI
import WebKit

@main
struct RLLiveApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RLLiveWebContainer()
                .preferredColorScheme(.dark)
                .task { await RLActivityController.shared.syncLiveMatches() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        Task { await RLActivityController.shared.syncLiveMatches() }
                    }
                }
        }
    }
}

struct RLLiveWebContainer: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let controller = WKUserContentController()
        controller.add(context.coordinator, name: "rlLiveActivity")
        let configuration = WKWebViewConfiguration()
        configuration.userContentController = controller

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 16/255, green: 16/255, blue: 21/255, alpha: 1)
        webView.load(URLRequest(url: URL(string: "https://lourn72.github.io/Rl-live/")!))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKScriptMessageHandler {
        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard message.name == "rlLiveActivity",
                  let payload = message.body as? [String: Any] else { return }
            Task { await RLActivityController.shared.handle(payload) }
        }
    }
}

@MainActor
final class RLActivityController {
    static let shared = RLActivityController()

    func handle(_ payload: [String: Any]) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        guard let action = payload["action"] as? String else { return }

        switch action {
        case "start":
            guard let matchID = payload["matchID"] as? String,
                  let home = payload["homeTeam"] as? String,
                  let away = payload["awayTeam"] as? String else { return }

            let attributes = RLMatchAttributes(
                matchID: matchID,
                tournament: payload["tournament"] as? String ?? "Rocket League",
                homeTeam: home,
                awayTeam: away,
                homeTeamShort: payload["homeTeamShort"] as? String ?? String(home.prefix(3)),
                awayTeamShort: payload["awayTeamShort"] as? String ?? String(away.prefix(3))
            )
            let state = RLMatchAttributes.ContentState(
                homeScore: payload["homeScore"] as? Int ?? 0,
                awayScore: payload["awayScore"] as? Int ?? 0,
                status: payload["status"] as? String ?? "EN DIRECT",
                gameClock: payload["gameClock"] as? String,
                updatedAt: Date()
            )
            do {
                let activity = try Activity.request(
                    attributes: attributes,
                    content: ActivityContent(state: state, staleDate: Date().addingTimeInterval(90)),
                    pushType: .token
                )
                observePushToken(for: activity)
            } catch {
                print("RL LIVE ActivityKit start failed: \(error)")
            }

        case "update":
            guard let matchID = payload["matchID"] as? String else { return }
            for activity in Activity<RLMatchAttributes>.activities where activity.attributes.matchID == matchID {
                let state = RLMatchAttributes.ContentState(
                    homeScore: payload["homeScore"] as? Int ?? activity.content.state.homeScore,
                    awayScore: payload["awayScore"] as? Int ?? activity.content.state.awayScore,
                    status: payload["status"] as? String ?? activity.content.state.status,
                    gameClock: payload["gameClock"] as? String ?? activity.content.state.gameClock,
                    updatedAt: Date()
                )
                await activity.update(ActivityContent(state: state, staleDate: Date().addingTimeInterval(90)))
            }

        case "end":
            guard let matchID = payload["matchID"] as? String else { return }
            for activity in Activity<RLMatchAttributes>.activities where activity.attributes.matchID == matchID {
                await activity.end(nil, dismissalPolicy: .default)
            }

        default:
            break
        }
    }

    func syncLiveMatches() async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        guard let url = URL(string: "https://rllive.duckdns.org/live") else { return }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let matches = try JSONSerialization.jsonObject(with: data) as? [[String: Any]],
                  let match = matches.first,
                  let rawID = match["id"] else { return }
            let matchID = String(describing: rawID)

            let opponents = match["opponents"] as? [[String: Any]] ?? []
            let names = opponents.compactMap { ($0["opponent"] as? [String: Any])?["name"] as? String }
            guard names.count >= 2 else { return }

            let tournamentObject = match["tournament"] as? [String: Any]
            let tournament = tournamentObject?["name"] as? String
                ?? (match["serie"] as? [String: Any])?["full_name"] as? String
                ?? (match["league"] as? [String: Any])?["name"] as? String
                ?? "Rocket League"

            let results = match["results"] as? [[String: Any]] ?? []
            let scoreByTeam = Dictionary(uniqueKeysWithValues: results.compactMap { item -> (String, Int)? in
                guard let teamID = item["team_id"] else { return nil }
                let score = (item["score"] as? NSNumber)?.intValue ?? 0
                return (String(describing: teamID), score)
            })
            let teamIDs = opponents.map { String(describing: ($0["opponent"] as? [String: Any])?["id"] ?? "") }
            let homeScore = scoreByTeam[teamIDs.first ?? ""] ?? 0
            let awayScore = scoreByTeam[teamIDs.dropFirst().first ?? ""] ?? 0
            let state = RLMatchAttributes.ContentState(
                homeScore: homeScore,
                awayScore: awayScore,
                status: "EN DIRECT",
                gameClock: match["game_clock"] as? String,
                updatedAt: Date()
            )

            if let existing = Activity<RLMatchAttributes>.activities.first(where: { $0.attributes.matchID == matchID }) {
                await existing.update(ActivityContent(state: state, staleDate: Date().addingTimeInterval(90)))
            } else {
                let attributes = RLMatchAttributes(
                    matchID: matchID,
                    tournament: tournament,
                    homeTeam: names[0],
                    awayTeam: names[1],
                    homeTeamShort: String(names[0].prefix(3)),
                    awayTeamShort: String(names[1].prefix(3))
                )
                let activity = try Activity.request(
                    attributes: attributes,
                    content: ActivityContent(state: state, staleDate: Date().addingTimeInterval(90)),
                    pushType: .token
                )
                observePushToken(for: activity)
            }
        } catch {
            print("RL LIVE sync ActivityKit failed: \(error)")
        }
    }

    private func observePushToken(for activity: Activity<RLMatchAttributes>) {
        Task {
            for await token in activity.pushTokenUpdates {
                let tokenHex = token.map { String(format: "%02x", $0) }.joined()
                guard let url = URL(string: "https://rllive.duckdns.org/activity-token") else { continue }
                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try? JSONSerialization.data(withJSONObject: [
                    "activity_id": activity.id,
                    "match_id": activity.attributes.matchID,
                    "push_token": tokenHex
                ])
                do {
                    let (_, response) = try await URLSession.shared.data(for: request)
                    if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                        print("RL LIVE token registration failed: HTTP \(http.statusCode)")
                    }
                } catch {
                    print("RL LIVE token registration failed: \(error)")
                }
            }
        }

        Task {
            for await state in activity.activityStateUpdates {
                if state == .ended || state == .dismissed {
                    guard let url = URL(string: "https://rllive.duckdns.org/activity-token/delete") else { return }
                    var request = URLRequest(url: url)
                    request.httpMethod = "POST"
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    request.httpBody = try? JSONSerialization.data(withJSONObject: ["activity_id": activity.id])
                    _ = try? await URLSession.shared.data(for: request)
                    break
                }
            }
        }
    }
}
