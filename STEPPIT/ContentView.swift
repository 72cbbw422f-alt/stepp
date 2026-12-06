import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var healthStore: StepHealthStore
    @Environment(\.dailyStepGoal) private var dailyStepGoal
    @State private var selectedTab = 0
    @State private var showingGoalEditor = false

    private var progress: Double {
        guard dailyStepGoal.wrappedValue > 0 else { return 0 }
        return min(healthStore.todaySteps / Double(dailyStepGoal.wrappedValue), 1)
    }

    var body: some View {
        ZStack {
            SteppitTheme.background.ignoresSafeArea()

            TabView(selection: $selectedTab) {
                dashboard
                    .tag(0)
                    .tabItem { Label("Idag", systemImage: "figure.walk") }

                HistoryView()
                    .environmentObject(healthStore)
                    .tag(1)
                    .tabItem { Label("Historik", systemImage: "chart.bar.xaxis") }

                goalView
                    .tag(2)
                    .tabItem { Label("Mål", systemImage: "target") }
            }
            .tint(SteppitTheme.amber)
        }
        .task {
            if !healthStore.authorizationRequested {
                await healthStore.requestAccessAndRefresh()
            } else {
                await healthStore.refreshToday()
            }
        }
        .preferredColorScheme(.dark)
    }

    private var dashboard: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    header
                    progressCard
                    metricsRow
                    weekPreview
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(SteppitTheme.background)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var header: some View {
        HStack {
            HStack(spacing: 9) {
                Image(systemName: "figure.walk")
                    .font(.system(size: 23, weight: .bold))
                    .foregroundStyle(SteppitTheme.warmGradient)
                Text("steppit")
                    .font(.system(size: 27, weight: .bold, design: .rounded))
                    .tracking(-0.8)
                    .foregroundStyle(.white)
            }
            Spacer()
            Button {
                showingGoalEditor = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(11)
                    .background(.white.opacity(0.07), in: Circle())
            }
            .accessibilityLabel("Inställningar för stegmål")
            .sheet(isPresented: $showingGoalEditor) {
                GoalEditorView()
                    .presentationDetents([.medium])
            }
        }
    }

    private var progressCard: some View {
        VStack(spacing: 13) {
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.07), lineWidth: 17)

                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        SteppitTheme.warmGradient,
                        style: StrokeStyle(lineWidth: 17, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .shadow(color: SteppitTheme.orange.opacity(0.38), radius: 15)

                VStack(spacing: 5) {
                    Image(systemName: "figure.walk")
                        .font(.system(size: 25, weight: .semibold))
                        .foregroundStyle(SteppitTheme.amber)
                    Text(healthStore.todaySteps.formatted(.number.precision(.fractionLength(0))))
                        .font(.system(size: 43, weight: .bold, design: .rounded))
                        .contentTransition(.numericText())
                        .minimumScaleFactor(0.65)
                        .lineLimit(1)
                        .foregroundStyle(.white)
                    Text("AV \(dailyStepGoal.wrappedValue.formatted()) STEG")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(SteppitTheme.mutedText)
                    Text("\(Int(progress * 100)) %")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(SteppitTheme.amber)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 6)
                        .background(SteppitTheme.amber.opacity(0.12), in: Capsule())
                        .padding(.top, 3)
                }
                .padding(28)
            }
            .frame(height: 270)
            .padding(.vertical, 8)

            Text(healthStore.todaySteps >= Double(dailyStepGoal.wrappedValue)
                 ? "Dagens mål uppnått. Snyggt jobbat!"
                 : "Varje steg räknas. Fortsätt i din takt.")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(SteppitTheme.mutedText)
        }
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [SteppitTheme.orange.opacity(0.13), .clear],
                        center: .top,
                        startRadius: 10,
                        endRadius: 290
                    )
                )
                .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 30))
                .overlay {
                    RoundedRectangle(cornerRadius: 30)
                        .stroke(.white.opacity(0.07), lineWidth: 1)
                }
        }
    }

    private var metricsRow: some View {
        HStack(spacing: 10) {
            MetricTile(title: "DISTANS", value: "—", unit: "km", symbol: "location")
            MetricTile(title: "KALORIER", value: "—", unit: "kcal", symbol: "flame")
            MetricTile(title: "AKTIV TID", value: "—", unit: "min", symbol: "clock")
        }
    }

    private var weekPreview: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Text("Den här veckan")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text("Mer statistik")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(SteppitTheme.amber)
            }
            HStack(alignment: .bottom, spacing: 12) {
                ForEach(Array(["M", "T", "O", "T", "F", "L", "S"].enumerated()), id: \.offset) { index, day in
                    VStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 5)
                            .fill(SteppitTheme.warmGradient.opacity(index == 6 ? 1 : 0.55))
                            .frame(height: index == 6 ? 78 : 28 + CGFloat((index * 13) % 42))
                        Text(day)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(SteppitTheme.mutedText)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text("Veckografen fylls med dina HealthKit-data när historikvyn kopplas in.")
                .font(.system(size: 11))
                .foregroundStyle(SteppitTheme.mutedText)
        }
        .padding(18)
        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 24))
        .overlay {
            RoundedRectangle(cornerRadius: 24).stroke(SteppitTheme.hairline, lineWidth: 1)
        }
    }

    private var goalView: some View {
        GoalEditorView()
    }
}

private struct MetricTile: View {
    let title: String
    let value: String
    let unit: String
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(SteppitTheme.amber)
            Text(value)
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(unit)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(SteppitTheme.mutedText)
            Text(title)
                .font(.system(size: 9, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(SteppitTheme.mutedText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(SteppitTheme.surface, in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20).stroke(SteppitTheme.hairline, lineWidth: 1)
        }
    }
}

struct GoalEditorView: View {
    @Environment(\.dailyStepGoal) private var dailyStepGoal
    @Environment(\.dismiss) private var dismiss
    @State private var draftGoal = 10_000

    var body: some View {
        NavigationStack {
            Form {
                Section("Ditt dagliga mål") {
                    Stepper(value: $draftGoal, in: 1_000...30_000, step: 500) {
                        Text(draftGoal.formatted() + " steg")
                            .font(.title3.weight(.semibold))
                    }
                }
                Section {
                    Text("Välj ett mål som passar din vardag. Du kan ändra det när som helst.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Stegmål")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Avbryt") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Spara") {
                        dailyStepGoal.wrappedValue = draftGoal
                        dismiss()
                    }
                }
            }
            .onAppear { draftGoal = dailyStepGoal.wrappedValue }
        }
        .tint(SteppitTheme.amber)
    }
}

struct HistoryView: View {
    @EnvironmentObject private var healthStore: StepHealthStore

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Image(systemName: "chart.bar.xaxis")
                    .font(.system(size: 42))
                    .foregroundStyle(SteppitTheme.amber)
                Text("Din steghistorik")
                    .font(.title2.bold())
                Text("Här kommer dina dagliga steg och veckosammanställningar från Apple Hälsa att visas.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(SteppitTheme.mutedText)
                    .padding(.horizontal, 28)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(SteppitTheme.background)
            .navigationTitle("Historik")
        }
    }
}
