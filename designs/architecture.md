# Architecture

> The parts of the app and how a flight runs. Describes the code as it is.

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

Views: `ContentView` shows the display (`PFDView`) with the softkeys (`SoftkeyBar`) and, on request, the checklist or answers
(`AnswerPanel`). See `cas-screen.md`. `TimerView` and `SettingsView` (Setup) are sheets.

`NotificationManager` hands alerts to `AlertViewModel` through `onOpen`, and posts `notificationWereUpdated` when the scheduled ones
change.

`AlertViewModel` loads the settings in its `init`, before anything can save them: the system may start the app in the background.

## A flight

1. **Start:** duration and interval are checked and notification permission is requested. `Flight.computeAlerts`
   draws **all** alerts up front, one per interval, up to 40% of it early or late.
2. All are saved to UserDefaults and scheduled as local notifications.
3. **An alert is shown** when the user taps its notification (`notifications.md`), or with "Alert now", which bypasses notifications.
4. **End:** the clock, or "Stop alerts", cancels what is pending. Changing aircraft in Setup stops it too, and says so.

`Flight` supports a protected time at the start and the end, but it isn't
set outside the tests (`modernization.md`, finding 3).

## Drawing

With probability `knowledgeQuestionProportion`, up to three questions of one section, as an alert with `uid` -2.
Otherwise first the type: with `situationProportion` (a share of **all** alerts) a situation or memory item, else a CAS message.
Then one alert of that type, weighted by its priority's multiplier (`none` is 0, never drawn). By default 75% CAS, 15% situations,
10% quizzes. Without the first step, situations were a third of the G6 alerts, as all are high or medium. An aircraft that has
none of a type gets the others. The last
`alertRepeatThreshold` alerts are left out. That memory is lost at each start: it doesn't span flights.

## What is saved

UserDefaults only: aircraft, current flight with its alerts, drawing parameters, data
version and last update check. There is **no history**: once an alert is cleared, nothing records it was given.
