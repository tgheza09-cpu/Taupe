"""Exercise the real Sparkle tools with an ephemeral key, without networking to a feed."""
import os, plistlib, base64, tempfile, subprocess
from pathlib import Path
from config import ARCHIVE, ROOT, VERSION, settings
from appcast import sign, sparkle
os.chdir(ROOT)
with tempfile.TemporaryDirectory() as tmp:
    folder=Path(tmp)
    key=folder/'test-key'
    key.write_bytes(base64.b64encode(os.urandom(32)))
    pub=subprocess.check_output(['xcrun','swift','tools/key.swift'],input=key.read_bytes()).decode().strip()
    os.environ.update(TAUPE_REPOSITORY='Example/Taupe',TAUPE_BUNDLE_ID='org.example.Taupe',SPARKLE_PUBLIC_KEY=pub)
    subprocess.run(['python3','build.py','--integration-test'],check=True)
    app=ROOT/'out'/('Taupe-'+VERSION)/'Taupe.app'
    info=plistlib.loads((app/'Contents/Info.plist').read_bytes())
    if not all(info[k]==v for k,v in settings().items()): raise RuntimeError('Info.plist')
    if b'@rpath/Sparkle.framework/' not in subprocess.check_output(['otool','-L',app/'Contents/MacOS/Taupe']):
        raise RuntimeError('Lien Sparkle')
    package=folder/ARCHIVE
    subprocess.run(['ditto','-c','-k','--keepParent',app,package],check=True)
    sig=sign(folder,key)
    for file,args in ((package,[sig]),(folder/'appcast.xml',[])):
        data=file.read_bytes()
        file.write_bytes(data.replace(b'<title>Taupe',b'<title>Other',1) if not args else data[:-1]+bytes([data[-1]^1]))
        try: sparkle(key,'--verify',file,*args)
        except RuntimeError: pass
        else: raise RuntimeError('Modification non détectée')
    print('Sparkle linkage, ZIP, signed feed and tamper tests OK')
