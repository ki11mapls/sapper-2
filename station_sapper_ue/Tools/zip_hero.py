"""Create a local self-contained Development archive from the UAT directory, without test saves."""
import hashlib,zipfile
from pathlib import Path
root=Path(__file__).resolve().parents[1]
src=root/'Saved/HeroFinal/Windows'
dest=src.parent/'48-Parallel-Hero-Win64.zip'
assert (src/'Station.exe').is_file()
assert (src/'Station/Binaries/Win64/Station.exe').is_file()
assert (src/'Station/Content/Paks/Station-Windows.ucas').stat().st_size>100_000_000
assert not dest.exists(), 'Keep existing archives in a dated folder before creating a new one'
license_file=root/'Content/Data/Fonts/ROBOTO_License.txt'
files=[]
for item in sorted(src.rglob('*')):
    if not item.is_file():continue
    short=item.relative_to(src)
    if 'Saved' in short.parts or item.suffix.lower() in {'.pdb','.log','.sav','.csv'}:continue
    if item.name.startswith('Manifest_') or short.parts[:2]==('Engine','Extras'):continue
    files.append((item,short.as_posix()))
with zipfile.ZipFile(dest,'x',allowZip64=True) as z:
    for item,k in files:
        method=zipfile.ZIP_STORED if item.suffix=='.ucas' else zipfile.ZIP_DEFLATED
        z.write(item,'48-Parallel/'+k,compress_type=method,compresslevel=2 if method==zipfile.ZIP_DEFLATED else None)
    if not (src/license_file.name).exists():z.write(license_file,'48-Parallel/'+license_file.name)
    for item in (root/'Content/Data/Fonts/Oswald-OFL.txt',root/'Content/Data/HeroCredits.txt'):
        if not (src/item.name).exists():z.write(item,'48-Parallel/'+item.name)
with zipfile.ZipFile(dest) as z:
    assert z.testzip() is None
    assert '48-Parallel/Station.exe' in z.namelist()
    assert not any('/Saved/' in f or f.endswith(('.pdb','.sav')) for f in z.namelist())
with dest.open('rb') as f:
    digest=hashlib.file_digest(f,'sha256').hexdigest()
dest.with_suffix('.zip.sha256').write_text(digest+'  '+dest.name+'\n',encoding='ascii')
print(dest,len(files),dest.stat().st_size,digest)

