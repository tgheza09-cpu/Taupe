'use strict';
const $=s=>document.querySelector(s), api=window.taupe;
const esc=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const bytes=n=>{if(n==null||!Number.isFinite(n))return '—';if(n<1000)return Math.round(n)+' o';let i=Math.min(4,Math.floor(Math.log(n)/Math.log(1000)));return (n/1000**i).toLocaleString('fr-CH',{maximumFractionDigits:1})+' '+['o','Ko','Mo','Go','To'][i];};
const paths={
 home:'<path d="m3 10 9-7 9 7v10H5V10"/>',
 clean:'<path d="m14 3-4 8 7 4-5 7-9-5 4-8 7 2M5 17l4 2"/>',
 gauge:'<path d="M4 19a10 10 0 1 1 16 0M12 12l5-5"/><circle cx="12" cy="12" r="2"/>',
 apps:'<rect x="3" y="3" width="7" height="7" rx="2"/><rect x="14" y="3" width="7" height="7" rx="2"/><rect x="3" y="14" width="7" height="7" rx="2"/><rect x="14" y="14" width="7" height="7" rx="2"/>',
 folder:'<path d="M3 7V5h7l2 3h9v12H3Z"/>',
 library:'<rect x="3" y="4" width="5" height="16" rx="1"/><rect x="10" y="4" width="5" height="16" rx="1"/><path d="m17 5 4 14"/>',
 history:'<path d="M3 11a9 9 0 1 1 3 8M3 4v7h7m2-4v5l4 2"/>',
 settings:'<circle cx="12" cy="12" r="4"/><path d="M12 2v4m0 12v4M2 12h4m12 0h4M5 5l3 3m8 8 3 3M5 19l3-3m8-8 3-3"/>',
 keyboard:'<rect x="2" y="5" width="20" height="14" rx="3"/><path d="M6 9h1m4 0h1m4 0h1M6 12h1m4 0h1m4 0h1m-9 4h8"/>',
 spark:'<path d="m12 2 3 7 7 3-7 3-3 7-3-7-7-3 7-3Z"/>',
 file:'<path d="M14 2H5v20h14V7Zm0 0v6h5M8 13h8m-8 4h8"/>',
 shield:'<path d="m12 3 8 3v6c0 5-4 8-8 10-4-2-8-5-8-10V6Z"/>'
};
const icon=n=>'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">'+(paths[n]||paths.spark)+'</svg>';
const pages=[['home','Accueil','home'],['clean','Nettoyage','clean'],['performance','Performances','gauge'],['storage','Stockage','folder'],['apps','Applications','apps'],['library','Bibliothèque','library'],['history','Activité','history'],['settings','Réglages','settings']];
const tools=[
 ['large','Gros fichiers','Repère les fichiers volumineux.','file','Fichiers'],
 ['old','Anciens fichiers','Retrouve les fichiers de plus de 90 jours.','folder','Fichiers'],
 ['duplicates','Doublons exacts','Compare les fichiers par leur contenu.','file','Fichiers'],
 ['photos','Photos identiques','Repère les copies identiques hors de Photos.','file','Fichiers'],
 ['development','Projets de développement','Repère node_modules, target et .build.','folder','Maintenance'],
 ['installers','Installateurs','Repère les anciens fichiers DMG, PKG et ZIP.','file','Maintenance'],
 ['login','Ouverture au démarrage','Consulte les éléments de session et ouvre les réglages macOS.','apps','Maintenance'],
 ['security','Vérifier une application','Contrôle son acceptation par Gatekeeper.','shield','Utilitaires'],
 ['brew','Mises à jour des apps','Vérifie les applications installées avec Homebrew.','apps','Maintenance'],
 ['updates','Mises à jour macOS','Vérifie les mises à jour disponibles.','gauge','Maintenance'],
 ['privacy','Confidentialité','Retire les données sélectionnées de navigateurs fermés.','shield','Utilitaires'],
 ['trash','Vider la Corbeille','Libère l’espace de la Corbeille du Mac.','folder','Maintenance'],
 ['keyboard','Nettoyer le clavier','Bloque temporairement les commandes pendant 90 secondes.','keyboard','Utilitaires'],
 ['ai','Assistant IA','Conseils avec un modèle Ollama local.','spark','Utilitaires']
];
let page='home',info=null,monitor=null,prevCpu=null,history=[],working=false,modalLocked=false,guardInterval=null,libraryQuery='';
const call=(name,...args)=>api.call(name,...args);
let toastTimer;
function toast(text){$('#toast').textContent=text;$('#toast').hidden=false;clearTimeout(toastTimer);toastTimer=setTimeout(()=>$('#toast').hidden=true,5500);}
function safe(fn){return async(...args)=>{try{await fn(...args);}catch(e){toast(e.message);}};}
function button(label,fn,kind='secondary'){const b=document.createElement('button');b.className='button '+kind;b.textContent=label;b.onclick=safe(fn);return b;}
function bind(sel,fn){const el=$(sel);if(el)el.onclick=safe(fn);}
function intro(k,title,desc){return '<div class="intro"><div class="eyebrow">'+esc(k)+'</div><h1>'+esc(title)+'</h1><p>'+esc(desc)+'</p></div>';}
function tile(id,title,desc,glyph,tone=0){return '<button class="tool-card" data-go="'+esc(id)+'"><span class="tile-icon tone-'+tone+'">'+icon(glyph)+'</span><strong>'+esc(title)+'</strong><small>'+esc(desc)+'</small></button>';}
function wireTiles(){document.querySelectorAll('[data-go]').forEach(b=>b.onclick=safe(()=>go(b.dataset.go)));}
function go(id){if(working||!$('#modal').hidden){toast('Une action est en cours.');return;}page=id;$('#content').scrollTop=0;render();if(id==='apps')safe(loadApps)();if(id==='storage')safe(storageView)();if(id==='history')safe(loadHistory)();if(id==='performance')safe(()=>refresh(false))();}
function nav(){
 $('#navigation').innerHTML=pages.map(([id,label,glyph],i)=>(i===1?'<div class="nav-group">Entretien</div>':i===5?'<div class="nav-group">Outils</div>':'')+'<button class="nav-item '+(page===id?'active':'')+'" data-page="'+id+'">'+icon(glyph)+esc(label)+'</button>').join('');
 document.querySelectorAll('[data-page]').forEach(b=>b.onclick=()=>go(b.dataset.page));
 $('#breadcrumb').textContent=pages.find(p=>p[0]===page)?.[1]||'Bibliothèque';
}
function render(){
 nav();const c=$('#content');
 if(page==='home'){
  const total=history.filter(h=>!h.recovered).reduce((s,h)=>s+(h.bytes||0),0);
  c.innerHTML='<div class="welcome"><div>'+intro('Soin intelligent','Prends soin de ton Mac.','Nettoyage, performances et outils réunis dans Taupe.')+'</div><div class="welcome-art" aria-hidden="true"><div class="hero-glow"></div><div class="orbit"></div><div class="computer"><div class="screen"><div class="face">t</div></div><div class="stand"></div><div class="base"></div></div><div class="floating floating-one">'+icon('clean')+'</div><div class="floating floating-two">'+icon('spark')+'</div></div></div>' +
  '<div class="panel"><div class="eyebrow">Espace déplacé vers la Corbeille</div><div class="metric">'+bytes(total)+'</div><div class="bar"><span style="width:'+Math.min(100,monitor?.disk?100*monitor.disk.free/monitor.disk.total:0)+'%"></span></div><div class="muted">'+(monitor?.disk?bytes(monitor.disk.free)+' disponibles sur '+bytes(monitor.disk.total):'Mesure du stockage en cours')+'</div><div class="actions"><button id="quick" class="button primary">Analyser le nettoyage</button></div></div>'+
  '<h2 class="section-title">Accès rapide</h2><div class="grid three">'+tile('clean','Nettoyage','Caches et anciens journaux','clean',1)+tile('performance','Performances','État et maintenance','gauge',3)+tile('library','Bibliothèque','Tous les outils de Taupe','library',2)+'</div>';
  bind('#quick',()=>scanClean('quick'));wireTiles();
 }else if(page==='clean'){
  c.innerHTML=intro('Entretien','Nettoyage','Choisis une analyse. Tu peux vérifier chaque élément avant de le déplacer.')+
  '<div class="grid"><div class="panel"><h2>Rapide</h2><p class="muted">Caches d’applications, navigateurs et anciens journaux.</p><button id="quick" class="button primary">Analyser</button></div><div class="panel"><h2>Complet</h2><p class="muted">Ajoute les compilations Xcode et les anciens installateurs.</p><button id="full" class="button secondary">Analyser en profondeur</button></div></div>';
  bind('#quick',()=>scanClean('quick'));bind('#full',()=>scanClean('full'));
 }else if(page==='performance'){
  const m=monitor;
  c.innerHTML=intro('Entretien','Performances','Mesures du Mac et entretien des services disponibles.')+
  '<div class="grid three"><div class="panel"><small class="muted">Processeur</small><div class="metric">'+(m?.usage!=null?m.usage+' %':'—')+'</div></div><div class="panel"><small class="muted">Mémoire libre</small><div class="metric">'+bytes(m?.memory?.free)+'</div><small class="muted">Sur '+bytes(m?.memory?.total)+'</small></div><div class="panel"><small class="muted">Batterie</small><div class="metric">'+(Number.isFinite(m?.battery)?m.battery+' %':'—')+'</div></div></div>'+
  '<h2 class="section-title">Maintenance</h2><div class="panel"><p class="muted">Rapide rafraîchit Finder et les aperçus. Complet permet aussi de choisir le cache réseau.</p><div class="actions"><button id="perf-quick" class="button primary">Rapide</button><button id="perf-full" class="button secondary">Complet</button><button id="mole-status" class="button secondary">État détaillé</button></div></div>';
  bind('#perf-quick',()=>performancePlan(false));bind('#perf-full',()=>performancePlan(true));bind('#mole-status',async()=>{const r=await waitFor(()=>call('mole-status'));showHealth(r);});
 }else if(page==='library')renderLibrary();
 else if(page==='storage')renderStorage();
 else if(page==='history')renderHistory();
 else if(page==='settings')renderSettings();
 else if(page==='apps')renderApps();
}
function modal(title,html,actions=[]){
 $('#modal-title').textContent=title;$('#modal-body').innerHTML=html;$('#modal-actions').replaceChildren(...actions);
 $('#modal').hidden=false;
 $('main').inert=true;$('.sidebar').inert=true;
 $('.modal-card').scrollTop=0;$('#modal-close').disabled=modalLocked;
}
function close(){if(!modalLocked){$('#modal').hidden=true;$('main').inert=false;$('.sidebar').inert=false;}}
bind('#modal-close',close);
async function waitFor(fn){
 if(working)throw Error('Une opération est en cours.');
 working=modalLocked=true;
 modal('Taupe','<div class="loading-panel"><span class="spinner"></span> Opération en cours…</div>');
 try{return await fn();}
 finally{working=modalLocked=false;$('#modal-close').disabled=false;close();}
}
function showHealth(r){
 const rows=[['Modèle',r.hardware?.model],['Processeur',r.hardware?.cpu_model],['macOS',r.hardware?.os_version],['Mémoire',r.hardware?.total_ram],['Temps de fonctionnement',r.uptime],['Batterie',r.batteries?.[0]?.health],['Processus',r.procs]];
 modal('État détaillé du Mac',rows.filter(x=>x[1]!=null&&x[1]!=='').map(([k,v])=>'<div class="row"><div><strong>'+esc(k)+'</strong></div><span>'+esc(v)+'</span></div>').join('')+
 '<h3>Processus les plus actifs</h3>'+(r.top_processes||[]).slice(0,8).map(p=>'<div class="row"><div>'+esc(p.name)+'</div><span>'+Number(p.cpu||0).toFixed(1)+' %</span></div>').join(''),[button('Fermer',close)]);
}
function showText(title,text){modal(title,'<pre>'+esc(text)+'</pre>',[button('Fermer',close)]);}
function planModal(title,plan,execute,selected=true){
 const items=plan.items||[];
 if(!items.length){modal(title,plan.partial?'<p>Analyse incomplète. Vérifie les accès au dossier avant de réessayer.</p>':'<p>Aucun élément trouvé dans les emplacements analysés.</p>',[button('Fermer',close)]);return;}
 const total=items.reduce((s,i)=>s+i.bytes,0);
 modal(title,'<p class="muted">'+items.length+' éléments · '+bytes(total)+' estimés. Les éléments choisis seront déplacés vers la Corbeille.</p>'+
 (plan.partial?'<p class="warning-banner">Analyse partielle. Certains éléments ont été ignorés.</p>':'')+
 (plan.warnings?.length?'<p class="muted">'+esc(plan.warnings.join(' · '))+'</p>':'')+
 '<div class="actions"><button id="all" class="tiny-button">Tout sélectionner</button><button id="none" class="tiny-button">Tout désélectionner</button></div><div class="result-list">'+
 items.map((i,n)=>'<label class="row"><input type="checkbox" data-index="'+n+'" '+(selected&&!i.group?'checked':'')+'><div><strong>'+esc(i.name)+'</strong><small>'+esc(i.label||'')+'<br><span class="item-path">'+esc(i.path)+'</span>'+(i.keep?'<br>Copie conservée '+esc(i.keep):'')+'</small></div><span>'+bytes(i.bytes)+'</span></label>').join('')+'</div>',
 [button('Annuler',close),button('Déplacer vers la Corbeille',async()=>{
  const ids=[...document.querySelectorAll('[data-index]:checked')].map(x=>Number(x.dataset.index));
  if(!ids.length){toast('Sélectionne au moins un élément.');return;}
  const r=await waitFor(()=>execute(ids));resultModal(r);await loadHistory(false);
 },'primary')]);
 const checks=[...document.querySelectorAll('[data-index]')];
 const summary=document.createElement('span');summary.id='selection';$('#modal-actions').prepend(summary);
 const update=()=>{const chosen=checks.filter(box=>box.checked);summary.textContent=chosen.length+' · '+bytes(chosen.reduce((sum,b)=>sum+items[Number(b.dataset.index)].bytes,0));$('#modal-actions .primary').disabled=!chosen.length;};
 checks.forEach(box=>box.onchange=update);
 bind('#all',()=>{checks.forEach(x=>x.checked=true);update();});
 bind('#none',()=>{checks.forEach(x=>x.checked=false);update();});update();
}
function resultModal(r){
 modal(r.failed?.length?(r.moved?'Opération partielle':'Aucun déplacement'):'Opération terminée','<div class="metric">'+bytes(r.bytes)+'</div><p class="muted">'+(r.recovered?'Variation mesurée de l’espace disponible après vidage.':'Volume estimé des éléments déplacés vers la Corbeille. L’espace sera libéré après vidage de la Corbeille.')+'</p>'+(r.recovered?'':'<p>'+r.moved+' élément(s) déplacé(s).</p>')+
 (r.failed?.length?'<p class="warning-banner">'+esc(r.failed.map(f=>f.name+' · '+f.error).join('\n'))+'</p>':''),[button('Terminé',async()=>{close();storageScan=null;if(page==='apps'){appList=[];await loadApps();}else{await refresh(false);render();}},'primary')]);
}
async function scanClean(mode){
 const p=await waitFor(()=>call('scan',mode));
 planModal(mode==='quick'?'Aperçu du nettoyage':'Nettoyage complet',p,ids=>call('apply',p.id,ids.map(i=>p.items[i].id)));
}
function performancePlan(full){
 modal(full?'Maintenance complète':'Maintenance rapide','<p class="muted">Choisis les services à rafraîchir.</p>'+
 ['finder','previews',...(full&&info?.prefs.authorization==='system'?['network']:[])].map(id=>'<label class="row"><input type="checkbox" data-service="'+id+'" '+(id!=='network'?'checked':'')+'><div><strong>'+({finder:'Finder',previews:'Aperçus Quick Look',network:'Cache réseau'}[id])+'</strong><small>'+({finder:'Relance le Finder. Termine tes copies de fichiers avant de le faire.',previews:'Rafraîchit les miniatures.',network:'Une autorisation macOS sera demandée.'}[id])+'</small></div></label>').join('')+
 (full&&info?.prefs.authorization!=='system'?'<p class="muted">Le cache réseau nécessite l’autorisation système dans les réglages.</p>':''),[
 button('Annuler',close),button('Lancer',async()=>{
  const ids=[...document.querySelectorAll('[data-service]:checked')].map(x=>x.dataset.service);
  if(!ids.length)return toast('Choisis un service.');
  const r=await waitFor(()=>call('maintenance',ids));
  modal(r.failed.length?'Maintenance incomplète':'Maintenance terminée','<p>'+r.items.length+' service(s) traité(s).</p>'+(r.failed.length?'<pre>'+esc(r.failed.map(f=>f.name+' · '+f.error).join('\n'))+'</pre>':''),[button('Terminé',close,'primary')]);
  await loadHistory(false);
 },'primary')]);
}
function renderLibrary(){
 $('#content').innerHTML=intro('Outils','Bibliothèque','Tous les outils supplémentaires de Taupe.')+
 '<input type="search" class="search" id="search" placeholder="Rechercher un outil…" value="'+esc(libraryQuery)+'"><div id="tools"></div>';
 const fill=()=>{
  const list=tools.filter(t=>(t[1]+' '+t[2]+' '+t[4]).toLocaleLowerCase('fr').includes(libraryQuery.toLocaleLowerCase('fr')));
  $('#tools').innerHTML=['Fichiers','Maintenance','Utilitaires'].map(group=>{
   const filtered=list.filter(t=>t[4]===group);
   return filtered.length?'<h2 class="section-title">'+group+'</h2><div class="grid">'+filtered.map(([id,t,d,g],i)=>tile('tool:'+id,t,d,g,i%4)).join('')+'</div>':'';
  }).join('')||'<p class="muted">Aucun outil trouvé.</p>';
  document.querySelectorAll('[data-go]').forEach(b=>b.onclick=safe(()=>tool(b.dataset.go.slice(5))));
 };
 $('#search').oninput=e=>{libraryQuery=e.target.value;fill();};fill();
}
async function tool(id){
 if(id==='keyboard')return keyboard();
 if(id==='privacy'){
  const p=await waitFor(()=>call('privacy-plan'));
  if(!p.items.length){modal('Confidentialité','<p>Aucune donnée accessible. Ferme Chrome et Firefox pour examiner les cookies et l’historique de Chrome.</p>',[button('Fermer',close)]);return;}
  planModal('Confidentialité · données des navigateurs',p,ids=>call('extra-apply',p.id,ids.map(i=>p.items[i].id)),false);
  $('#modal-body').insertAdjacentHTML('afterbegin','<p class="warning-banner">Retirer les cookies peut te déconnecter. Les données synchronisées peuvent être concernées.</p>');return;
 }
 if(id==='trash'){
  modal('Vider la Corbeille','<p>Cette action supprime définitivement tous les éléments de la Corbeille du Mac.</p>',[button('Annuler',close),button('Continuer',async()=>{const r=await waitFor(()=>call('empty-trash'));if(r)resultModal(r);else close();await loadHistory(false);},'primary')]);return;
 }
 if(id==='login'){
  const list=await waitFor(()=>call('login-items'));
  modal('Ouverture au démarrage','<p class="muted">Éléments de session déclarés à macOS.</p><pre>'+esc(list||'Aucun élément déclaré.')+'</pre>',[button('Fermer',close),button('Réglages macOS',()=>call('open-login'),'primary')]);return;
 }
 if(id==='security'){
  const list=await waitFor(()=>call('apps'));
  modal('Vérifier une application','<p class="muted">Gatekeeper vérifie l’acceptation de l’application par macOS. Ce contrôle ne constitue pas une analyse antivirus.</p><select id="assess">'+list.map((a,i)=>'<option value="'+i+'">'+esc(a.name)+'</option>').join('')+'</select>',[
   button('Annuler',close),button('Vérifier',async()=>{
    const a=list[Number($('#assess').value)];if(!a)return;
    const r=await waitFor(()=>call('assess-app',a.path));
    modal('Résultat Gatekeeper','<p>'+esc(a.name)+' · '+(r.accepted?'Acceptée par macOS':'Vérification refusée ou indisponible')+'</p><pre>'+esc(r.detail)+'</pre>',[button('Fermer',close)]);
   },'primary')]);return;
 }
 if(id==='brew'){
  const list=await waitFor(()=>call('brew-check'));
  if(!list.length){modal('Mises à jour des apps','<p>Aucune mise à jour Homebrew disponible.</p>',[button('Fermer',close)]);return;}
  modal('Mises à jour des apps','<p class="muted">Sélectionne les applications à mettre à jour avec Homebrew.</p><div class="result-list">'+list.map((a,i)=>'<label class="row"><input type="checkbox" data-brew="'+i+'"><div><strong>'+esc(a.name)+'</strong><small>'+esc(a.installed)+' → '+esc(a.current)+'</small></div></label>').join('')+'</div>',[
   button('Annuler',close),button('Mettre à jour',async()=>{
    const names=[...document.querySelectorAll('[data-brew]:checked')].map(b=>list[Number(b.dataset.brew)].name);
    if(!names.length)return toast('Sélectionne une application.');
    const r=await waitFor(()=>call('brew-upgrade',names));
    if(!r)return close();
    modal('Résultats des mises à jour',r.map(x=>'<div class="row"><div><strong>'+esc(x.name)+'</strong><small>'+esc(x.ok?'Mise à jour terminée':x.error)+'</small></div></div>').join(''),[button('Fermer',close)]);
    await loadHistory(false);
   },'primary')]);return;
 }
 if(id==='updates'){
  const text=await waitFor(()=>call('updates'));
  modal('Mises à jour macOS','<pre>'+esc(text||'Aucune information disponible.')+'</pre>',[button('Fermer',close),button('Réglages de mise à jour',()=>call('open-updates'),'primary')]);return;
 }
 if(id==='ai'){
  modal('Assistant IA local','<p class="muted">Envoie uniquement les mesures agrégées à Ollama sur ton Mac. Le modèle llama3.2 doit être installé et démarré.</p>',[button('Annuler',close),button('Demander des conseils',async()=>showText('Conseils de l’assistant',await waitFor(()=>call('insights'))),'primary')]);return;
 }
 const item=tools.find(t=>t[0]===id);
 modal(item[1],'<p class="muted">'+esc(item[2])+'</p><label>Dossier à analyser <select id="file-root">'+['Downloads','Documents','Pictures','Desktop'].map(r=>'<option value="'+r+'" '+(((id==='photos'&&r==='Pictures')||(id==='development'&&r==='Documents'))?'selected':'')+'>'+({Downloads:'Téléchargements',Documents:'Documents',Pictures:'Images',Desktop:'Bureau'}[r])+'</option>').join('')+'</select></label><p class="muted">Les résultats restent décochés pour te laisser choisir.</p>',[
 button('Annuler',close),button('Analyser',async()=>{
  const root=info.home+'/'+$('#file-root').value;
  const p=await waitFor(()=>call('file-scan',id,root));
  planModal(item[1],p,ids=>call('extra-apply',p.id,ids.map(i=>p.items[i].id)),false);
 },'primary')]);
}
function keyboard(){
 modal('Nettoyage du clavier','<p>Le clavier et le trackpad seront bloqués pendant 1 minute 30 secondes. Échap reste disponible pour arrêter immédiatement.</p><p class="muted">macOS peut demander l’autorisation Accessibilité ou Surveillance de l’entrée.</p>',[
 button('Annuler',close),button('Démarrer',async()=>{
  close();
  if(working)return;
  working=true;
  try{await call('guard-start');}finally{working=false;}
  $('#clean-screen').hidden=false;
  const end=Date.now()+90000;
  const tick=()=>{const left=Math.max(0,Math.ceil((end-Date.now())/1000));$('#timer').textContent=Math.floor(left/60)+':'+String(left%60).padStart(2,'0');$('#timer-bar').style.width=100*left/90+'%';};
  tick();guardInterval=setInterval(tick,200);
 },'primary')]);
}
api?.on('guard-ended',()=>{clearInterval(guardInterval);$('#clean-screen').hidden=true;toast('Blocage terminé.');});
document.addEventListener('keydown',e=>{if(e.key==='Escape'){if(!$('#clean-screen').hidden)safe(()=>call('guard-stop'))();else if(!$('#modal').hidden)close();}});
api?.on('progress',p=>{if(!$('#modal').hidden&&modalLocked)$('#modal-body').innerHTML='<div class="loading-panel"><span class="spinner"></span> '+p.done+' / '+p.total+' · '+esc(p.name)+'</div>';});
api?.on('notice',toast);
let storageScan=null,appList=[],samples=[];
function renderStorage(){
 const s=storageScan, entries=(s?.entries||[]).slice().sort((a,b)=>b.size-a.size);
 $('#content').innerHTML=intro('Fichiers','Stockage','Explore la répartition des fichiers de ton Mac.')+
 '<div class="actions"><button id="home-dir" class="button primary">Dossier personnel</button><button id="pick-dir" class="button secondary">Choisir un dossier</button>'+(s&&s.path!==info.home?'<button id="parent-dir" class="button secondary">Dossier parent</button>':'')+'</div>'+
 (s?'<h2 class="section-title">'+bytes(s.total_size)+'</h2><p class="muted">'+esc(s.path)+(s.scan_status!=='complete'?' · Mesure partielle':'')+'</p>'+
 '<div class="file-map">'+entries.slice(0,24).map((e,i)=>'<button class="map-cell tone-'+(i%4)+'" data-entry="'+i+'" style="flex-grow:'+Math.max(1,Math.round(20*e.size/Math.max(1,s.total_size)))+'"><strong>'+esc(e.name)+'</strong><br>'+bytes(e.size)+'</button>').join('')+'</div>'+
 '<div class="panel">'+entries.map((e,i)=>'<div class="row">'+icon(e.is_dir?'folder':'file')+'<div><strong>'+esc(e.name)+'</strong><small>'+bytes(e.size)+'</small></div>'+(e.is_dir?'<button class="tiny-button" data-browse="'+i+'">Explorer</button>':'')+'<button class="tiny-button" data-reveal="'+i+'">Finder ↗</button></div>').join('')+'</div>':
 '<div class="panel"><p class="muted">L’analyse est en lecture seule. Les tailles APFS peuvent différer de l’espace réellement libérable.</p></div>');
 bind('#home-dir',()=>storageAnalyze(info.home));
 bind('#pick-dir',async()=>{const p=await call('choose-root');if(p)await storageAnalyze(p);});
 bind('#parent-dir',()=>storageAnalyze(s.path.replace(/\/[^/]+\/?$/,'')||'/'));
 document.querySelectorAll('[data-browse],[data-entry]').forEach(b=>b.onclick=safe(()=>{
  const e=entries[Number(b.dataset.browse??b.dataset.entry)];
  return e.is_dir?storageAnalyze(e.path):call('reveal',e.path);
 }));
 document.querySelectorAll('[data-reveal]').forEach(b=>b.onclick=safe(()=>call('reveal',entries[Number(b.dataset.reveal)].path)));
}
async function storageAnalyze(p){storageScan=await waitFor(()=>call('mole-analyze',p));renderStorage();}
async function storageView(){renderStorage();if(!storageScan)await storageAnalyze(info.home);}
function renderApps(){
 $('#content').innerHTML=intro('Applications','Applications installées','Sélectionne une application pour examiner ses fichiers associés.')+
 '<input type="search" id="app-search" class="search" placeholder="Rechercher une application…"><div id="app-list" class="panel"></div>';
 function fill(q){
  const list=appList.filter(a=>a.name.toLowerCase().includes(q.toLowerCase()));
  $('#app-list').innerHTML=list.map(a=>'<div class="row">'+icon('apps')+'<div><strong>'+esc(a.name)+'</strong><small>'+bytes(a.bytes)+(a.partial?' au minimum':'')+'</small></div><button class="tiny-button" data-app="'+appList.indexOf(a)+'">Examiner</button></div>').join('')||'<p class="muted">Aucune application trouvée.</p>';
  document.querySelectorAll('[data-app]').forEach(b=>b.onclick=safe(async()=>{
   const a=appList[Number(b.dataset.app)];
   const p=await waitFor(()=>call('app-plan',a.path));
   planModal('Désinstaller '+a.name,p,ids=>call('extra-apply',p.id,ids.map(i=>p.items[i].id)));
  }));
 }
 $('#app-search').oninput=e=>fill(e.target.value);fill('');
}
async function loadApps(){appList=await waitFor(()=>call('apps'));if(page==='apps')renderApps();}
function renderHistory(){
 const now=Date.now(), periods=[['Aujourd’hui',new Date().setHours(0,0,0,0)],['7 jours',now-7*86400000],['30 jours',now-30*86400000],['12 mois',now-365*86400000],['Total',0]];
 $('#content').innerHTML=intro('Statistiques','Mon activité','Volumes estimés envoyés à la Corbeille pour toutes les opérations conservées.')+
 '<div class="grid three">'+periods.map(([label,date])=>'<div class="panel"><small class="muted">'+label+'</small><div class="metric">'+bytes(history.filter(h=>!h.recovered&&Date.parse(h.date)>=date).reduce((s,h)=>s+(h.bytes||0),0))+'</div></div>').join('')+'</div>'+
 '<h2 class="section-title">Variation après vidage de la Corbeille</h2><div class="panel metric">'+bytes(history.filter(h=>h.recovered).reduce((s,h)=>s+(h.bytes||0),0))+'</div><h2 class="section-title">Opérations récentes</h2><div class="panel">'+(history.slice(0,1000).map(h=>'<div class="row">'+icon('history')+'<div><strong>'+esc(h.type)+'</strong><small>'+esc(new Date(h.date).toLocaleString('fr-CH'))+' · '+(h.moved||0)+' élément(s)'+(h.failed?.length?' · '+h.failed.length+' échec(s)':'')+'</small></div><span>'+bytes(h.bytes||0)+'</span></div>').join('')||'<p class="muted">Aucune opération enregistrée.</p>')+'</div>';
}
async function loadHistory(redraw=true){history=await call('history');if(redraw&&page==='history')renderHistory();}
async function setup(){
 const p=await call('permissions');
 modal('Bienvenue dans Taupe','<p class="muted">Configure les accès utiles à ton Mac. Tu peux terminer maintenant et revenir ici depuis les réglages.</p>'+
 [['accessibility','Accessibilité',p.accessibility?'Autorisée':'Utile pour bloquer le clavier et le trackpad.'],
 ['input','Surveillance de l’entrée','macOS peut la demander pour le blocage du clavier.'],
 ['files','Accès complet au disque','Facultatif. Permet d’examiner les dossiers protégés lors du nettoyage.'],
 ['automation','Automatisation','macOS demande cet accès lors des actions qui pilotent Finder ou System Events.']].map(([id,title,desc])=>'<div class="row"><div><strong>'+title+'</strong><small>'+desc+'</small></div><button class="tiny-button" data-permission="'+id+'">Configurer</button></div>').join('')+
 '<p class="muted">Les autorisations sont accordées dans Réglages Système. Certaines apparaissent uniquement lors de la première utilisation.</p>',[
 button('Actualiser',setup),button('Terminer',async()=>{info.prefs=await call('setup-complete');close();},'primary')]);
 document.querySelectorAll('[data-permission]').forEach(b=>b.onclick=safe(async()=>{await call('permission-open',b.dataset.permission);}));
}
function drawUpdates(state){
 const toggle=$('#update-auto'),check=$('#update-check');
 if(!toggle||!check)return;
 const locked=!state.configured||state.installing||state.checking||state.queued;
 toggle.disabled=check.disabled=Boolean(locked);
 toggle.checked=Boolean(state.automatic);
 $('#update-text').textContent=state.message||(state.configured?'Version stable · GitHub Releases':'Service indisponible.');
 const last=Date.parse(state.last);
 $('#update-last').textContent=Number.isFinite(last)?'Dernière recherche le '+new Date(last).toLocaleString('fr-CH'):'';
}
api?.on('update-state',drawUpdates);
async function refreshUpdates(action,value){
 const toggle=$('#update-auto'),check=$('#update-check');
 if(!toggle)return;
 toggle.disabled=check.disabled=true;
 try{
  const state=action==='auto'?await call('update-auto',value):action==='check'?await call('update-check'):await call('update-state');
  drawUpdates(state);
 }catch(e){
  if(action)await refreshUpdates();
  else drawUpdates({message:'Service indisponible.'});
  throw e;
 }
}
function renderSettings(){
 $('#content').innerHTML=intro('Préférences','Réglages','Configure les autorisations et les données de Taupe.')+
 '<div class="panel update-panel"><h2>Mises à jour de Taupe <small>· '+esc(info.version)+'</small></h2>'+
 '<label class="row"><div><strong>Mises à jour automatiques</strong><small>Recherche quotidienne et téléchargement des versions stables signées. Installation à la fermeture de Taupe, une fois tes opérations terminées.</small></div><input type="checkbox" role="switch" id="update-auto" disabled></label>'+
 '<div class="update-info"><button class="button secondary" id="update-check" disabled>Rechercher une mise à jour</button><div role="status"><span id="update-text">Lecture des réglages…</span><small id="update-last"></small></div></div></div>'+
 '<div class="panel"><h2>Autorisations</h2><label class="row"><div><strong>Mode standard</strong><small>Les actions utilisent les droits de ta session.</small></div><input type="radio" name="auth" value="standard" '+(info.prefs.authorization==='standard'?'checked':'')+'></label>'+
 '<label class="row"><div><strong>Autorisation système à la demande</strong><small>Permet le cache réseau. macOS peut demander Touch ID ou le mot de passe dans sa propre fenêtre.</small></div><input type="radio" name="auth" value="system" '+(info.prefs.authorization==='system'?'checked':'')+'></label></div>'+
 '<div class="actions"><button id="setup-open" class="button secondary">Configurer les autorisations</button></div><h2 class="section-title">Données locales</h2><div class="panel"><p class="muted">'+esc(info.root)+'</p><p id="own-size" class="muted">Mesure…</p><div class="actions"><button id="storage-open" class="button secondary">Ouvrir le dossier</button><button id="cache-clear" class="button secondary">Vider les caches</button></div></div>'+
 '<p class="muted">Ce dossier regroupe tes réglages, sauvegardes, caches et journaux. macOS gère les autorisations, les préférences de Sparkle et les téléchargements de mise à jour.</p>'+
 '<p class="muted">Taupe '+esc(info.version)+' · Interface indépendante basée sur Mole · GPLv3</p>';
 document.querySelectorAll('[name=auth]').forEach(r=>r.onchange=safe(async()=>{info.prefs=await call('settings',{authorization:r.value});toast('Réglage enregistré.');}));
 bind('#setup-open',setup);bind('#storage-open',()=>call('storage'));bind('#cache-clear',async()=>{if(await call('clear-caches')){toast('Caches vidés.');await ownSize();}});
 $('#update-auto').onchange=safe(e=>refreshUpdates('auto',e.target.checked));
 bind('#update-check',()=>refreshUpdates('check'));
 safe(refreshUpdates)();
 safe(ownSize)();
}
async function ownSize(){const r=await call('storage-size');if($('#own-size'))$('#own-size').textContent=bytes(r.bytes)+(r.partial?' au minimum':'')+' utilisés par Taupe';}
async function refresh(redraw=true){
 const m=await call('monitor');
 if(prevCpu&&m.cpu.total>prevCpu.total)m.usage=Math.round(100*(1-(m.cpu.idle-prevCpu.idle)/(m.cpu.total-prevCpu.total)));
 prevCpu=m.cpu;monitor=m;
 samples.push(m.usage??0);if(samples.length>30)samples.shift();
 if(redraw&&(page==='home'||page==='performance'))render();
}
const originalRender=render;
render=function(){
 originalRender();
 if(page==='performance'){
  const c=$('#content');
  const section=document.createElement('div');
  section.innerHTML='<h2 class="section-title">Réseau</h2><div class="panel"><p class="muted">Reçu '+bytes(monitor?.traffic?.received)+' · Envoyé '+bytes(monitor?.traffic?.sent)+'</p></div><h2 class="section-title">Suivi du processeur</h2><div class="panel"><div class="sample-chart">'+samples.map(v=>'<span style="height:'+Math.max(3,Math.min(100,v))+'%"></span>').join('')+'</div><small class="muted">Derniers relevés pendant la session</small></div>';
  c.append(section);
 }
};
bind('#refresh',async()=>{await Promise.all([refresh(false),loadHistory(false)]);if(page==='storage')await storageAnalyze(storageScan?.path||info.home);else if(page==='apps')await loadApps();else render();toast('Données actualisées.');});
(async()=>{
 if(!api){$('#content').innerHTML=intro('Taupe','Connexion à macOS indisponible.','Quitte Taupe et rouvre l’application.');return;}
 try{info=await call('info');await Promise.allSettled([loadHistory(false),refresh(false)]);render();if(!info.prefs.setupComplete)await setup();}
 catch(e){toast(e.message);if(!info){$('#content').innerHTML=intro('Démarrage','Taupe ne peut pas démarrer.',e.message);return;}render();}
 setInterval(()=>{if(page==='performance'&&!working&&!modalLocked&&$('#modal').hidden)refresh().catch(()=>{});},5000);
})();
