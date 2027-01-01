import Foundation

enum ChecklistError: Error {
    case fileNotFound
    case decodingError
}

struct Checklist: Codable, Identifiable {
    let id: String = UUID().uuidString
    let title: String
    let section: String
    let subsection: String?
    let alert: String?
    let alertType: String?
    let alertMessage: String?
    /// Situations it answers, linked by hand and approved by the owner
    let situations: [String]?
    let steps: [ChecklistItem]
    
    enum CodingKeys: String, CodingKey {
        case title
        case section
        case subsection
        case alert
        case alertType = "alert_type"
        case alertMessage = "alert_message"
        case situations
        case steps
    }
    
    static func load(for aircraft: Aircraft) throws -> [Checklist] {
        let fileName = "\(aircraft.aircraftName)-Checklists"
        guard let url = Bundle.main.url(forResource: fileName, withExtension: "json") else {
            return []
        }
        
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        return try decoder.decode([Checklist].self, from: data)
    }
}

/// A step and how deep it is, for a flat list
struct ChecklistLine: Identifiable {
    let step: ChecklistItem
    let depth: Int
    var id: String { step.id }
}

extension Checklist {
    var lines: [ChecklistLine] {
        func flatten(_ steps: [ChecklistItem], _ depth: Int) -> [ChecklistLine] {
            steps.flatMap { [ChecklistLine(step: $0, depth: depth)] + flatten($0.subSteps, depth + 1) }
        }
        return flatten(steps, 0)
    }
}
