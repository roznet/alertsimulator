import Foundation
import Testing
import UserNotifications
@testable import alertsimulator

// MARK: - Mock Notification Center
@MainActor
final class MockNotificationCenter: UserNotificationCenter {
    var delegate: UNUserNotificationCenterDelegate?
    var authorized = true
    var scheduledRequests: [UNNotificationRequest] = []
    var delivered: [UNNotificationRequest] = []
    /// Called after each request is added
    var onAdd: (() -> Void)?

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool { authorized }
    func add(_ request: UNNotificationRequest) async throws {
        scheduledRequests.append(request)
        onAdd?()
    }
    func pendingRequests() async -> [UNNotificationRequest] { scheduledRequests }
    func removePendingRequests(withIdentifiers identifiers: [String]) {
        scheduledRequests.removeAll { identifiers.contains($0.identifier) }
    }
    func removeAllPendingRequests() { scheduledRequests.removeAll() }
    func deliveredRequests() async -> [UNNotificationRequest] { delivered }
    func removeAllDelivered() { delivered.removeAll() }
}

// One at a time: these tests share UserDefaults
@MainActor @Suite(.serialized) struct AlertFlowTests {
    
    // MARK: - Setup
    private func setupTestEnvironment() -> (AlertManager, Flight, NotificationManager) {
        let manager = AlertManager()
        let aircraft = Aircraft(aircraftName: "SF50")
        // Minutes, not seconds: a slow machine must not reach the first alert while the test runs
        let flight = Flight(aircraft: aircraft, duration: 3600, interval: 300)
        let mockCenter = MockNotificationCenter()
        
        let notificationManager = NotificationManager(center: mockCenter)
        
        // Reset any existing notifications
        notificationManager.cancelAll()
        
        return (manager, flight, notificationManager)
    }
    
    // MARK: - Alert Generation Tests
    @Test func testAlertGeneration() async throws {
        var (manager, _, _) = setupTestEnvironment()
        var testParameters = AlertParameters()
        testParameters.knowledgeQuestionProportion = 0.0
        // Test regular alert generation
        let regularAlert = manager.drawNextAlert(alertParameters: testParameters)
        #expect(regularAlert.uid != -2) // Not a knowledge question
        #expect(regularAlert.message != nil)
        
        // Test knowledge question generation by setting proportion to 100%
        testParameters.knowledgeQuestionProportion = 1.0
        let knowledgeAlert = manager.drawNextAlert(alertParameters: testParameters)
        #expect(knowledgeAlert.uid == -2) // Knowledge question UID
        #expect(knowledgeAlert.message?.contains("Knowledge Questions") == true)
    }
    
    @Test func testAlertScheduling() async throws {
        var (_, flight, notificationManager) = setupTestEnvironment()
        let testParameters = AlertParameters()
        // Start flight and schedule alerts
        flight.start(alertParameters: testParameters)
        await notificationManager.scheduleAll(for: flight)
        
        // Get pending notifications
        let pendingAlerts = await notificationManager.pendingAlerts()
        
        // One every 5 minutes, none at the start or the end
        #expect(pendingAlerts.count == 11)
        for alert in pendingAlerts {
            #expect(alert.date > flight.start && alert.date < flight.end)
        }
    }
    
    // MARK: - Notification Handling Tests

    private func alert(_ message: String, uid: Int = 900_001, category: FlightAlert.Category = .emergency, aircraft: String = "S22TG6") -> FlightAlert {
        FlightAlert(category: category, action: .simulate, alertType: .cas, message: message, uid: uid, submessage: "Description.", aircraftName: aircraft)
    }

    private func request(_ alert: FlightAlert, minutesAgo: Double = 0) -> UNNotificationRequest {
        let tracked = TrackedAlert(date: Date().addingTimeInterval(-60 * minutesAgo), alert: alert)
        return UNNotificationRequest(identifier: tracked.identifier, content: tracked.notificationContent, trigger: nil)
    }

