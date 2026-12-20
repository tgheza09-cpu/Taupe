"""Build Taupe for development or sign a macOS distribution with Sparkle."""
import pathlib,sys,shutil,os,tarfile,struct,subprocess,plistlib,zipfile,io,lzma,hashlib,json
P=pathlib.Path
os.chdir(P(__file__).resolve().parent)
import argparse
from tools.config import VERSION as version, BUILD, SDK, settings
args=argparse.ArgumentParser()
mode=args.add_mutually_exclusive_group()
mode.add_argument('--release',action='store_true')
mode.add_argument('--integration-test',action='store_true')
opts=args.parse_args()
sparkle=opts.release or opts.integration_test
if sparkle and sys.platform!='darwin':sys.exit("Sparkle requires macOS")
extra=settings() if sparkle else {}
identity=os.environ['TAUPE_SIGN_ID'] if opts.release else '-'
if opts.release and not __import__('re').fullmatch('[A-Fa-f0-9]{40}',identity):sys.exit("Developer ID identity required")
base=P('out')/('Taupe-'+version)
app=base/'Taupe.app'
contents=app/'Contents'
res=contents/'Resources'
binary=contents/'MacOS/Taupe'
if app.exists():shutil.rmtree(app)
(res/'ui').mkdir(parents=True)
binary.parent.mkdir()
manifest=dict(CFBundleIdentifier='org.taupeapp.Taupe',CFBundleDevelopmentRegion='fr',CFBundleExecutable='Taupe',CFBundleIconFile='Taupe.icns',CFBundleInfoDictionaryVersion='6.0',CFBundleName='Taupe',CFBundleDisplayName='Taupe',CFBundlePackageType='APPL',CFBundleShortVersionString=version,CFBundleVersion=str(BUILD),LSMinimumSystemVersion='13.0',NSHighResolutionCapable=True,NSPrincipalClass='NSApplication',LSApplicationCategoryType='public.app-category.utilities',NSAppleEventsUsageDescription='Taupe utilise le Finder pour vider la Corbeille sur confirmation et lit les éléments de session avec System Events.',NSDesktopFolderUsageDescription='Rechercher les fichiers que tu souhaites trier sur le Bureau.',NSDocumentsFolderUsageDescription='Analyser les fichiers et projets que tu souhaites trier.',NSDownloadsFolderUsageDescription='Repérer les anciens téléchargements et installateurs.',NSHumanReadableCopyright='Taupe · GPLv3 · Mole CLI (macOS)')
manifest.update(extra)
(contents/'Info.plist').write_bytes(plistlib.dumps(manifest,fmt=plistlib.FMT_BINARY))
# Original icons through 512px, retaining small Retina variants.
ic=P('Taupe.icns').read_bytes();o=8;chunks=[]
while o<len(ic):
 tag,n=struct.unpack_from('>4sI',ic,o)
 if tag in (b'ic07',b'ic08',b'ic09',b'ic11',b'ic12'):chunks.append(ic[o:o+n])
 o+=n
body=b''.join(chunks)
(res/'Taupe.icns').write_bytes(struct.pack('>4sI',b'icns',8+len(body))+body)
for name in ['index.html','app.js','bridge.js','workspace.css','style.css']:shutil.copyfile('ui/'+name,res/'ui'/name)
for item in ['LICENSE','CREDITS.md','engine-manifest.json','licenses/Mole-trademark.md']+(['licenses/Sparkle-2.11.0.txt'] if sparkle else []):
 shutil.copyfile(item,res/P(item).name)
# Only the dry-run command and its dependencies are needed. Preserve entire script files.
files=[P('Engine/bin/clean.sh'),*sorted(P('Engine/lib/core').glob('*.sh')),*sorted(P('Engine/lib/clean').glob('*.sh'))]
files=[f for f in files if f.name not in ('project.sh','history.sh','commands.sh')]
entries=json.loads(P('engine-manifest.json').read_text())['files']
if {str(f):hashlib.sha256(f.read_bytes()).hexdigest() for f in files}!={'Engine/'+e['path']:e['sha256'] for e in entries}:
 sys.exit('Mole source manifest mismatch')
raw=io.BytesIO()
with tarfile.open(fileobj=raw,mode='w',format=tarfile.USTAR_FORMAT) as t:
 for file in files:
  info=tarfile.TarInfo(str(file));info.mode=0o600;info.size=file.stat().st_size
  with file.open('rb') as f:t.addfile(info,f)
archive=lzma.compress(raw.getvalue(),preset=7|lzma.PRESET_EXTREME)
(res/'Mole.tar.xz').write_bytes(archive)
P('.objects').mkdir(exist_ok=True)
P('.objects/Checksum.h').write_text('static const volatile unsigned char moleHash[32]={'+','.join(map(str,hashlib.sha256(archive).digest()))+'};\n')
if sys.platform=='darwin':
 flags=['-DTAUPE_SPARKLE=1','-F'+str(SDK),'-framework','Sparkle','-Wl,-rpath,@executable_path/../Frameworks'] if sparkle else []
 subprocess.run(['xcrun','clang',*flags,'-mmacosx-version-min=13.0','-arch','arm64','-fobjc-arc','-fblocks','-Oz','-framework','Cocoa','-framework','WebKit','-framework','ApplicationServices','-framework','CoreGraphics','-framework','CoreFoundation','-o',str(binary),'Taupe.m'],check=True)
 subprocess.run(['strip','-x',str(binary)],check=True)
else:
 subprocess.run([sys.executable,'aux/cross.py'],check=True)
 shutil.copyfile('.objects/Taupe',binary)
binary.chmod(0o755)
if sys.platform=='darwin':
 def sign(path,extra=()):
  subprocess.run(['codesign','--force','--options','runtime','--timestamp' if opts.release else '--timestamp=none','--sign',identity,*extra,str(path)],check=True)
 if sparkle:
  framework=contents/'Frameworks/Sparkle.framework'
  framework.parent.mkdir()
  subprocess.run(['ditto',SDK/'Sparkle.framework',framework],check=True)
  versionDir=framework/'Versions/B'
  # Non-sandboxed host. Remove unused XPC services and development headers.
  for item in ('Headers','PrivateHeaders','Modules','XPCServices'):
   link=framework/item
   if link.is_symlink():link.unlink()
   shutil.rmtree(versionDir/item)
  sign(versionDir/'Autoupdate')
  sign(versionDir/'Updater.app')
  sign(framework)
 sign(app,['--entitlements','tools/entitlements.plist'])
 subprocess.run(['codesign','--verify','--deep','--strict',app],check=True)
# Distribution is zipped only after successful notarization and stapling.
if not sparkle:
 with zipfile.ZipFile(P('out')/(base.name+'-local.zip'),'w',zipfile.ZIP_DEFLATED,compresslevel=9) as z:
  for f in sorted(app.rglob('*')):
   if f.is_file():z.write(f,f.relative_to('out'))
print('Bundle',sum(f.stat().st_size for f in app.rglob('*') if f.is_file()),'bytes, Mole',len(archive),'bytes, preview scripts',len(files))
