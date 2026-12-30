# Architecture

> The parts of the app and how a flight runs. Describes the code as it is (version 1.3).

## Parts

| Type | Role |
|---|---|
| `AlertSimulatorApp`, `AppDelegate` | Entry. Owns the one `NotificationManager` as a static |
| `AlertViewModel` | All UI state and actions, shared by every view. Owns the current `Flight` |
| `Flight` (struct) | Start, end, interval, and the list of alerts drawn for it |
| `AlertManager` (struct) | Draws alerts at random, weighted by priority, avoiding recent ones |
| `FlightAlert` | One alert definition. Also loads and updates the alert file (static functions) |
| `TrackedAlert` | An alert with a date and a notification identifier |
| `NotificationManager` | Wraps `UNUserNotificationCenter`. See `notifications.md` |
| `Aircraft` | A name; its alerts, checklists and questions are read from file **on every access** |
| `Settings` | Static, property wrappers over UserDefaults |

Views: `ContentView` stacks `AircraftView`, `FlightControlView`, `TimerPickerView`, `NotificationsView` and `CASView`
in one screen, without scrolling. Checklist, answers and settings are sheets.

Parts talk through `AlertViewModel` and three `NotificationCenter` names: `didReceiveSimulatedAlert` (show this
alert), `notificationWereUpdated` (count pending ones again) and `aircraftChanged` (nobody listens).

## A flight

1. **Start:** duration and interval are checked and notification permission is requested. `Flight.computeAlerts`
   draws **all** alerts up front, one per interval; the first comes one interval after the start.
2. All are saved to UserDefaults and scheduled as local notifications.
3. **An alert is shown** in `CASView` when the user taps its notification, or with "Run One Now", which bypasses notifications.
4. **End:** a `Timer`, or "Stop Flight", cancels what is pending. Changing aircraft stops the flight without asking.

`Flight` supports a protected time at the start and the end, and `AlertParameters` a random offset. Neither is
set outside the tests (`modernization.md`, findings 2 and 3).

## Drawing

With probability `knowledgeQuestionProportion`, three questions of one section, as an alert with `uid` -2.
Otherwise an alert weighted by its priority's multiplier (`none` is 0, never drawn). The last
`alertRepeatThreshold` alerts are left out. That memory is lost at each start: it doesn't span flights.

## What is saved

UserDefaults only: aircraft, current flight with its alerts, tracked notifications, drawing parameters, data
version and last update check. There is **no history**: once an alert is cleared, nothing records it was given.

## Dead code

`PrimaryFlightDisplayView`, `AltitudeView`, `AltitudeTapeView`, `AirspeedTapeView`, `AirplaneAttitude` (an attitude
display never connected), `CASViewModel`, `ValidationAlert` (the modifier is used), `getPendingNotificationsOLD`,
`AlertSimulatorApp.worker`, `aircraftChanged`, the remote notification handler, and the push and macOS sandbox entitlements.
