///  MIT License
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

import SwiftUI

struct ContentView: View {
    @StateObject private var alertViewModel: AlertViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingTimer = false
    @State private var showingSetup = false

    init() {
        _alertViewModel = StateObject(wrappedValue: AlertViewModel())
    }

    init(alertViewModel: AlertViewModel) {
        _alertViewModel = StateObject(wrappedValue: alertViewModel)
    }

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                display(in: geometry.size)
                SoftkeyBar(keys: keys, alertsKey: alertsKey, blanks: geometry.size.width >= 700 ? 4 : 0)
            }
        }
        .background(.black)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showingTimer) {
            TimerView(alertViewModel: alertViewModel)
        }
        .sheet(isPresented: $showingSetup) {
            SettingsView(alertViewModel: alertViewModel)
        }
        .onAppear {
            alertViewModel.fromSettings()
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active: alertViewModel.becameActive()
            case .background: alertViewModel.enteredBackground()
            default: break
            }
        }
        .onChange(of: alertViewModel.alertCount) {
            // An alert that comes must be seen
            showingTimer = false
            showingSetup = false
        }
        .onReceive(NotificationCenter.default.publisher(for: .notificationWereUpdated)) { _ in
            Task { await alertViewModel.countPending() }
        }
    }

    @ViewBuilder
    private func display(in size: CGSize) -> some View {
        let pfd = PFDView(alertViewModel: alertViewModel)
        if alertViewModel.answerOpen {
            let panel = AnswerPanel(alertViewModel: alertViewModel)
            switch PFDLayout.panel(in: size) {
            case .beside:
                HStack(spacing: 0) {
                    panel.frame(width: size.width / 2)
                    pfd
                }
            case .above:
                VStack(spacing: 0) {
                    panel.frame(height: size.height * 0.52)
                    pfd
                }
            case .over:
                panel
            }
        } else {
            pfd
        }
    }

    private var keys: [Softkey] {
        let timer = Softkey(title: "Timer") { showingTimer = true }
        guard let alert = alertViewModel.currentAlert else {
            return [Softkey(title: "Alert now") { alertViewModel.generateSingleAlert() },
                    Softkey(title: "Setup") { showingSetup = true },
                    timer]
        }
        return [Softkey(title: alert.isKnowledgeQuestion ? "Answers" : "Checklist",
                        look: alertViewModel.answerOpen ? .white : .normal,
                        enabled: alertViewModel.hasAnswer) { alertViewModel.answerOpen.toggle() },
                Softkey(title: "Clear") { alertViewModel.clearAlerts() },
                timer]
    }

    /// Shows the level of a new alert until it is pressed
    private var alertsKey: Softkey {
        let action = { alertViewModel.pressAlertsKey() }
        guard let level = alertViewModel.currentAlert?.level, !alertViewModel.acknowledged else {
            return Softkey(title: "Alerts", look: alertViewModel.alertsWindowOpen ? .white : .normal, action: action)
        }
        switch level {
        case .warning: return Softkey(title: level.rawValue, look: .warning, action: action)
        case .caution: return Softkey(title: level.rawValue, look: .caution, action: action)
        case .advisory, .message: return Softkey(title: level.rawValue, look: .white, action: action)
        }
    }
}

#Preview {
    ContentView()
}
