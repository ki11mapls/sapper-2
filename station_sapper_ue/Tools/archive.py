"""Make a local Win64 archive without symbols, profiles or user settings."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

release = Path(__file__).resolve().parents[1] / "Saved" / "Release"
game = release / "Windows"
target = release / "Station-Win64.zip"
stage = target.with_suffix(".partial")
with ZipFile(stage, "w", ZIP_DEFLATED, compresslevel=1) as archive:
    for source in sorted(game.rglob("*")):
        if not source.is_file() or "Saved" in source.relative_to(game).parts:
            continue
        if source.suffix == ".pdb" or source.name.startswith("Manifest_"):
            continue
        archive.write(source, source.relative_to(release))
with ZipFile(stage) as archive:
    for name in ("Windows/Station.exe", "Windows/Station/Binaries/Win64/Station.exe",
                 "Windows/Station/Content/Paks/Station-Windows.ucas"):
        assert archive.getinfo(name).file_size > 0
    assert archive.testzip() is None
    print(len(archive.infolist()), sum(item.file_size for item in archive.infolist()), stage.stat().st_size)
stage.replace(target)
