"""Fail-closed GitHub destination, stable release and asset checks."""
import hashlib, json, os, re, subprocess, sys, time
from config import ROOT, TAG, VERSION, BUILD, ARCHIVE, stable, settings

def require(ok, message):
    if not ok: raise SystemExit(message)

def gh(*args):
    return subprocess.check_output(['gh',*args],cwd=ROOT)

def api(path,*args):
    return json.loads(gh('api',path,*args))

def validate_destination(env, data, sha):
    config=settings(env)
    repo=config['TaupeRepository']
    require(env['GITHUB_EVENT_NAME']=='workflow_dispatch' and env['GITHUB_REF']=='refs/heads/main',
            'Lancement manuel sur main uniquement')
    require(env['GITHUB_SERVER_URL']=='https://github.com' and env['GITHUB_REPOSITORY']==repo==data['full_name'],
            'Dépôt non approuvé')
    require(str(data['id'])==env['TAUPE_REPOSITORY_ID'] and str(data['owner']['id'])==env['TAUPE_OWNER_ID'],
            'Propriétaire ou dépôt différent')
    visibility={'private-check':'private','public-release':'public'}[env['TAUPE_MODE']]
    require(data['visibility']==visibility and not data['fork'] and not data['archived']
            and data['default_branch']=='main' and data['permissions']['push'],'Dépôt non publiable')
    require(env['TAUPE_APPROVED_SHA']==env['GITHUB_SHA']==sha and re.fullmatch('[a-f0-9]{40}',sha),
            'Le commit approuvé doit être celui de main')
    require(re.fullmatch(r'[A-Z0-9]{10}',env['APPLE_TEAM_ID']),'Équipe Apple non configurée')
    return config

def previous_release(config,team,tag,metadata):
    require(tag=='v'+metadata['version'] and stable(metadata['version'])<stable(VERSION),'Version non croissante')
    require(type(metadata['build']) is int and metadata['build']<BUILD,'Build non croissant')
    require(metadata['repo']==config['TaupeRepository'] and metadata['bundle']==config['CFBundleIdentifier']
            and metadata['team']==team and metadata['publicKey']==config['SUPublicEDKey'],
            'Changement d’identité de signature ou de dépôt')

def preflight():
    env=os.environ
    path='repos/'+env['GITHUB_REPOSITORY']
    config=validate_destination(env,api(path),api(path+'/commits/main')['sha'])
    require(subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT).decode().strip()==env['GITHUB_SHA'],'HEAD différent')
    require(not subprocess.check_output(['git','status','--porcelain','--untracked-files=normal'],cwd=ROOT),'Sources locales modifiées')
    require(not any(ref['ref']=='refs/tags/'+TAG for ref in api(path+'/git/matching-refs/tags/'+TAG)), 'Tag déjà pris')
    pages=json.loads(gh('api','--paginate','--slurp',path+'/releases?per_page=100'))
    all_releases=[r for page in pages for r in page]
    require(all(r['tag_name']!=TAG for r in all_releases),'Brouillon ou release existant')
    stable_releases=[r for r in all_releases if not r['draft'] and not r['prerelease']]
    if stable_releases:
        latest=api(path+'/releases/latest')
        require(not latest['draft'] and not latest['prerelease'],'Canal non stable')
        for r in stable_releases:
            require(r['tag_name'].startswith('v') and stable(r['tag_name'][1:])<stable(VERSION),'Ancienne version ou format inconnu')
        asset=next(a for a in latest['assets'] if a['name']=='release.json')
        metadata=json.loads(gh('api',path+'/releases/assets/'+str(asset['id']),'-H','Accept: application/octet-stream'))
        previous_release(config,env['APPLE_TEAM_ID'],latest['tag_name'],metadata)
    else:
        require(env.get('TAUPE_FIRST_RELEASE')=='yes','Confirmer la première distribution')
    return path

def match_assets(release,files):
    expected={p.name:'sha256:'+hashlib.sha256(p.read_bytes()).hexdigest() for p in files}
    actual={a['name']:a['digest'] for a in release['assets'] if a['state']=='uploaded'}
    require(release['tag_name']==TAG and not release['prerelease'] and expected==actual,'Fichiers distants différents')

def publish():
    require(os.environ['TAUPE_MODE']=='public-release','Aucune publication en répétition privée')
    path=preflight()
    d=ROOT/'out/release'
    files=sorted(d.iterdir())
    require({f.name for f in files}=={ARCHIVE,'appcast.xml','release.json','SHA256SUMS',
           f'Taupe-{VERSION}-Sources.zip','Sparkle-2.11.0.tar.gz'} and all(f.is_file() and not f.is_symlink() for f in files),
           'Liste des fichiers inattendue')
    sha=os.environ['GITHUB_SHA']
    repo=os.environ['TAUPE_REPOSITORY']
    gh('release','create',TAG,'--repo',repo,'--draft','--target',sha,'--title','Taupe '+VERSION,
       '--notes','macOS 13+ · Apple Silicon · GPLv3. Depuis 0.3.0, suivre le passage manuel du README. Sources et empreintes jointes.',
       *map(str,files))
    drafts=json.loads(gh('api','--paginate','--slurp',path+'/releases?per_page=100'))
    draft,=[r for page in drafts for r in page if r['tag_name']==TAG and r['draft']]
    require(draft['target_commitish']==sha and api(path+'/commits/main')['sha']==sha,'Cible du brouillon différente')
    match_assets(draft,files)
    url=path+'/releases/'+str(draft['id'])
    published=api(url,'-X','PATCH','-F','draft=false','-f','make_latest=true')
    match_assets(published,files)
    require(not published['draft'],'Brouillon non publié')
    for delay in (1,3,8,15,30):
        time.sleep(delay)
        try:
            latest=api(path+'/releases/latest')
            if latest['id']!=published['id'] or api(path+'/commits/'+TAG)['sha']!=sha: continue
        except subprocess.CalledProcessError:
            continue
        match_assets(latest,files)
        data=subprocess.run(['curl','-fsSL','--proto','=https','--max-time','20',settings()['SUFeedURL']],capture_output=True)
        if not data.returncode and data.stdout==(d/'appcast.xml').read_bytes():
            print('Release et flux vérifiés',published['html_url'])
            return
    raise SystemExit('Release publiée, vérification publique incomplète. Inspecter GitHub avant de poursuivre.')

if __name__=='__main__':
    if sys.argv[1:]==['publish']:publish()
    elif sys.argv[1:]==['check']:preflight()
    else:raise SystemExit('Usage release.py check | publish')
