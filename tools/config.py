"""Shared release and Info.plist policy. No default signing identity or feed."""
from pathlib import Path
import json, re, base64, os
ROOT = Path(__file__).resolve().parents[1]
SDK_VERSION = '2.11.0'
SDK_SHA = '34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e'
SDK = ROOT/'.sdk'/SDK_VERSION
def stable(value):
    if not isinstance(value,str) or not re.fullmatch(r'(?:0|[1-9][0-9]{0,3})(?:\.(?:0|[1-9][0-9]{0,3})){2}',value):
        raise ValueError("Version stable x.y.z requise")
    return tuple(map(int,value.split('.')))
meta = json.loads((ROOT/'version.json').read_text())
VERSION, BUILD = meta['version'], meta['build']
stable(VERSION)
if type(BUILD) is not int or not 30 < BUILD < 10**9:
    raise ValueError("Build invalide")
ARCHIVE = f'Taupe-{VERSION}-macOS.zip'
TAG = 'v'+VERSION
def key32(value):
    raw = base64.b64decode(value,validate=True)
    if len(raw)!=32 or not any(raw) or base64.b64encode(raw).decode()!=value:
        raise ValueError('Clé invalide')
    return raw
def settings(env=None):
    env = os.environ if env is None else env
    repo = env['TAUPE_REPOSITORY']
    if not re.fullmatch(r'[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,37}[a-zA-Z0-9])?/Taupe',repo) or '--' in repo:
        raise ValueError('Dépôt GitHub non valide')
    bid = env['TAUPE_BUNDLE_ID']
    if not re.fullmatch(r'[A-Za-z][A-Za-z0-9-]*(?:\.[A-Za-z0-9-]+)+\.Taupe',bid) or bid=='org.taupeapp.Taupe':
        raise ValueError('Identifiant de distribution requis')
    key = env['SPARKLE_PUBLIC_KEY']
    key32(key)
    return dict(CFBundleIdentifier=bid,TaupeRepository=repo,SUPublicEDKey=key,
        SUFeedURL=f'https://github.com/{repo}/releases/latest/download/appcast.xml',
        SUEnableAutomaticChecks=False,SUAutomaticallyUpdate=False,SUAllowsAutomaticUpdates=True,
        SUScheduledCheckInterval=86400,SUVerifyUpdateBeforeExtraction=True,SURequireSignedFeed=True,
        SURequireFeedBundleIdentifier=True,SUSignedFeedFailureExpirationInterval=0,
        SUAllowsKeyRotationBeforeExtraction=False,SUAllowsPackageUpdates=False,
        SUEnableJavaScript=False,SUSendProfileInfo=False)
