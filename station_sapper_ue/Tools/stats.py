"""Reduce Unreal CSV profiler output without copying machine metadata to Git."""
import csv
from pathlib import Path
from statistics import mean,quantiles
root=Path(__file__).resolve().parents[1]
csv.field_size_limit(16*1024*1024)
columns=["FrameTime","GameThreadTime","RenderThreadTime","GPUTime"]
with (root/"Saved/Parallel48/performance.csv").open("w",encoding="utf-8",newline="") as out:
    table=csv.writer(out)
    table.writerow(["Preset","Frame"]+columns)
    for name in ("Low","Medium","High"):
        directory=root/"Saved/Parallel48"/("Profile_"+name)
        with (directory/"frames.csv").open(encoding="utf-8-sig",errors="replace") as data:
            rows=list(csv.DictReader(data))[120:720]
        assert len(rows)==600
        for frame,row in enumerate(rows,120):
            table.writerow([name,frame]+[row[col] for col in columns])
        times=[float(row["FrameTime"]) for row in rows]
        print(name,round(1000/mean(times),1),"fps, mean ms",
              [round(mean(float(row[col]) for row in rows),2) for col in columns],
              "p95",round(quantiles(times,n=100,method="inclusive")[94],2),
              "over 16.67 ms",sum(t>1000/60 for t in times))
