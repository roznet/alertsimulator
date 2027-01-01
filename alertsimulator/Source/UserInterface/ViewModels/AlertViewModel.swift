//  MIT License
//
//  Created on 04/01/2025 for alertsimulator
//
//  Copyright (c) 2025 Brice Rosenzweig
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in all
//  copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
//  OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
//  SOFTWARE.
//



import Foundation
import SwiftUI
import OSLog

@MainActor
class AlertViewModel: ObservableObject {
    @Published var flightIsRunning : Bool = false
    @Published var selectedDurationHours: Int = 0
    @Published var selectedDurationMinutes: Int = 0
    @Published var selectedIntervalMinutes: Int = 0
    
    @Published var hasPendingNotification : Int = 0
    
    /// The alert on the display. A new one takes the place of the one before.
    @Published private(set) var currentAlert : FlightAlert?
    @Published private(set) var alertCount = 0
    /// Flashes, and the alerts key shows its level, until the pilot presses that key
    @Published private(set) var acknowledged = true
    @Published private(set) var alertsWindowOpen = false

    // The answer, which the pilot asks for after finding their own
    @Published var answerOpen = false
    /// Those of the alert on screen. Several when the app can't know which one applies.
    @Published private(set) var checklists : [Checklist] = []
    /// The one shown: the only one, or the one chosen
    @Published var checklist : Checklist?
    @Published var doneSteps : Set<String> = []
    @Published private(set) var questions : [KnowledgeQuestion] = []
    var hasAnswer : Bool { !checklists.isEmpty || !questions.isEmpty }
    
    @Published var selectedAircraftName : String = FlightAlert.aircrafts.first?.aircraftName ?? "undefined"
    
    var durationMinutes : Int {
        get { selectedDurationHours * 60 + selectedDurationMinutes }
        set {
            selectedDurationHours = newValue / 60
            selectedDurationMinutes = newValue % 60
        }
    }
    private var duration : TimeInterval {
        get {
            return TimeInterval( 3600.0 * Double(selectedDurationHours) + 60.0 * Double(selectedDurationMinutes))
        }
        set {
            selectedDurationHours = Int(newValue / 3600)
            selectedDurationMinutes = Int((newValue - Double(selectedDurationHours * 3600)) / 60)
        }
    }
    private var interval : TimeInterval {
        get {
            return TimeInterval( 60.0 * Double(selectedIntervalMinutes))
        }
        set {
            selectedIntervalMinutes = Int(newValue / 60)
        }
    }
    
    private var aircraft : Aircraft {
        return Aircraft(aircraftName: self.selectedAircraftName)
    }
    var availableAircraftNames : [String] {
        return FlightAlert.aircrafts.map { $0.aircraftName }
    }
    
    var flight : Flight = Flight()
    let notificationManager : NotificationManager
    
    private var flightEnd: Task<Void, Never>?

    /// Stops the flight at its end time, while the app runs. `becameActive` does it otherwise.
    private func startTimer(){
        flightEnd?.cancel()
        let remaining = max(0, self.flight.end.timeIntervalSinceNow)
        flightEnd = Task { [weak self] in
            try? await Task.sleep(for: .seconds(remaining))
            guard !Task.isCancelled else { return }
            self?.stopFlight()
        }
    }

    init(notificationManager: NotificationManager? = nil) {
        if let notificationManager {
            self.notificationManager = notificationManager
        } else {
            self.notificationManager = AlertSimulatorApp.notificationManager
        }
        // Before anything can save them: the system may start the app in the background, which saves
        self.fromSettings()
        self.notificationManager.onOpen = { [weak self] tracked in
            self?.show(tracked.flightAlert)
        }
        
        // Check for alert data updates
        FlightAlert.checkForUpdates()
    }

    deinit {
        flightEnd?.cancel()
    }

    private func fromSettings() {
        // Version 1.3 could save 0, where it started
        let (duration, interval) = (Settings.shared.currentFlightDuration, Settings.shared.currentFlightInterval)
        self.duration = duration > 0 ? duration : 90 * 60
        self.interval = interval > 0 ? interval : 15 * 60
        
        self.selectedAircraftName = Settings.shared.currentAircraft.aircraftName
        self.flight = Flight(aircraft: self.aircraft,
                           duration: duration, 
                           interval: interval, 
                           start: Settings.shared.currentFlightStart,
                           end: Settings.shared.currentFlightEnd,
                           flightAlerts: Settings.shared.currentFlightAlerts)
        Logger.app.info("Settings loaded")
        self.flightIsRunning = self.flight.isRunning()
        if self.flightIsRunning {
            self.startTimer()
        }
    }

    // MARK: - App state

