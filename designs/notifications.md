# Notifications

> How an alert reaches the pilot. Describes the code as it is (version 1.3), then its known faults.

## Flow

- Permission (alert, sound, badge) is requested at launch when `NotificationManager` is created, before the user
  knows why, and again for every alert scheduled (`scheduleNext`), where it acts as a check.
- `scheduleAll` cancels everything, then adds one request per alert with a time interval trigger.
- The request holds only an identifier. The alert is found through `trackedNotifications`, a dictionary saved
  to UserDefaults and reloaded at launch.
- Content: title `"\(category) \(alertType)"` ("emergency cas"), body `message`, default sound. No subtitle,
  category, actions, thread, interruption level or user info.

## What happens to an alert

| App state | What the user sees |
|---|---|
| Background or locked | Banner with the default sound. Tapping it opens the app on the alert |
| Same, but the app is opened from its icon | The alert is **not** shown: delivered notifications are never read |
| In front | Banner over the app. `CASView` **keeps the old alert** until the banner is tapped (`willPresent` only sets presentation options) |
| A Focus is on | Silenced, unless the user allowed the app |

The first row is how the owner uses it: ForeFlight in front on an iPad, this app behind. When iPadOS has ended the app
in the meantime, the tap launches it, so the launch path must be as reliable as the resume path.

By default a banner leaves after a few seconds. The app can't change that; the user can, in the iPad's Settings, Notifications, Alert
Simulator, Banner Style: Persistent. Worth a hint in the app's setup.

## Known faults

Read from the code, not reproduced on a device, unless noted. Numbers refer to `modernization.md`.

- **The flight may never end by itself (5).** `validateFlightParameters` calls back from `requestAuthorization`,
  which can be on a background thread. `startFlight` then creates its `Timer` on that thread's run loop, which
  nobody runs. UI state is changed there too.
- **After a relaunch the timer restarts from zero (5):** it uses the full duration, not the time left.
- **A tap that launches the app can be lost (6).** `fromSettings` fills the dictionary in a callback; if
  `didReceive` comes first, the identifier is unknown and only a log line remains.
- **Data race (6).** `trackedNotifications` is changed from callbacks and from the main thread without protection.
- **More than 64 alerts (7).** iOS keeps 64 pending requests per app. A 2 h flight at 1 min makes 119, a 10 h one
  at 9 min makes 66. Which are dropped is disputed (soonest kept, or last added kept), so never go over.
- **The body leaves out `submessage` (4)**, often the only thing that tells two alerts with the same message apart.
- **The app shows when the next alert comes (2)** (`NotificationsView`).

## Tests

`MockNotificationCenter` stands in for the system. `testNotificationHandling` posts the event it then waits for, so it
tests nothing of ours and can hang if the post comes first. Nothing covers taps, relaunch or the foreground.
