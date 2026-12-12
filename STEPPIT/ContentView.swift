import SwiftUI
import UIKit

struct ContentView: View {
    @EnvironmentObject private var healthStore: StepHealthStore
    @Environment(\.dailyStepGoal) private var dailyStepGoal
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab = 0

    private var progress: Double {
        guard dailyStepGoal.wrappedValue > 0 else { return 0 }
        return min(healthStore.todaySteps / Double(dailyStepGoal.wrappedValue), 1)
    }

    private var yesterdayDifference: Double {
        healthStore.todaySteps - healthStore.yesterdaySteps
    }

    private var stepsRemaining: Int {
        max(0, dailyStepGoal.wrappedValue - Int(healthStore.todaySteps.rounded()))
    }

    private var projectedDailySteps: Int? {
        let calendar = Calendar.current
        let now = Date()
        guard let lastUpdated = healthStore.lastUpdated,
              calendar.isDateInToday(lastUpdated),
              let interval = calendar.dateInterval(of: .day, for: now) else { return nil }
        let elapsed = now.timeIntervalSince(interval.start)
        let duration = interval.duration
        guard elapsed >= 15 * 60, duration > 0 else { return nil }
        return Int((healthStore.todaySteps / elapsed * duration).rounded())
    }

    var body: some View {
        ZStack {
            SteppitTheme.background
                .ignoresSafeArea(.all)
            TabView(selection: $selectedTab) {
                dashboard
                    .tag(0)
                    .tabItem { Label("Idag", systemImage: "figure.walk") }
                HistoryView()
                    .environmentObject(healthStore)
                    .tag(1)
                    .tabItem { Label("Historik", systemImage: "chart.bar.xaxis") }
                GoalEditorView()
                    .tag(2)
                    .tabItem { Label("Mål", systemImage: "target") }
            }
            .tint(SteppitTheme.amber)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(SteppitTheme.background)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            if !healthStore.authorizationRequested {
                await healthStore.requestAccessAndRefresh()
            } else {
                await healthStore.refreshAll()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active, !healthStore.isLoading else { return }
            Task { await healthStore.refreshAll() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            guard !healthStore.isLoading else { return }
            Task { await healthStore.refreshAll() }
        }
        .preferredColorScheme(.dark)
    }

    // Decode the large full-screen background once. Re-decoding it whenever
    // HealthKit publishes a new value can cause avoidable memory and render pressure.
    private static let cachedSunsetBackground: Image? = {
        guard let url = Bundle.main.url(forResource: "SunsetEnergy", withExtension: "jpg"),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        return Image(uiImage: image)
    }()

    private var sunsetBackground: Image? {
        Self.cachedSunsetBackground
    }

    // Read the hosting window's real top inset. A TabView child can report
    // zero from GeometryReader even while the status bar overlays its content.
    private var windowTopSafeAreaInset: CGFloat {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow })?
            .safeAreaInsets.top ?? 0
    }