    @Test func testNotificationReadsLikeTheCAS() {
        let warning = request(alert("M BUS 1\u{a0}")).content
        #expect(warning.title == "M BUS 1")
        #expect(warning.subtitle == "WARNING")
        #expect(warning.body == "Description.")
        #expect(warning.interruptionLevel == .timeSensitive)
        #expect(request(alert("M BUS 1", category: .abnormal)).content.subtitle == "CAUTION")
    }

    /// iPadOS ended the app: the tap launches it, and comes before the screen is there
    @Test func testTapThatLaunchesTheAppShowsTheAlert() {
        let manager = NotificationManager(center: MockNotificationCenter())
        manager.opened(request(alert("OIL PRESS")))

        var shown: [FlightAlert] = []
        manager.onOpen = { shown.append($0.flightAlert) }
        #expect(shown == [alert("OIL PRESS")])

        // Once only
        manager.onOpen = { shown.append($0.flightAlert) }
        #expect(shown.count == 1)
    }

    @Test func testAlertInFrontIsShown() {
        let manager = NotificationManager(center: MockNotificationCenter())
        var shown: [String?] = []
        manager.onOpen = { shown.append($0.flightAlert.message) }
        manager.arrived(request(alert("CHT")))
        #expect(shown == ["CHT"])
    }

    @Test func testAppOpenedFromItsIconShowsTheLastMissedAlert() async {
        let center = MockNotificationCenter()
        let manager = NotificationManager(center: center)
        var shown: [String?] = []
        manager.onOpen = { shown.append($0.flightAlert.message) }
        center.delivered = [request(alert("NEW"), minutesAgo: 1), request(alert("OLD"), minutesAgo: 20)]

        await manager.showMissed()

        #expect(shown == ["NEW"])
        #expect(center.delivered.isEmpty)
    }

    @Test func testMissedAlertDoesNotReplaceTheOneTapped() async {
        let center = MockNotificationCenter()
        let manager = NotificationManager(center: center)
        var shown: [String?] = []
        manager.onOpen = { shown.append($0.flightAlert.message) }

        center.delivered = [request(alert("MISSED"))]
        manager.opened(request(alert("TAPPED"), minutesAgo: 5))
        await manager.showMissed()
        #expect(shown == ["TAPPED"])

        // The next time the app comes to the front, missed ones count again
        manager.enteredBackground()
        center.delivered = [request(alert("LATER"))]
        await manager.showMissed()
        #expect(shown == ["TAPPED", "LATER"])
    }

    /// Version 1.3 sent only the identifier: a flight under way during the update must still work
    @Test func testNotificationFromVersion13() {
        let saved = Settings.shared.currentFlightAlerts
        defer { Settings.shared.currentFlightAlerts = saved }
        let tracked = TrackedAlert(date: Date(), alert: alert("OLD VERSION"))
        Settings.shared.currentFlightAlerts = [tracked]

        let old = UNNotificationRequest(identifier: tracked.identifier, content: UNMutableNotificationContent(), trigger: nil)
        #expect(TrackedAlert(request: old)?.flightAlert == tracked.flightAlert)
        let unknown = UNNotificationRequest(identifier: "unknown", content: UNMutableNotificationContent(), trigger: nil)
        #expect(TrackedAlert(request: unknown) == nil)
    }

    @Test func testStoppingWhileSchedulingLeavesNothing() async {
        var (_, flight, _) = setupTestEnvironment()
        flight.start(alertParameters: AlertParameters())
        let center = MockNotificationCenter()
        let manager = NotificationManager(center: center)
        center.onAdd = {
            if center.scheduledRequests.count == 3 { manager.cancelAll() }
        }
        await manager.scheduleAll(for: flight)
        #expect(center.scheduledRequests.isEmpty)
    }

    // MARK: - Timing

