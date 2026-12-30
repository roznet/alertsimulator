import Foundation
import Testing
import UserNotifications
@testable import alertsimulator

// MARK: - Mock Notification Center
class MockNotificationCenter: UserNotificationCenter {
    var delegate: (any UNUserNotificationCenterDelegate)? = nil
    
    func requestAuthorization(options: UNAuthorizationOptions, completionHandler: @escaping (Bool, (any Error)?) -> Void) {
        completionHandler(true, nil)
    }
    
    var scheduledRequests: [UNNotificationRequest] = []
    var deliveredNotifications: [UNNotification] = []
    
    func add(_ request: UNNotificationRequest, withCompletionHandler completionHandler: ((Error?) -> Void)?) {
        scheduledRequests.append(request)
        completionHandler?(nil)
    }
    
    func getPendingNotificationRequests(completionHandler: @escaping ([UNNotificationRequest]) -> Void) {
        completionHandler(scheduledRequests)
    }
    
    func removeAllPendingNotificationRequests() {
        scheduledRequests.removeAll()
    }
}


// One at a time: these tests share UserDefaults and NotificationCenter.default
@Suite(.serialized) struct AlertFlowTests {
    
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
        notificationManager.scheduleAll(for: flight)
        
        // Get pending notifications
        let pendingAlerts = await notificationManager.getPendingNotifications()
        
        // One every 5 minutes, none at the start or the end
        #expect(pendingAlerts.count == 11)
        for alert in pendingAlerts {
            #expect(alert.date > flight.start && alert.date < flight.end)
        }
    }
    
    // MARK: - Notification Handling Tests

    /// Alerts posted through `didReceiveSimulatedAlert`. Posting is synchronous, so there is nothing to wait for.
    private final class AlertRecorder {
        private(set) var alerts: [FlightAlert] = []
        private var token: (any NSObjectProtocol)?

        init() {
            token = NotificationCenter.default.addObserver(forName: .didReceiveSimulatedAlert, object: nil, queue: nil) { [weak self] notification in
                if let alert = notification.object as? FlightAlert {
                    self?.alerts.append(alert)
                }
            }
        }

        deinit {
            if let token { NotificationCenter.default.removeObserver(token) }
        }
    }

    @Test func testTapShowsTheScheduledAlert() {
        let (_, _, notificationManager) = setupTestEnvironment()
        let alert = FlightAlert(category: .emergency, action: .simulate, alertType: .cas, message: "TEST TAP", uid: 900_001)
        let tracked = TrackedAlert(date: Date().addingTimeInterval(60), alert: alert)
        notificationManager.scheduleNext(tracked: tracked)

        let recorder = AlertRecorder()
        notificationManager.handleTap(identifier: tracked.identifier)

        #expect(recorder.alerts == [alert])
        #expect(notificationManager.lastNotification?.identifier == tracked.identifier)
    }

    @Test func testTapOnUnknownNotificationShowsNothing() {
        let (_, _, notificationManager) = setupTestEnvironment()

        let recorder = AlertRecorder()
        notificationManager.handleTap(identifier: "unknown")

        #expect(recorder.alerts.isEmpty)
        #expect(notificationManager.lastNotification == nil)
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
        notificationManager.scheduleAll(for: flight)
        
        // Stop flight
        flight.stop()
        notificationManager.cancelAll()
       
        let pendingAlerts = await notificationManager.getPendingNotifications()
        
        #expect(pendingAlerts.isEmpty)
    }
} 
