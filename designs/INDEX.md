# Alert Simulator

> iOS app that sends simulated cockpit alerts during a flight, for pilot training

## Modules

### architecture
The parts of the app, how a flight runs from start to end, what is saved, and what is dead code. Start here.
Key exports: `AlertViewModel`, `Flight`, `AlertManager`, `Settings`
→ Full doc: architecture.md

### notifications
How alerts are scheduled, delivered and opened today, what the app does in each state, and the known faults.
Key exports: `NotificationManager`, `UserNotificationCenter`, `TrackedAlert`
→ Full doc: notifications.md

### alert-data
Alerts, checklists and questions: formats, how they are produced, remote update, and how an alert finds its checklist.
Key exports: `FlightAlert`, `Checklist`, `KnowledgeQuestions`, `AlertsToSimulate.json`
→ Full doc: alert-data.md

### modernization
Review of the app (2026-12) and proposed plan: findings by severity, target design, phases, open decisions. Not built.
→ Full doc: modernization.md