    @Test func testAlertTimesAreIrregularButApart() {
        let interval = 900.0
        var flight = Flight(aircraft: Aircraft(aircraftName: "SF50"), duration: 36000, interval: interval)
        let dates = flight.computeAlerts(alertParameters: AlertParameters().withRandomTimes(interval: interval)).map { $0.date }
        let gaps = zip(dates.dropFirst(), dates).map { $0.timeIntervalSince($1) }

        #expect(dates.count == 39)
        #expect(gaps.allSatisfy { $0 >= interval * 0.2 - 0.001 && $0 <= interval * 1.8 + 0.001 })
        #expect(gaps.contains { abs($0 - interval) > 30 })
    }

    @Test func testTooManyAlertsAreRefused() async {
        let model = AlertViewModel(notificationManager: NotificationManager(center: MockNotificationCenter()))
        model.selectedDurationHours = 2
        model.selectedDurationMinutes = 0
        model.selectedIntervalMinutes = 1
        #expect(await model.validateFlightParameters() == [.tooManyAlerts])
        model.selectedIntervalMinutes = 2
        #expect(await model.validateFlightParameters().isEmpty)
    }

    @Test func testFlightThatEndedInTheBackgroundIsStopped() {
        let model = AlertViewModel(notificationManager: NotificationManager(center: MockNotificationCenter()))
        let start = Date().addingTimeInterval(-3600)
        model.flight = Flight(duration: 1800, interval: 600, start: start,
                              flightAlerts: [TrackedAlert(date: start.addingTimeInterval(600), alert: alert("CHT"))])
        model.flightIsRunning = true
        model.becameActive()
        #expect(!model.flightIsRunning)
    }

    /// The system may start the app in the background: saving then must not wipe what was saved before
    @Test func testStartInTheBackgroundKeepsWhatWasSaved() {
        let saved = (Settings.shared.currentAircraftName, Settings.shared.currentFlightAlerts)
        defer { (Settings.shared.currentAircraftName, Settings.shared.currentFlightAlerts) = saved }
        let tracked = TrackedAlert(date: Date(), alert: alert("CHT"))
        Settings.shared.currentAircraftName = "SF50"
        Settings.shared.currentFlightAlerts = [tracked]

        let model = AlertViewModel(notificationManager: NotificationManager(center: MockNotificationCenter()))
        model.enteredBackground()

        #expect(model.selectedAircraftName == "SF50")
        #expect(Settings.shared.currentAircraftName == "SF50")
        #expect(Settings.shared.currentFlightAlerts.map { $0.identifier } == [tracked.identifier])
    }

    // MARK: - Checklists

    @Test func testChecklistHasTheLevelOfTheAlert() throws {
        let aircraft = Aircraft(aircraftName: "S22TG6")
        func titles(_ message: String, _ category: FlightAlert.Category) -> [String] {
            aircraft.checklists(for: alert(message, category: category)).map { $0.title }
        }
        #expect(titles("OIL PRESS", .emergency) == ["Oil Pressure Out of Range"])
        #expect(titles("OIL PRESS", .abnormal) == ["Low Idle Oil Pressure"])
        #expect(titles("M BUS 1", .emergency) == ["High Voltage on Main Bus 1"])
        #expect(titles("M BUS 1", .abnormal) == ["Low Voltage on Main Bus 1"])
        // Can't know if on ground or in flight: both
        #expect(titles("CHT", .emergency).count == 2)
        // The data has a space at the end
        #expect(titles("AVIONICS OFF\u{a0}", .abnormal).count == 1)
        #expect(titles("NOT A MESSAGE", .emergency).isEmpty)

        // All real alerts
        for real in aircraft.alerts {
            let section = real.category == .emergency ? "EMERGENCY" : "ABNORMAL"
            for checklist in aircraft.checklists(for: real) {
                #expect(checklist.section == section)
                let linked = real.alertType == .situation ? checklist.situations?.contains(real.trimmedMessage) == true : checklist.alert == real.trimmedMessage
                #expect(linked)
            }
        }
    }

