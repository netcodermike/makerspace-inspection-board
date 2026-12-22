# Makerspace Inspection Board

Turn recorded makerspace inspections into a dated checklist for missing records, upcoming checks, and open follow-up.

![Sample run from Makerspace Inspection Board](docs/demo.webp)

## Run

Install PowerShell 7 or newer. Run these commands from the repository root.

```sh
pwsh -NoProfile -File app.ps1 sample.json
```

Replace `sample.json` with a JSON file following the same structure. The app prints a JSON report to standard output.

Use yyyy-MM-dd dates and a due-soon window of 0–365 calendar days. Supply a unique id and a label for each asset. An inspection records the check date, next due date, and whether follow-up is open. Use null for a missing record. Open follow-up takes precedence over the date-based status. The board classifies paperwork and dates recorded in the input.

## Verify

Run `python check.py` with Python 3.11 or newer after the build step when applicable. The check verifies the bundled scenario and confirms that an invalid input returns an error.

## Report field `due_today`

IDs with inspection dates due today, including assets with open follow-up items.

Supply a single JSON object. A surrounding array is rejected even if it contains just one object.
