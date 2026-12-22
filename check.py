from pathlib import Path
from tempfile import TemporaryDirectory
import json
import subprocess
import sys

root = Path(__file__).resolve().parent
spec = json.loads((root / "check.json").read_text(encoding="utf-8"))
command = [sys.executable if item == "{python}" else item for item in spec["command"]]
result = subprocess.run([*command, "sample.json"], cwd=root, check=True, capture_output=True, text=True)
report = json.loads(result.stdout)
assert all(report[key] == value for key, value in spec["expected"].items()), report
invalid = subprocess.run([*command, "check.json"], cwd=root, capture_output=True, text=True)
assert invalid.returncode == 2 and invalid.stderr, "Malformed input was accepted"
print("Sample and invalid input checks passed.")

root = Path(__file__).resolve().parent
with TemporaryDirectory() as directory:
    path = Path(directory) / "case.json"
    data = json.loads((root / "sample.json").read_text(encoding="utf-8"))
    data.update({'assets': [{'id': 'A', 'label': 'Tool', 'inspection': {'checked_on': '2026-11-20', 'next_due': '2026-11-25', 'follow_up_open': True}}]})
    path.write_text(json.dumps(data), encoding="utf-8")
    args = ['pwsh', '-NoProfile', '-File', 'app.ps1'] + [str(path)]
    actual = json.loads(subprocess.check_output(args, cwd=root, timeout=30))
    assert actual["due_today"] == ['A'], actual
    path.write_text(json.dumps([data]), encoding="utf-8")
    wrapped = subprocess.run(args, cwd=root, capture_output=True, timeout=30)
    assert wrapped.returncode == 2 and not wrapped.stdout and wrapped.stderr

    data.update({'due_soon_days': -1})
    path.write_text(json.dumps(data), encoding="utf-8")
    bad = subprocess.run(args, cwd=root, capture_output=True, timeout=30)
    assert bad.returncode == 2 and bad.stderr and not bad.stdout, bad
print("due_today and input validation passed.")
