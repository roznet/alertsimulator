import Foundation

struct AlertParameters : Hashable, Codable {
    static let defaultSituationProportion = 0.15

    /// Shares of all alerts. CAS messages are the rest.
    var knowledgeQuestionProportion: Double
    var situationProportion: Double
    var alertRepeatThreshold: Int
    var highPriorityMultiplier: Double
    var mediumPriorityMultiplier: Double
    var lowPriorityMultiplier: Double
    var randomOffsetRange : Double
    
    init(
        knowledgeQuestionProportion: Double = 0.0,
        situationProportion: Double = AlertParameters.defaultSituationProportion,
        alertRepeatThreshold: Int = 3,
        highPriorityMultiplier: Double = 10.0,
        mediumPriorityMultiplier: Double = 5.0,
        lowPriorityMultiplier: Double = 1.0,
        randomOffsetRange: Double = 0.0
    ) {
        self.knowledgeQuestionProportion = knowledgeQuestionProportion
        self.situationProportion = situationProportion
        self.alertRepeatThreshold = alertRepeatThreshold
        self.highPriorityMultiplier = highPriorityMultiplier
        self.mediumPriorityMultiplier = mediumPriorityMultiplier
        self.lowPriorityMultiplier = lowPriorityMultiplier
        self.randomOffsetRange = randomOffsetRange
    }

    /// Random times around each interval, so that alerts are a surprise. Below half the interval, two alerts can't
    /// come together or swap.
    func withRandomTimes(interval: TimeInterval) -> AlertParameters {
        var parameters = self
        parameters.randomOffsetRange = interval * 0.4
        return parameters
    }
}
