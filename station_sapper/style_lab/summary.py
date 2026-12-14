"""Summarize the raw frame intervals collected by test.gd."""
import csv
from collections import defaultdict
from pathlib import Path
from statistics import mean, pstdev

folder = Path(__file__).resolve().parents[2] / "visual_tests" / "ppmagic"
groups = defaultdict(list)
with (folder / "frames.csv").open() as source:
    for row in csv.DictReader(source):
        groups[row["preset"], row["radius"]].append((float(row["ms"]), float(row["gpu_ms"])))
assert len(groups) == 9
baseline = mean(t for t, _ in groups["0", "0"])
with (folder / "summary.csv").open("w", newline="") as out:
    writer = csv.writer(out)
    writer.writerow("preset radius fps fps_delta_pct mean_ms std_ms p95_ms gpu_ms".split())
    for key, samples in groups.items():
        assert len(samples) == 180
        times, gpu = zip(*samples)
        ms = mean(times)
        values = [1000/ms, 100*(baseline/ms-1), ms, pstdev(times), sorted(times)[170], mean(gpu)]
        writer.writerow([*key, *(f"{value:.2f}" for value in values)])
