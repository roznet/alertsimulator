# Notifications

> How an alert reaches the pilot, and what must stay true

The usual way in: an iPad with ForeFlight in front and this app behind. A banner comes, a tap opens the app on the alert. iPadOS may
have ended the app meanwhile, so **the launch path must be as reliable as the resume path**.

## Flow

1. "Start Flight" asks for permission (the first time) and `NotificationManager.scheduleAll` replaces what was scheduled with one request
   per alert. At most 60: iOS keeps 64 per app, and which ones it drops beyond that is disputed. Longer flights are refused before the start.
2. A tap, an arrival with the app in front, or a missed alert gives a `TrackedAlert` to `onOpen`, set by `AlertViewModel`. One that comes
   before `onOpen` is set waits for it: that is a launch from a tap.

| App state | What happens |
|---|---|
| Behind, locked or ended | Banner. A tap shows the alert |
| Same, then opened from its icon | `showMissed` shows the last alert that came and removes the others |
| In front | The alert is shown at once, with the sound and no banner |

## Content

Title the message, subtitle `WARNING`, `CAUTION` or `ADVISORY`, body the description. The subtitle matters: the other two can be the same
for a caution and a warning. Situations have no level.

**The whole alert is in `userInfo`**, so opening it depends on nothing the app remembers. Notifications scheduled by 1.3 have only an
identifier: they are looked up in the saved flight. That can go once 1.3 is a memory.

Interruption level is Time Sensitive, to get through Focus; it needs the entitlement, and the user can turn it off. It doesn't override the
silent switch. A banner leaves after a few seconds unless the user sets Banner Style to Persistent in the iPad's Settings.

## Rules

- `NotificationManager` must be created before launch ends (`AppDelegate`): it sets the delegate, or a launching tap is lost.
- Everything is on the main actor. The delegate methods can be called on any thread and hop first.
- A missed alert never replaces one the user tapped (`openedByTap`, reset in the background).
- Stopping while scheduling is under way must leave nothing scheduled (`schedule` counter).
- The flight ends by the clock: `becameActive` checks it, the timer only serves while the app runs.

## Tests

`MockNotificationCenter` stands in for the system. `opened`, `arrived` and `showMissed` take requests, because a `UNNotificationResponse`
can't be created in a test. **Not covered, needs a device:** the delegate calls themselves, a real launch from a tap, Focus, and the order in which
iPadOS reports a tap and the app becoming active.