    private var dashboard: some View {
        GeometryReader { geometry in
            ZStack {
                SteppitTheme.background
                    .ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 15) {
                        header
                        healthStatusRow
                        progressCard
                        if healthStore.lastUpdated == nil {
                            initialDataState
                        } else if healthStore.todaySteps == 0 {
                            noStepDataNotice
                        }
                        metricsRow
                        weekPreview
                        dailyPaceCard
                        yesterdayComparison
                        if let message = healthStore.errorMessage, healthStore.lastUpdated != nil {
                            Label(message, systemImage: "info.circle")
                                .font(.footnote)
                                .foregroundStyle(SteppitTheme.mutedText)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14)
                                .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 16))
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, max(geometry.safeAreaInsets.top, windowTopSafeAreaInset) + 10)
                    .padding(.bottom, 104)
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .refreshable { await healthStore.refreshAll() }
                .background {
                    ZStack {
                        if let sunsetBackground {
                            sunsetBackground
                                .resizable()
                                .interpolation(.high)
                                .antialiased(true)
                                .scaledToFill()
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .clipped()
                        }
                        LinearGradient(
                            stops: [
                                .init(color: .black.opacity(0.24), location: 0),
                                .init(color: .black.opacity(0.08), location: 0.34),
                                .init(color: SteppitTheme.background.opacity(0.82), location: 0.72),
                                .init(color: SteppitTheme.background, location: 1)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                    .ignoresSafeArea()
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "figure.walk")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(SteppitTheme.amber)
                    .shadow(color: SteppitTheme.orange.opacity(0.6), radius: 9)
                Text("STEPPIT")
                    .font(.system(size: 25, weight: .semibold, design: .rounded))
                    .tracking(1.3)
                    .foregroundStyle(.white)
            }
            Spacer()
            Button {
                withAnimation(.easeInOut(duration: 0.22)) {
                    selectedTab = 2
                }
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 42, height: 42)
                    .background(.white.opacity(0.08), in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.08), lineWidth: 1))
            }
            .accessibilityLabel("Öppna målsidan")
        }
        .padding(.top, 4)
    }

        private var healthStatusRow: some View {
        HStack(spacing: 9) {
            if healthStore.isLoading {
                ProgressView()
                    .tint(SteppitTheme.amber)
                    .scaleEffect(0.82)
                Text("Uppdaterar från Apple Hälsa…")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(SteppitTheme.mutedText)
            } else {
                Circle()
                    .fill(healthStore.lastUpdated == nil ? SteppitTheme.mutedText : SteppitTheme.amber)
                    .frame(width: 7, height: 7)
                VStack(alignment: .leading, spacing: 2) {
                    Text(healthStore.lastUpdated == nil ? "Väntar på hälsodata" : "Senast uppdaterad")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(SteppitTheme.mutedText)
                    if let updated = healthStore.lastUpdated {
                        Text(updated.formatted(date: .omitted, time: .shortened))
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
            }
            Spacer()
            Button {
                Task { await healthStore.refreshAll() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SteppitTheme.amber)
                    .padding(9)
                    .background(SteppitTheme.amber.opacity(0.10), in: Circle())
            }
            .disabled(healthStore.isLoading)
            .accessibilityLabel("Uppdatera hälsodata")
        }
        .padding(.horizontal, 3)
        .accessibilityElement(children: .contain)
    }

    private var progressCard: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(SteppitTheme.orange.opacity(0.22))
                    .frame(width: 260, height: 260)
                    .blur(radius: 70)
                    .offset(y: -5)

                Circle()
                    .stroke(.white.opacity(0.18), lineWidth: 4)
                    .frame(width: 224, height: 224)
                    .shadow(color: .black.opacity(0.22), radius: 16, y: 8)

                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        AngularGradient(
                            colors: [
                                Color(red: 1, green: 0.83, blue: 0.38),
                                Color(red: 1, green: 0.57, blue: 0.12),
                                Color(red: 1, green: 0.29, blue: 0.035)
                            ],
                            center: .center,
                            startAngle: .degrees(-90),
                            endAngle: .degrees(270)
                        ),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round)
                    )
                    .frame(width: 224, height: 224)
                    .rotationEffect(.degrees(-90))
                    .shadow(color: SteppitTheme.orange, radius: 16)
                    .shadow(color: SteppitTheme.orange.opacity(0.72), radius: 30)
                    .shadow(color: Color(red: 1, green: 0.72, blue: 0.28).opacity(0.32), radius: 42)

                VStack(spacing: 5) {
                    Image(systemName: "shoeprints.fill")
                        .font(.system(size: 29, weight: .semibold))
                        .foregroundStyle(SteppitTheme.amber)
                        .shadow(color: SteppitTheme.orange.opacity(0.7), radius: 11)
                        .shadow(color: SteppitTheme.orange, radius: 12)
                    Text("Dagens steg")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.86))
                    Text(healthStore.todaySteps.formatted(.number.precision(.fractionLength(0))))
                        .font(.system(size: 43, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.65)
                        .lineLimit(1)
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                    Text("av \(dailyStepGoal.wrappedValue.formatted())")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.80))
                    Text("\(Int(progress * 100)) %")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 1, green: 0.72, blue: 0.25))
                        .padding(.horizontal, 15)
                        .padding(.vertical, 6)
                        .background(.black.opacity(0.22), in: Capsule())
                        .overlay(Capsule().stroke(SteppitTheme.amber.opacity(0.8), lineWidth: 1))
                        .padding(.top, 3)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 274)
            .padding(.top, 4)

            ZStack {
                EnergyWave()
                    .fill(
                        LinearGradient(
                            colors: [SteppitTheme.orange.opacity(0.30), SteppitTheme.orange.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                EnergyWave()
                    .stroke(SteppitTheme.amber.opacity(0.95), lineWidth: 1.8)
                    .shadow(color: SteppitTheme.orange.opacity(0.95), radius: 12)
                EnergyWave()
                    .stroke(Color(red: 1, green: 0.72, blue: 0.28).opacity(0.68), lineWidth: 1)
                    .scaleEffect(x: 1, y: 0.72)
                    .offset(y: 12)
            }
            .frame(height: 82)
            .padding(.horizontal, -10)
            .padding(.top, -2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }

    private var initialDataState: some View {
        VStack(spacing: 11) {
            if healthStore.isLoading {
                ProgressView()
                    .controlSize(.large)
                    .tint(SteppitTheme.amber)
                Text("Hämtar dina hälsodata")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                Text("Steg, aktivitet och historik hämtas från Apple Hälsa.")
                    .font(.system(size: 12))
                    .foregroundStyle(SteppitTheme.mutedText)
                    .multilineTextAlignment(.center)
            } else {
                Image(systemName: "heart.text.square")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(SteppitTheme.amber)
                Text("Hälsodata kunde inte hämtas")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                Text(healthStore.errorMessage ?? "Kontrollera åtkomsten i Apple Hälsa och försök igen.")
                    .font(.system(size: 11))
                    .foregroundStyle(SteppitTheme.mutedText)
                    .multilineTextAlignment(.center)
                Button {
                    Task {
                        if !healthStore.authorizationRequested {
                            await healthStore.requestAccessAndRefresh()
                        } else {
                            await healthStore.refreshAll()
                        }
                    }
                } label: {
                    Label("Försök igen", systemImage: "arrow.clockwise")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(SteppitTheme.background)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 11)
                        .background(SteppitTheme.warmGradient, in: Capsule())
                }
                .disabled(healthStore.isLoading)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
        .padding(.vertical, 20)
        .background(.ultraThinMaterial.opacity(0.72), in: RoundedRectangle(cornerRadius: 22))
        .background(Color(red: 0.15, green: 0.065, blue: 0.035).opacity(0.34), in: RoundedRectangle(cornerRadius: 22))
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .stroke(.white.opacity(0.14), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.22), radius: 18, y: 9)
        .accessibilityElement(children: .contain)
    }

    private var noStepDataNotice: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("Inga steg registrerade ännu", systemImage: "info.circle")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(SteppitTheme.amber)
            Text("Om du förväntar dig stegräkning kan du kontrollera att STEPPIT har tillgång till Steg i Inställningar > Hälsa. Apple visar inte för appen om läsbehörigheten har nekats, så noll värden betyder inte säkert att du varit inaktiv.")
                .font(.system(size: 11))
                .foregroundStyle(SteppitTheme.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).stroke(SteppitTheme.hairline, lineWidth: 1) }
        .accessibilityElement(children: .combine)
    }

    private var dailyPaceCard: some View {
        let reached = stepsRemaining == 0
        return HStack(spacing: 13) {
            Image(systemName: reached ? "checkmark.seal.fill" : "figure.walk.motion")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(SteppitTheme.amber)
            VStack(alignment: .leading, spacing: 4) {
                Text(reached ? "Dagsmålet är uppnått" : "\(stepsRemaining.formatted()) steg kvar till målet")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                if let projected = projectedDailySteps, !reached {
                    Text("Med nuvarande takt: cirka \(projected.formatted()) steg idag")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(SteppitTheme.mutedText)
                } else if reached {
                    Text("Du har nått ditt personliga stegmål.")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(SteppitTheme.mutedText)
                } else {
                    Text("Fortsätt i din egen takt.")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(SteppitTheme.mutedText)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(15)
        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).stroke(SteppitTheme.hairline, lineWidth: 1) }
        .accessibilityElement(children: .combine)
    }

    private var yesterdayComparison: some View {
        let difference = yesterdayDifference
        let isAhead = difference > 0
        let isBehind = difference < 0
        let differenceText: String
        if difference == 0 {
            differenceText = "Samma antal steg hittills"
        } else {
            let directionWord = isAhead ? "fler" : "färre"
            differenceText = Int(abs(difference)).formatted() + " steg " + directionWord + " hittills"
        }

        let percentageText: String
        if healthStore.yesterdaySteps > 0 {
            let percentage = Int(((difference / healthStore.yesterdaySteps) * 100).rounded())
            percentageText = (percentage > 0 ? "+" : "") + String(percentage) + " %"
        } else if healthStore.todaySteps > 0 {
            percentageText = "Nytt underlag"
        } else {
            percentageText = "—"
        }

        return HStack(spacing: 13) {
            Image(systemName: difference == 0 ? "equal.circle.fill" : (isAhead ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill"))
                .font(.system(size: 25))
                .foregroundStyle(isAhead ? SteppitTheme.amber : SteppitTheme.mutedText)
            VStack(alignment: .leading, spacing: 4) {
                Text("Jämfört med igår")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                Text(differenceText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(SteppitTheme.mutedText)
            }
            Spacer()
            Text(percentageText)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(isAhead ? SteppitTheme.amber : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(16)
        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 19))
        .overlay { RoundedRectangle(cornerRadius: 19).stroke(SteppitTheme.hairline, lineWidth: 1) }
        .accessibilityElement(children: .combine)
    }

    private var metricsRow: some View {
        HStack(spacing: 10) {
            MetricTile(title: "DISTANS", value: String(format: "%.1f", healthStore.todayDistanceMeters / 1_000), unit: "km", symbol: "location")
            MetricTile(title: "KALORIER", value: "\(Int(healthStore.todayActiveEnergy.rounded()))", unit: "kcal", symbol: "flame")
            MetricTile(title: "AKTIV TID", value: "\(Int(healthStore.todayExerciseMinutes.rounded()))", unit: "min", symbol: "clock")
        }
    }

    private var weekPreview: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 11) {
                Image(systemName: "chart.bar.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(SteppitTheme.amber)
                    .frame(width: 38, height: 38)
                    .background(SteppitTheme.orange.opacity(0.16), in: RoundedRectangle(cornerRadius: 12))
                    .shadow(color: SteppitTheme.orange.opacity(0.25), radius: 10)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Veckoöversikt")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("\(Int(healthStore.week.reduce(0) { $0 + $1.steps }).formatted()) steg · Snitt \(Int((healthStore.week.reduce(0) { $0 + $1.steps } / Double(max(healthStore.week.count, 1))).rounded()).formatted())/dag")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(SteppitTheme.mutedText)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.65))
            }
            if healthStore.week.isEmpty {
                ProgressView().tint(SteppitTheme.amber).frame(maxWidth: .infinity).padding(.vertical, 24)
            } else {
                let maximum = max(healthStore.week.map(\.steps).max() ?? 1, 1)
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(healthStore.week) { day in
                        VStack(spacing: 7) {
                            RoundedRectangle(cornerRadius: 5)
                                .fill(Calendar.current.isDateInToday(day.date) ? AnyShapeStyle(SteppitTheme.warmGradient) : AnyShapeStyle(LinearGradient(colors: [SteppitTheme.orange.opacity(0.78), SteppitTheme.amber.opacity(0.42)], startPoint: .top, endPoint: .bottom)))
                                .frame(height: max(7, CGFloat(day.steps / maximum) * 72))
                                .shadow(color: Calendar.current.isDateInToday(day.date) ? SteppitTheme.orange.opacity(0.35) : .clear, radius: 8)
                            Text(day.date.formatted(.dateTime.weekday(.narrow)))
                                .font(.system(size: 10, weight: .medium)).foregroundStyle(SteppitTheme.mutedText)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(day.date.formatted(date: .abbreviated, time: .omitted)), \(Int(day.steps)) steg")
                    }
                }
            }
        }
        .padding(15)
        .background(.ultraThinMaterial.opacity(0.72), in: RoundedRectangle(cornerRadius: 22))
        .background(Color(red: 0.13, green: 0.055, blue: 0.025).opacity(0.72), in: RoundedRectangle(cornerRadius: 22))
        .overlay { RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.12), lineWidth: 1) }
    }
}

