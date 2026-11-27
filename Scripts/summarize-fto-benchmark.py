#!/usr/bin/env python3
"""Summarize incremental FTO logs, retaining incomplete/censored sample counts."""
import json
import math
import statistics
import sys

reports = []
rows_by_path = []
for filename in sys.argv[1:]:
    with open(filename) as source:
        rows = [json.loads(line) for line in source if line.strip()]
    rows_by_path.append(rows)
    complete = [row for row in rows if row.get("kind") == "complete"]
    starts = {row["index"] for row in rows if row.get("kind") == "start"}
    terminal = {row["index"] for row in rows if row.get("kind") in ("complete", "failure")}
    values = sorted(row["ms"] for row in complete)
    def percentile(p):
        return values[max(0, math.ceil(len(values)*p)-1)] if values else None
    reports.append({
        "file": filename,
        "environment": next((row for row in rows if row.get("kind") == "environment"), None),
        "completed": len(values),
        "pendingOrCensored": sorted(starts-terminal),
        "failures": sum(row.get("kind") == "failure" for row in rows),
        "unstartedBudget": sum(row.get("remainingUnstarted", 0) for row in rows),
        "min": min(values, default=None), "mean": statistics.mean(values) if values else None,
        "p50": percentile(.5), "p90": percentile(.9), "p95": percentile(.95),
        "p99": percentile(.99) if len(values) >= 100 else None,
        "max": max(values, default=None), "stddev": statistics.pstdev(values) if values else None,
        "exceedances": {str(ms): {"count": sum(v>ms for v in values),
                                "percent": 100*sum(v>ms for v in values)/len(values) if values else None}
                        for ms in (100, 500, 1000, 3000, 5000, 10000)},
        "slowest": sorted(complete, key=lambda row: row["ms"], reverse=True)[:5],
    })
result = {"runs": reports}
if len(rows_by_path) == 2:
    before, after = [{row["seed"]: row for row in rows if row.get("kind") == "complete"}
                     for rows in rows_by_path]
    paired = sorted(before.keys() & after.keys())
    result["paired"] = {
        "count": len(paired),
        "mismatches": [seed for seed in paired if any(
            before[seed][key] != after[seed][key] for key in ("scramble", "state", "draws"))],
        "beforeMean": statistics.mean(before[s]["ms"] for s in paired) if paired else None,
        "afterMean": statistics.mean(after[s]["ms"] for s in paired) if paired else None,
    }
    for label, source in (("before", before), ("after", after)):
        values = sorted(source[s]["ms"] for s in paired)
        result["paired"][label] = {
            "p50": values[math.ceil(len(values)*.5)-1] if values else None,
            "p95": values[math.ceil(len(values)*.95)-1] if values else None,
            "p99": values[math.ceil(len(values)*.99)-1] if len(values) >= 100 else None,
            "max": max(values, default=None),
            "above": {str(ms): sum(v > ms for v in values) for ms in (100,500,1000,3000,5000,10000)},
        }
print(json.dumps(result, indent=2))
