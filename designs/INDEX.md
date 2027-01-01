# Alert Simulator

> iOS app that sends simulated cockpit alerts during a flight, for pilot training

## Modules

### architecture
The parts of the app, how a flight runs from start to end, and what is saved. Start here.
Key exports: `AlertViewModel`, `Flight`, `AlertManager`, `Settings`
→ Full doc: architecture.md

### notifications
How alerts are scheduled, delivered and opened, what the app does in each state, and the rules that keep it reliable.
Key exports: `NotificationManager`, `UserNotificationCenter`, `TrackedAlert`
→ Full doc: notifications.md

### alert-data
Alerts, checklists and questions: formats, how they are produced, remote update, and how an alert finds its checklist.
Key exports: `FlightAlert`, `Checklist`, `KnowledgeQuestions`, `AlertsToSimulate.json`
→ Full doc: alert-data.md

### cas-screen
The aircraft display the main screen imitates, element by element, its behaviour and layouts. Read before touching the views.
Key exports: `PFDView`, `SoftkeyBar`, `AnswerPanel`, `PFDLayout`, `CASLevel`
→ Full doc: cas-screen.md

### modernization
Review of the app (2026-12) and proposed plan: findings by severity, target design, phases, open decisions, and what is done.
→ Full doc: modernization.md

### release
Steps to put a version in the App Store, and the texts of its page.
→ Full doc: release.md
