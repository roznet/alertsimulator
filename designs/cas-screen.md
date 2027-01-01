# CAS screen

> What the main screen imitates and how it behaves. **Status: built** (2026-12-30), after a mockup the
> owner tried. Not yet used in flight.
>
> Key files: `ContentView` (keys, what goes where), `PFDView`, `PFDBackground`, `SoftkeyBar`, `ExerciseWindow`, `AnswerPanel`, `PFDLayout`, `CASLevel`.

## Reference

SR2x with Cirrus Perspective+ (aircraft `S22TG6`), Garmin Pilot's Guide 190-02183-03 Rev. A, Appendix A, page 501, given by
the owner, and page 11 for the whole display. Don't commit the pages. Other aircraft may look different: ask for a reference, don't guess.

| Element | On the aircraft | Version 1.3, before |
|---|---|---|
| CAS window | Black box right of the altitude tape. Message only: red warnings first, then yellow cautions, then white. Several at once | One message at the top |
| Alerts window | Lower right, grey border, cyan title "Alerts". Lines of `MESSAGE - Description.` in white, separated, scrolling | Description only, without the message |
| Softkey | Last on the right. "Alerts" when quiet; becomes **Warning** (red, white text), **Caution** (yellow, black text), **Advisory** or **Message** (white, black text) | A label, not a button. White alerts say "Alerts" |
| Same message at two levels | Only the higher is shown. Going up, it flashes and needs a new acknowledgement | Not handled |

**Colour is often the only clue to the level**: the G6 caution and warning for `M BUS 1` have the same message and description.
It must be right in the CAS window, the softkey and the notification.

## Behaviour

1. Quiet: no message, softkeys **Alert now, Setup, Timer, Alerts**. The app's controls are softkeys too.
2. New alert, also when opened from its notification: the message flashes and the last softkey shows its level.
3. Pressing it acknowledges: flashing stops, the Alerts window opens, the key says "Alerts" again and opens or closes the window.
4. The message stays until **Clear**. **Checklist** opens the answer; if several fit, it asks which one. For questions the key is
   **Answers**, shown one at a time.
5. Situations, memory items and quizzes are not CAS messages, so they never use the CAS window, the Alerts window or the level
   softkey. They open at once in their own window (`ExerciseWindow`) in the middle, titled "Situation" ("What would you do?"),
   "Memory items" or "Quiz", in violet or green, colours the display doesn't use. **Clear** closes it. (Owner's decision, 2027-01-01.)

A new alert takes the place of the one before, so the pilot always lands on the one they tapped. The aircraft would list both.
**Checklist** is dimmed when the app has none. All S22TG6 situations have one.

Flashing on every new alert, and the softkey acknowledging it, are assumptions: the page only says so for a rise in level. Owner to confirm.

## Layout

The whole display, as on the PFD: airspeed tape at the left, attitude in the middle, altitude tape right of it, CAS window right of
that just below the horizon, compass below the attitude, Alerts window at the lower right, a row of softkeys along the bottom
with the level key last.

| Space | Layout |
|---|---|
| iPad landscape | Whole PFD. The checklist opens on the left half; CAS and Alerts stay visible at the right |
| iPad portrait | The same, taller. The checklist opens above, the PFD below next to the softkeys |
| Split View beside another app | PFD as in portrait. The checklist covers it |
| iPhone | Horizon, CAS window and Alerts window at full width; no tapes or compass. The checklist covers it |

Choose by the size of the window, never by device: the iPad window can be any size.

**Differences from the aircraft, on purpose:** text is larger, to read at arm's length; and the instruments are drawn **without
values** (dashes, wings level). A made-up altitude or heading next to the real instruments could be read by mistake.