private struct EnergyWave: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height * 0.62))
        path.addCurve(
            to: CGPoint(x: rect.width * 0.52, y: rect.height * 0.54),
            control1: CGPoint(x: rect.width * 0.18, y: rect.height * 0.02),
            control2: CGPoint(x: rect.width * 0.31, y: rect.height * 1.08)
        )
        path.addCurve(
            to: CGPoint(x: rect.width, y: rect.height * 0.43),
            control1: CGPoint(x: rect.width * 0.72, y: rect.height * 0.05),
            control2: CGPoint(x: rect.width * 0.84, y: rect.height * 0.90)
        )
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

private struct MetricTile: View {
    let title: String
    let value: String
    let unit: String
    let symbol: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(SteppitTheme.amber)
                .shadow(color: SteppitTheme.orange.opacity(0.5), radius: 8)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Text(unit)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)
            }
            Text(title == "DISTANS" ? "Sträcka" : (title == "KALORIER" ? "Förbränt" : "Aktiv tid"))
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(SteppitTheme.mutedText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .padding(.horizontal, 6)
        .background(.ultraThinMaterial.opacity(0.72), in: RoundedRectangle(cornerRadius: 17))
        .background(Color(red: 0.16, green: 0.065, blue: 0.03).opacity(0.70), in: RoundedRectangle(cornerRadius: 17))
        .overlay { RoundedRectangle(cornerRadius: 17).stroke(.white.opacity(0.12), lineWidth: 1) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(value) \(unit)")
    }
}

