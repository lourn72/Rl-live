import ActivityKit
import SwiftUI
import WidgetKit

struct RLLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RLMatchAttributes.self) { context in
            LockScreenMatchView(context: context)
                .activityBackgroundTint(Color(red: 0.07, green: 0.08, blue: 0.11))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    teamScore(context.attributes.homeTeamShort, score: context.state.homeScore)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    teamScore(context.attributes.awayTeamShort, score: context.state.awayScore)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.attributes.tournament).lineLimit(1)
                        Spacer()
                        Text(context.state.gameClock ?? context.state.status)
                            .fontWeight(.semibold)
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            } compactLeading: {
                Text(context.attributes.homeTeamShort.prefix(3))
                    .font(.caption2.bold())
            } compactTrailing: {
                Text("\(context.state.homeScore)-\(context.state.awayScore)")
                    .font(.caption2.monospacedDigit().bold())
            } minimal: {
                Text("RL").font(.caption2.bold())
            }
            .keylineTint(Color(red: 0.92, green: 0.72, blue: 0.34))
        }
    }

    private func teamScore(_ name: String, score: Int) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(.caption2).lineLimit(1)
            Text("\(score)").font(.title2.bold().monospacedDigit())
        }
        .foregroundStyle(.white)
    }
}

private struct LockScreenMatchView: View {
    let context: ActivityViewContext<RLMatchAttributes>

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(context.attributes.tournament.uppercased())
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color(red: 0.92, green: 0.72, blue: 0.34))
                    .lineLimit(1)
                Spacer()
                Text(context.state.status.uppercased())
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                team(context.attributes.homeTeam, score: context.state.homeScore)
                Text("—").foregroundStyle(.secondary)
                team(context.attributes.awayTeam, score: context.state.awayScore)
            }
            if let clock = context.state.gameClock {
                Text(clock).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }

    private func team(_ name: String, score: Int) -> some View {
        VStack(spacing: 4) {
            Text(name).font(.caption.weight(.semibold)).lineLimit(1)
            Text("\(score)").font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
        }
        .frame(maxWidth: .infinity)
        .foregroundStyle(.white)
    }
}
