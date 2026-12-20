// SPDX-License-Identifier: GPL-3.0-only
// Included after the Cocoa file helpers. The session lock covers recovery,
// schema detection, initialization and all later writes from this process.
static int sessionLock=-1;
static S *const PrefsFile=@"Settings/preferences.json";
static S *const HistoryFile=@"Logs/activity.json";
static id checkedJSON(S *name,id missing){
 struct stat st;
 if(lstat(fs(local(name)),&st)&&errno==ENOENT)return missing;
 id obj=readJSON(name);
 if(!obj)fail(fmt(@"Lecture impossible de %@. Le fichier existant est conservé.",name));
 return obj;
}
static bool verifyV1(const void *ctx){
 @try{
  D *expected=(__bridge D *)ctx;
  return eq(readJSON(PrefsFile),expected);
 }@catch(NSException *e){return false;}
}
static void readAndMigrate(void){
 TStore store;
 if(!openStore(fs(root),&store))fail(@"Dossier de données inaccessible. Aucun écrasement autorisé.");
 @try{
  if(!recoverStore(store,[uuid() UTF8String]))fail(@"Restauration interrompue. Conserve le dossier Backups/pending et vérifie les droits et l’espace libre.");
  D *old=checkedJSON(PrefsFile,[D new]);
  A *log=checkedJSON(HistoryFile,[A new]);
  if(!is(old,D)||!is(log,A))fail(@"Format des données inconnu. Les fichiers sont conservés.");
  for(D *h in log){
   if(!is(h,D)||!is(h[@"bytes"],NUM)||!is(h[@"date"],S)||!is(h[@"type"],S)||!is(h[@"moved"],NUM)||!is(h[@"failed"],A))fail(@"Historique non reconnu. Taupe conserve l’original.");
  }
  id schema=old[@"schemaVersion"]?:@0;
  if(!is(schema,NUM)||(!eq(schema,@0)&&!eq(schema,@(TAUPE_SCHEMA))))fail(@"Cette version ne sait pas lire tes données. Installe une version compatible.");
  if(old[@"authorization"]&&!eq(old[@"authorization"],@"standard")&&!eq(old[@"authorization"],@"system"))fail(@"Mode d’autorisation non reconnu. Tes réglages restent intacts.");
  MD *next=[old mutableCopy];
  if(!next[@"authorization"])next[@"authorization"]=@"standard";
  if(!next[@"setupComplete"])next[@"setupComplete"]=@NO;
  if(!is(next[@"setupComplete"],NUM))fail(@"Réglages non reconnus.");
  if(eq(schema,@0)){
   // Schema 0 (0.3.0) has no version. Schema 1 preserves unknown fields,
   // adds the version and leaves statistics in the original activity log.
   next[@"schemaVersion"]=@1;
   NSData *payload=json(next);
   if(!payload||!eq(decode(payload),next))fail(@"Conversion non fidèle. Migration annulée avant écriture.");
   enum TMigration rc=migrateV1(store,[uuid() UTF8String],[payload bytes],[payload length],verifyV1,(__bridge const void*)next);
   if(rc==TBeforeWrite)fail(@"Sauvegarde impossible. Les données n’ont pas été modifiées.");
   if(rc==TRollback)fail(@"Échec de la migration. Les réglages ont été restaurés et le journal est intact.");
   if(rc!=TCommit)fail(@"Restauration en attente. Conserve Backups/pending puis relance Taupe après vérification du disque.");
  }
  prefs=next;history=[log mutableCopy];
 }@finally{closeStore(store);}
}