struct GoalEditorView: View {
    @EnvironmentObject private var healthStore: StepHealthStore
    @Environment(\.dailyStepGoal) private var dailyStepGoal
    @State private var draftGoal = 8_000

    private var todaySteps: Int {
        Int(healthStore.todaySteps.rounded())
    }

    private var progress: Double {
        guard dailyStepGoal.wrappedValue > 0 else { return 0 }
        return min(Double(todaySteps) / Double(dailyStepGoal.wrappedValue), 1)
    }

    private var remaining: Int {
        max(0, dailyStepGoal.wrappedValue - todaySteps)
    }

    private static let goalBackground: Image? = {
        guard let url = Bundle.main.url(forResource: "SunsetEnergy", withExtension: "jpg"),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        return Image(uiImage: image)
    }()

    // TabView content can extend beneath the status bar on some iPhone layouts.
    // Use the hosting window's actual safe-area inset, as on the dashboard.
    private var windowTopSafeAreaInset: CGFloat {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow })?
            .safeAreaInsets.top ?? 0
    }

    var body: some View {
        ZStack {
            SteppitTheme.background.ignoresSafeArea()
            if let background = Self.goalBackground {
                background
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .overlay {
                        LinearGradient(
                            stops: [
                                .init(color: .black.opacity(0.38), location: 0),
                                .init(color: .black.opacity(0.52), location: 0.48),
                                .init(color: SteppitTheme.background.opacity(0.97), location: 1)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .ignoresSafeArea()
                    }
            }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    pageHeader
                    goalProgressCard
                    goalEditorCard
                    dailyTargetWidget
                    motivationCard
                }
                .padding(.horizontal, 20)
                .padding(.top, max(windowTopSafeAreaInset, 0) + 10)
                .padding(.bottom, 115)
            }
        }
        .onAppear { draftGoal = dailyStepGoal.wrappedValue }
        .onChange(of: dailyStepGoal.wrappedValue) { _, value in draftGoal = value }
        .preferredColorScheme(.dark)
    }

    private var pageHeader: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("DITT DAGLIGA MÅL")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.5)
                        .foregroundStyle(SteppitTheme.amber)
                    Text("Sikta framåt.")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                Spacer()
                Image(systemName: "target")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(SteppitTheme.amber)
                    .frame(width: 54, height: 54)
                    .background(.black.opacity(0.24), in: Circle())
                    .overlay(Circle().stroke(SteppitTheme.amber.opacity(0.35), lineWidth: 1))
            }
            Text("Små steg varje dag blir stora framsteg.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.72))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }

    private var goalProgressCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.13), lineWidth: 13)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        AngularGradient(
                            colors: [SteppitTheme.amber, SteppitTheme.orange, Color(red: 1, green: 0.82, blue: 0.42)],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 13, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .shadow(color: SteppitTheme.orange.opacity(0.65), radius: 12)
                VStack(spacing: 4) {
                    Image(systemName: remaining == 0 ? "checkmark.seal.fill" : "shoeprints.fill")
                        .font(.system(size: 25, weight: .semibold))
                        .foregroundStyle(SteppitTheme.amber)
                    Text("\(Int(progress * 100)) %")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text("AV DAGENS MÅL")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(.white.opacity(0.62))
                }
            }
            .frame(width: 190, height: 190)
            .padding(.top, 5)

            VStack(spacing: 4) {
                Text(remaining == 0 ? "Målet är uppnått!" : remaining.formatted() + " steg kvar")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                Text("\(todaySteps.formatted()) av \(dailyStepGoal.wrappedValue.formatted()) steg")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.72))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .background(.ultraThinMaterial.opacity(0.72), in: RoundedRectangle(cornerRadius: 28))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(.white.opacity(0.16), lineWidth: 1))
        .shadow(color: .black.opacity(0.25), radius: 22, y: 12)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Dagens mål")
        .accessibilityValue("\(todaySteps) av \(dailyStepGoal.wrappedValue) steg, \(Int(progress * 100)) procent. \(remaining) steg kvar.")
    }

    private var goalEditorCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Ditt stegmål")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                    Text("Anpassa nivån efter din vardag")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(SteppitTheme.mutedText)
                }
                Spacer()
                Text(draftGoal.formatted())
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(SteppitTheme.amber)
            }

            HStack(spacing: 12) {
                goalAdjustButton(symbol: "minus", enabled: draftGoal > 1_000) {
                    draftGoal = max(1_000, draftGoal - 500)
                }
                VStack(spacing: 3) {
                    Text("STEG PER DAG")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(1)
                        .foregroundStyle(SteppitTheme.mutedText)
                    Text("500-stegsintervall")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.72))
                }
                .frame(maxWidth: .infinity)
                goalAdjustButton(symbol: "plus", enabled: draftGoal < 30_000) {
                    draftGoal = min(30_000, draftGoal + 500)
                }
            }

            Button {
                dailyStepGoal.wrappedValue = draftGoal
            } label: {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                    Text(draftGoal == dailyStepGoal.wrappedValue ? "Målet är sparat" : "Spara nytt mål")
                    Spacer()
                    if draftGoal != dailyStepGoal.wrappedValue {
                        Image(systemName: "arrow.right")
                    }
                }
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.black.opacity(0.88))
                .padding(.horizontal, 17)
                .padding(.vertical, 14)
                .background(SteppitTheme.warmGradient, in: Capsule())
            }
            .disabled(draftGoal == dailyStepGoal.wrappedValue)
            .opacity(draftGoal == dailyStepGoal.wrappedValue ? 0.65 : 1)
        }
        .padding(18)
        .background(SteppitTheme.surface.opacity(0.92), in: RoundedRectangle(cornerRadius: 23))
        .overlay(RoundedRectangle(cornerRadius: 23).stroke(SteppitTheme.hairline, lineWidth: 1))
    }

    private func goalAdjustButton(symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(enabled ? SteppitTheme.amber : SteppitTheme.mutedText)
                .frame(width: 52, height: 48)
                .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 15))
                .overlay(RoundedRectangle(cornerRadius: 15).stroke(.white.opacity(0.08), lineWidth: 1))
        }
        .disabled(!enabled)
        .accessibilityLabel(symbol == "plus" ? "Öka stegmålet med 500" : "Minska stegmålet med 500")
    }

    private var dailyTargetWidget: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("DAGENS MÅLWIDGET", systemImage: "sparkles")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(SteppitTheme.amber)
                Spacer()
                Text("LIVE")
                    .font(.system(size: 9, weight: .heavy))
                    .tracking(1)
                    .foregroundStyle(SteppitTheme.amber)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(SteppitTheme.amber.opacity(0.12), in: Capsule())
            }
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 17)
                        .fill(SteppitTheme.orange.opacity(0.16))
                        .frame(width: 58, height: 58)
                    Image(systemName: remaining == 0 ? "trophy.fill" : "figure.walk")
                        .font(.system(size: 25, weight: .semibold))
                        .foregroundStyle(SteppitTheme.amber)
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text(remaining == 0 ? "Du klarade det!" : "Nästa delmål")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                    Text(remaining == 0 ? "Dags att njuta av vinsten." : "Nå \(min(remaining, 1_000).formatted()) steg till.")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(SteppitTheme.mutedText)
                }
                Spacer(minLength: 0)
                Text("\(Int(progress * 100))%")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(SteppitTheme.amber)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.10))
                    Capsule()
                        .fill(SteppitTheme.warmGradient)
                        .frame(width: proxy.size.width * progress)
                }
            }
            .frame(height: 8)
            HStack {
                Text("0")
                Spacer()
                Text("\(dailyStepGoal.wrappedValue.formatted()) steg")
            }
            .font(.system(size: 9, weight: .medium, design: .rounded))
            .foregroundStyle(SteppitTheme.mutedText)
        }
        .padding(17)
        .background(.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(SteppitTheme.amber.opacity(0.24), lineWidth: 1))
    }

    private var motivationCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "sun.max.fill")
                .font(.system(size: 21))
                .foregroundStyle(SteppitTheme.amber)
            VStack(alignment: .leading, spacing: 3) {
                Text(remaining == 0 ? "Starkt jobbat!" : "Hitta din rytm")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                Text(remaining == 0 ? "Du har nått dagens stegmål." : "Varje promenad räknas. En bit i taget.")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(SteppitTheme.mutedText)
            }
            Spacer()
        }
        .padding(16)
        .background(SteppitTheme.surface.opacity(0.88), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(SteppitTheme.hairline, lineWidth: 1))
    }
}

