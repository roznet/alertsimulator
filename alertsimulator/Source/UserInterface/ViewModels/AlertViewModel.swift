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

extension Notification.Name {
    static let aircraftChanged = Notification.Name("aircraftChanged")
}

@MainActor
class AlertViewModel: ObservableObject {
    @Published var flightIsRunning : Bool = false
    @Published var selectedDurationHours: Int = 0
    @Published var selectedDurationMinutes: Int = 0
    @Published var selectedIntervalMinutes: Int = 0
    
    @Published var hasPendingNotification : Int = 0
    
    @Published var casMessage : CASMessage = CASMessage()
    private(set) var currentAlert : FlightAlert?
    /// Those of the alert on screen. Several when the app can't know which one applies.
    @Published private(set) var checklists : [Checklist] = []
    var hasChecklist : Bool { !checklists.isEmpty }
    
    @Published var selectedAircraftName : String = FlightAlert.aircrafts.first?.aircraftName ?? "undefined"
    @Published var numberOfAlertForAircraft : Int = 0
    @Published var numberOfKnowledgeQuestionsForAircraft : Int = 0
    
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
    var alertManager : AlertManager = AlertManager()
    let notificationManager : NotificationManager
    
    private let intervalStep : Int = 1
    private let minuteStep : Int = 1
   
    var hourChoices : [Int] {
        Array(0..<10)
    }
    var minuteChoices : [Int] {
        let numberOfMinute = 60 / self.minuteStep
        return (0..<numberOfMinute).map { $0 * self.minuteStep }
    }
    var intervalChoices : [Int] {
        let numberOfInterval = 60 / intervalStep
        return (0..<numberOfInterval).map { $0 * intervalStep }
    }
    
    var selectedDurationDescription : String {
        return String(format: "%02d h %02d", selectedDurationHours, selectedDurationMinutes)
    }
    
    var selectedIntervalDescription : String {
        return String(format: "%02d m", selectedIntervalMinutes)
    }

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
        self.notificationManager.onOpen = { [weak self] tracked in
            self?.show(tracked.flightAlert)
        }
        
        // Check for alert data updates
        FlightAlert.checkForUpdates()
    }

    deinit {
        flightEnd?.cancel()
    }

    func fromSettings() {
        self.duration = Settings.shared.currentFlightDuration
        self.interval = Settings.shared.currentFlightInterval
        
        self.selectedAircraftName = Settings.shared.currentAircraft.aircraftName
        self.numberOfAlertForAircraft = self.aircraft.alerts.count
        self.numberOfKnowledgeQuestionsForAircraft = self.aircraft.knowledgeQuestions?.knowledgeQuestionsCount ?? 0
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
    }

    func show(_ alert: FlightAlert) {
        self.currentAlert = alert
        self.casMessage = alert.casMessage
        self.checklists = self.alertAircraft.checklists(for: alert)
    }

    /// The alert says which aircraft it is for: the one selected may not be loaded yet, or have changed
    private var alertAircraft : Aircraft {
        return self.currentAlert?.aircraft ?? self.aircraft
    }
    
    
    func updateFromFlight() {
        self.selectedAircraftName = self.flight.aircraft.aircraftName
        self.duration = self.flight.duration
        self.interval = self.flight.averageAlertInterval
        self.flightIsRunning = self.flight.isRunning()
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
        case notificationsNotAuthorized = "Notifications should be enabled to simulate flight alert in the background. Tap open Settings to enable, or cancel to simulate a single flight alert now"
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
        self.casMessage = CASMessage()
        self.checklists = []
        self.currentAlert = nil
    }
    
    func findAnswers(for questionsText: String) -> [String] {
        return alertAircraft.knowledgeQuestions?.findAnswers(for: questionsText) ?? []
    }
    
    func countPending() async {
        self.hasPendingNotification = await self.notificationManager.pendingAlerts().count
    }
    
    func updateAircraft() {
        // If aircraft change, make sure all current alerts are canceled
        self.numberOfAlertForAircraft = self.aircraft.alerts.count
        self.numberOfKnowledgeQuestionsForAircraft = self.aircraft.knowledgeQuestions?.knowledgeQuestionsCount ?? 0
        self.stopFlight()
        self.clearAlerts()
        self.toSettings()
       
        // need to create new flight with the new plane
        self.flight = Flight(aircraft: self.aircraft, duration: self.duration, interval: self.interval)
        NotificationCenter.default.post(name: .aircraftChanged, object: nil)
    }
    
}
