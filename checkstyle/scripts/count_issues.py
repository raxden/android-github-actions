#!/usr/bin/env python3
# Prints the number of Detekt issues found in the reports under build/reports:
# SARIF first, then checkstyle-style XML. Prints an empty line when no report exists.
#
# No env vars; run it from the workspace root.
import glob, json
import xml.etree.ElementTree as ET

total = None
for f in sorted(set(glob.glob("**/build/reports/**/detekt*.sarif", recursive=True))):
    try:
        data = json.load(open(f))
    except Exception:
        continue
    total = (total or 0) + sum(len(r.get("results", [])) for r in data.get("runs", []))
if total is None:
    for f in sorted(set(glob.glob("**/build/reports/**/detekt*.xml", recursive=True))):
        try:
            root = ET.parse(f).getroot()
        except ET.ParseError:
            continue
        total = (total or 0) + len(list(root.iter("error")))
print("" if total is None else total)