    /// The matches the owner approved (`designs/alert-data.md`)
    @Test func testSituationsHaveTheirChecklist() {
        let aircraft = Aircraft(aircraftName: "S22TG6")
        let titles = Dictionary(uniqueKeysWithValues: aircraft.alerts.filter { $0.exercise == .situation && $0.priority != .none }.map {
            ($0.trimmedMessage, aircraft.checklists(for: $0).map { $0.title })
        })
        #expect(titles == [
            "ADC Failed": ["Air Data Computer (ADC) Failure"],
            "AHRS Failed": ["Attitude & Heading Reference System (AHRS) Failure"],
            "Anti Ice Failed": ["Anti-Ice System Failure / Excessive Ice Accumulation"],
            "Autopilot Failed": ["Electric Trim/Autopilot Failure"],
            "Brake failed": ["Landing With Failed Brakes One brake inoperative"],
            "Cabin Fire": ["Cabin Fire In Flight"],
            "Electric Trim Failed": ["Electric Trim/Autopilot Failure"],
            "Engine Failed": ["Engine Failure In Flight"],
            "Engine Fire": ["Engine Fire In Flight"],
            "Lift Transducer has ice": ["Heated Lift Transducer Malfunction"],
            "Main Gear Flat Tire": ["Landing With Flat Tire Main Gear"],
            "Manifold Pressure is dropping": ["Unexpected Loss Of Manifold Pressure"],
            "Nose Gear Flat Tire": ["Landing With Flat Tire Nose Gear"],
            "Partial Power Loss": ["Engine Partial Power Loss"],
            "Windshield ice but not wings": ["Windshield De-Ice System Malfunction"],
            "Wing Fire": ["Wing Fire In Flight"],
        ])
    }

    /// The import once dropped the point: reduce to less than 365
    @Test func testChecklistsKeepDecimals() throws {
        let checklists = Aircraft(aircraftName: "S22TG6").checklists(for: alert("MAN PRESSURE"))
        #expect(try #require(checklists.first).lines.first?.step.action == "REDUCE MAP TO LESS THAN 36.5 IN.HG")
    }

    /// After a launch from a tap, the aircraft selected may not be the one of the alert
    @Test func testChecklistIsForTheAircraftOfTheAlert() {
        let model = AlertViewModel(notificationManager: NotificationManager(center: MockNotificationCenter()))
        model.selectedAircraftName = "SF50"
        model.show(alert("OIL PRESS"))
        #expect(model.checklists.map { $0.title } == ["Oil Pressure Out of Range"])
        #expect(model.currentAlert == alert("OIL PRESS"))
        model.show(alert("OIL PRESS", aircraft: "SF50"))
        #expect(!model.hasAnswer)
    }

    // MARK: - Knowledge Question Integration Tests
    @Test func testKnowledgeQuestionIntegration() async throws {
        var (manager, _, _) = setupTestEnvironment()
        
        // Set knowledge question proportion to 50%
        let testParameters = AlertParameters(knowledgeQuestionProportion: 0.5)
        
        // With 1000 draws, a share more than 0.1 from 0.5 is over 6 standard deviations away: it doesn't happen by chance
        let draws = 1000
        let questions = (0..<draws).filter { _ in manager.drawNextAlert(alertParameters: testParameters).uid == -2 }.count

        #expect(abs(Double(questions) / Double(draws) - 0.5) < 0.1)
    }
    
    // MARK: - State Management Tests
    @Test func testStateManagement() async throws {
        var (_, flight, notificationManager) = setupTestEnvironment()
        let testParameters = AlertParameters()
        // Start flight
        flight.start(alertParameters: testParameters)
        await notificationManager.scheduleAll(for: flight)
        
        // Stop flight
        flight.stop()
        notificationManager.cancelAll()
       
        let pendingAlerts = await notificationManager.pendingAlerts()
        
        #expect(pendingAlerts.isEmpty)
    }
} 
