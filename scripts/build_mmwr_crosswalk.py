#!/usr/bin/env python3
"""Build the MMWR week-to-month crosswalk.

An R version with the same options and output is in build_mmwr_crosswalk.R.

Writes examples-and-templates/MMWR_week_to_month_crosswalk.csv with columns
mmwr_week, mmwr_year, start, end, month.

MMWR weeks (CDC): weeks run Sunday to Saturday; week 1 of a year is the first
week with at least 4 days in that calendar year.

Month rule (majority of days): each MMWR week is assigned to the calendar
month holding at least 4 of its 7 days, which is always the month of the
week's Wednesday (start Sunday + 3 days). Weeks are never split, so each month
gets 4 or 5 weeks; week 1 always maps to January and the last week (52 or 53)
to December.

Month labels match the `mmwr_month` values in the USDT data dictionary.

Usage:
    python3 scripts/build_mmwr_crosswalk.py                 # write the CSV
    python3 scripts/build_mmwr_crosswalk.py --check         # report differences, exit 1 if any
    python3 scripts/build_mmwr_crosswalk.py --years 2025 2030 --out path.csv
"""
import argparse
import csv
import datetime as dt
import sys
from pathlib import Path

MONTH_LABELS = ['Jan', 'Feb', 'March', 'April', 'May', 'June',
                'July', 'August', 'Sept', 'Oct', 'Nov', 'Dec']
FIELDS = ['mmwr_week', 'mmwr_year', 'start', 'end', 'month']
DEFAULT_OUT = (Path(__file__).resolve().parent.parent
               / 'examples-and-templates' / 'MMWR_week_to_month_crosswalk.csv')
DEFAULT_YEARS = (2025, 2028)


def week1_start(year):
    """Sunday that starts MMWR week 1 of `year`."""
    jan1 = dt.date(year, 1, 1)
    sunday = jan1 - dt.timedelta((jan1.weekday() + 1) % 7)  # Sunday on/before Jan 1
    return sunday if (jan1 - sunday).days <= 3 else sunday + dt.timedelta(7)


def mmwr_weeks(year):
    start = week1_start(year)
    n_weeks = (week1_start(year + 1) - start).days // 7
    for week in range(1, n_weeks + 1):
        a = start + dt.timedelta(7 * (week - 1))
        month = MONTH_LABELS[(a + dt.timedelta(3)).month - 1]
        yield week, a, a + dt.timedelta(6), month


def build_rows(first_year, last_year):
    return [{'mmwr_week': str(w), 'mmwr_year': str(y), 'start': a.isoformat(),
             'end': b.isoformat(), 'month': m}
            for y in range(first_year, last_year + 1)
            for w, a, b, m in mmwr_weeks(y)]


def main():
    p = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    p.add_argument('--years', nargs=2, type=int, metavar=('FIRST', 'LAST'),
                   default=DEFAULT_YEARS, help='MMWR years to include (inclusive)')
    p.add_argument('--out', type=Path, default=DEFAULT_OUT)
    p.add_argument('--check', action='store_true',
                   help='compare with --out instead of writing; exit 1 on any difference')
    args = p.parse_args()

    if args.years[0] > args.years[1]:
        p.error('FIRST must be less than or equal to LAST')
    rows = build_rows(*args.years)

    if args.out.exists():
        with open(args.out, newline='') as f:
            old_rows = list(csv.DictReader(f))
            old = {(r['mmwr_year'], r['mmwr_week']): r for r in old_rows}
            if args.check and len(old) != len(old_rows):
                sys.exit(f'{args.out} contains duplicate MMWR year/week rows')
        new = {(r['mmwr_year'], r['mmwr_week']): r for r in rows}
        diffs = 0
        for key in sorted(old.keys() | new.keys(), key=lambda k: (int(k[0]), int(k[1]))):
            o, n = old.get(key), new.get(key)
            if o != n:
                diffs += 1
                print(f'{key[0]} week {key[1]}: {o} -> {n}')
        print(f'{diffs} row(s) differ from {args.out}')
        if args.check:
            sys.exit(1 if diffs else 0)
    elif args.check:
        sys.exit(f'{args.out} does not exist')

    with open(args.out, 'w', newline='') as f:
        w = csv.DictWriter(f, fieldnames=FIELDS, lineterminator='\n')
        w.writeheader()
        w.writerows(rows)
    print(f'wrote {len(rows)} rows to {args.out}')


if __name__ == '__main__':
    main()
