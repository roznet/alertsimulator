# Alert data

> Alerts, checklists and questions: formats, sources, remote update, and matching

## Files

| File (in `data/`) | Bundled | Made by |
|---|---|---|
| `AlertsToSimulate.json` | yes | `update_alerts.py`, from `AlertsToSimulate.xlsx` (the source of truth) |
| `S22TG6-Checklists.json` | yes | `extract_checklists.py`, from the text of the checklist |
| `S22TG6-Quiz.json`, `SF50-Quiz.json` | yes | by hand |
| `sf50_*` | no | sources and `process_sf50.py` output, pasted into the spreadsheet |
| `epic.txt` | no | source for E1000GX |

The columns of an alert are explained in `data/README.md`.

## Content (version 2027.01.01.1448)

| Aircraft | Alerts | Can be drawn | Checklists | Questions |
|---|---|---|---|---|
| S22TG6 | 86 | 64 | 132 | 34 |
| S22TG7 | 121 | 106 | none | none |
| SF50 | 193 | 193 | none | 63 |
| E1000GX | 92 | 92 | none | none |
| Phenom 300E | 17 | 17 (all memory items) | none | none |

Alerts with priority `none` are never drawn; today these are exactly those with action `ignore`. `uid` 73, "Flat Tire",
is retired that way: 85 and 86 (main and nose gear) replace it, as the procedures differ.

## Matching an alert to its checklist

`Aircraft.checklists(for:)` gives those with the same message, spaces trimmed, **and** the same level: emergency for a warning, abnormal
for a caution. When several are left the pilot chooses. Version 1.3 ignored the level and took the first; for the 48 S22TG6 CAS alerts
that can be drawn, that gave:

| Result | Alerts |
|---|---|
| Right | 25 |
| **Wrong section**: a warning shows the caution's checklist | 7: `BRAKE TEMP`, `M BUS 1`, `M BUS 2`, `MAN PRESSURE`, `OIL PRESS`, `OIL TEMP`, `START ENGAGED` |
| **Ambiguous**: several in the right section, the first is shown | 5: `ANTI ICE PRESS` (low and high pressure, two alerts), `START ENGAGED`, `CHT`, `FUEL FLOW` (on ground or in flight) |
| None | 11, one only because of a trailing space (`AVIONICS OFF`) |

The steps differ for all of the wrong ones except `BRAKE TEMP`. Example: `OIL PRESS` as a warning means pressure out of range
(reduce power, land as soon as possible, prepare for engine failure), but the checklist that opens is low idle pressure ("land
as soon as practicable"). `M BUS 1` as a warning is high voltage, but the low voltage checklist opens.

Now none are wrong, 6 offer a choice and 10 have none (`known_checklist_gaps.json`).

**Situations** are linked by hand, never by similar words: a line `Situation: Engine Failed` right after the title of the checklist in
`S22TG6-Checklists.txt`, which the import puts in `situations`. The level must be the same too. The owner approved the matches on
2027-01-01, and a test lists them: change one only with the owner. The situation is the one in cruise, so "Engine Failed" and
"Engine Fire" open the procedure in flight, and "Brake failed" the landing with one brake inoperative. S22TG7 has the same
situations but no checklists.

Later: the same kind of link for `ANTI ICE PRESS`, whose description says which one.

## Text to clean

115 messages end with a space, mostly a non-breaking one from copy and paste. S22TG7 has footnote digits stuck to
names (`OXYGEN REQUIRED1`, `AOA OVERHEAT2`). Clean them when generating the JSON.

## Remote update

Once a day at launch `FlightAlert.checkForUpdates` downloads `https://flyfun.aero/latest/AlertsToSimulate.json` and, if its
version is newer, saves it in Documents. At launch the newer of that file and the bundled one is used.

- Decoding is all or nothing: an unknown enum value or missing field rejects the file. That protects old apps,
  and means they stop getting updates.
- The list of aircraft isn't refreshed until relaunch.
- `versionToDate` sets no fixed locale, so parsing can fail with some region and calendar settings.
- Checklists and questions are only updated with the app. How the file gets to the server isn't in this repo.

## Tools

- `check_data.py` (run by CI): spreadsheet and JSON are the same, values are ones the app knows, uids are unique, the checklists are
  what the import makes of their text with every decimal number (11 had lost the point: 365 for 36.5), and every G6 warning, caution or situation has exactly one checklist or is listed in `known_checklist_gaps.json`. It checks the data, not how the
  app matches.
- `update_alerts.py --validate` compares **counts** per aircraft and type, not content. Its examples use `-j`, which
  doesn't exist: the JSON is given with `-o`. The content was compared separately on 2026-12-30 and is identical.
- `CHECKLIST_README.md` has old file names and refers to a Swift file that is gone.
