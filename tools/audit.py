"""Audit the actual source list, not just ignore patterns."""
from pathlib import Path
import hashlib, json, os, re, subprocess, struct
from config import ROOT
os.chdir(ROOT)
names=[Path(p.decode()) for p in subprocess.check_output(['git','ls-files','-z']).split(b'\0') if p]
def require(ok,what):
    if not ok: raise SystemExit('Audit impossible ou anomalie dans '+str(what))
require(len(names)>45,'index Git')
for path in names:
    require(path.is_file() and not path.is_symlink(),path)
    require(path.parts[0] in {'Engine','licenses','ui','tools','tests','docs','aux','.github'} or
            str(path) in {'LICENSE','.gitignore','CREDITS.md','README.md','SECURITY.md','Migration.h','Safety.h','Data.inc',
                           'Updates.inc','Taupe.m','Taupe.icns','build.py','verify.sh','version.json','engine-manifest.json','UpdatePolicy.h'},path)
    require(path.name in {'LICENSE','.gitignore'} or path.suffix in {'.h','.inc','.m','.c','.swift','.icns','.sh','.md','.txt',
                  '.css','.html','.js','.cjs','.json','.py','.plist','.yml'},path)
    require(path.name not in {'preferences.json','activity.json','auth.json','secrets.json','credentials.json'},path)
    if str(path)=='Taupe.icns':continue
    text=path.read_text()
    # Two unchanged upstream comments use example paths in app_protection.sh.
    if str(path)=='Engine/lib/core/app_protection.sh':
        text=text.replace('/Users/'+'x//','').replace('/Users/'+'tw93/Library/Caches/Claude','')
    require(not re.search(r'/Users/(?!Essai\b|Shared\b|\$|\*|<)[\w.-]+/|/home/[a-z][\w.-]+/|/workspace/scratch/\w+',text),path)
    if path.parts[0] not in ('licenses','Engine') and str(path)!='LICENSE':
        require(not re.search(r'[a-zA-Z0-9_.+%-]+@[a-zA-Z0-9][a-zA-Z0-9.-]+\.[a-zA-Z]{2,}',text),path)
raw=Path('Taupe.icns').read_bytes()
require(raw[:4]==b'icns' and int.from_bytes(raw[4:8],'big')==len(raw),'icône')
i=8
toc=None
entries=[]
while i<len(raw):
    kind,n=struct.unpack_from('>4sI',raw,i)
    require(8<n<=len(raw)-i,'taille icône')
    body=raw[i+8:i+n]
    if kind==b'TOC ' and i==8:
        toc=body
        i+=n
        continue
    entries.append(raw[i:i+8])
    require(body.startswith(b'\x89PNG\r\n\x1a\n'),'format icône')
    j=8
    while j<len(body):
        length,tag=struct.unpack_from('>I4s',body,j)
        require(tag in {b'IHDR',b'IDAT',b'IEND',b'sRGB',b'gAMA',b'pHYs',b'PLTE',b'tRNS'},'métadonnées icône')
        j+=length+12
    require(j==len(body),'PNG')
    i+=n
require(toc==b''.join(entries),'index icône')
manifest=json.loads(Path('engine-manifest.json').read_text())
files=manifest['files']
require({Path('Engine')/e['path'] for e in files}=={p for p in names if p.parts[0]=='Engine'} and len(files)==25,'Engine')
for entry in files:
    path=Path('Engine')/entry['path']
    require(hashlib.sha256(path.read_bytes()).hexdigest()==entry['sha256'],path)
    require(entry['modified']==(entry['original_sha256']!=entry['sha256']),path)
    if entry['modified']:require('Modified for Taupe' in path.read_text(),path)
require(hashlib.sha256(Path('LICENSE').read_bytes()).hexdigest()=='3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986','LICENSE')
print(len(names),'fichiers sources, icône et manifeste vérifiés')
