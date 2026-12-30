//  MIT License
//
//  Created on 28/12/2024 for alertsimulator
//
//  Copyright (c) 2024 Brice Rosenzweig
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
import UserNotifications
import OSLog

extension Notification.Name {
    /// The scheduled alerts changed: count them again
    static let notificationWereUpdated = Notification.Name("notificationWereUpdated")
}

/// What the app uses of `UNUserNotificationCenter`, so tests can stand in for it.
@MainActor
protocol UserNotificationCenter: AnyObject {
    var delegate: UNUserNotificationCenterDelegate? { get set }

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool
    func add(_ request: UNNotificationRequest) async throws
    func pendingRequests() async -> [UNNotificationRequest]
    func removePendingRequests(withIdentifiers identifiers: [String])
    func removeAllPendingRequests()
    /// Notifications that came and that the user has not opened
    func deliveredRequests() async -> [UNNotificationRequest]
    func removeAllDelivered()
}

@MainActor
final class SystemNotificationCenter: UserNotificationCenter {
    private let center = UNUserNotificationCenter.current()

    var delegate: UNUserNotificationCenterDelegate? {
        get { center.delegate }
        set { center.delegate = newValue }
    }

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        try await center.requestAuthorization(options: options)
    }
    func add(_ request: UNNotificationRequest) async throws {
        try await center.add(request)
    }
    func pendingRequests() async -> [UNNotificationRequest] {
        await center.pendingNotificationRequests()
    }
    func removePendingRequests(withIdentifiers identifiers: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }
    func removeAllPendingRequests() {
        center.removeAllPendingNotificationRequests()
    }
    func deliveredRequests() async -> [UNNotificationRequest] {
        await center.deliveredNotifications().map { $0.request }
    }
    func removeAllDelivered() {
        center.removeAllDeliveredNotifications()
    }
}

/// Schedules the alerts of a flight, and hands over the one to show. See `designs/notifications.md`.
@MainActor
final class NotificationManager: NSObject {
    /// iOS keeps 64 pending notifications per app, and which ones it drops beyond that isn't certain
    static let maximumAlerts = 60

    private let center: UserNotificationCenter

    /// Shows an alert. One that comes before this is set, as when a tap launches the app, waits for it.
    var onOpen: ((TrackedAlert) -> Void)? {
        didSet { handOver() }
    }
    private var waiting: TrackedAlert?

    /// The user chose an alert since the app came to the front: a missed one must not replace it
    private var openedByTap = false

    /// Changes when the scheduled alerts are replaced, so that a scheduling still under way stops
    private var schedule = 0

    init(center: UserNotificationCenter? = nil) {
        if let center {
            self.center = center
        } else {
            self.center = SystemNotificationCenter()
        }
        super.init()
        self.center.delegate = self
    }

    // MARK: - Scheduling

    /// Asks the user the first time, then gives their answer
    func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            Logger.app.error("No authorization \(error)")
            return false
        }
    }

    func cancelAll() {
        schedule += 1
        center.removeAllPendingRequests()
        NotificationCenter.default.post(name: .notificationWereUpdated, object: nil)
    }

    func scheduleAll(for flight: Flight) async {
        cancelAll()
        let current = schedule
        for tracked in flight.flightAlerts.prefix(Self.maximumAlerts) {
            let delay = tracked.date.timeIntervalSinceNow
            guard delay > 0 else { continue }
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: tracked.identifier, content: tracked.notificationContent, trigger: trigger))
            } catch {
                Logger.app.error("Error adding request \(error)")
            }
            guard current == schedule else {
                center.removePendingRequests(withIdentifiers: [tracked.identifier])
                return
            }
        }
        NotificationCenter.default.post(name: .notificationWereUpdated, object: nil)
    }

    func pendingAlerts() async -> [TrackedAlert] {
        await center.pendingRequests().compactMap { TrackedAlert(request: $0) }
    }

    // MARK: - Showing

    /// The user tapped a notification
    func opened(_ request: UNNotificationRequest) {
        guard let tracked = TrackedAlert(request: request) else {
            Logger.app.error("No alert in notification \(request.identifier)")
            return
        }
        openedByTap = true
        show(tracked)
    }

    /// A notification came while the app was in front
    func arrived(_ request: UNNotificationRequest) {
        if let tracked = TrackedAlert(request: request) {
            show(tracked)
        }
    }

    /// The app came to the front: shows the last alert that came and was not opened
    func showMissed() async {
        let missed = await center.deliveredRequests().compactMap { TrackedAlert(request: $0) }
        center.removeAllDelivered()
        if !openedByTap, let last = missed.max(by: { $0.date < $1.date }) {
            show(last)
        }
    }

    func enteredBackground() {
        openedByTap = false
    }

    private func show(_ tracked: TrackedAlert) {
        waiting = tracked
        handOver()
    }

    private func handOver() {
        guard let onOpen, let tracked = waiting else { return }
        waiting = nil
        onOpen(tracked)
    }
}

// The system can call these from any thread
extension NotificationManager: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let request = notification.request
        Task { @MainActor in
            self.arrived(request)
            // No banner: the alert is on the screen
            completionHandler(.sound)
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let request = response.notification.request
        Task { @MainActor in
            self.opened(request)
            completionHandler()
        }
    }
}
