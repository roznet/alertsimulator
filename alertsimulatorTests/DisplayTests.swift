import Foundation
import Testing
@testable import alertsimulator

/// The display and its keys (`designs/cas-screen.md`)
@MainActor struct DisplayTests {
    private func model() -> AlertViewModel {
        AlertViewModel(notificationManager: NotificationManager(center: MockNotificationCenter()))
    }

    private func alert(_ message: String, _ category: FlightAlert.Category = .emergency, type: FlightAlert.AlertType = .cas) -> FlightAlert {
        FlightAlert(category: category, action: .simulate, alertType: type, message: message, uid: 900_002, submessage: "Description.", aircraftName: "S22TG6")
    }

    @Test func testAlertsKeyAcknowledgesThenOpensAndCloses() {
        let model = model()
        model.show(alert("OIL PRESS"))
        #expect(!model.acknowledged && !model.alertsWindowOpen)
        model.pressAlertsKey()
        #expect(model.acknowledged && model.alertsWindowOpen)
        model.pressAlertsKey()
        #expect(model.acknowledged && !model.alertsWindowOpen)
    }

    @Test func testNewAlertStartsAfresh() {
        let model = model()
        model.show(alert("OIL PRESS"))
        model.pressAlertsKey()
        model.answerOpen = true
        model.doneSteps = ["step"]

        model.show(alert("CHT"))
        #expect(model.currentAlert?.message == "CHT")
        #expect(!model.acknowledged && !model.alertsWindowOpen)
        // Never opened by itself: finding the checklist is the exercise
        #expect(!model.answerOpen)
        #expect(model.doneSteps.isEmpty)
        // On ground or in flight: not chosen for the pilot
        #expect(model.checklists.count == 2 && model.checklist == nil)

        model.clearAlerts()
        #expect(model.currentAlert == nil && model.acknowledged && !model.hasAnswer)
    }

    @Test func testLevels() {
        #expect(alert("A").level == .warning)
        #expect(alert("A", .abnormal).level == .caution)
        #expect(alert("A", .normal).level == .advisory)
        #expect(alert("A").exercise == nil)
    }

    @Test func testAlertsWindowLines() {
        #expect(alert("OIL PRESS").alertsWindowLines == ["OIL PRESS - Description."])
    }

    /// The aircraft would not announce them: not in the CAS or Alerts window, nor on the alerts key
    @Test func testSituationsHaveTheirOwnWindow() {
        for (type, exercise) in [(FlightAlert.AlertType.situation, Exercise.situation), (.memory, .memoryItems)] {
            let model = model()
            let situation = alert("Engine Failed", type: type)
            model.show(situation)
            #expect(situation.exercise == exercise && situation.exerciseHeading == "Engine Failed")
            #expect(situation.level == nil && situation.alertsWindowLines.isEmpty)
            #expect(model.acknowledged && !model.alertsWindowOpen)
        }
    }

    @Test func testKnowledgeQuestionsHaveTheirAnswers() throws {
        var manager = AlertManager(aircraft: Aircraft(aircraftName: "SF50"))
        let all = try KnowledgeQuestions.load(forAircraft: "SF50")
        let model = model()
        for _ in 0..<30 {
            let drawn = manager.drawNextAlert(alertParameters: AlertParameters(knowledgeQuestionProportion: 1))
            #expect(drawn.exercise == .quiz && drawn.quizQuestions.count == 3)
            #expect(drawn.level == nil && drawn.alertsWindowLines.isEmpty)
            #expect(all.allSections.contains(drawn.exerciseHeading))
            model.show(drawn)
            #expect(model.questions.map { $0.question } == drawn.quizQuestions)
            let known = all.sections.values.flatMap { $0.questions }
            #expect(model.questions.allSatisfy { known.contains($0) })
        }
    }

    @Test func testChecklistLinesKeepEveryStepInOrder() throws {
        let checklist = try #require(Aircraft(aircraftName: "S22TG6").checklists(for: alert("OIL PRESS")).first)
        #expect(checklist.lines.map { $0.step.instruction } == [
            "Oil Pressure Gauge", "If pressure low / high:", "Power", "Land as soon as possible.", "Prepare for potential engine failure."])
        #expect(checklist.lines.first?.depth == 0)
    }

    @Test func testLayoutFollowsTheWindow() {
        #expect(PFDLayout.panel(in: CGSize(width: 1180, height: 820)) == .beside)
        #expect(PFDLayout.panel(in: CGSize(width: 820, height: 1180)) == .above)
        #expect(PFDLayout.panel(in: CGSize(width: 590, height: 820)) == .over)
        #expect(PFDLayout.panel(in: CGSize(width: 393, height: 852)) == .over)
        #expect(PFDLayout.panel(in: CGSize(width: 852, height: 393)) == .over)
        #expect(!PFDLayout.isFull(CGSize(width: 393, height: 750)))
    }

    @Test func testDurationText() {
        #expect(TimerView.text(30) == "30 min")
        #expect(TimerView.text(60) == "1 h")
        #expect(TimerView.text(95) == "1 h 35")
    }
}
