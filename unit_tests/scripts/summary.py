#!/usr/bin/env python3
# Writes the unit test results (JUnit XML under build/test-results) to the job summary.
# Prints an error annotation for each failing test (the first 20).
#
# Env:
#   JOB_STATUS           job status, shown when no test results are found
#   GITHUB_STEP_SUMMARY  (set by the runner)
import glob, os
import xml.etree.ElementTree as ET

MAX = 20
tests = failures = skipped = 0
failed = []
files = glob.glob("**/build/test-results/**/TEST-*.xml", recursive=True)

for f in files:
    try:
        root = ET.parse(f).getroot()
    except ET.ParseError:
        continue
    for case in root.iter("testcase"):
        tests += 1
        cls = case.get("classname", "?")
        name = case.get("name", "?")
        bad = case.find("failure")
        if bad is None:
            bad = case.find("error")
        if bad is not None:
            failures += 1
            msg = (bad.get("message") or bad.text or "").strip().splitlines()
            failed.append((cls, name, msg[0] if msg else ""))
        elif case.find("skipped") is not None:
            skipped += 1

def esc(t):
    return t.replace("|", "\\|").replace("<", "&lt;").replace(">", "&gt;")

out = ["## 🧪 Unit tests", ""]
if not files:
    out.append("No test results found (**%s**)." % os.environ.get("JOB_STATUS", "unknown"))
else:
    icon = "❌" if failures else "✅"
    out.append("%s **%d** tests, **%d** failed, **%d** skipped" % (icon, tests, failures, skipped))
out.append("")
if failed:
    out += ["| Failing test | Message |", "|---|---|"]
    for cls, name, msg in failed[:MAX]:
        out.append("| `%s.%s` | %s |" % (cls, name, esc(msg[:200])))
    if len(failed) > MAX:
        out += ["", "_... and %d more_" % (len(failed) - MAX)]
    out.append("")
    for cls, name, _ in failed[:MAX]:
        print("::error title=Test failed::%s.%s" % (cls, name))

with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as fh:
    fh.write("\n".join(out) + "\n")
