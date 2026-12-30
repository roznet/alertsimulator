# Alert Simulator

An iPad and iPhone app that sends a pilot random cockpit alerts in flight, to practise the response.

Start the timer, go back to your usual app, and once in a while a notification comes. Tap it, and the alert is there on a screen
that looks like the aircraft's display. Find the checklist, think through the decision, locate the controls. Then open the
checklist in the app to compare.

- Alerts for SR22T G6 and G7, SF50, E1000GX and Phenom 300E; checklists for the SR22T G6
- Knowledge questions for the SR22T G6 and SF50
- "Alert now" for one straight away

For training only. Always use the approved checklists and manuals of your aircraft.

## Build

Needs Xcode 26 and iOS 18 or later. Open `alertsimulator.xcodeproj` and run the `alertsimulator` scheme. Tests: Product > Test, or see
`CLAUDE.md` for the command line. CI runs them on every push.

## More

- `designs/INDEX.md`: how it works
- `data/README.md`: how to add alerts

MIT license, see `LICENSE`.
