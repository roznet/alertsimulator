# Modernization: review and plan

> Review of version 1.3 and a proposed plan. **Status: proposal, nothing built (2026-12-30).**

**Method:** all the Swift code, data and tools were read, and the data findings computed by script. The app wasn't run (no Xcode
in the cloud), so faults of behaviour are read from the code and need a check on a device.
**Related:** `architecture.md`, `notifications.md`, `alert-data.md`.

## 1. In short

The idea and the data are good and the model is small. Fix what the app teaches first, then notifications, then rebuild the
one screen. Don't start with the looks: a better looking app that opens the wrong checklist is worse.

| Question | Proposal |
|---|---|
| Rewrite? | Keep the model types and data. Rewrite `NotificationManager` and the view model, and rebuild the UI (about 2,000 lines, a fifth of it unused) |
| Process | Lighter than ConnectStats: this file set, CI that runs the tests, one `implement-issue` skill. No review bot, migrations or fixture app until needed |
| Biggest gap in the product | Nothing records what was practised. A debrief is worth more than any widget |

## 2. Findings

### Affects the training

1. **Wrong or uncertain checklist for 12 of 48 S22TG6 CAS alerts** (6 open the wrong steps, 1 the wrong section with the same steps, 5 are ambiguous). `AlertViewModel.swift:254`,
   details in `alert-data.md`.
2. **Alerts are not random in time.** `Settings.alertParameters` never sets `randomOffsetRange`, so it is 0 and alerts come at
   exact intervals. The screen also shows the time of the next one.
3. **No protected phases.** `startFlight` doesn't pass `protectedStart` or `protectedEnd`: a simulated engine fire can come
   during the approach. The code supports them and the tests cover them.
4. **An alert can't be understood from its notification**: "emergency cas / M BUS 1", without `submessage`, and
   nothing says it is simulated.

### Reliability

5. The flight may not end by itself, and ends late after a relaunch.
6. Taps that launch the app can be lost, and shared state is changed from several threads.
7. More than 64 alerts can be scheduled.
8. An alert that arrives with the app in front, or whose banner is missed, isn't shown.

### Interface

9. First launch shows 0h 0m and an interval of 0, so "Start Flight" answers with an error.
10. The title is always "Configure Flight Alerts", even in flight. Setup takes most of the screen; the alert, the
    point of the app, gets what is left. Nothing scrolls: small phones, landscape and large text are cut off.
11. Without permission, the alert is titled "Invalid Flight Parameters" and its "Cancel" button runs an alert.
12. Changing aircraft in flight ends the flight without asking.
13. Two buttons open the same checklist. Answers all show at once, so there is no self-test. Checklist steps can't be ticked.
14. "Reset" sets knowledge questions to 0%, but the initial value is 10%. Multipliers are implementation details
    shown as settings.
15. No accessibility labels, no haptics, colours fixed in each view.

### Code and tests

16. `testKnowledgeQuestionIntegration` fails by chance about 1 run in 13, `testNotificationHandling` can hang, and the
    scheme names a missing target. All must go before CI can be trusted.
17. Files are decoded again on each access, including 300 KB of checklists when an alert is shown.
18. Swift 5 mode hides the threading faults. RZUtils and FMDB are there for two property wrappers and a logger.

## 3. Target

### Alert delivery

- **Content:** title `SIMULATED WARNING` or `SIMULATED CAUTION`, subtitle the CAS message, body the submessage.
- **Time Sensitive** level, with its entitlement, to get through Focus. It doesn't override the silent switch.
- **Own sounds**, one for warnings and one for cautions. They must not copy a real aircraft's warning: the pilot has to
  know at once that it's the phone. Audibility in a headset needs a try in the aircraft.
- **Actions:** Handled, Show checklist, Repeat in 5 min. "Handled" records the time without opening the app.
- **Everything needed in `userInfo`** (alert uid, flight id), so a tap never depends on state loaded in time.
- **Foreground:** show the alert full screen with sound and haptic, no banner. On becoming active, also read
  delivered notifications and show the last one not handled.
- **At most 60 scheduled.** Refuse shorter intervals for long flights rather than refill in the background, which iOS doesn't guarantee.
- **State from the clock:** a flight runs if now is before its end. A timer only refreshes the screen.
- **Permission** requested at the first start, with a line that says why.

Considered: **AlarmKit** (iOS 26) gets through silent mode and Focus, but it is made for alarms, has no silent option, and
developers report late alarms when many are scheduled. Try it only if Time Sensitive proves too easy to miss.
**Live Activity:** optional, later, for the time left in the flight. It must not show the next alert. A **Watch** app isn't needed:
notifications and their actions are mirrored.

### Screens

1. **Setup:** aircraft, flight time and "about every N min" as presets with fine adjustment, quiet time at start and end,
   mix of cautions, warnings and questions. One large Start button. Last values kept, 1 h 30 and 15 min at first.
2. **In flight:** dark and calm. Time left, alerts given so far, pause, stop. A **pause** is needed: real work comes first.
3. **Alert:** looks like the CAS window: black, red or amber, large text readable at arm's length, a permanent "SIMULATED" mark.
   One main button, "Handled", then the checklist, whose steps can be ticked. Questions show one at a time: question, reveal, knew it or not.
4. **Debrief:** what came, time to respond, own rating, checklist to review. Then a history per aircraft, and draws
   that favour what was missed. This also makes the app useful on the ground.

iPad: alert and checklist side by side. A `Theme` with named colours, as in ConnectStats, in light and dark; the alert screen is always dark.

### Code

- `@Observable` model on the main actor, Swift 6 mode. Notifications behind an async protocol, with clock and random generator injected.
- `AlertCatalog` loads and indexes the data once. SwiftData, or a Codable file, for the history.
- Plain wrappers for UserDefaults and `Logger` instead of RZUtils. **Keep the existing keys**, so users keep their settings.

## 4. Phases

Each is one or two PRs and leaves the app working.

| Phase | Content | Done when |
|---|---|---|
| 0. Safety net | Fix the three test problems, CI running the tests on each push, a data check in Python (matching, spaces, unique uids), delete dead code and unused entitlements, correct the READMEs | CI is green and fails when a checklist match is ambiguous and not listed |
| 1. Right content | Findings 1 to 4 on the current screen | Every S22TG6 CAS alert opens the right checklist, a choice, or none |
| 2. Notifications | Findings 5 to 8, new content, actions, sounds | Checked on a phone: locked, killed, in front, Focus on, icon instead of banner |
| 3. Screens | Setup, in flight, alert, checklist, iPad | Works at the largest text sizes and in landscape |
| 4. Debrief | History, ratings, draws that favour what was missed | |
| 5. Data | Checklists for SF50 and S22TG7, checklists for situations, source in a text format that can be reviewed in a diff | |

Phases 0 to 2 are worth a release (1.4) by themselves.

## 5. Decisions for the owner

| Question | Recommended |
|---|---|
| Minimum iOS | 18 until phase 3, then 26 for the new design, as ConnectStats |
| Who flies with it: alone, or with an instructor or safety pilot? | Decides how loud and frequent the defaults are. Until known: quiet for the first and last 10 min, 15 min interval |
| On ground or in flight for `CHT`, `FUEL FLOW`, `START ENGAGED` | Show both, labelled: the app can't know the phase |
| Pilot's review of the alert to checklist links | Needed: an agent can propose them, not approve them |
| Spreadsheet or text as source | CSV in the repo: an agent and a diff can read it, and Excel still opens it |
