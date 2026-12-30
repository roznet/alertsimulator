import SwiftUI

/// What the pilot compares with, on request: the checklist, a choice when several could apply, or the answers to the questions
struct AnswerPanel: View {
    @ObservedObject var alertViewModel: AlertViewModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                if alertViewModel.checklists.count > 1 && alertViewModel.checklist != nil {
                    Button {
                        alertViewModel.checklist = nil
                    } label: {
                        Image(systemName: "chevron.left").frame(minWidth: 32, minHeight: 44)
                    }
                    .accessibilityLabel("Other checklists")
                }
                Text(title)
                    .font(.title2.bold())
                    .fontWidth(.condensed)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("Close") { alertViewModel.answerOpen = false }
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .foregroundStyle(headerInk)
            .background(headerColor)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
        .foregroundStyle(.white)
        .background(PFDStyle.panel)
    }

    private var title: String {
        if let checklist = alertViewModel.checklist { return checklist.title }
        return alertViewModel.questions.isEmpty ? "Which checklist?" : "Answers"
    }

    /// By the checklist's own section, so a wrong match would show
    private var checklistLevel: CASLevel? {
        alertViewModel.checklist.map { $0.section == "EMERGENCY" ? .warning : .caution }
    }
    private var headerColor: Color {
        switch checklistLevel {
        case .warning: return Color(red: 0.79, green: 0.15, blue: 0.06)
        case .some: return Color(red: 0.93, green: 0.77, blue: 0.1)
        case nil: return Color(white: 0.2)
        }
    }
    private var headerInk: Color { checklistLevel == .caution ? .black : .white }

    @ViewBuilder
    private var content: some View {
        if let checklist = alertViewModel.checklist {
            ForEach(checklist.lines) { line in
                ChecklistLineView(line: line, done: alertViewModel.doneSteps.contains(line.id)) {
                    alertViewModel.doneSteps.formSymmetricDifference([line.id])
                }
            }
        } else if !alertViewModel.questions.isEmpty {
            ForEach(alertViewModel.questions) { question in
                QuestionView(question: question)
            }
        } else {
            ForEach(alertViewModel.checklists) { checklist in
                Button {
                    alertViewModel.checklist = checklist
                } label: {
                    Text(checklist.title)
                        .font(.title3)
                        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                        .padding(.horizontal, 14)
                        .background(Color(white: 0.13), in: RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(white: 0.45)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 12)
            }
        }
    }
}

private struct ChecklistLineView: View {
    let line: ChecklistLine
    let done: Bool
    let toggle: () -> Void

    var body: some View {
        Group {
            if line.step.isConditional {
                row
                    .foregroundStyle(PFDStyle.cyan)
                    .padding(.top, 8)
            } else {
                Button(action: toggle) { row.contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .foregroundStyle(done ? Color.green : .white)
                    .accessibilityAddTraits(done ? .isSelected : [])
            }
        }
        .padding(.leading, CGFloat(line.depth) * 18)
        Rectangle().fill(Color(white: 0.22)).frame(height: line.step.isConditional ? 0 : 1)
    }

    private var row: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(done ? "✓" : line.step.stepNumber ?? "")
                .foregroundStyle(done ? Color.green : .secondary)
                .frame(minWidth: 26, alignment: .leading)
            Text(line.step.instruction)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !line.step.action.isEmpty {
                Text(line.step.action)
                    .bold()
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .font(.title3)
        .fontWidth(.condensed)
        .padding(.vertical, 8)
        .frame(minHeight: 48)
    }
}

/// One answer at a time, so the pilot can answer first
private struct QuestionView: View {
    let question: KnowledgeQuestion
    @State private var revealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(question.question)
                .font(.title3)
            if revealed {
                Text(question.answer)
                    .font(.title3.bold())
                    .foregroundStyle(PFDStyle.cyan)
                    .frame(minHeight: 44)
            } else {
                Button("Show answer") { revealed = true }
                    .buttonStyle(.bordered)
                    .frame(minHeight: 44)
            }
        }
        .padding(.vertical, 12)
        Rectangle().fill(Color(white: 0.22)).frame(height: 1)
    }
}
