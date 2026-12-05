#!/usr/bin/env python3
"""Fail when validate.py and the setup §7.3 table disagree on the checks.

The table in skills/setup/SKILL.md describes each check; validate.py runs
them. A check added to one and not the other is the drift this catches.
Run from the repo root: python3 tests/check_validate_drift.py
"""

import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKILL = os.path.join(ROOT, "skills", "setup", "SKILL.md")
SCRIPT = os.path.join(ROOT, "skills", "setup", "scripts", "validate.py")


def table_checks():
    text = open(SKILL, encoding="utf-8").read()
    section = text.split("#### 7.3", 1)[1].split("\n#### ", 1)[0].split("\n### ", 1)[0]
    names, in_table = [], False
    for line in section.splitlines():
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if line.startswith("| Check |"):
            in_table = True
        elif in_table and line.startswith("|") and not re.fullmatch(r"-+", cells[0]):
            names.append(cells[0])
        elif in_table and not line.startswith("|"):
            break
    return names


def script_checks():
    out = subprocess.run([sys.executable, SCRIPT, "--list-checks"],
                         capture_output=True, text=True, check=True).stdout
    return [line for line in out.splitlines() if line]


def main():
    table, script = table_checks(), script_checks()
    if not table:
        print("found no §7.3 table in %s" % SKILL)
        return 1
    only_table = [c for c in table if c not in script]
    only_script = [c for c in script if c not in table]
    for c in only_table:
        print("in the §7.3 table, not in validate.py: %s" % c)
    for c in only_script:
        print("in validate.py, not in the §7.3 table: %s" % c)
    if only_table or only_script:
        return 1
    print("validate.py and §7.3 agree on %d checks" % len(table))
    return 0


if __name__ == "__main__":
    sys.exit(main())
