import DualNBackCore
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var game: GameEngine
    @Environment(\.scenePhase) private var scenePhase
    @State private var showHelp = false
    @State private var showSettings = false
    @State private var showStatistics = false
    @AppStorage("showLiveStatusText") private var showLiveStatusText = true
    @AppStorage("atAppOpenResumeLastLevel") private var atAppOpenResumeLastLevel = true
    @AppStorage("atAppOpenStartLevel") private var atAppOpenStartLevel = 2
    @AppStorage("highlightColorRed") private var highlightRed = 0.98
    @AppStorage("highlightColorGreen") private var highlightGreen = 0.62
    @AppStorage("highlightColorBlue") private var highlightBlue = 0.33
    @AppStorage("randomColorEnabled") private var randomColorEnabled = false
    @AppStorage("distractionFreeRuns") private var distractionFreeRuns = true
    @State private var appliedStartupLevel = false
    @State private var visualTapFlash = false
    @State private var audioTapFlash = false
    @State private var visualTapToken = 0
    @State private var audioTapToken = 0

    @State private var haptic = UIImpactFeedbackGenerator(style: .medium)
    private let presetColorsRGB: [(Double, Double, Double)] = [
        (0.98, 0.62, 0.33),
        (0.37, 0.70, 0.94),
        (0.42, 0.78, 0.61),
        (0.96, 0.78, 0.42),
        (0.79, 0.64, 0.96),
        (0.95, 0.49, 0.57),
    ]

    private var sessionActive: Bool {
        game.isRunning || game.isPreparingStart
    }

    private var hideSystemChrome: Bool {
        distractionFreeRuns && sessionActive
    }

    private var highlightColor: Color {
        Color(red: highlightRed, green: highlightGreen, blue: highlightBlue)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                nLevelRow

                GameGridView(
                    currentDisplayIndex: game.currentDisplayIndex,
                    highlightColor: highlightColor
                )
                .overlay {
                    if let value = game.countdownValue {
                        ZStack {
                            RoundedRectangle(cornerRadius: 16)
                                .fill(.black.opacity(0.5))
                            Text("\(value)")
                                .font(.system(size: 80, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .padding(.horizontal, 8)

                controlRow

                matchButtons

                if showLiveStatusText && !game.statusText.isEmpty {
                    Text(game.statusText)
                        .font(.callout)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal)
                }

                if game.didCompleteSession && !game.isRunning && !game.isPreparingStart {
                    scoreBreakdown
                }
            }
            .padding(.vertical, 16)
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Stats") { showStatistics = true }
                    .disabled(sessionActive)
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Help") { showHelp = true }
                    .disabled(sessionActive)
                Button("Settings") { showSettings = true }
                    .disabled(sessionActive)
            }
        }
        .statusBarHidden(hideSystemChrome)
        .persistentSystemOverlays(hideSystemChrome ? .hidden : .automatic)
        .sheet(isPresented: $showHelp) {
            HelpView()
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(
                highlightRed: $highlightRed,
                highlightGreen: $highlightGreen,
                highlightBlue: $highlightBlue,
                randomColorEnabled: $randomColorEnabled,
                showLiveStatusText: $showLiveStatusText,
                distractionFreeRuns: $distractionFreeRuns,
                atAppOpenResumeLastLevel: $atAppOpenResumeLastLevel,
                atAppOpenStartLevel: $atAppOpenStartLevel
            )
        }
        .sheet(isPresented: $showStatistics) {
            StatisticsView()
        }
        .sheet(isPresented: $game.showResultPopup) {
            resultPopup
        }
        .onAppear {
            applyStartupLevelIfNeeded()
            haptic.prepare()
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase != .active {
                game.handleAppBecameInactive()
            }
        }
        .onChange(of: sessionActive) { active in
            // A run lasts over a minute; auto-lock would end it partway through.
            UIApplication.shared.isIdleTimerDisabled = active
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    // MARK: - Subviews

    private var nLevelRow: some View {
        HStack {
            Text("Trials: \(game.totalTrials)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Stepper("N: \(game.nLevel)", value: $game.nLevel, in: GameLimits.nLevelRange)
                .fixedSize()
                .disabled(game.isRunning || game.isPreparingStart)
        }
        .padding(.horizontal)
    }

    private var controlRow: some View {
        HStack(spacing: 16) {
            Button {
                if randomColorEnabled, let pick = presetColorsRGB.randomElement() {
                    highlightRed = pick.0
                    highlightGreen = pick.1
                    highlightBlue = pick.2
                }
                game.start()
            } label: {
                Text(game.isRunning || game.isPreparingStart ? "Running…" : "Start")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(game.isRunning || game.isPreparingStart)

            Button {
                game.stop()
            } label: {
                Text("Stop")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(!game.isRunning && !game.isPreparingStart)
        }
        .padding(.horizontal)
    }

    private var matchButtons: some View {
        HStack(spacing: 12) {
            Button {
                haptic.impactOccurred()
                haptic.prepare()
                flashVisualTap()
                game.registerPositionAction()
            } label: {
                VStack(spacing: 6) {
                    Image(systemName: "square.grid.3x3.fill")
                        .font(.title2)
                    Text("Visual Match")
                        .font(.subheadline.bold())
                }
                .frame(maxWidth: .infinity)
                .frame(height: 80)
            }
            .buttonStyle(MatchButtonStyle(isFlashing: visualTapFlash))
            .disabled(!game.buttonsAvailable)

            Button {
                haptic.impactOccurred()
                haptic.prepare()
                flashAudioTap()
                game.registerAudioAction()
            } label: {
                VStack(spacing: 6) {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.title2)
                    Text("Auditory Match")
                        .font(.subheadline.bold())
                }
                .frame(maxWidth: .infinity)
                .frame(height: 80)
            }
            .buttonStyle(MatchButtonStyle(isFlashing: audioTapFlash))
            .disabled(!game.buttonsAvailable)
        }
        .padding(.horizontal)
    }

    private var scoreBreakdown: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Visual  TP:\(game.posHits)  Miss:\(game.posMisses)  FP:\(game.posFalse)")
            Text("Audio   TP:\(game.audHits)  Miss:\(game.audMisses)  FP:\(game.audFalse)")
        }
        .font(.system(.footnote, design: .monospaced))
        .padding(.horizontal)
    }

    private var resultPopup: some View {
        VStack(spacing: 24) {
            Text("Session Complete")
                .font(.title.bold())
            Text(game.resultSummaryText)
                .font(.body)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Button("Close") {
                game.showResultPopup = false
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(28)
        .presentationDetents([.medium])
    }

    // MARK: - Helpers

    // Every tap flashes the same color for the same time, whether or not the
    // answer was right and whether or not the engine accepted the tap.
    private func flashVisualTap() {
        visualTapToken += 1
        let token = visualTapToken
        visualTapFlash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + MatchButtonStyle.flashDuration) {
            if visualTapToken == token { visualTapFlash = false }
        }
    }

    private func flashAudioTap() {
        audioTapToken += 1
        let token = audioTapToken
        audioTapFlash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + MatchButtonStyle.flashDuration) {
            if audioTapToken == token { audioTapFlash = false }
        }
    }

    private func applyStartupLevelIfNeeded() {
        guard !appliedStartupLevel else { return }
        appliedStartupLevel = true
        if atAppOpenResumeLastLevel {
            // Derive from the most recent session's end N-level so clipboard sync is reflected.
            // Falls back to the default (2) if no sessions exist.
            if let lastSession = game.statisticsHistory.last {
                game.nLevel = clampLevel(lastSession.endN)
            }
        } else {
            game.nLevel = clampLevel(atAppOpenStartLevel)
        }
    }

    private func clampLevel(_ value: Int) -> Int {
        GameLimits.clampedNLevel(value)
    }
}

/// Match button with one fixed tap color. The system button styles dim the
/// button while a finger is down, so a long press looked different from a
/// quick tap; this style shows the same color for both.
struct MatchButtonStyle: ButtonStyle {
    static let flashDuration: TimeInterval = 0.15
    static let tapColor = Color.orange

    let isFlashing: Bool
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let highlighted = isEnabled && (configuration.isPressed || isFlashing)
        return configuration.label
            .foregroundStyle(isEnabled ? Color.white : Color.secondary)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(fillColor(highlighted: highlighted))
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .transaction { $0.animation = nil }
    }

    private func fillColor(highlighted: Bool) -> Color {
        if !isEnabled { return Color.gray.opacity(0.25) }
        return highlighted ? Self.tapColor : Color.accentColor
    }
}
