#!/usr/bin/env python3
"""
Check the data bundled in the app. Run by CI on every push.

    python data/check_data.py

Fails when:
- AlertsToSimulate.json differs from AlertsToSimulate.xlsx, or its version can't be read by the app
- an alert has a missing field, an unknown value, or a uid used twice
- a warning or caution that can be drawn has no checklist, or several, and isn't listed in
  known_checklist_gaps.json (only for aircraft that have a checklist file)
- known_checklist_gaps.json lists something that is no longer true

Spaces around messages are counted, not refused.
"""

import json
import sys
from collections import Counter
from datetime import datetime
from pathlib import Path

DATA = Path(__file__).resolve().parent

# As in FlightAlert.swift. Installed apps reject the whole file on any other value.
ALLOWED = {
    'category': {'abnormal', 'emergency', 'normal'},
    'alertType': {'cas', 'situation', 'memory'},
    'action': {'simulate', 'ignore', 'review'},
    'priority': {'high', 'medium', 'low', 'none'},
}
TEXT = ('aircraftName', 'message', 'submessage')


def load(name):
    return json.loads((DATA / name).read_text(encoding='utf-8'))


def check_alerts(data):
    errors = []
    try:
        datetime.strptime(data['version'], '%Y.%m.%d.%H%M')
    except (KeyError, ValueError):
        errors.append(f"version {data.get('version')!r} isn't YYYY.MM.DD.HHMM")
    for alert in data['alerts']:
        name = f"alert {alert.get('uid')}"
        if type(alert.get('uid')) is not int:
            errors.append(f'{name}: uid is not a whole number')
        for field, values in ALLOWED.items():
            if alert.get(field) not in values:
                errors.append(f'{name}: {field} is {alert.get(field)!r}')
        for field in TEXT:
            if not isinstance(alert.get(field), str):
                errors.append(f'{name}: {field} is not text')
        if not str(alert.get('message', '')).strip():
            errors.append(f'{name}: no message')
    for uid, count in Counter(a.get('uid') for a in data['alerts']).items():
        if count > 1:
            errors.append(f'uid {uid} is used {count} times')
    return errors


def check_spreadsheet(alerts):
    from openpyxl import load_workbook
    rows = load_workbook(DATA / 'AlertsToSimulate.xlsx', data_only=True).worksheets[0].iter_rows(values_only=True)
    header = next(rows)
    sheet = [{k: '' if v is None else v for k, v in zip(header, row)} for row in rows if any(v is not None for v in row)]
    if sheet == alerts:
        return []
    different = [a.get('uid') for a, b in zip(sheet, alerts) if a != b]
    return [f'AlertsToSimulate.json differs from the spreadsheet ({len(alerts)} and {len(sheet)} alerts, '
            f'different uids: {different[:10]}). Run update_alerts.py']


def checklist_gaps(alerts):
    """uid: checklist titles, for drawable warnings and cautions that don't have exactly one checklist."""
    gaps = {}
    for path in sorted(DATA.glob('*-Checklists.json')):
        aircraft = path.name.removesuffix('-Checklists.json')
        checklists = load(path.name)
        for alert in alerts:
            if (alert['aircraftName'] != aircraft or alert['alertType'] != 'cas'
                    or alert['priority'] == 'none' or alert['category'] == 'normal'):
                continue
            titles = [c['title'] for c in checklists
                      if (c['alert'] or '').strip() == alert['message'].strip()
                      and c['section'].lower() == alert['category']]
            if len(titles) != 1:
                gaps[str(alert['uid'])] = {'message': alert['message'].strip(), 'checklists': titles}
    return gaps


def check_checklists(alerts):
    gaps, known = checklist_gaps(alerts), load('known_checklist_gaps.json')
    errors = []
    for uid in sorted(gaps.keys() | known.keys(), key=int):
        if uid not in known:
            errors.append(f"alert {uid} {gaps[uid]['message']}: {len(gaps[uid]['checklists'])} checklists, not one, "
                          'and not in known_checklist_gaps.json')
        elif uid not in gaps:
            errors.append(f"alert {uid} {known[uid]['message']}: fixed, remove it from known_checklist_gaps.json")
        elif gaps[uid] != known[uid]:
            errors.append(f'alert {uid}: known_checklist_gaps.json says {known[uid]}, now {gaps[uid]}')
    return errors


def main():
    data = load('AlertsToSimulate.json')
    alerts = data['alerts']
    errors = check_alerts(data)
    if not errors:
        errors = check_spreadsheet(alerts) + check_checklists(alerts)
    spaces = sum(a['message'] != a['message'].strip() for a in alerts if isinstance(a.get('message'), str))
    print(f'{len(alerts)} alerts, {spaces} messages with spaces around them')
    for error in errors:
        print(f'ERROR {error}')
    print('Failed' if errors else 'OK')
    return 1 if errors else 0


if __name__ == '__main__':
    sys.exit(main())
