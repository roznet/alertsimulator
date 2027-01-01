#!/usr/bin/env python3
"""
Check the data bundled in the app. Run by CI on every push.

    python data/check_data.py

Fails when:
- AlertsToSimulate.json differs from AlertsToSimulate.xlsx, or its version can't be read by the app
- an alert has a missing field, an unknown value, or a uid used twice
- a checklist file differs from what extract_checklists.py makes of its text, or has lost a decimal point
- a checklist is linked to a situation that isn't in the alerts
- a warning, caution or situation that can be drawn has no checklist, or several, and isn't listed in
  known_checklist_gaps.json (only for aircraft that have a checklist file)
- known_checklist_gaps.json lists something that is no longer true

Spaces around messages are counted, not refused.
"""

import json
import re
import sys
import tempfile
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
    """uid: checklist titles, for drawable warnings, cautions and situations that don't have exactly one checklist."""
    gaps = {}
    for path in sorted(DATA.glob('*-Checklists.json')):
        aircraft = path.name.removesuffix('-Checklists.json')
        checklists = load(path.name)
        for alert in alerts:
            if (alert['aircraftName'] != aircraft or alert['alertType'] == 'memory'
                    or alert['priority'] == 'none' or alert['category'] == 'normal'):
                continue
            titles = [c['title'] for c in checklists
                      if (alert['message'].strip() in c['situations'] if alert['alertType'] == 'situation'
                          else (c['alert'] or '').strip() == alert['message'].strip())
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


def steps_text(steps):
    return ' '.join(f"{s['instruction']} {s['action']} {steps_text(s['sub_steps'])}" for s in steps)


def check_checklist_source(alerts):
    """The checklist files are what the script makes of their text, with every decimal number and no unknown situation."""
    from extract_checklists import ChecklistParser
    errors = []
    for path in sorted(DATA.glob('*-Checklists.json')):
        checklists = load(path.name)
        source = path.with_suffix('.txt')
        with tempfile.TemporaryDirectory() as folder:
            made = Path(folder) / path.name
            ChecklistParser().parse_checklist(str(source), str(made))
            if json.loads(made.read_text(encoding='utf-8')) != checklists:
                errors.append(f'{path.name} differs from {source.name}. Run extract_checklists.py')
        decimal = re.compile(r'(?<![\d.])\d+\.\d+(?![\d.])')
        lost = Counter(decimal.findall(source.read_text(encoding='utf-8')))
        lost -= Counter(decimal.findall(' '.join(steps_text(c['steps']) for c in checklists)))
        if lost:
            errors.append(f'{path.name} has lost decimal numbers: {dict(lost)}')
        aircraft = path.name.removesuffix('-Checklists.json')
        known = {a['message'].strip() for a in alerts if a['aircraftName'] == aircraft and a['alertType'] == 'situation'}
        for checklist in checklists:
            for situation in set(checklist['situations']) - known:
                errors.append(f"{path.name}: {checklist['title']} is linked to {situation!r}, not a situation of {aircraft}")
    return errors


def main():
    data = load('AlertsToSimulate.json')
    alerts = data['alerts']
    errors = check_alerts(data)
    if not errors:
        errors = check_spreadsheet(alerts) + check_checklists(alerts) + check_checklist_source(alerts)
    spaces = sum(a['message'] != a['message'].strip() for a in alerts if isinstance(a.get('message'), str))
    print(f'{len(alerts)} alerts, {spaces} messages with spaces around them')
    for error in errors:
        print(f'ERROR {error}')
    print('Failed' if errors else 'OK')
    return 1 if errors else 0


if __name__ == '__main__':
    sys.exit(main())
