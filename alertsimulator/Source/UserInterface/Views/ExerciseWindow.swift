import SwiftUI

/// A situation, memory items or a quiz: what the aircraft would not announce. In the middle and in colours the display
/// never uses, so it can't be taken for the CAS or Alerts window.
struct ExerciseWindow: View {
    let alert: FlightAlert
    let exercise: Exercise

    var body: some View {
        VStack(spacing: 0) {
            Label(exercise.title, systemImage: symbol)
                .font(.title3.bold())
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(.white.opacity(0.14))
            // Scrolls only when it has to
            ViewThatFits(in: .vertical) {
                content
                ScrollView { content }
            }
        }
        .foregroundStyle(.white)
        .background(color)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .shadow(color: .black.opacity(0.6), radius: 18, y: 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("exerciseWindow")
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(alert.exerciseHeading)
                .font(.title.bold())
            if exercise == .quiz {
                ForEach(Array(alert.quizQuestions.enumerated()), id: \.offset) { index, question in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(index + 1).").bold()
                        Text(question)
                    }
                    .font(.title3)
                }
            } else {
                if !alert.trimmedSubmessage.isEmpty {
                    Text(alert.trimmedSubmessage).font(.title3)
                }
                Text(exercise.prompt).font(.title2)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }

    private var symbol: String {
        switch exercise {
        case .situation: return "person.fill.questionmark"
        case .memoryItems: return "brain.head.profile"
        case .quiz: return "graduationcap.fill"
        }
    }

    private var color: Color {
        exercise == .quiz ? Color(red: 0.05, green: 0.36, blue: 0.33) : Color(red: 0.29, green: 0.2, blue: 0.56)
    }
}
