// Headless WebKit. The OS adapter is replaced by deterministic, non-destructive test data.
const assert=require('node:assert/strict'),path=require('node:path'),{pathToFileURL}=require('node:url');
const {webkit}=require('playwright');
(async()=>{
const browser=await webkit.launch(process.env.WEBKIT_BIN?{executablePath:process.env.WEBKIT_BIN}:{});
const page=await browser.newPage({viewport:{width:1000,height:700}});page.setDefaultTimeout(4000);
let count=0;
const pass=name=>console.log(++count,name),errors=[];
page.on('pageerror',e=>errors.push(e.message));
await page.addInitScript(()=>{
 window.state={configured:true,automatic:false,last:null};
 window.requests=[];window.failNext=false;window.gone=false;
 const handler={postMessage:async msg=>{
  const [name,x,y]=msg;requests.push(msg);
  if(failNext){failNext=false;throw Error('Accès refusé');}
  const sample={id:'key',items:[{id:'one',name:'<script>test</script>',path:'/A & B/t',label:'Cache',bytes:30},{id:'two',group:'installers',name:'B',path:'/B',bytes:10}]};
  const common={date:new Date().toISOString(),bytes:30,moved:1,items:['B'],failed:[]};
  if(name==='extra-apply')window.gone=true;
  if(name==='update-auto'){state.automatic=x;state.message=x?'Recherche et téléchargement automatiques activés.':'Recherche manuelle uniquement.';}
  if(name==='update-check')state.checking=true;
  const data={
   'update-state':state,'update-auto':state,'update-check':state,
   info:{version:'0.4.0',home:'/Users/Essai',root:'/Users/Essai/Library/Application Support/Taupe',prefs:{authorization:'standard',setupComplete:false}},
   history:[{...common,type:'Entretien'}],monitor:{cpu:{idle:20,total:50},memory:{free:1000,total:4000},disk:{total:5000,free:100},battery:65},
   permissions:{accessibility:false},'permission-open':true,'setup-complete':{authorization:'standard',setupComplete:true},'storage-size':{bytes:5},
   settings:x,scan:sample,apply:common,'extra-apply':common,'file-scan':sample,'app-plan':sample,'privacy-plan':sample,
   apps:gone?[]:[{name:'Exemple',path:'/Applications/Exemple.app',bytes:100}],
   'mole-analyze':{path:x,entries:[{name:'Dossier',is_dir:true,size:200,path:'/Users/Essai/Dossier'}],total_size:200,scan_status:'complete'},
   'mole-status':{hardware:{model:'Modèle test'}},maintenance:common,'brew-check':[],updates:'Résultat',insights:'Conseils',
   'login-items':'Essai','guard-start':true,'guard-stop':true,'empty-trash':null
  };if(!(name in data))throw Error('Appel imprévu '+name);return data[name];
 }};
 Object.defineProperty(window,'webkit',{value:{messageHandlers:{taupe:handler}},configurable:true});
});
const l=s=>page.locator(s),click=s=>l(s).click(),go=s=>click('[data-page="'+s+'"]'),quit=()=>click('#modal-close'),primary=()=>click('#modal-actions .primary'),vis=async s=>l(s).waitFor({state:'visible'}),hidden=async s=>l(s).waitFor({state:'hidden'});
const requests=()=>page.evaluate(()=>requests);
try{
 await page.goto(pathToFileURL(path.resolve(process.argv[2]||path.join(__dirname,'../ui/index.html'))).href);
 await vis('[data-permission=files]');assert.equal(await l('[data-permission]').count(),4);pass('Assistant et quatre liens de réglages');
 await click('[data-permission=input]');assert.equal((await requests()).at(-1)[1],'input');pass('Panneau de confidentialité demandé');
 await primary();await hidden('#modal');pass('Clôture de la configuration');
 await click('#quick');await vis('[data-index] >> nth=0');assert.equal(await l('[data-index]:checked').count(),1);pass('Sélection prudente');
 assert.equal(await l('.result-list script').count(),0);assert.match(await l('.result-list').innerText(),/A & B/);pass('Nom HTML neutralisé et chemin visible');
 await click('#none');assert(await l('#modal-actions .primary').isDisabled());pass('Sélection vide bloquée');
 await click('#all');assert.match(await l('#selection').innerText(),/40 o/);pass('Recalcul du volume');
 await primary();await vis('#modal-actions .primary');assert.deepEqual((await requests()).find(m=>m[0]==='apply'),['apply','key',['one','two']]);pass('Identifiants de la sélection transmis');await quit();
 await go('clean');await click('#full');await vis('#all');assert.equal((await requests()).at(-1)[1],'full');pass('Nettoyage complet');await quit();
 await go('storage');await vis('[data-browse]');await hidden('#modal');pass('Stockage accessible après analyse');
 await click('[data-browse]');await vis('#parent-dir');await hidden('#modal');pass('Navigation dans le stockage');
 await go('apps');await vis('[data-app]');await hidden('#modal');pass('Applications accessibles après inventaire');
 await click('[data-app]');await vis('#all');await primary();await vis('#modal-actions .primary');await primary();await hidden('#modal');await vis('#app-list');assert.equal(await l('[data-app]').count(),0);pass('Liste actualisée après désinstallation');
 await go('settings');await click('[name=auth][value=system]');await click('#setup-open');await vis('[data-permission=automation]');await quit();pass('Réouverture de la configuration');
 assert(!(await l('#update-auto').isChecked()));assert.equal(await l('#update-check').innerText(),'Rechercher une mise à jour');
 await click('#update-check');assert(await l('#update-check').isDisabled());pass('Recherche manuelle sans activation automatique');
 await page.evaluate(()=>window.taupeEvent('update-state',Object.assign(state,{checking:false,last:'2026-01-02T12:00:00Z',message:'À jour'})));
 assert.match(await l('#update-last').innerText(),/2026/);await click('#update-auto');assert(await l('#update-auto').isChecked());
 await go('home');await go('settings');assert(await l('#update-auto').isChecked());pass('Activation, date et retour aux réglages');
 await page.evaluate(()=>window.failNext=true);await click('#update-auto');await vis('#toast');assert(await l('#update-auto').isChecked());pass('Retour à la valeur effective après refus');
 await click('#update-auto');assert(!(await l('#update-auto').isChecked()));pass('Désactivation');
 await page.evaluate(()=>window.taupeEvent('update-state',{configured:true,queued:true,message:'À la fermeture'}));assert(await l('#update-check').isDisabled());assert.equal(await l('#update-text').innerText(),'À la fermeture');pass('Installation en attente');
 await page.evaluate(()=>window.taupeEvent('update-state',{configured:false,message:'Hors ligne'}));assert(await l('#update-auto').isDisabled());pass('Édition sans flux');
 await go('performance');await click('#perf-full');await vis('[data-service=network]');assert(!(await l('[data-service=network]').isChecked()));pass('Action administrateur facultative');await quit();
 await click('#mole-status');await vis('#modal-actions button');assert.match(await l('#modal-body').innerText(),/Modèle test/);await quit();pass('Détail du Mac');
 await go('history');assert.match(await l('#content').innerText(),/Entretien/);pass('Journal');
 await go('library');assert.equal(await l('#tools button').count(),14);pass('14 outils visibles');
 await l('#search').fill('doublons');assert.equal(await l('#tools button').count(),1);pass('Recherche');await l('#search').fill('');
 for(const tool of ['large','old','duplicates','photos','development','installers']){
  await click('[data-go="tool:'+tool+'"]');await primary();await vis('#all');assert.equal(await l('[data-index]:checked').count(),0);await quit();pass(tool+' sans sélection initiale');
 }
 await click('[data-go="tool:keyboard"]');await primary();await vis('#clean-screen');assert.match(await l('#timer').innerText(),/1:(29|30)/);await page.evaluate(()=>window.taupeEvent('guard-ended',{}));await hidden('#clean-screen');pass('Affichage et fin du compte à rebours');
 await page.evaluate(()=>window.failNext=true);await click('[data-go="tool:updates"]');await hidden('#modal');await vis('#toast');assert.match(await l('#toast').innerText(),/refusé/);pass('Erreur sans fenêtre bloquée');
 await click('[data-go="tool:ai"]');await primary();await vis('#modal-actions button');assert.match(await l('#modal-body').innerText(),/Conseils/);await quit();pass('Assistant local');
 await click('[data-go="tool:trash"]');await primary();await hidden('#modal');pass('Annulation du vidage');
 await page.setViewportSize({width:950,height:645});await go('home');assert(await page.evaluate(()=>document.body.scrollWidth<=innerWidth));pass('Largeur minimale');
 assert.deepEqual(errors,[]);pass('Aucune exception de page');
}finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
