# Release

> How a version gets to the App Store, and the texts of its page

1. In a pull request: `MARKETING_VERSION` of the app (Debug and Release), and the texts below. A second upload of the same version
   needs a higher `CURRENT_PROJECT_VERSION`.
2. If the screens changed, new screenshots: run `StoreScreenshotTests` with `TEST_RUNNER_STORE_SCREENSHOTS=<folder>` on an
   iPad Pro 13-inch and on an iPhone Pro Max.
3. Once merged, archive `main` (Release, `generic/platform=iOS`) into `~/Library/Developer/Xcode/Archives`, then the owner uploads it
   from Xcode's Organizer and submits it in App Store Connect.
4. After approval: tag `main` with the version, and make the GitHub release.

`PrivacyInfo.xcprivacy` says that the app collects nothing and why it uses UserDefaults and file information (the size of its own log). Update it if that changes.

Checklists and questions only reach users with a release. So do alerts today: on 2027-01-01 the address the app downloads them
from (`alert-data.md`) answered 404.

## Texts, version 1.4

### What's new

The app now looks like the aircraft's display.

• New display with CAS window, Alerts window and softkeys, made for iPad and working on iPhone
• Each warning and caution opens its own checklist, which you can tick off (SR22T G6)
• Important: some checklist figures had lost their decimal point, such as 365 for 36.5 in.Hg and 1215 for 121.5 MHz. They are now correct
• Checklists for situations such as an engine failure or a cabin fire (SR22T G6)
• Situations and quizzes have their own window, and Setup lets you choose how often they come
• More reliable notifications: tapping one always opens its alert, and alerts come at irregular times

### Description

Alert Simulator sends you random cockpit alerts in flight, so you can practise your response when there is little else to do.

Set how long and how often, then go back to your usual app, such as your electronic flight bag. Once in a while a notification comes. Tap it, and the alert is there on a screen that looks like the aircraft's display. Find the checklist, think through the decision and locate every switch you would need. Then open the checklist in the app to compare. Or press Alert now to get one straight away.

You get:
• Crew alerting (CAS) messages: warnings, cautions and advisories
• Situations, such as an engine failure or a flat tire: what would you do?
• Short quizzes about your aircraft

Alerts are available for the Cirrus SR22T G6 and G7, the Cirrus Vision Jet SF50, the Epic E1000 GX and the Phenom 300E. Checklists are included for the SR22T G6, and quizzes for the SR22T G6 and SF50.

For training only. Always use the approved checklists and manuals of your aircraft.

This app is open source on GitHub.
