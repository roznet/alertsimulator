import SwiftUI

/// Alerts from time to time, while another app is in front
struct TimerView: View {
    @ObservedObject var alertViewModel: AlertViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var errors: [AlertViewModel.FlightValidationError] = []

    var body: some View {
        NavigationStack {
            Form {
                if alertViewModel.flightIsRunning {
                    Section {
                        LabeledContent("An alert about every", value: "\(alertViewModel.selectedIntervalMinutes) min")
                        LabeledContent("Until", value: alertViewModel.flight.end.formatted(date: .omitted, time: .shortened))
                        Button("Stop alerts", role: .destructive) {
                            alertViewModel.stopFlight()
                            dismiss()
                        }
                    }
                } else {
                    Section("An alert about every") {
                        presets($alertViewModel.selectedIntervalMinutes, [5, 10, 15, 20, 30])
                        Stepper("\(alertViewModel.selectedIntervalMinutes) min", value: $alertViewModel.selectedIntervalMinutes, in: 1...60)
                    }
                    Section("For") {
                        presets($alertViewModel.durationMinutes, [30, 60, 90, 120, 180])
                        Stepper(Self.text(alertViewModel.durationMinutes), value: $alertViewModel.durationMinutes, in: 5...600, step: 5)
                    }
                    Section {
                        Button {
                            start()
                        } label: {
                            Text("Start alerts").bold().frame(maxWidth: .infinity)
                        }
                        ForEach(errors, id: \.self) { error in
                            Text(error.rawValue).foregroundStyle(.red)
                        }
                        if errors.contains(.notificationsNotAuthorized) {
                            Button("Open Settings") { alertViewModel.openNotificationSettings() }
                        }
                    } footer: {
                        Text("Alerts come as notifications while you use another app. To keep each one on screen until you tap it, set Banner Style to Persistent in Settings, Notifications, Alert Simulator.")
                    }
                }
            }
            .navigationTitle("Timer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func presets(_ selection: Binding<Int>, _ values: [Int]) -> some View {
        Picker("Presets", selection: selection) {
            ForEach(values, id: \.self) { Text(Self.text($0)).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    static func text(_ minutes: Int) -> String {
        let (hours, rest) = (minutes / 60, minutes % 60)
        if hours == 0 { return "\(rest) min" }
        return rest == 0 ? "\(hours) h" : String(format: "%d h %02d", hours, rest)
    }

    private func start() {
        Task {
            errors = await alertViewModel.validateFlightParameters()
            if errors.isEmpty {
                alertViewModel.startFlight()
                dismiss()
            }
        }
    }
}
