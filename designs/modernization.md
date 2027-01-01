# Modernization: review and plan

> Review of version 1.3 and a proposed plan. **Status (2026-12-30): phases 0 to 3 built,
> to be checked on an iPad. Left: finding 3 (quiet time), part of 14 and 17, 18, own sounds, "Repeat in 5 min", pause, `data/CHECKLIST_README.md`, and
> phases 4 (history) and 5 (more checklists).**

**Method:** all the Swift code, data and tools were read, and the data findings computed by script. The app wasn't run (no Xcode
in the cloud), so faults of behaviour are read from the code and need a check on a device.
**Use** (owner, 2026-12-30): alone, in cruise, on an iPad with ForeFlight in front. The way in is a tap on a notification. A random alert that looks like the CAS, then the pilot finds
the checklist, thinks through the decision and locates the controls. See `CLAUDE.md`.
**Related:** `architecture.md`, `notifications.md`, `alert-data.md`.

## 1. In short

The idea and the data are good and the model is small. Fix what the app teaches first, then notifications, then rebuild the
one screen. Don't start with the looks: a better looking app that opens the wrong checklist is worse.

| Question | Proposal |
|---|---|
| Rewrite? | Keep the model types and data. Rewrite `NotificationManager` and the view model, and rebuild the UI (about 2,000 lines, a fifth of it unused) |
| Process | Lighter than ConnectStats: this file set, CI that runs the tests, one `implement-issue` skill. No review bot, migrations or fixture app until needed |
| What to improve most | The likeness to the CAS, full screen, and an alert that comes as a surprise |

## 2. Findings

As found in version 1.3. The status above says which are fixed.

### Affects the training

1. **Wrong or uncertain checklist for 12 of 48 S22TG6 CAS alerts** (6 open the wrong steps, 1 the wrong section with the same steps, 5 are ambiguous). `AlertViewModel.swift:254`,
   details in `alert-data.md`.
2. **Alerts are not random in time.** `Settings.alertParameters` never sets `randomOffsetRange`, so it is 0 and alerts come at
   exact intervals. The screen also shows the time of the next one.
3. **Quiet time is not connected.** `startFlight` doesn't pass `protectedStart` or `protectedEnd`. Minor: the app is started in
   cruise, so it only matters when the time set runs into the descent.
4. **The notification doesn't read like the CAS**: "emergency cas / M BUS 1", without `submessage`.

### Reliability

5. The flight may not end by itself, and ends late after a relaunch.
6. **Taps that launch the app can be lost**, and shared state is changed from several threads. This is the main way in: behind a
   large app in front, iPadOS can end this one to free memory, and the tap then has to launch it.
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

16. (Fixed.) `testKnowledgeQuestionIntegration` fails by chance about 1 run in 13, `testNotificationHandling` can hang, and the
    scheme names a missing target. All must go before CI can be trusted.
17. Files are decoded again on each access, including 300 KB of checklists when an alert is shown.
18. Swift 5 mode hides the threading faults. RZUtils and FMDB are there for two property wrappers and a logger.

## 3. Target

### Alert delivery

- **Content:** as on the CAS: title the message (`M BUS 1`), subtitle `WARNING` or `CAUTION`, body the submessage.
- **Time Sensitive** level, with its entitlement, to get through Focus. It doesn't override the silent switch.
- **Own sounds**, one for warnings and one for cautions. Audibility in a headset needs a try in the aircraft.
- **Action:** Repeat in 5 min, for when real work comes first. Tapping opens the CAS screen. No checklist action: it would give the answer away.
- **Everything needed in `userInfo`** (alert uid, flight id), so a tap never depends on state loaded in time.
- **Foreground:** show the alert full screen with sound and haptic, no banner. On becoming active, also read
  delivered notifications and show the last one not seen.
- **At most 60 scheduled.** Refuse shorter intervals for long flights rather than refill in the background, which iOS doesn't guarantee.
- **State from the clock:** a flight runs if now is before its end. A timer only refreshes the screen.
- **Permission** requested at the first start, with a line that says why.

Considered: **AlarmKit** (iOS 26) gets through silent mode and Focus, but it is made for alarms, has no silent option, and
developers report late alarms when many are scheduled. Try it only if Time Sensitive proves too easy to miss.
**Live Activity:** optional, later, for the time left in the flight. It must not show the next alert. A **Watch** app isn't needed:
notifications and their actions are mirrored.

### Screens

1. **CAS (main screen):** the whole screen is the display: message at the top, alerts window at the bottom, softkey that lights
   up red or amber. Quiet when there is no alert. Pressing the softkey opens and clears the alerts window, as in the aircraft. It
   follows the layout of the aircraft chosen where they differ; details in `cas-screen.md`.
2. **Controls,** in a small bar or sheet over it: **Alert now** (as important as the timer: the app is for quiet moments), or time and
   "about every N min" with Start, Pause and Stop. Aircraft and mix of cautions, warnings and questions behind it. Last values kept.
3. **Checklist, on request:** opened once the pilot has found their own, to compare. Steps can be ticked. For questions: one at a time, then reveal.
4. **History, small:** the list of alerts given, to look at again on the ground, with a mark for "review this one" that makes it
   come back more often. No scores or response times.

iPad is the main device: CAS and checklist side by side in landscape, one above the other in portrait. A `Theme` with named colours, as in ConnectStats, in light and dark; the CAS is always black.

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
| 3. Screens | CAS full screen, controls, checklist, iPad | Works at the largest text sizes and in landscape |
| 4. History | Alerts given, "review this one", draws that favour those | |
| 5. Data | Checklists for SF50 and S22TG7 (situations of the S22TG6: done), source in a text format that can be reviewed in a diff | |

Phases 0 to 2 are worth a release (1.4) by themselves.

## 5. Decisions for the owner

| Question | Recommended |
|---|---|
| Minimum iOS | 18 until phase 3, then 26 for the new design, as ConnectStats |
| Who flies with it? | **Decided:** alone, in cruise. No quiet time by default, 15 min interval |
| "Simulated" labels? | **Decided:** no. The whole app is a simulator |
| Reference for the CAS screen | **Given** for the G6, see `cas-screen.md`. Still needed for the other aircraft |
| On ground or in flight for `CHT`, `FUEL FLOW`, `START ENGAGED` | Show both, labelled: the app can't know the phase |
| Pilot's review of the alert to checklist links | Needed: an agent can propose them, not approve them |
| Spreadsheet or text as source | CSV in the repo: an agent and a diff can read it, and Excel still opens it |
