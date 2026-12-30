# CAS screen

> What the main screen imitates and how it behaves. **Status: proposal, not built.** A tap-through mockup was shown to the owner (2026-12-30).

## Reference

SR2x with Cirrus Perspective+ (aircraft `S22TG6`), Garmin Pilot's Guide 190-02183-03 Rev. A, Appendix A, page 501, given by
the owner. Don't commit the page. Other aircraft may look different: ask for a reference, don't guess.

| Element | On the aircraft | App 1.3 |
|---|---|---|
| CAS window | Black box right of the altitude tape. Message only: red warnings first, then yellow cautions, then white. Several at once | One message at the top |
| Alerts window | Lower right, grey border, cyan title "Alerts". Lines of `MESSAGE - Description.` in white, separated, scrolling | Description only, without the message |
| Softkey | Last on the right. "Alerts" when quiet; becomes **Warning** (red, white text), **Caution** (yellow, black text), **Advisory** or **Message** (white, black text) | A label, not a button. White alerts say "Alerts" |
| Same message at two levels | Only the higher is shown. Going up, it flashes and needs a new acknowledgement | Not handled |

**Colour is often the only clue to the level**: the G6 caution and warning for `M BUS 1` have the same message and description.
It must be right in the CAS window, the softkey and the notification.

## Behaviour proposed

1. Quiet: horizon only, softkeys **Alert now, Setup, Timer, Alerts**. The app's controls are softkeys too.
2. New alert: the message flashes and the last softkey shows its level.
3. Pressing it acknowledges: flashing stops, the Alerts window opens, the key says "Alerts" again and opens or closes the window.
4. The message stays until **Clear**. **Checklist** opens the answer; if several fit, it asks which one.
5. Situations and questions are not CAS messages: only in the Alerts window, softkey "Message".

Flashing on every new alert, and the softkey acknowledging it, are assumptions: the page only says so for a rise in level. Owner to confirm.

**Differences from the aircraft, on purpose:** text is larger, to read at arm's length; and there is **no altitude, speed or
attitude**. A made-up altitude on a screen next to the real instruments could be read by mistake.
