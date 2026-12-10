#!/usr/bin/env python3
"""Summarise an EasyAudit report: counts by rule and level, by level, by file.

  python3 summarize.py <report.sarif | report.json>

SARIF is what every edition of EasyAudit writes. The JSON report (sponsors edition) also carries
`count` on entries where detections on consecutive lines were merged; SARIF does not, so on SARIF
the "detections" column equals "entries" and can be lower than the console counters.
"""
import json
import os
import sys
from collections import Counter

LEVELS = ("error", "warning", "note")
SEVERITY = {"high": "error", "medium": "warning", "low": "note"}  # as EasyAudit's SarifReporter maps them
TOP_FILES = 20


def entries(report):
    """Yield (rule, level, file, detections) for each entry; returns nothing for an unknown shape."""
    if isinstance(report, dict) and "runs" in report:  # SARIF
        for run in report.get("runs") or []:
            for result in run.get("results") or []:
                locations = result.get("locations") or [{}]
                uri = locations[0].get("physicalLocation", {}).get("artifactLocation", {}).get("uri", "")
                yield result.get("ruleId", "?"), result.get("level") or "warning", uri or "?", 1
        return
    findings = report.values() if isinstance(report, dict) else report  # JSON: a list, or a map with "metadata"
    for finding in findings:
        if not isinstance(finding, dict) or not isinstance(finding.get("files"), list):
            continue
        for location in finding["files"]:
            level = SEVERITY.get(location.get("severity", "medium"), "warning")
            yield finding.get("ruleId", "?"), level, location.get("file") or "?", int(location.get("count") or 1)


def table(title, rows):
    """rows: (label, entries, detections), already sorted."""
    width = max([len(title)] + [len(row[0]) for row in rows])
    print("%-*s  %7s  %10s" % (width, title, "entries", "detections"))
    for label, count, detections in rows:
        print("%-*s  %7d  %10d" % (width, label, count, detections))
    print()


def summarize(path):
    with open(path, encoding="utf-8") as handle:
        report = json.load(handle)
    rows = list(entries(report))
    sarif = isinstance(report, dict) and "runs" in report
    files = [row[2] for row in rows if os.path.isabs(row[2])]
    root = os.path.commonpath(files) if len(set(files)) > 1 else ""
    count, detections = Counter(), Counter()
    for rule, level, file, merged in rows:
        file = os.path.relpath(file, root) if root and os.path.isabs(file) else file
        for key in (("rule", rule, level), ("level", level), ("file", file)):
            count[key] += 1
            detections[key] += merged
    order = lambda level: LEVELS.index(level) if level in LEVELS else len(LEVELS)
    pick = lambda kind: [key for key in count if key[0] == kind]

    print("%d entries, %d detections%s\n" % (
        len(rows), sum(row[3] for row in rows),
        " (SARIF: merged detections are not counted; the JSON report of the sponsors edition has them)" if sarif else ""))
    table("rule [level]", [("%s [%s]" % key[1:], count[key], detections[key])
                           for key in sorted(pick("rule"), key=lambda key: (order(key[2]), -detections[key], key[1]))])
    table("level", [(key[1], count[key], detections[key]) for key in sorted(pick("level"), key=lambda key: order(key[1]))])
    by_file = sorted(pick("file"), key=lambda key: (-detections[key], key[1]))
    table("file (top %d of %d)" % (min(TOP_FILES, len(by_file)), len(by_file)),
          [(key[1], count[key], detections[key]) for key in by_file[:TOP_FILES]])


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__.strip())
    try:
        summarize(sys.argv[1])
    except (OSError, ValueError) as error:
        sys.exit("summarize.py: cannot read %s: %s" % (sys.argv[1], error))