struct HistoryView: View {
    @EnvironmentObject private var healthStore: StepHealthStore
    @Environment(\.dailyStepGoal) private var dailyStepGoal

    private var averageSteps: Int {
        guard !healthStore.history.isEmpty else { return 0 }
        let total = healthStore.history.reduce(0) { $0 + $1.steps }
        return Int((total / Double(healthStore.history.count)).rounded())
    }

    private var bestDay: DailyStepTotal? {
        // Exclude today's incomplete total so it cannot appear as the period's
        // best day before the day has finished.
        completedHistory
            .filter { $0.steps > 0 }
            .max { $0.steps < $1.steps }
    }

    private var periodTotalSteps: Int {
        Int(healthStore.history.reduce(0) { $0 + $1.steps }.rounded())
    }

    private var recordedDays: Int {
        healthStore.history.filter { $0.steps > 0 }.count
    }

    private var weekdayAverages: [(label: String, average: Double)] {
        let calendar = Calendar.current
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let mondayFirstWeekdays = [2, 3, 4, 5, 6, 7, 1]
        return mondayFirstWeekdays.map { weekday in
            // Compare completed days only; today's partial count would
            // otherwise make its weekday average artificially low.
            let values = completedHistory.filter {
                calendar.component(.weekday, from: $0.date) == weekday
            }
            let average = values.isEmpty ? 0 : values.reduce(0) { $0 + $1.steps } / Double(values.count)
            let label = symbols.indices.contains(weekday - 1) ? symbols[weekday - 1] : "?"
            return (label, average)
        }
    }

    private var halfPeriodComparison: (first: Double, second: Double, difference: Double, percent: Int)? {
        // Exclude today's incomplete total and compare two equal seven-day periods.
        guard healthStore.history.count >= 15 else { return nil }
        let completedDays = Array(healthStore.history.dropLast())
        let firstWeek = completedDays.suffix(14).prefix(7)
        let secondWeek = completedDays.suffix(7)
        guard firstWeek.count == 7, secondWeek.count == 7 else { return nil }
        let firstAverage = firstWeek.reduce(0) { $0 + $1.steps } / 7
        let secondAverage = secondWeek.reduce(0) { $0 + $1.steps } / 7
        let difference = secondAverage - firstAverage
        let percent = firstAverage > 0 ? Int((difference / firstAverage * 100).rounded()) : 0
        return (firstAverage, secondAverage, difference, percent)
    }


