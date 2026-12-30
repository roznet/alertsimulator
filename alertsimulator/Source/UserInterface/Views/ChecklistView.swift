import SwiftUI

/// The checklist of an alert, or the choice when several could apply
struct ChecklistView: View {
    let alertMessage: String
    let checklists: [Checklist]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if checklists.count == 1 {
                    ChecklistStepsView(alertMessage: alertMessage, checklist: checklists[0])
                } else {
                    List(checklists) { checklist in
                        NavigationLink(checklist.title) {
                            ChecklistStepsView(alertMessage: alertMessage, checklist: checklist)
                        }
                    }
                    .navigationTitle("Which checklist?")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

private struct ChecklistStepsView: View {
    let alertMessage: String
    let checklist: Checklist

    private var isWarning: Bool { checklist.section == "EMERGENCY" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(checklist.title)
                    .font(.title)
                Text("\(isWarning ? "WARNING" : "CAUTION"): \(alertMessage)")
                    .font(.title3.bold())
                    .foregroundStyle(isWarning ? .red : .orange)
                Divider()
                ForEach(checklist.steps) { step in
                    ChecklistStepView(step: step)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .navigationTitle("Checklist")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ChecklistStepView: View {
    let step: ChecklistItem
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top) {
                // Indentation based on level
                if step.indentLevel > 0 {
                    ForEach(0..<step.indentLevel, id: \.self) { _ in
                        Rectangle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(width: 2)
                            .padding(.horizontal, 8)
                    }
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    if step.isConditional {
                        Text(step.instruction)
                            .font(.subheadline)
                            .foregroundColor(.blue)
                            .fontWeight(.medium)
                    } else {
                        HStack(alignment: .top) {
                            Text(step.instruction)
                                .font(.body)
                            
                            Spacer()
                            
                            if !step.action.isEmpty {
                                Text(step.action)
                                    .font(.body)
                                    .fontWeight(.bold)
                                    .foregroundColor(.primary)
                            }
                        }
                    }
                }
            }
            
            if !step.subSteps.isEmpty {
                ForEach(step.subSteps) { subStep in
                    ChecklistStepView(step: subStep)
                        .padding(.leading)
                }
            }
        }
        .padding(.vertical, 4)
    }
} 
