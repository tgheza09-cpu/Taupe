"""Shared build version."""
from pathlib import Path
import json, re
ROOT = Path(__file__).resolve().parents[1]
def stable(value):
    if not isinstance(value,str) or not re.fullmatch(r'(?:0|[1-9][0-9]{0,3})(?:\.(?:0|[1-9][0-9]{0,3})){2}',value):
        raise ValueError("Version stable x.y.z requise")
    return tuple(map(int,value.split('.')))
meta = json.loads((ROOT/'version.json').read_text())
VERSION, BUILD = meta['version'], meta['build']
stable(VERSION)
if type(BUILD) is not int or not 30 < BUILD < 10**9:
    raise ValueError("Build invalide")
