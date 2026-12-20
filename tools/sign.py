"""Run only in the signing environment on an ephemeral macOS runner."""
from pathlib import Path
import base64, json, os, re, secrets, subprocess, sys, tempfile, plistlib, hashlib, shutil
from config import ROOT, ARCHIVE, TAG, BUILD, VERSION, settings, key32
from appcast import sign

def run(*args,secret=False,stdin=None):
    p=subprocess.run(args,input=stdin,stdout=subprocess.PIPE,stderr=subprocess.PIPE if secret else None)
    if p.returncode:
        raise SystemExit('Échec de '+str(args[0])+' (détails confidentiels masqués)' if secret else 'Échec de '+str(args[0]))
    return p.stdout.decode().strip()

def main():
    os.chdir(ROOT)
    os.umask(0o077)
    config=settings()
    team=os.environ['APPLE_TEAM_ID']
    if sys.platform!='darwin' or not re.fullmatch(r'[A-Z0-9]{10}',team): raise SystemExit('macOS et équipe Apple requis')
    dest=ROOT/'out/release'
    dest.mkdir(parents=True,exist_ok=False)
    app=ROOT/'out'/('Taupe-'+VERSION)/'Taupe.app'
    secret_names=['APPLE_P12_BASE64','APPLE_P12_PASSWORD','ASC_KEY_BASE64','ASC_KEY_ID','ASC_ISSUER_ID','SPARKLE_PRIVATE_KEY']
    values={k:os.environ.pop(k) for k in secret_names}
    if not all(values.values()): raise SystemExit('Identifiants de signature incomplets')
    with tempfile.TemporaryDirectory() as tmp:
        folder=Path(tmp)
        seed=folder/'signing'
        seed.write_text(values['SPARKLE_PRIVATE_KEY'].strip())
        key32(seed.read_text())
        if run('xcrun','swift','tools/key.swift',secret=True,stdin=seed.read_bytes())!=config['SUPublicEDKey']:
            raise SystemExit('Clés Sparkle incompatibles')
        cert=folder/'developer.p12'
        cert.write_bytes(base64.b64decode(values['APPLE_P12_BASE64'],validate=True))
        asc=folder/'AuthKey.p8'
        asc.write_bytes(base64.b64decode(values['ASC_KEY_BASE64'],validate=True))
        old=run('security','list-keychains','-d','user').splitlines()
        old=[s.strip().strip('"') for s in old if s.strip()]
        keychain=folder/'taupe.keychain-db'
        pw=secrets.token_hex(32)
        def sec(*args): return run('security',*args,secret=True)
        sec('create-keychain','-p',pw,keychain)
        try:
            sec('set-keychain-settings','-lut','5400',keychain)
            sec('unlock-keychain','-p',pw,keychain)
            sec('list-keychains','-d','user','-s',keychain,*old)
            sec('import',cert,'-k',keychain,'-P',values['APPLE_P12_PASSWORD'],'-T','/usr/bin/codesign')
            sec('set-key-partition-list','-S','apple-tool:,apple:,codesign:','-s','-k',pw,keychain)
            ids=sec('find-identity','-v','-p','codesigning',keychain)
            matches=re.findall(r'([A-Fa-f0-9]{40}) "Developer ID Application: [^"\n]+ \('+team+r'\)"',ids)
            if len(matches)!=1: raise SystemExit('Identité Developer ID Application absente ou ambiguë')
            os.environ['TAUPE_SIGN_ID']=matches[0]
            run(sys.executable,'build.py','--release')
            props=plistlib.loads((app/'Contents/Info.plist').read_bytes())
            if any(props[k]!=v for k,v in config.items()): raise SystemExit('Configuration non conforme')
            notary=['xcrun','notarytool']
            auth=['--key',asc,'--key-id',values['ASC_KEY_ID'],'--issuer',values['ASC_ISSUER_ID']]
            temp=folder/'submit.zip'
            run('ditto','-c','-k','--sequesterRsrc','--keepParent',app,temp)
            result=json.loads(run(*notary,'submit',temp,*auth,'--wait','--timeout','40m','--output-format','json',secret=True))
            if result.get('status')!='Accepted': raise SystemExit('Notarisation refusée ou en attente')
            run('xcrun','stapler','staple',app)
            run('xcrun','stapler','validate',app)
            run('codesign','--verify','--deep','--strict',app)
            run('spctl','--assess','--type','execute',app)
            run('ditto','-c','-k','--sequesterRsrc','--keepParent',app,dest/ARCHIVE)
            extracted=folder/'roundtrip'
            run('ditto','-x','-k',dest/ARCHIVE,extracted)
            run('codesign','--verify','--deep','--strict',extracted/'Taupe.app')
            run('xcrun','stapler','validate',extracted/'Taupe.app')
            sign(dest,seed)
        finally:
            try: sec('list-keychains','-d','user','-s',*old)
            finally: sec('delete-keychain',keychain)
    sha=os.environ['GITHUB_SHA']
    if run('git','rev-parse','HEAD')!=sha: raise SystemExit('Révision source inattendue')
    run('git','archive','--format=zip','--prefix=Taupe-'+VERSION+'/', '-o',dest/f'Taupe-{VERSION}-Sources.zip',sha)
    shutil.copyfile(ROOT/'.sdk/Sparkle-2.11.0.tar.gz',dest/'Sparkle-2.11.0.tar.gz')
    (dest/'release.json').write_text(json.dumps(dict(version=VERSION,build=BUILD,commit=sha,team=team,
        repo=config['TaupeRepository'],bundle=config['CFBundleIdentifier'],publicKey=config['SUPublicEDKey']),indent=2)+'\n')
    sums=''.join(hashlib.sha256(f.read_bytes()).hexdigest()+'  '+f.name+'\n' for f in sorted(dest.iterdir()))
    (dest/'SHA256SUMS').write_text(sums)

if __name__=='__main__':main()
