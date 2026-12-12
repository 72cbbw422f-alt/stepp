import SwiftUI
import WidgetKit

private let sharedSuite = "group.se.steppit.shared"

struct SteppitWidgetEntry: TimelineEntry {
    let date: Date
    let steps: Int
    let goal: Int
    let hasSharedSnapshot: Bool
    let sharedContainerAvailable: Bool

    var progress: Double {
        guard goal > 0 else { return 0 }
        return min(Double(steps) / Double(goal), 1)
    }

    var remaining: Int { max(0, goal - steps) }
}

struct SteppitWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> SteppitWidgetEntry {
        SteppitWidgetEntry(date: .now, steps: 4_902, goal: 8_000, hasSharedSnapshot: true, sharedContainerAvailable: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (SteppitWidgetEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SteppitWidgetEntry>) -> Void) {
        let entry = loadEntry()
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: .now) ?? .now.addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }

    private func loadEntry() -> SteppitWidgetEntry {
        let containerAvailable = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: sharedSuite
        ) != nil
        let defaults = containerAvailable ? UserDefaults(suiteName: sharedSuite) : nil
        let hasGoal = defaults?.object(forKey: "widgetGoal") != nil
        let hasSteps = defaults?.object(forKey: "widgetSteps") != nil
        let goal = max(1_000, defaults?.integer(forKey: "widgetGoal") ?? 8_000)
        let steps = max(0, defaults?.integer(forKey: "widgetSteps") ?? 0)
        return SteppitWidgetEntry(
            date: .now,
            steps: steps,
            goal: goal,
            hasSharedSnapshot: containerAvailable && hasGoal && hasSteps,
            sharedContainerAvailable: containerAvailable
        )
    }
}

struct SteppitWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SteppitWidgetEntry

    private let orange = Color(red: 1.0, green: 0.48, blue: 0.12)

    var body: some View {
        Group {
            if family == .systemSmall {
                smallWidget
            } else {
                mediumWidget
            }
        }
        .containerBackground(for: .widget) {
            ZStack {
                Color(red: 0.10, green: 0.075, blue: 0.07)
                LinearGradient(
                    colors: [orange.opacity(0.25), .clear, .black.opacity(0.35)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    private var smallWidget: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Image(systemName: "figure.walk")
                    .foregroundStyle(orange)
                Text("STEPPIT")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.85))
            }
            Spacer(minLength: 0)
            ZStack {
                Circle().stroke(.white.opacity(0.13), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: entry.progress)
                    .stroke(orange, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 1) {
                    Text(entry.hasSharedSnapshot ? "\(Int(entry.progress * 100))%" : "—")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text("AV MÅLET")
                        .font(.system(size: 7, weight: .bold))
                        .tracking(0.7)
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
            .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
            Text(entry.hasSharedSnapshot ? entry.steps.formatted() + " steg" : (entry.sharedContainerAvailable ? "Ingen synk ännu" : "App Group saknas"))
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(entry.hasSharedSnapshot ? (entry.remaining == 0 ? "Mål uppnått!" : "\(entry.remaining.formatted()) kvar") : (entry.sharedContainerAvailable ? "Öppna STEPPIT" : "Kontrollera signering"))
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(orange)
        }
        .padding(3)
    }

    private var mediumWidget: some View {
        HStack(spacing: 15) {
            ZStack {
                Circle().stroke(.white.opacity(0.13), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: entry.progress)
                    .stroke(orange, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 1) {
                    Text(entry.hasSharedSnapshot ? "\(Int(entry.progress * 100))%" : "—")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text("AV MÅLET")
                        .font(.system(size: 7, weight: .bold))
                        .tracking(0.7)
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
            .frame(width: 94, height: 94)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "figure.walk").foregroundStyle(orange)
                    Text("STEPPIT")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(.white.opacity(0.8))
                }
                Text(entry.hasSharedSnapshot ? entry.steps.formatted() : "Inväntar synk")
                    .font(.system(size: 27, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                Text(entry.hasSharedSnapshot ? "av \(entry.goal.formatted()) steg" : "Öppna appen för att synka")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
                Spacer(minLength: 0)
                Text(entry.hasSharedSnapshot
                     ? (entry.remaining == 0 ? "Dagens mål uppnått!" : "\(entry.remaining.formatted()) steg kvar")
                     : (entry.sharedContainerAvailable ? "Öppna appen för synk" : "App Group saknas – kontrollera signering"))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(orange)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }
}

@main
struct SteppitWidget: Widget {
    let kind = "SteppitWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SteppitWidgetProvider()) { entry in
            SteppitWidgetView(entry: entry)
        }
        .configurationDisplayName("STEPPIT – Dagens mål")
        .description("Följ dina steg, måluppfyllelse och hur många steg du har kvar.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
