"""Package the runnable Godot source without editor caches or user saves."""
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

root = Path(__file__).resolve().parents[1]
output = root / 'SAPPER-0.2.zip'
folders = ['assets', 'data', 'scenes', 'scripts', 'field', 'tests', 'tools']
files = ['project.godot', 'README.md', 'README-v01.md', 'LICENSE', '.gitignore', 'launch.ps1', 'test.ps1']
with ZipFile(output, 'w', ZIP_DEFLATED) as archive:
    for name in files:
        archive.write(root / name, 'SAPPER/' + name)
    for folder in folders:
        for path in sorted((root / folder).rglob('*')):
            if path.is_file() and '__pycache__' not in path.parts:
                archive.write(path, 'SAPPER/' + path.relative_to(root).as_posix())
print(f'{output} ({output.stat().st_size:,} bytes)')
