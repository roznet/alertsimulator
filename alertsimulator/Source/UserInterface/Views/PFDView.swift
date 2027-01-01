import SwiftUI

/// The display: instruments, CAS window, Alerts window, and over them the window of a situation or quiz. See `designs/cas-screen.md`.
struct PFDView: View {
    @ObservedObject var alertViewModel: AlertViewModel

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let full = PFDLayout.isFull(size)
            ZStack(alignment: .topLeading) {
                PFDBackground()
                status
                if let alert = alertViewModel.currentAlert, let level = alert.level {
                    CASWindow(message: alert.trimmedMessage, level: level, flashing: !alertViewModel.acknowledged,
                              fontSize: full ? min(max(20, size.width * 0.031), 32) : 26)
                        .frame(width: full ? size.width * 0.29 : min(size.width * 0.64, 290))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .offset(y: size.height * (size.height > 380 ? 0.46 : 0.2))
                }
                if alertViewModel.alertsWindowOpen {
                    AlertsWindow(lines: alertViewModel.currentAlert?.alertsWindowLines ?? [])
                        .frame(width: full ? size.width * 0.4 : min(size.width - 20, 480),
                               height: size.height * (size.height > 380 ? 0.33 : 0.5))
                        .padding(10)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                }
                if let alert = alertViewModel.currentAlert, let exercise = alert.exercise {
                    ExerciseWindow(alert: alert, exercise: exercise)
                        .frame(maxWidth: 560)
                        .padding(.horizontal, 16)
                        .padding(.top, 44)
                        .padding(.bottom, 12)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .clipped()
    }

    private var status: some View {
        HStack {
            Text(alertViewModel.selectedAircraftName)
            Spacer()
            // How many, never when: alerts should be a surprise
            Text(alertViewModel.flightIsRunning ? "Alerts on, \(alertViewModel.hasPendingNotification) to come" : "Alerts off")
        }
        .font(.subheadline)
        .lineLimit(1)
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(PFDStyle.window.opacity(0.72))
    }
}

private struct CASWindow: View {
    let message: String
    let level: CASLevel
    let flashing: Bool
    let fontSize: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.5, paused: !flashing || reduceMotion)) { timeline in
            let second = timeline.date.timeIntervalSinceReferenceDate
            let inverted = flashing && (reduceMotion || second.truncatingRemainder(dividingBy: 1) < 0.5)
            Text(message)
                .font(.system(size: fontSize, weight: .semibold))
                .fontWidth(.condensed)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(inverted ? PFDStyle.ink(level) : PFDStyle.color(level))
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(inverted ? PFDStyle.color(level) : PFDStyle.window)
        }
        .accessibilityLabel("\(level.rawValue): \(message)")
        .accessibilityIdentifier("casMessage")
    }
}

private struct AlertsWindow: View {
    let lines: [String]

    var body: some View {
        VStack(spacing: 0) {
            Text("Alerts")
                .font(.headline.weight(.medium))
                .foregroundStyle(PFDStyle.cyan)
                .padding(.vertical, 4)
            Rectangle().fill(PFDStyle.frame).frame(height: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if lines.isEmpty {
                        Text("No alerts").padding(.vertical, 10)
                    }
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        Text(line).padding(.vertical, 10)
                        Rectangle().fill(Color(white: 0.4)).frame(height: 1)
                    }
                }
                .font(.title3)
                .fontWidth(.condensed)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
            }
        }
        .background(PFDStyle.window.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(PFDStyle.frame, lineWidth: 2))
    }
}
