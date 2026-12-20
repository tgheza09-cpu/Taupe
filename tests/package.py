"""Validate the delivered binary, ZIP, command bridge and private Mole payload."""
from pathlib import Path
import os,tempfile,subprocess,re,tarfile,hashlib,struct,zipfile,plistlib
os.chdir(Path(__file__).resolve().parent.parent)
import json
version=json.loads(Path('version.json').read_text())['version']
z=Path(f'out/Taupe-{version}-local.zip')
folder=Path(f'out/Taupe-{version}/Taupe.app/Contents')
with zipfile.ZipFile(z) as archive:
 assert archive.testzip() is None
 for f in archive.infolist():
  assert f.filename.startswith(f'Taupe-{version}/') and '..' not in Path(f.filename).parts
  assert archive.read(f)==(Path('out')/f.filename).read_bytes()
 assert any(f.filename.endswith('/MacOS/Taupe') and (f.external_attr>>16)&0o111 for f in archive.infolist())
 assert not any(k in f.filename for f in archive.infolist() for k in ('node_modules','Electron','Tests/','.dSYM','__MACOSX','.DS_Store','Sources.zip'))
print('ZIP integrity, content and execution mode OK')
info=plistlib.loads((folder/'Info.plist').read_bytes())
assert info['CFBundleIdentifier']=='org.taupeapp.Taupe' and info['CFBundleShortVersionString']==version and info['LSMinimumSystemVersion']=='13.0'
assert 'NSAppleEventsUsageDescription' in info
binary=(folder/'MacOS'/info['CFBundleExecutable']).read_bytes()
assert struct.unpack_from('<II',binary,0)==(0xfeedfacf,0x100000c)
i=32;libs=[]
for _ in range(struct.unpack_from('<I',binary,16)[0]):
 c,n=struct.unpack_from('<II',binary,i)
 if c==12:libs.append(binary[i+24:i+n].split(b'\0')[0].decode())
 if c==29:offset,size=struct.unpack_from('<II',binary,i+8)
 if c==50:assert struct.unpack_from('<II',binary,i+8)==(1,13<<16)
 i+=n
assert all(k.startswith(('/System/Library/','/usr/lib/')) for k in libs)
assert any('/WebKit.framework/' in k for k in libs)
assert any('/AppKit.framework/' in k for k in libs)
print('Mach-O ARM64, plist, macOS target and imports OK')
magic,length,count=struct.unpack_from('>3I',binary,offset)
assert magic==0xfade0cc0 and length<=size
cd=offset+struct.unpack_from('>I',binary,offset+16)[0]
assert struct.unpack_from('>I',binary,cd)[0]==0xfade0c02
start,_,_,pages,limit=struct.unpack_from('>5I',binary,cd+16)
pageSize=1<<binary[cd+39]
assert binary[cd+37]==2 and limit==offset and pages==(limit+pageSize-1)//pageSize
for i in range(pages):
 digest=hashlib.sha256(binary[i*pageSize:min(limit,(i+1)*pageSize)]).digest()
 assert digest==binary[cd+start+32*i:cd+start+32*i+32]
print('Mach-O CodeDirectory SHA-256 pages OK',pages)
u=folder/'Resources/ui'
for f in u.glob('*.js'):subprocess.run(['node','--check',f],check=True)
html=(u/'index.html').read_text()
for f in re.findall('(?:src|href)="([^"]+)"',html):assert (u/f).is_file()
cmds=set(re.findall(r"call\('([^']+)'",(u/'app.js').read_text()))
code=Path('Taupe.m').read_text()+Path('Updates.inc').read_text()
for cmd in cmds:assert ('eq(cmd,@"'+cmd+'")') in code,cmd
assert len(cmds)==36,len(cmds)
print('JS requests mapped to native handlers',len(cmds))
engine=folder/'Resources/Mole.tar.xz'
assert hashlib.sha256(engine.read_bytes()).digest() in binary
with tempfile.TemporaryDirectory() as tmp:
 work=Path(tmp)
 with tarfile.open(engine) as tf:
  assert len(tf.getmembers())==25
  for f in tf:
   assert f.name.startswith('Engine/') and '..' not in Path(f.name).parts and f.isfile()
   assert tf.extractfile(f).read()==Path(f.name).read_bytes()
 subprocess.run(['tar','-xf',engine,'-C',tmp],check=True)
 for f in work.rglob('*.sh'):subprocess.run(['bash','-n',f],check=True)
 home=work/'home';(home/'Library/Application Support/Taupe/Settings/Mole').mkdir(parents=True)
 env=dict(PATH='/usr/bin:/bin:/usr/sbin:/sbin',HOME=str(home),TMPDIR=tmp,MOLE_DRY_RUN='1',MOLE_SKIP_UPDATE_CHECK='1',MOLE_TEST_NO_AUTH='1')
 helptext=subprocess.check_output(['bash',work/'Engine/bin/clean.sh','--help'],env=env,timeout=15)
 assert b'--dry-run' in helptext
 target=home/'Library/Caches/A & B';target.mkdir(parents=True)
 ledger=work/'sample'
 script='source "$1"; CLEAN_PREVIEW_LEDGER_FILE="$2"; : > "$2"; CURRENT_SECTION="Cache"; append_dry_run_cleanup_target "$3" 42 1 true'
 subprocess.run(['bash','-c',script,'taupe',work/'Engine/bin/clean.sh',ledger,target],env=env,check=True,timeout=15)
 fields=ledger.read_bytes().split(b'\0')
 assert len(fields)==7 and fields[1:]==[b'42',b'1',b'true',b'Cache',os.fsencode(target),b'']
print('Engine hash, 25 source files, Bash syntax, help and dry-run record OK')
