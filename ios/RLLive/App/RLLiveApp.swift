import ActivityKit
import SwiftUI
import WebKit

@main
struct RLLiveApp: App {
    var body: some Scene {
        WindowGroup {
            RLLiveWebContainer()
                .preferredColorScheme(.dark)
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

    private func observePushToken(for activity: Activity<RLMatchAttributes>) {
        Task {
            for await token in activity.pushTokenUpdates {
                let tokenHex = token.map { String(format: "%02x", $0) }.joined()
                // TODO: send this token to the authenticated RL LIVE backend.
                // Never expose or log push tokens in production.
                print("RL LIVE ActivityKit token received (length: \(tokenHex.count))")
            }
        }
    }
}
