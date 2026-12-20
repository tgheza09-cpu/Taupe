from pathlib import Path
import sys, unittest, base64, hashlib
from xml.etree import ElementTree as ET
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from config import settings, stable, VERSION, BUILD, ARCHIVE
from appcast import feed, sp
from release import validate_destination, previous_release, match_assets

class Release(unittest.TestCase):
    def setUp(self):
        self.sha='a'*40
        self.env=dict(TAUPE_MODE="public-release",TAUPE_REPOSITORY='Example/Taupe',TAUPE_BUNDLE_ID='org.example.Taupe',
                      SPARKLE_PUBLIC_KEY=base64.b64encode(bytes(range(32))).decode(),
                      GITHUB_REPOSITORY='Example/Taupe',GITHUB_SERVER_URL='https://github.com',
                      TAUPE_REPOSITORY_ID='2',TAUPE_OWNER_ID='3',GITHUB_EVENT_NAME='workflow_dispatch',
                      GITHUB_REF='refs/heads/main',GITHUB_SHA=self.sha,TAUPE_APPROVED_SHA=self.sha,
                      APPLE_TEAM_ID='A'*10)
        self.data=dict(id=2,owner={'id':3},full_name='Example/Taupe',visibility='public',fork=False,
                       archived=False,default_branch='main',permissions={'push':True})
        self.c=settings(self.env)
        self.sig=base64.b64encode(bytes(range(64))).decode()
    def test_opt_in(self):
        for name in ('SUEnableAutomaticChecks','SUAutomaticallyUpdate','SUAllowsPackageUpdates',
                     'SUAllowsKeyRotationBeforeExtraction','SUSendProfileInfo','SUEnableJavaScript'):
            self.assertIs(self.c[name],False)
        for name in ('SUVerifyUpdateBeforeExtraction','SURequireSignedFeed','SURequireFeedBundleIdentifier','SUAllowsAutomaticUpdates'):
            self.assertIs(self.c[name],True)
        self.assertEqual(self.c['SUSignedFeedFailureExpirationInterval'],0)
        self.assertEqual(self.c['SUFeedURL'],'https://github.com/Example/Taupe/releases/latest/download/appcast.xml')
    def test_bad_config(self):
        for key,values in {'TAUPE_REPOSITORY':['a/b/Taupe','../Taupe','a/Taupe?x','a/taupe','a--b/Taupe','user'+'@'+'example.com'],
                        'TAUPE_BUNDLE_ID':['org.taupeapp.Taupe','invalid','io.example.App'],
                        'SPARKLE_PUBLIC_KEY':['','abcd','?','A'*43+'=']}.items():
            for val in values:
                with self.assertRaises(ValueError): settings(dict(self.env,**{key:val}))
    def test_version(self):
        for v in ('0.4.0-beta','v0.4.0','0.4.0+12','0.04.0','1.2','1.0.0\n','1.2.10000','9.0.٠'):
            with self.assertRaises(ValueError):stable(v)
        self.assertGreater(stable('0.11.0'),stable('0.9.9'))
    def test_feed(self):
        xml=ET.fromstring(feed(self.c,4321,self.sig))
        channel=xml.find('channel')
        self.assertEqual(channel.findtext(sp('bundleIdentifier')),self.c['CFBundleIdentifier'])
        self.assertEqual(len(channel.findall('item')),1)
        item=channel.find('item')
        self.assertEqual(item.findtext(sp('version')),str(BUILD))
        self.assertEqual(item.findtext(sp('shortVersionString')),VERSION)
        self.assertEqual(item.findtext(sp('minimumSystemVersion')),'13.0')
        self.assertIsNone(item.find(sp('channel')))
        a=item.find('enclosure')
        self.assertEqual(a.get('length'),'4321')
        self.assertEqual(a.get(sp('edSignature')),self.sig)
        self.assertEqual(a.get('url'),f'https://github.com/Example/Taupe/releases/download/v{VERSION}/{ARCHIVE}')
        with self.assertRaises(ValueError):feed(self.c,0,self.sig)
        with self.assertRaises(ValueError):feed(self.c,99,'wrong')
    def test_destination(self):
        self.assertEqual(validate_destination(self.env,self.data,self.sha),self.c)
        for key,value in [('id',4),('owner',dict(id=1)),('full_name','Another/Taupe'),('visibility','private'),
                          ('fork',True),('archived',True),('permissions',dict(push=False))]:
            with self.assertRaises(SystemExit):validate_destination(self.env,dict(self.data,**{key:value}),self.sha)
        with self.assertRaises(SystemExit):validate_destination(self.env,self.data,'0'*40)
        for key,value in [('GITHUB_REF','refs/heads/dev'),('GITHUB_EVENT_NAME','push'),('TAUPE_APPROVED_SHA','')]:
            with self.assertRaises(SystemExit):validate_destination(dict(self.env,**{key:value}),self.data,self.sha)
    def test_private_check(self):
        env=dict(self.env,TAUPE_MODE="private-check")
        self.assertEqual(validate_destination(env,dict(self.data,visibility='private'),self.sha),self.c)
        with self.assertRaises(SystemExit):validate_destination(env,self.data,self.sha)
    def test_continuity(self):
        prev=dict(version='0.3.0',build=30,team='A'*10,bundle=self.c['CFBundleIdentifier'],publicKey=self.c['SUPublicEDKey'],repo=self.c['TaupeRepository'])
        previous_release(self.c,'A'*10,'v0.3.0',prev)
        for key,val in [('team','B'*10),('publicKey',''),('build',BUILD),('bundle','org.other.Taupe'),('version',VERSION),('repo','Other/Taupe')]:
            with self.assertRaises(SystemExit):previous_release(self.c,'A'*10,'v0.3.0',dict(prev,**{key:val}))
    def test_remote_digest(self):
        f=Path(__file__)
        asset=dict(name=f.name,state='uploaded',digest='sha256:'+hashlib.sha256(f.read_bytes()).hexdigest())
        release=dict(tag_name='v'+VERSION,prerelease=False,assets=[asset])
        match_assets(release,[f])
        asset['digest']='sha256:'+'0'*64
        with self.assertRaises(SystemExit):match_assets(release,[f])
