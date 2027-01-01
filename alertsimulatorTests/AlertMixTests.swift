import Foundation
import Testing
@testable import alertsimulator

/// How often each type comes (`designs/architecture.md`, Drawing)
struct AlertMixTests {
    private func draw(_ count: Int, _ aircraft: String, _ parameters: AlertParameters) -> [FlightAlert] {
        var manager = AlertManager(aircraft: Aircraft(aircraftName: aircraft))
        return (0..<count).map { _ in manager.drawNextAlert(alertParameters: parameters) }
    }

    private func share(_ alerts: [FlightAlert], _ matches: (FlightAlert) -> Bool) -> Double {
        Double(alerts.filter(matches).count) / Double(alerts.count)
    }

    /// The tolerance is 5 standard deviations or more, so as not to fail by chance
    @Test func testSharesOfEachType() {
        let drawn = draw(2000, "S22TG6", AlertParameters(knowledgeQuestionProportion: 0.1, situationProportion: 0.15))
        #expect(abs(share(drawn) { $0.exercise == .quiz } - 0.1) < 0.04)
        #expect(abs(share(drawn) { $0.exercise == .situation } - 0.15) < 0.04)
        #expect(abs(share(drawn) { $0.level != nil } - 0.75) < 0.05)
        // Priorities still count within a type
        #expect(drawn.allSatisfy { $0.isKnowledgeQuestion || $0.priority != .none })
        let cas = drawn.filter { $0.level != nil }
        #expect(share(cas) { $0.priority == .high } > share(cas) { $0.priority == .low })
    }

    @Test func testNoneOrOnlySituations() {
        #expect(draw(200, "S22TG6", AlertParameters(situationProportion: 0)).allSatisfy { $0.level != nil })
        #expect(draw(200, "S22TG6", AlertParameters(situationProportion: 1)).allSatisfy { $0.exercise == .situation })
    }

    /// The Engine section of the S22TG6 has only two questions: it was refused, and an alert came in place of the quiz
    @Test func testEveryQuizSectionComes() {
        let drawn = draw(300, "S22TG6", AlertParameters(knowledgeQuestionProportion: 1))
        #expect(drawn.allSatisfy { $0.exercise == .quiz && !$0.quizQuestions.isEmpty })
        #expect(Set(drawn.map { $0.exerciseHeading }) == Set(Aircraft(aircraftName: "S22TG6").knowledgeQuestionSections))
    }

    @Test func testAircraftWithoutATypeGetsTheOthers() {
        // Only memory items
        #expect(draw(50, "Phenom 300E", AlertParameters(knowledgeQuestionProportion: 0.1)).allSatisfy { $0.exercise == .memoryItems })
        // No questions
        #expect(draw(50, "S22TG7", AlertParameters(knowledgeQuestionProportion: 1)).allSatisfy { $0.exercise != .quiz && $0.uid > 0 })
    }
}
