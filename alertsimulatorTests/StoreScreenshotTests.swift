import SwiftUI
import Testing
import UIKit
@testable import alertsimulator

private let folder = ProcessInfo.processInfo.environment["STORE_SCREENSHOTS"]

/// The screenshots of the App Store page, at the full size of the device. Run on an iPad Pro 13-inch and an iPhone Pro Max with
/// `TEST_RUNNER_STORE_SCREENSHOTS=<folder>`, for a release whose screens changed. CI doesn't.
@MainActor @Suite(.serialized, .enabled(if: folder != nil)) struct StoreScreenshotTests {
    private func save(_ model: AlertViewModel, _ name: String) async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let screen = scene.screen.bounds.size
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        // The iPad lies on its side in the aircraft
        let size = isPad ? CGSize(width: max(screen.width, screen.height), height: min(screen.width, screen.height)) : screen
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = UIHostingController(rootView: ContentView(alertViewModel: model))
        window.isHidden = false
        defer { window.isHidden = true }
        try await Task.sleep(for: .seconds(0.6))
        let format = UIGraphicsImageRendererFormat()
        format.scale = scene.screen.scale
        // The App Store refuses images with transparency
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            window.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: true)
        }
        let url = URL(fileURLWithPath: try #require(folder))
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try #require(image.pngData()).write(to: url.appendingPathComponent("\(isPad ? "ipad" : "iphone")-\(name).png"))
    }

    private func model(_ message: String, _ category: FlightAlert.Category = .emergency) throws -> AlertViewModel {
        let model = AlertViewModel(notificationManager: NotificationManager(center: MockNotificationCenter()))
        model.selectedAircraftName = "S22TG6"
        model.show(try #require(Aircraft(aircraftName: "S22TG6").alerts.first {
            $0.trimmedMessage == message && $0.category == category && $0.priority != .none
        }))
        return model
    }

    @Test func store() async throws {
        let warning = try model("OIL PRESS")
        warning.pressAlertsKey()
        try await save(warning, "1-warning")
        warning.answerOpen = true
        try await save(warning, "2-checklist")
        try await save(try model("Engine Failed"), "3-situation")

        let questions = Aircraft(aircraftName: "S22TG6").knowledgeQuestions(for: "Icing").prefix(3)
        let quiz = AlertViewModel(notificationManager: NotificationManager(center: MockNotificationCenter()))
        quiz.selectedAircraftName = "S22TG6"
        quiz.show(FlightAlert(category: .normal, action: .review, alertType: .situation, message: "Icing" + FlightAlert.knowledgeQuestionSuffix,
                              uid: FlightAlert.knowledgeQuestionUid, submessage: questions.map { "Q: \($0.question)" }.joined(separator: "\n\n"),
                              aircraftName: "S22TG6"))
        try await save(quiz, "4-quiz")
    }
}
