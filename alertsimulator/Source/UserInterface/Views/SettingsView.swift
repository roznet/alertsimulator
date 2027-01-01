import SwiftUI

struct SettingsView: View {
    @ObservedObject var alertViewModel: AlertViewModel
    @State private var aircraftName: String
    @Environment(\.dismiss) var dismiss
    @State private var alertRepeatThreshold: Double
    @State private var highPriorityMultiplier: Double
    @State private var mediumPriorityMultiplier: Double
    @State private var lowPriorityMultiplier: Double
    @State private var knowledgeQuestionProportion: Double
    @State private var situationProportion: Double
    @State private var showHelp: Bool = false
    
    // Add default values as static constants
    private static let defaultAlertRepeatThreshold: Double = 5
    private static let defaultHighPriorityMultiplier: Double = 10.0
    private static let defaultMediumPriorityMultiplier: Double = 5.0
    private static let defaultLowPriorityMultiplier: Double = 1.0
    private static let defaultKnowledgeQuestionProportion: Double = 0.1
    
    init(alertViewModel: AlertViewModel) {
        self.alertViewModel = alertViewModel
        _aircraftName = State(initialValue: alertViewModel.selectedAircraftName)
        _alertRepeatThreshold = State(initialValue: Double(Settings.shared.alertRepeatThreshold))
        _highPriorityMultiplier = State(initialValue: Settings.shared.highPriorityMultiplier)
        _mediumPriorityMultiplier = State(initialValue: Settings.shared.mediumPriorityMultiplier)
        _lowPriorityMultiplier = State(initialValue: Settings.shared.lowPriorityMultiplier)
        _knowledgeQuestionProportion = State(initialValue: Settings.shared.knowledgeQuestionProportion)
        _situationProportion = State(initialValue: Settings.shared.situationProportion)
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Aircraft", selection: $aircraftName) {
                        ForEach(alertViewModel.availableAircraftNames, id: \.self) { Text($0) }
                    }
                    LabeledContent("Alerts", value: "\(aircraft.alerts.filter { $0.priority != .none }.count)")
                    LabeledContent("Knowledge questions", value: "\(aircraft.knowledgeQuestions?.knowledgeQuestionsCount ?? 0)")
                } footer: {
                    if alertViewModel.flightIsRunning && aircraftName != alertViewModel.selectedAircraftName {
                        Text("Saving stops the alerts now running: they are for the \(alertViewModel.selectedAircraftName).")
                    }
                }
                
                Section {
                    LabeledContent("CAS messages", value: percent(max(0, 1 - situationProportion - knowledgeQuestionProportion)))
                    share("Situations", $situationProportion, takesFrom: $knowledgeQuestionProportion)
                    share("Quizzes", $knowledgeQuestionProportion, takesFrom: $situationProportion)
                } header: {
                    Text("Mix")
                } footer: {
                    Text("Changes apply from the next flight. An aircraft without one of these gets more of the others.")
                }

                Section(header: Text("Alert Repeat Prevention")) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Minimum alerts before repeat")
                        HStack {
                            Slider(value: $alertRepeatThreshold, in: 1...20, step: 1)
                            Text("\(Int(alertRepeatThreshold))")
                        }
                        if showHelp {
                            Text("Controls how many different alerts must be shown before an alert can be repeated. Higher values ensure more variety but may exhaust available alerts for the aircraft type.")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                    }
                }
                
                Section(header: Text("Priority Weights")) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("High Priority Multiplier")
                        HStack {
                            Slider(value: $highPriorityMultiplier, in: 1...20)
                            Text(String(format: "%.1f", highPriorityMultiplier))
                        }
                        
                        Text("Medium Priority Multiplier")
                        HStack {
                            Slider(value: $mediumPriorityMultiplier, in: 1...10)
                            Text(String(format: "%.1f", mediumPriorityMultiplier))
                        }
                        
                        Text("Low Priority Multiplier")
                        HStack {
                            Slider(value: $lowPriorityMultiplier, in: 0.0...5)
                            Text(String(format: "%.1f", lowPriorityMultiplier))
                        }
                        
                        if showHelp {
                            Text("Adjusts the relative frequency of different alert priorities. Higher multipliers increase the likelihood of that priority being selected. For example, setting High to 10.0 makes high-priority alerts ten times more likely than a multiplier of 1.0.")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                    }
                }
            }
            .navigationTitle("Setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .bottomBar) {
                    HStack {
                        Button(action: {
                            showHelp.toggle()
                        }) {
                            Image(systemName: showHelp ? "questionmark.circle.fill" : "questionmark.circle")
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    HStack(spacing: 16) {
                        Button("Reset") {
                            resetToDefaults()
                        }
                        .foregroundColor(.red)
                        
                        Button("Save") {
                            saveSettings()
                            dismiss()
                        }
                    }
                }
            }
        }
    }
    
    private var aircraft: Aircraft { Aircraft(aircraftName: aircraftName) }

    private func percent(_ share: Double) -> String { "\(Int((share * 100).rounded()))%" }

    /// CAS messages are what is left. When nothing is, the other share gives way.
    private func share(_ title: String, _ value: Binding<Double>, takesFrom other: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            LabeledContent(title, value: percent(value.wrappedValue))
            Slider(value: value, in: 0...1, step: 0.05) { Text(title) }
                .onChange(of: value.wrappedValue) { _, new in
                    if new + other.wrappedValue > 1 { other.wrappedValue = 1 - new }
                }
        }
    }
    
    private func resetToDefaults() {
        alertRepeatThreshold = Self.defaultAlertRepeatThreshold
        highPriorityMultiplier = Self.defaultHighPriorityMultiplier
        mediumPriorityMultiplier = Self.defaultMediumPriorityMultiplier
        lowPriorityMultiplier = Self.defaultLowPriorityMultiplier
        knowledgeQuestionProportion = Self.defaultKnowledgeQuestionProportion
        situationProportion = AlertParameters.defaultSituationProportion
    }
    
    private func saveSettings() {
        Settings.shared.alertRepeatThreshold = Int(alertRepeatThreshold)
        Settings.shared.highPriorityMultiplier = highPriorityMultiplier
        Settings.shared.mediumPriorityMultiplier = mediumPriorityMultiplier
        Settings.shared.lowPriorityMultiplier = lowPriorityMultiplier
        Settings.shared.knowledgeQuestionProportion = knowledgeQuestionProportion
        Settings.shared.situationProportion = situationProportion
        if aircraftName != alertViewModel.selectedAircraftName {
            alertViewModel.selectedAircraftName = aircraftName
            alertViewModel.updateAircraft()
        }
    }
}

#Preview {
    SettingsView(alertViewModel: AlertViewModel())
} 