    func becameActive() {
        // The timer doesn't run in the background
        if self.flightIsRunning && !self.flight.isRunning() {
            self.stopFlight()
        }
        Task {
            await self.notificationManager.showMissed()
            await self.countPending()
        }
    }

    func enteredBackground() {
        self.notificationManager.enteredBackground()
        self.toSettings()
    }

    func show(_ alert: FlightAlert) {
        self.clearAlerts()
        self.currentAlert = alert
        // A situation or quiz is in its own window: nothing to acknowledge
        self.acknowledged = alert.level == nil
        self.checklists = self.alertAircraft.checklists(for: alert)
        self.checklist = self.checklists.count == 1 ? self.checklists.first : nil
        if alert.isKnowledgeQuestion {
            self.questions = self.alertAircraft.knowledgeQuestions?.questions(askedIn: alert.submessage ?? "") ?? []
        }
        self.alertCount += 1
    }

    /// Acknowledges a new alert and opens the Alerts window. Then opens and closes it.
    func pressAlertsKey() {
        if self.acknowledged {
            self.alertsWindowOpen.toggle()
        } else {
            self.acknowledged = true
            self.alertsWindowOpen = true
        }
    }

    /// The alert says which aircraft it is for: the one selected may not be loaded yet, or have changed
    private var alertAircraft : Aircraft {
        return self.currentAlert?.aircraft ?? self.aircraft
    }
    
    
    func toSettings() {
        Settings.shared.currentFlightDuration = self.duration
        Settings.shared.currentFlightInterval = self.interval
        Settings.shared.currentFlightStart = self.flight.start
        Settings.shared.currentFlightEnd = self.flight.end
        Settings.shared.currentFlightAlerts = self.flight.flightAlerts
        Settings.shared.currentAircraftName = self.selectedAircraftName
        Logger.app.info("Settings updated")
    }
    
    // Add validation result type
    enum FlightValidationError: String {
        case durationZero = "Flight duration must be greater than 0"
        case intervalZero = "Alert interval must be greater than 0"
        case intervalGreaterThanDuration = "Alert interval must be less than flight duration"
        case tooManyAlerts = "Too many alerts for one flight. Choose a longer interval or a shorter flight"
        case notificationsNotAuthorized = "Notifications are off for Alert Simulator. It needs them to send alerts while you use another app"
    }
    
    func openNotificationSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }
    
    /// Asks for the permission to notify the first time
    func validateFlightParameters() async -> [FlightValidationError] {
        var errors: [FlightValidationError] = []
        
        if duration <= 0 {
            errors.append(.durationZero)
        }
        
        if interval <= 0 {
            errors.append(.intervalZero)
        }
        
        if interval >= duration && duration > 0 && interval > 0 {
            errors.append(.intervalGreaterThanDuration)
        }
        
        if interval > 0 && duration / interval - 1 > Double(NotificationManager.maximumAlerts) {
            errors.append(.tooManyAlerts)
        }
        
        if await !notificationManager.requestAuthorization() {
            errors.append(.notificationsNotAuthorized)
        }
        return errors
    }
    
    func startFlight() {
        guard !flight.isRunning() else { return }
        
        // Calculate flight duration in seconds
        self.flight = Flight(aircraft: self.aircraft, 
                           duration: self.duration, 
                           interval: self.interval)
        // Start the flight
        self.flight.start(alertParameters: Settings.shared.alertParameters.withRandomTimes(interval: self.interval))
        self.toSettings()
        self.flightIsRunning = self.flight.isRunning()
        self.startTimer()
        let flight = self.flight
        Task { await self.notificationManager.scheduleAll(for: flight) }
    }
    func stopFlight() {
        self.notificationManager.cancelAll()
        flight.stop()
        self.flightIsRunning = self.flight.isRunning()
        flightEnd?.cancel()
        flightEnd = nil
        self.toSettings()
    }
    
    func generateSingleAlert() {
        // Generate an immediate alert and update the CAS message directly
        let alert = self.flight.immediateAlert(alertParameters: Settings.shared.alertParameters)
        self.show(alert.flightAlert)
    }
    
    func clearAlerts() {
        self.currentAlert = nil
        self.acknowledged = true
        self.alertsWindowOpen = false
        self.answerOpen = false
        self.checklists = []
        self.checklist = nil
        self.doneSteps = []
        self.questions = []
    }
    
    func countPending() async {
        self.hasPendingNotification = await self.notificationManager.pendingAlerts().count
    }
    
    /// Stops the flight: its alerts are for the aircraft before
    func updateAircraft() {
        // If aircraft change, make sure all current alerts are canceled
        self.stopFlight()
        self.clearAlerts()
        self.toSettings()
       
        // need to create new flight with the new plane
        self.flight = Flight(aircraft: self.aircraft, duration: self.duration, interval: self.interval)
    }
    
}
