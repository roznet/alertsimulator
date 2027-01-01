import Foundation

/// The level of a CAS message, as the last softkey shows it. See `designs/cas-screen.md`.
enum CASLevel: String {
    case warning = "Warning"
    case caution = "Caution"
    case advisory = "Advisory"
}

/// What the aircraft would not announce. Shown in its own window, never in the CAS or Alerts window.
enum Exercise {
    case situation, memoryItems, quiz

    var title: String {
        switch self {
        case .situation: return "Situation"
        case .memoryItems: return "Memory items"
        case .quiz: return "Quiz"
        }
    }

    /// Empty for a quiz, which has its own questions
    var prompt: String {
        switch self {
        case .situation: return "What would you do?"
        case .memoryItems: return "What are the memory items?"
        case .quiz: return ""
        }
    }
}

extension FlightAlert {
    /// Nil when it is not a CAS message: then it is an `exercise`
    var level: CASLevel? {
        guard alertType == .cas else { return nil }
        switch category {
        case .emergency: return .warning
        case .abnormal: return .caution
        case .normal: return .advisory
        }
    }

    /// Nil for a CAS message
    var exercise: Exercise? {
        if isKnowledgeQuestion { return .quiz }
        switch alertType {
        case .cas: return nil
        case .situation: return .situation
        case .memory: return .memoryItems
        }
    }

    var isKnowledgeQuestion: Bool { uid == Self.knowledgeQuestionUid }

    /// The situation, or the subject of the quiz
    var exerciseHeading: String {
        let suffix = Self.knowledgeQuestionSuffix
        guard isKnowledgeQuestion, trimmedMessage.hasSuffix(suffix) else { return trimmedMessage }
        return String(trimmedMessage.dropLast(suffix.count))
    }

    var quizQuestions: [String] {
        isKnowledgeQuestion ? KnowledgeQuestions.questionTexts(in: trimmedSubmessage) : []
    }

    /// What the Alerts window says, one entry per separated line. Only CAS messages.
    var alertsWindowLines: [String] {
        guard level != nil else { return [] }
        return [[trimmedMessage, trimmedSubmessage].filter { !$0.isEmpty }.joined(separator: " - ")]
    }
}
