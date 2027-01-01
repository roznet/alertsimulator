import SwiftUI
import Testing
import UIKit
@testable import alertsimulator

private let folder = ProcessInfo.processInfo.environment["SCREENSHOTS"]

/// Draws the real screens to PNG files, for whoever can't run the app. CI keeps them as the `screenshots` artifact.
@MainActor @Suite(.serialized, .enabled(if: folder != nil)) struct ScreenshotTests {
    private static let sizes: [(name: String, size: CGSize)] = [
        ("ipad-landscape", CGSize(width: 1180, height: 820)),
        ("ipad-portrait", CGSize(width: 820, height: 1180)),
        ("ipad-split", CGSize(width: 590, height: 820)),
        ("iphone-portrait", CGSize(width: 393, height: 780)),
        ("iphone-landscape", CGSize(width: 780, height: 393)),
    ]

    private func save(_ view: some View, _ name: String, size: CGSize) async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = UIHostingController(rootView: view)
        window.isHidden = false
        defer { window.isHidden = true }
        try await Task.sleep(for: .seconds(0.6))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            window.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: true)
        }
        let url = URL(fileURLWithPath: try #require(folder))
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try #require(image.pngData()).write(to: url.appendingPathComponent("\(name).png"))
    }

    private func model(_ message: String? = nil, _ category: FlightAlert.Category = .emergency) throws -> AlertViewModel {
        let model = AlertViewModel(notificationManager: NotificationManager(center: MockNotificationCenter()))
        model.selectedAircraftName = "S22TG6"
        if let message {
            model.show(try #require(Aircraft(aircraftName: "S22TG6").alerts.first { $0.trimmedMessage == message && $0.category == category }))
        }
        return model
    }

    @Test func screens() async throws {
        for (name, size) in Self.sizes {
            try await save(ContentView(alertViewModel: try model()), "\(name)-1-quiet", size: size)

            let warning = try model("OIL PRESS")
            try await save(ContentView(alertViewModel: warning), "\(name)-2-new", size: size)
            warning.pressAlertsKey()
            try await save(ContentView(alertViewModel: warning), "\(name)-3-open", size: size)
            warning.answerOpen = true
            try await save(ContentView(alertViewModel: warning), "\(name)-4-checklist", size: size)

            let situation = try model("AHRS Failed")
            try await save(ContentView(alertViewModel: situation), "\(name)-7-situation", size: size)
            situation.answerOpen = true
            try await save(ContentView(alertViewModel: situation), "\(name)-7b-situation-checklist", size: size)
            var manager = AlertManager()
            let quiz = try model()
            quiz.show(manager.drawNextAlert(alertParameters: AlertParameters(knowledgeQuestionProportion: 1)))
            try await save(ContentView(alertViewModel: quiz), "\(name)-8-quiz", size: size)
            quiz.answerOpen = true
            try await save(ContentView(alertViewModel: quiz), "\(name)-9-answers", size: size)
        }
        let (name, size) = Self.sizes[0]
        let caution = try model("ALT 1", .abnormal)
        caution.answerOpen = true
        try await save(ContentView(alertViewModel: caution), "\(name)-5-caution", size: size)
        let several = try model("CHT")
        several.answerOpen = true
        try await save(ContentView(alertViewModel: several), "\(name)-6-choice", size: size)

        let setup = try model()
        setup.selectedIntervalMinutes = 15
        setup.durationMinutes = 90
        try await save(TimerView(alertViewModel: setup).preferredColorScheme(.dark), "sheet-timer", size: CGSize(width: 600, height: 700))
        try await save(SettingsView(alertViewModel: setup).preferredColorScheme(.dark), "sheet-setup", size: CGSize(width: 600, height: 900))
    }
}
