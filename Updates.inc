// SPDX-License-Identifier: GPL-3.0-only
// Main-thread only. Sparkle owns checks, HTTPS, verification, staging, quit
// observation and replacement. There is no second downloader or installer.
static BOOL installing,queued,checking;
static S *updateMessage;
static void afterTask(void);
#if TAUPE_SPARKLE
static SPUUpdater *updater;
static void (^delayedInstall)(void);
static BOOL automatic(void){return updater.automaticallyChecksForUpdates&&updater.automaticallyDownloadsUpdates;}
static BOOL blocked(void){return holdTermination(busy,tap!=NULL,pendingWrites);}
static D *updateState(void){
 NSDate *date=updater.lastUpdateCheckDate;
 return @{@"configured":@(updater!=nil?YES:NO),@"automatic":@(automatic()),
 @"queued":@(queued),@"checking":@(checking),@"installing":@(installing),
 @"message":updateMessage?:@"",@"last":date?[[NSISO8601DateFormatter new] stringFromDate:date]:null};
}
static void reportUpdate(S *s){updateMessage=s;emit(@"update-state",updateState());}
static BOOL veto(NSError **error,S *text){
 if(error)*error=[NSError errorWithDomain:@"Taupe.Update" code:1 userInfo:@{NSLocalizedDescriptionKey:text}];
 return NO;
}
@interface TUpdates : NSObject <SPUUpdaterDelegate>
@end
@implementation TUpdates
-(NSString*)feedURLStringForUpdater:(SPUUpdater*)u{
 return [[NSBundle mainBundle] objectForInfoDictionaryKey:@"SUFeedURL"];
}
-(BOOL)updater:(SPUUpdater*)u mayPerformUpdateCheck:(SPUUpdateCheck)kind error:(NSError**)err{
 BOOL manual=kind==SPUUpdateCheckUpdates;
 if(!mayCheck(manual,automatic(),busy||pendingWrites,tap!=NULL,installing||queued))
  return veto(err,@"Vérification différée. Termine d’abord l’opération en cours.");
 checking=YES;reportUpdate(@"Recherche d’une version stable…");return YES;
}
-(BOOL)updater:(SPUUpdater*)u shouldProceedWithUpdate:(SUAppcastItem*)item updateCheck:(SPUUpdateCheck)kind error:(NSError**)err{
 S *v=item.displayVersionString;
 S *repo=[[NSBundle mainBundle] objectForInfoDictionaryKey:@"TaupeRepository"];
 S *url=fmt(@"https://github.com/%@/releases/download/v%@/Taupe-%@-macOS.zip",repo,v,v);
 if(item.signingValidationStatus!=SPUAppcastSigningValidationStatusSucceeded||item.channel!=nil||
    !eq(item.installationType,@"application")||!eq(item.fileURL.absoluteString,url)||
    !newerStable([version UTF8String],[v UTF8String]))
  return veto(err,@"Version refusée. Le canal, la signature, le numéro ou l’origine ne correspond pas.");
 if(kind!=SPUUpdateCheckUpdates&&!automatic())return veto(err,@"Téléchargement automatique désactivé.");
 return YES;
}
-(void)updater:(SPUUpdater*)u didFindValidUpdate:(SUAppcastItem*)item{
 reportUpdate(fmt(@"Taupe %@ est disponible.",item.displayVersionString));
}
-(void)updater:(SPUUpdater*)u willDownloadUpdate:(SUAppcastItem*)item withRequest:(NSMutableURLRequest*)request{
 reportUpdate(fmt(@"Téléchargement de Taupe %@…",item.displayVersionString));
}
-(void)updater:(SPUUpdater*)u didDownloadUpdate:(SUAppcastItem*)item{
 reportUpdate(@"Vérification du téléchargement…");
}
-(BOOL)updater:(SPUUpdater*)u willInstallUpdateOnQuit:(SUAppcastItem*)item immediateInstallationBlock:(void(^)(void))install{
 // Claim the prepared cycle. Never invoke immediateInstallationBlock. The
 // Sparkle installer already waits for actual process termination.
 checking=NO;queued=YES;
 reportUpdate(fmt(@"Taupe %@ sera installée à la fermeture. Rouvre Taupe pour en profiter.",item.displayVersionString));
 return YES;
}
-(BOOL)updater:(SPUUpdater*)u shouldPostponeRelaunchForUpdate:(SUAppcastItem*)item untilInvokingBlock:(void(^)(void))resume{
 // A manual check can start before a cleanup and finish in the middle of it.
 if(!blocked()){installing=YES;return NO;}
 delayedInstall=[resume copy];reportUpdate(@"Relance différée jusqu’à la fin de l’action.");return YES;
}
-(void)updater:(SPUUpdater*)u willInstallUpdate:(SUAppcastItem*)item{
 installing=YES;reportUpdate(@"Installation de la mise à jour…");
}
-(void)updater:(SPUUpdater*)u didFinishUpdateCycleForUpdateCheck:(SPUUpdateCheck)kind error:(NSError*)error{
 checking=NO;
 if(error){delayedInstall=nil;installing=NO;queued=NO;
  reportUpdate(error.code==SUNoUpdateError?@"Ta version est à jour.":@"Mise à jour indisponible. Réessaie plus tard.");return;}
 if(!queued&&!installing)reportUpdate(@"Vérification terminée.");
}
@end
static TUpdates *updateDelegate;
static void startUpdates(void){
 NSBundle *host=[NSBundle mainBundle];
 updateDelegate=[TUpdates new];
 SPUStandardUserDriver *driver=[[SPUStandardUserDriver alloc] initWithHostBundle:host delegate:nil];
 updater=[[SPUUpdater alloc] initWithHostBundle:host applicationBundle:host userDriver:driver delegate:updateDelegate];
 [updater clearFeedURLFromUserDefaults];
 NSError *e=nil;
 if(![updater startUpdater:&e]){updater=nil;updateMessage=@"Configuration du service invalide.";return;}
 // Sparkle schedules the next cycle using its persisted opt-in and last check.
}
static void afterTask(void){
 if(!blocked()&&delayedInstall){
  void (^resume)(void)=delayedInstall;delayedInstall=nil;installing=YES;
  dispatch_async(dispatch_get_main_queue(),resume);
 }
}
static id updateRequest(S *cmd,id x){
 if(eq(cmd,@"update-state"))return updateState();
 if(!updater)fail(@"Service de mise à jour non configuré.");
 if(blocked()||installing)fail(@"Termine l’action en cours avant de continuer.");
 if(eq(cmd,@"update-auto")){
  if(!is(x,NUM)||(!eq(x,@YES)&&!eq(x,@NO)))fail(@"Option invalide.");
  if(checking||queued||updater.sessionInProgress)fail(@"Une mise à jour est en cours ou déjà préparée.");
  BOOL on=[x boolValue];
  if(on){updater.automaticallyChecksForUpdates=YES;updater.automaticallyDownloadsUpdates=YES;}
  else{updater.automaticallyDownloadsUpdates=NO;updater.automaticallyChecksForUpdates=NO;}
  [updater resetUpdateCycleAfterShortDelay];
  reportUpdate(on?@"Recherche et téléchargement automatiques activés.":@"Recherche manuelle uniquement.");
 }else if(eq(cmd,@"update-check")){
  if(queued||checking||!updater.canCheckForUpdates)fail(@"Une vérification ou une installation est déjà en attente.");
  [updater checkForUpdates];
 }
 return updateState();
}
#else
static void startUpdates(void){}
static void afterTask(void){}
static id updateRequest(S *cmd,id x){
 if(eq(cmd,@"update-state"))return @{@"configured":@NO,@"automatic":@NO,@"message":@"Édition locale sans flux signé. Installe une version officielle pour activer ce service."};
 fail(@"Aucun flux signé sur cette édition.");
}
#endif