    // Goal statistics use completed days only. Today's partial count must not
    // lower the goal rate or prematurely break a consecutive-day streak.
    private var completedHistory: [DailyStepTotal] {
        let today = Calendar.current.startOfDay(for: Date())
        return healthStore.history.filter { $0.date < today }
    }

    private var goalDays: Int {
        completedHistory.filter { $0.steps >= Double(dailyStepGoal.wrappedValue) }.count
    }

    private var goalRate: Int {
        guard !completedHistory.isEmpty else { return 0 }
        return Int((Double(goalDays) / Double(completedHistory.count) * 100).rounded())
    }

    private var longestGoalStreak: Int {
        var longest = 0
        var current = 0
        for day in completedHistory {
            if day.steps >= Double(dailyStepGoal.wrappedValue) {
                current += 1
                longest = max(longest, current)
            } else {
                current = 0
            }
        }
        return longest
    }

    private var rollingTrend: (recentAverage: Double, previousAverage: Double, difference: Double, percent: Int)? {
        // Exclude today because its step count is still partial. Compare two
        // complete seven-day periods to avoid a misleading downward trend.
        guard healthStore.history.count >= 15 else { return nil }
        let completedDays = Array(healthStore.history.dropLast())
        let recent = Array(completedDays.suffix(7))
        let previous = Array(completedDays.suffix(14).prefix(7))
        guard recent.count == 7, previous.count == 7 else { return nil }
        let recentAverage = recent.reduce(0) { $0 + $1.steps } / 7
        let previousAverage = previous.reduce(0) { $0 + $1.steps } / 7
        let difference = recentAverage - previousAverage
        let percent = previousAverage > 0
            ? Int(((difference / previousAverage) * 100).rounded())
            : 0
        return (recentAverage, previousAverage, difference, percent)
    }

