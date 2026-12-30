import Foundation

/// The level of an alert, as the last softkey shows it. See `designs/cas-screen.md`.
enum CASLevel: String {
    case warning = "Warning"
    case caution = "Caution"
    case advisory = "Advisory"
    /// Not a CAS message: a situation, memory items or questions. Only in the Alerts window.
    case message = "Message"
}

extension FlightAlert {
    var level: CASLevel {
        guard alertType == .cas else { return .message }
        switch category {
        case .emergency: return .warning
        case .abnormal: return .caution
        case .normal: return .advisory
        }
    }

    var isKnowledgeQuestion: Bool { uid == Self.knowledgeQuestionUid }

    /// What the Alerts window says, one entry per separated line
    var alertsWindowLines: [String] {
        if isKnowledgeQuestion {
            return [trimmedMessage] + KnowledgeQuestions.questionTexts(in: trimmedSubmessage)
        }
        let line = [trimmedMessage, trimmedSubmessage].filter { !$0.isEmpty }.joined(separator: " - ")
        return [alertType == .memory ? "MEMORY ITEMS - \(line)" : line]
    }
}
