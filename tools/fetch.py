"""Download only the pinned upstream Sparkle distribution."""
from config import SDK, SDK_SHA, SDK_VERSION, ROOT
import tempfile, subprocess, hashlib, shutil
with tempfile.TemporaryDirectory() as tmp:
    archive = tmp+'/Sparkle.tar.xz'
    subprocess.run(['curl','--fail','--silent','--show-error','--location','--proto','=https',
                    f'https://github.com/sparkle-project/Sparkle/releases/download/{SDK_VERSION}/Sparkle-{SDK_VERSION}.tar.xz',
                    '-o',archive],check=True)
    if hashlib.sha256(open(archive,'rb').read()).hexdigest()!=SDK_SHA:
        raise SystemExit('Empreinte de Sparkle incorrecte')
    if SDK.exists(): shutil.rmtree(SDK)
    SDK.mkdir(parents=True)
    subprocess.run(['tar','-xf',archive,'-C',SDK],check=True)
    if (SDK/'LICENSE').read_bytes()!=(ROOT/f'licenses/Sparkle-{SDK_VERSION}.txt').read_bytes():
        raise SystemExit('Licence Sparkle différente')
    # Matching upstream source tree, available next to every release archive.
    src=SDK.parent/f'Sparkle-{SDK_VERSION}.tar.gz'
    subprocess.run(['curl','--fail','--silent','--show-error','--location','--proto','=https',
                    f'https://codeload.github.com/sparkle-project/Sparkle/tar.gz/refs/tags/{SDK_VERSION}',
                    '-o',src],check=True)
    if hashlib.sha256(src.read_bytes()).hexdigest()!='ff582ca10279673c4525a0da14ba6715f65743c7a1bfe8308c9a2a993ef0e688':
        raise SystemExit('Empreinte des sources Sparkle incorrecte')