    private var weekComparison: (current: Double, previous: Double, elapsedDays: Int)? {
        let calendar = Calendar.current
        let now = Date()
        guard let currentInterval = calendar.dateInterval(of: .weekOfYear, for: now),
              let previousStart = calendar.date(byAdding: .day, value: -7, to: currentInterval.start) else {
            return nil
        }
        let currentStart = currentInterval.start
        let today = calendar.startOfDay(for: now)
        // Compare only complete days so today's partial count cannot distort the result.
        let elapsedDays = calendar.dateComponents([.day], from: currentStart, to: today).day ?? 0
        guard elapsedDays > 0,
              let previousEnd = calendar.date(byAdding: .day, value: elapsedDays, to: previousStart) else {
            return nil
        }

        let currentValues = healthStore.history.filter {
            $0.date >= currentStart && $0.date < today
        }
        let previousValues = healthStore.history.filter {
            $0.date >= previousStart && $0.date < previousEnd
        }
        guard currentValues.count == elapsedDays, previousValues.count == elapsedDays else { return nil }
        let currentTotal = currentValues.reduce(0) { $0 + $1.steps }
        let previousTotal = previousValues.reduce(0) { $0 + $1.steps }
        return (currentTotal, previousTotal, elapsedDays)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Senaste 30 dagarna")
                        .font(.title2.bold())
                        .foregroundStyle(.white)

                    if !healthStore.history.isEmpty && recordedDays == 0 {
                        VStack(alignment: .leading, spacing: 7) {
                            Label("Inga steg registrerade i perioden", systemImage: "info.circle")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(SteppitTheme.amber)
                            Text("Apple Hälsa har inte lämnat några steg för de senaste 30 dagarna. Det betyder inte säkert att du varit inaktiv. Om du förväntar dig data, kontrollera STEPPITs åtkomst till Steg i Inställningar > Hälsa.")
                                .font(.system(size: 11))
                                .foregroundStyle(SteppitTheme.mutedText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 16))
                        .overlay { RoundedRectangle(cornerRadius: 16).stroke(SteppitTheme.hairline, lineWidth: 1) }
                        .accessibilityElement(children: .combine)
                    }

                    if !healthStore.history.isEmpty {
                        HStack(spacing: 8) {
                            HistoryStatTile(title: "SNITT / DAG", value: averageSteps.formatted(), symbol: "chart.line.uptrend.xyaxis")
                            HistoryStatTile(title: "MÅLDAGAR", value: "\(goalDays) av \(completedHistory.count)", symbol: "target")
                            HistoryStatTile(title: "MÅLUPPFYLLELSE", value: "\(goalRate) %", symbol: "percent")
                        }

                        periodSummaryCard
                        weekdayPatternCard

                        if let halfComparison = halfPeriodComparison {
                            halfPeriodComparisonCard(halfComparison)
                        }

                        if let comparison = weekComparison {
                            weekComparisonCard(comparison)
                        }

                        if let trend = rollingTrend {
                            rollingTrendCard(trend)
                        }

                        historyChart

                        HStack(spacing: 12) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 21))
                                .foregroundStyle(SteppitTheme.amber)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Längsta målsviten")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(SteppitTheme.mutedText)
                                Text("\(longestGoalStreak) dagar i rad")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.white)
                            }
                            Spacer()
                        }
                        .padding(16)
                        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 18))

                        if let bestDay {
                            HStack(spacing: 12) {
                                Image(systemName: "trophy.fill")
                                    .font(.system(size: 21))
                                    .foregroundStyle(SteppitTheme.amber)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Periodens bästa dag")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(SteppitTheme.mutedText)
                                    Text(bestDay.date.formatted(.dateTime.weekday(.wide)) + " · " + Int(bestDay.steps).formatted() + " steg")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(.white)
                                }
                                Spacer()
                            }
                            .padding(16)
                            .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 18))
                        }
                    }

                    ForEach(healthStore.history.reversed()) { day in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(day.date.formatted(.dateTime.weekday(.wide)))
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text(day.date.formatted(date: .abbreviated, time: .omitted))
                                    .font(.caption)
                                    .foregroundStyle(SteppitTheme.mutedText)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                Text(Int(day.steps).formatted() + " steg")
                                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                                    .foregroundStyle(SteppitTheme.amber)
                                if day.steps >= Double(dailyStepGoal.wrappedValue) {
                                    Label("Mål uppnått", systemImage: "checkmark.circle.fill")
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(SteppitTheme.mutedText)
                                }
                            }
                        }
                        .padding(16)
                        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 17))
                    }

                    if healthStore.history.isEmpty {
                        if healthStore.isLoading {
                            VStack(spacing: 12) {
                                ProgressView()
                                    .tint(SteppitTheme.amber)
                                Text("Hämtar historik från Apple Hälsa…")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(SteppitTheme.mutedText)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 36)
                            .accessibilityElement(children: .combine)
                        } else if let error = healthStore.errorMessage {
                            ContentUnavailableView(
                                "Historiken kunde inte hämtas",
                                systemImage: "exclamationmark.triangle",
                                description: Text(error)
                            )
                            .padding(.top, 24)
                        } else {
                            ContentUnavailableView(
                                "Ingen historik ännu",
                                systemImage: "figure.walk",
                                description: Text("När STEPPIT får läsa dina steg från Apple Hälsa visas de här.")
                            )
                            .padding(.top, 24)
                        }
                    }
                }
                .padding(20)
            }
            .background(SteppitTheme.background.ignoresSafeArea())
            .navigationTitle("Historik")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { Task { await healthStore.refreshAll() } } label: {
                        Image(systemName: "arrow.clockwise")
                    }.tint(SteppitTheme.amber)
                }
            }
        }
    }

    private var periodSummaryCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("PERIODENS AKTIVITET")
                .font(.system(size: 11, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(SteppitTheme.mutedText)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(periodTotalSteps.formatted())
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("steg totalt")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(SteppitTheme.mutedText)
            }
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(recordedDays) av 30")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(SteppitTheme.amber)
                    Text("dagar med registrerade steg")
                        .font(.system(size: 10))
                        .foregroundStyle(SteppitTheme.mutedText)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(averageSteps.formatted())
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("steg per kalenderdag")
                        .font(.system(size: 10))
                        .foregroundStyle(SteppitTheme.mutedText)
                }
            }
        }
        .padding(17)
        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 20))
        .overlay { RoundedRectangle(cornerRadius: 20).stroke(SteppitTheme.hairline, lineWidth: 1) }
    }

    private var weekdayPatternCard: some View {
        let maximum = max(weekdayAverages.map(\.average).max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: 13) {
            Text("AKTIVITET PER VECKODAG")
                .font(.system(size: 11, weight: .bold))
                .tracking(0.7)
                .foregroundStyle(SteppitTheme.mutedText)
            HStack(alignment: .bottom, spacing: 9) {
                ForEach(Array(weekdayAverages.enumerated()), id: \.offset) { _, item in
                    VStack(spacing: 7) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(SteppitTheme.warmGradient)
                            .frame(height: max(5, CGFloat(item.average / maximum) * 74))
                        Text(item.label)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(SteppitTheme.mutedText)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(item.label), genomsnitt \(Int(item.average.rounded()).formatted()) steg")
                }
            }
            HStack {
                Text("Högst snitt")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(SteppitTheme.mutedText)
                Spacer()
                if weekdayAverages.contains(where: { $0.average > 0 }),
                   let best = weekdayAverages.max(by: { $0.average < $1.average }) {
                    Text("\(best.label) · \(Int(best.average.rounded()).formatted()) steg/dag")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(SteppitTheme.amber)
                } else {
                    Text("Inväntar registrerade steg")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(SteppitTheme.mutedText)
                }
            }
            Text("Genomsnittet räknas på de senaste 30 kalenderdagarna, inklusive dagar utan registrerade steg.")
                .font(.system(size: 10))
                .foregroundStyle(SteppitTheme.mutedText)
        }
        .padding(17)
        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 20))
        .overlay { RoundedRectangle(cornerRadius: 20).stroke(SteppitTheme.hairline, lineWidth: 1) }
    }

    private func halfPeriodComparisonCard(_ comparison: (first: Double, second: Double, difference: Double, percent: Int)) -> some View {
        let improved = comparison.difference > 0
        let percentText = comparison.first > 0
            ? (comparison.percent > 0 ? "+" : "") + "\(comparison.percent) %"
            : "Nytt underlag"
        return VStack(alignment: .leading, spacing: 12) {
            Text("FÖRSTA VECKAN MOT SENASTE VECKAN")
                .font(.system(size: 11, weight: .bold))
                .tracking(0.7)
                .foregroundStyle(SteppitTheme.mutedText)
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Tidigare 7 dagar")
                        .font(.system(size: 10))
                        .foregroundStyle(SteppitTheme.mutedText)
                    Text(Int(comparison.first.rounded()).formatted())
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("steg/dag")
                        .font(.system(size: 10))
                        .foregroundStyle(SteppitTheme.mutedText)
                }
                Spacer()
                Image(systemName: comparison.difference == 0 ? "equal" : (improved ? "arrow.right" : "arrow.left"))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(SteppitTheme.amber)
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Senaste 7 dagar")
                        .font(.system(size: 10))
                        .foregroundStyle(SteppitTheme.mutedText)
                    Text(Int(comparison.second.rounded()).formatted())
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("steg/dag")
                        .font(.system(size: 10))
                        .foregroundStyle(SteppitTheme.mutedText)
                }
            }
            HStack {
                Text(comparison.difference == 0 ? "Oförändrat" : (improved ? "Ökning" : "Minskning"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(SteppitTheme.mutedText)
                Spacer()
                Text(percentText)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(improved ? SteppitTheme.amber : .white)
            }
            Text("Jämförelsen visar genomsnittliga steg per dag i två perioder med sju hela dagar. Dagens ofullständiga data räknas inte med.")
                .font(.system(size: 10))
                .foregroundStyle(SteppitTheme.mutedText)
        }
        .padding(17)
        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 20))
        .overlay { RoundedRectangle(cornerRadius: 20).stroke(SteppitTheme.hairline, lineWidth: 1) }
    }

    private func rollingTrendCard(_ trend: (recentAverage: Double, previousAverage: Double, difference: Double, percent: Int)) -> some View {
        let improving = trend.difference > 0
        let changeText = Int(abs(trend.difference)).formatted() + " steg/dag"
        let percentText = trend.previousAverage > 0
            ? (trend.percent > 0 ? "+" : "") + "\(trend.percent) %"
            : "Nytt underlag"

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("UTVECKLING")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(SteppitTheme.mutedText)
                Spacer()
                Label(trend.difference == 0 ? "Oförändrat" : (improving ? "Uppåt" : "Nedåt"), systemImage: trend.difference == 0 ? "equal" : (improving ? "arrow.up.right" : "arrow.down.right"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(improving ? SteppitTheme.amber : SteppitTheme.mutedText)
            }
            Text("Senaste 7 hela dagarna jämfört med de 7 föregående")
                .font(.system(size: 12))
                .foregroundStyle(SteppitTheme.mutedText)
            HStack(alignment: .firstTextBaseline) {
                Text(Int(trend.recentAverage.rounded()).formatted())
                    .font(.system(size: 25, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("steg/dag")
                    .font(.system(size: 11))
                    .foregroundStyle(SteppitTheme.mutedText)
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text(percentText)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(improving ? SteppitTheme.amber : .white)
                    Text(changeText)
                        .font(.system(size: 10))
                        .foregroundStyle(SteppitTheme.mutedText)
                }
            }
            HStack(spacing: 8) {
                Text("Föregående")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(SteppitTheme.mutedText)
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.07))
                        Capsule()
                            .fill(SteppitTheme.warmGradient)
                            .frame(width: geometry.size.width * min(trend.recentAverage / max(max(trend.previousAverage, trend.recentAverage), 1), 1))
                    }
                }
                .frame(height: 7)
                Text(Int(trend.previousAverage.rounded()).formatted())
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
        .padding(16)
        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).stroke(SteppitTheme.hairline, lineWidth: 1) }
    }

    private var historyChart: some View {
        let maximum = max(healthStore.history.map(\.steps).max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: 12) {
            Text("STEG PER DAG")
                .font(.system(size: 11, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(SteppitTheme.mutedText)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(healthStore.history) { day in
                        VStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(day.steps >= Double(dailyStepGoal.wrappedValue)
                                      ? AnyShapeStyle(SteppitTheme.warmGradient)
                                      : AnyShapeStyle(SteppitTheme.amber.opacity(0.32)))
                                .frame(width: 7, height: max(4, CGFloat(day.steps / maximum) * 76))
                            Text(day.date.formatted(.dateTime.day()))
                                .font(.system(size: 8, weight: .medium))
                                .foregroundStyle(SteppitTheme.mutedText)
                        }
                        .frame(width: 10)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(day.date.formatted(date: .abbreviated, time: .omitted)), \(Int(day.steps)) steg")
                    }
                }
                .frame(height: 100, alignment: .bottom)
            }

            Text("0 steg betyder inga steg registrerade i Apple Hälsa den dagen.")
                .font(.system(size: 10, weight: .regular))
                .foregroundStyle(SteppitTheme.mutedText)
            HStack(spacing: 12) {
                Label("Mål uppnått", systemImage: "circle.fill")
                    .foregroundStyle(SteppitTheme.amber)
                Label("Under mål", systemImage: "circle.fill")
                    .foregroundStyle(SteppitTheme.mutedText)
            }
            .font(.system(size: 9, weight: .medium))
        }
        .padding(16)
        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).stroke(SteppitTheme.hairline, lineWidth: 1) }
    }

    private func weekComparisonCard(_ comparison: (current: Double, previous: Double, elapsedDays: Int)) -> some View {
        let difference = comparison.current - comparison.previous
        let isAhead = difference >= 0
        let differenceText = difference == 0
            ? "Oförändrat"
            : Int(abs(difference)).formatted() + (isAhead ? " fler steg" : " färre steg")
        let percentage: String
        if comparison.previous > 0 {
            let value = Int(((difference / comparison.previous) * 100).rounded())
            percentage = (value > 0 ? "+" : "") + "\(value) %"
        } else {
            percentage = "Nytt underlag"
        }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("VECKAN HITTILLS")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(SteppitTheme.mutedText)
                Spacer()
                Text("\(comparison.elapsedDays) hela dagar")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(SteppitTheme.mutedText)
            }
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Denna vecka")
                        .font(.caption)
                        .foregroundStyle(SteppitTheme.mutedText)
                    Text(Int(comparison.current).formatted())
                        .font(.system(size: 23, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Samma dagar förra veckan")
                        .font(.caption)
                        .foregroundStyle(SteppitTheme.mutedText)
                    Text(Int(comparison.previous).formatted())
                        .font(.system(size: 23, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.75))
                }
            }
            HStack {
                Image(systemName: isAhead ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                    .foregroundStyle(isAhead ? SteppitTheme.amber : SteppitTheme.mutedText)
                Text(differenceText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text(percentage)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(isAhead ? SteppitTheme.amber : .white)
            }
        }
        .padding(17)
        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 20))
        .overlay { RoundedRectangle(cornerRadius: 20).stroke(SteppitTheme.hairline, lineWidth: 1) }
    }
}

private struct HistoryStatTile: View {
    let title: String
    let value: String
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(SteppitTheme.amber)
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.system(size: 9, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(SteppitTheme.mutedText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).stroke(SteppitTheme.hairline, lineWidth: 1) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }
}
