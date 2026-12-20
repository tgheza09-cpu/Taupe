"""Emit a single stable item, then use Sparkle itself for both signatures."""
import base64
import subprocess
import xml.etree.ElementTree as ET
from email.utils import formatdate
from pathlib import Path
from config import ARCHIVE, BUILD, SDK, TAG, VERSION, settings

NS = 'http://www.andymatuschak.org/xml-namespaces/sparkle'
ET.register_namespace('sparkle', NS)
def sp(name):
    return '{'+NS+'}'+name

def feed(config, length, signature):
    if length <= 0 or len(base64.b64decode(signature,validate=True)) != 64:
        raise ValueError('Archive ou signature invalide')
    rss = ET.Element('rss',version='2.0')
    channel = ET.SubElement(rss,'channel')
    ET.SubElement(channel,'title').text = 'Taupe'
    ET.SubElement(channel,sp('bundleIdentifier')).text = config['CFBundleIdentifier']
    item = ET.SubElement(channel,'item')
    ET.SubElement(item,'title').text = 'Taupe '+VERSION
    ET.SubElement(item,'pubDate').text = formatdate(usegmt=True)
    ET.SubElement(item,sp('version')).text = str(BUILD)
    ET.SubElement(item,sp('shortVersionString')).text = VERSION
    ET.SubElement(item,sp('minimumSystemVersion')).text = '13.0'
    url = f"https://github.com/{config['TaupeRepository']}/releases/download/{TAG}/{ARCHIVE}"
    ET.SubElement(item,'enclosure',{'url':url,'type':'application/octet-stream',
                                  'length':str(length),sp('edSignature'):signature})
    return ET.tostring(rss,encoding='utf-8',xml_declaration=True)+b'\n'

def sparkle(seed,*args):
    # Avoid printing malformed key material even if an upstream tool fails.
    cmd = [SDK/'bin/sign_update','--ed-key-file',seed,*args]
    result = subprocess.run(cmd, capture_output=True)
    if result.returncode:
        raise RuntimeError('Échec de la signature ou vérification Sparkle')
    return result.stdout.decode().strip()

def sign(directory,seed):
    config = settings()
    package = directory/ARCHIVE
    xml = directory/'appcast.xml'
    sig = sparkle(seed,'-p',package)
    sparkle(seed,'--verify',package,sig)
    xml.write_bytes(feed(config,package.stat().st_size,sig))
    sparkle(seed,xml)
    sparkle(seed,'--verify',xml)
    enclosure=ET.parse(xml).find('channel/item/enclosure')
    if enclosure.get(sp('edSignature')) != sig:
        raise RuntimeError('Signature absente')
    return sig

if __name__=='__main__':
    import sys
    sign(Path(sys.argv[1]),Path(sys.argv[2]))
