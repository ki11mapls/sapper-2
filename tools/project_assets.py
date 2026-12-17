"""Pack or restore the external Unreal assets using local ZIP files and Python 3."""
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import shutil
import tempfile
import zipfile


ROOT = Path(__file__).resolve().parents[1]
UE = ROOT / "station_sapper_ue"
MANIFEST = ROOT / "assets-manifest.json"
PART_SIZE = 1800 * 1024**2
GROUPS = {
    "black-alder": ["Content/BlackAlder"],
    "norway-maple": ["Content/NorwayMaple"],
    "wasteland": ["Content/FreeWastelandProps_Meshingun"],
    "environment": [
        "Content/Fab", "Content/FreeIndustrialPipesSample", "Content/IBuilding_49",
        "Content/MSPresets", "Content/NeonGrid", "Content/PoleTowe_single",
    ],
    "station": [
        "Content/Environment/ValleyArt", "Content/Station/Cast",
        "Content/Station/Field48", "Content/Station/Finale", "Content/Station/UI48",
    ],
    "valley": ["Content/Station/Valley.umap"],
    "art": ["Art", "Reference/Finale", "References", "Graminea01.png"],
    "originals": ["from Leha"],
}


def digest(stream, output=None):
    h = hashlib.sha256()
    while chunk := stream.read(1024**2):
        h.update(chunk)
        if output is not None:
            output.write(chunk)
    return h.hexdigest()


def sha(path):
    with path.open("rb") as stream:
        return digest(stream)


def batches(paths):
    batch = []
    size = 0
    for path in sorted(paths):
        length = path.stat().st_size
        if batch and size + length > PART_SIZE:
            yield batch
            batch, size = [], 0
        batch.append(path)
        size += length
    if batch:
        yield batch


def pack_zip(archive, paths):
    checksums = {}
    with zipfile.ZipFile(archive, "x", allowZip64=True) as z:
        for path in paths:
            name = path.relative_to(ROOT).as_posix()
            if path.resolve() != path or not path.is_file():
                raise ValueError(f"Expected a regular project file: {path}")
            info = zipfile.ZipInfo(name)
            info.file_size = path.stat().st_size
            if path.suffix.lower() not in {".uasset", ".png", ".jpg", ".zip", ".7z", ".mp4"}:
                info.compress_type = zipfile.ZIP_DEFLATED
            with path.open("rb") as src, z.open(info, "w") as dst:
                checksums[name] = digest(src, dst)
    return {"size": archive.stat().st_size, "sha256": sha(archive), "files": checksums}


def pack(folder):
    previous = json.loads(MANIFEST.read_text("utf8")) if MANIFEST.exists() else {}
    folders = {}
    for group, names in GROUPS.items():
        paths = []
        for name in names:
            path = UE / name
            if path.is_file():
                paths.append(path)
            else:
                members = [p for p in path.rglob("*") if p.is_file()]
                if not members:
                    raise FileNotFoundError(path)
                paths.extend(members)
        folders[group] = paths
    expected = {name for part in previous.get("archives", {}).values() for name in part["files"]}
    missing = expected - {p.relative_to(ROOT).as_posix() for paths in folders.values() for p in paths}
    if missing:
        raise ValueError(f"Restore the missing assets before packing: {sorted(missing)[:5]}")
    folder.mkdir(parents=True, exist_ok=False)
    archives = {}
    for group, paths in folders.items():
        for number, batch in enumerate(batches(paths), 1):
            name = f"{group}-{number:02d}.zip"
            print(f"Packing {name} ({len(batch)} files)", flush=True)
            archives[name] = pack_zip(folder / name, batch)
    data = json.dumps({"version": 1, "archives": archives}, indent=2, ensure_ascii=False) + "\n"
    (folder / MANIFEST.name).write_bytes(data.encode("utf8"))
    MANIFEST.write_bytes(data.encode("utf8"))


def destination(name):
    path = PurePosixPath(name)
    if (path.is_absolute() or ".." in path.parts or ":" in name or "\\" in name
            or not name.startswith("station_sapper_ue/") or path.as_posix() != name):
        raise ValueError(f"Invalid asset path: {name}")
    target = ROOT / path
    if target.resolve() != target:
        raise ValueError(f"Linked asset path: {name}")
    return target


def restore(folder, verify_only):
    manifest = json.loads(MANIFEST.read_text("utf8"))
    if manifest["version"] != 1:
        raise ValueError("Unsupported asset manifest")
    pending = {}
    required = 0
    seen = set()
    for name, part in manifest["archives"].items():
        if Path(name).name != name or not name.endswith(".zip"):
            raise ValueError(name)
        archive = folder / name
        if archive.stat().st_size != part["size"] or sha(archive) != part["sha256"]:
            raise ValueError(f"Damaged or wrong archive: {name}")
        with zipfile.ZipFile(archive) as z:
            sizes = {item.filename: item.file_size for item in z.infolist()}
            if sorted(z.namelist()) != sorted(part["files"]):
                raise ValueError(f"Unexpected contents: {name}")
        for member, checksum in part["files"].items():
            path = destination(member)
            if path in seen:
                raise ValueError(f"Duplicate asset: {member}")
            seen.add(path)
            if path.exists():
                if sha(path) != checksum:
                    raise ValueError(f"Local file differs, refusing to overwrite: {member}")
            elif verify_only:
                raise FileNotFoundError(path)
            else:
                pending.setdefault(archive, []).append((member, path, checksum))
                required += sizes[member]
        print(f"Verified {name}", flush=True)
    if shutil.disk_usage(ROOT).free < required:
        raise OSError(f"Need {required} bytes free to restore assets.")
    for archive, entries in pending.items():
        print(f"Restoring {archive.name}", flush=True)
        with zipfile.ZipFile(archive) as z:
            for member, path, checksum in entries:
                path.parent.mkdir(parents=True, exist_ok=True)
                with tempfile.TemporaryDirectory(dir=path.parent) as temp:
                    staged = Path(temp) / "asset"
                    with z.open(member) as src, staged.open("xb") as out:
                        if digest(src, out) != checksum:
                            raise ValueError(f"Invalid checksum: {member}")
                    # Publish atomically without replacing a file created during extraction.
                    if os.name == "nt":
                        staged.rename(path)
                    else:
                        os.link(staged, path)
    print(f"{len(seen)} assets checked, {sum(map(len, pending.values()))} restored.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["pack", "restore", "verify"])
    parser.add_argument("folder", type=Path, help="Local folder containing the project ZIP files")
    args = parser.parse_args()
    if args.action == "pack":
        pack(args.folder.resolve())
    else:
        restore(args.folder.resolve(), args.action == "verify")
