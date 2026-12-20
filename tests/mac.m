// Real Foundation serializers, isolated temporary root. Never launch the cleaner.
#define main TaupeEntryPoint
#include "../Taupe.m"
#undef main
#include <assert.h>
int main(void){@autoreleasepool{
 char base[]="/tmp/taupe-json-XXXXXX";assert(mkdtemp(base));
 char path[PATH_MAX];assert(realpath(base,path));root=str(path);
 folder(local(@"Settings"));folder(local(@"Logs"));
 D *legacy=@{@"setupComplete":@YES,@"authorization":@"system",@"future":@[@"é",@13]};
 save(PrefsFile,legacy);
 MD *entry=result(@"Corbeille");entry[@"bytes"]=@12345;entry[@"recovered"]=@YES;
 MA *rows=[MA new];for(int i=0;i<1002;i++)[rows addObject:entry];
 save(HistoryFile,rows);
 NSData *orig=[NSData dataWithContentsOfFile:local(HistoryFile)];
 readAndMigrate();
 assert(eq(prefs[@"schemaVersion"],@1)&&eq(prefs[@"future"],legacy[@"future"]));
 assert(eq(prefs[@"authorization"],@"system")&&eq(prefs[@"setupComplete"],@YES));
 assert(eq(history,rows)&&eq([NSData dataWithContentsOfFile:local(HistoryFile)],orig));
 readAndMigrate();
 assert([[FM contentsOfDirectoryAtPath:local(@"Backups") error:NULL] count]==1);
 background(@"settings",@{@"authorization":@"standard"},nil);
 assert(eq(readJSON(PrefsFile)[@"schemaVersion"],@1)&&eq(readJSON(PrefsFile)[@"future"],legacy[@"future"]));
 for(S *input in @[@"{",@"[]",@"{\"schemaVersion\":999}",@"{\"authorization\":false}"]){
  NSData *bad=[input dataUsingEncoding:NSUTF8StringEncoding];
  assert([bad writeToFile:local(PrefsFile) atomically:YES]);
  BOOL refused=NO;@try{readAndMigrate();}@catch(NSException *e){refused=YES;}
  assert(refused&&eq([NSData dataWithContentsOfFile:local(PrefsFile)],bad));
 }
 save(PrefsFile,legacy);save(HistoryFile,@[@{}]);
 BOOL refused=NO;@try{readAndMigrate();}@catch(NSException *e){refused=YES;}
 assert(refused&&eq(readJSON(PrefsFile),legacy));
 assert([FM removeItemAtPath:root error:NULL]);
#if TAUPE_SPARKLE
 // Real delegate callbacks with no network or application termination.
 TUpdates *bridge=[TUpdates new];
 TaupeDelegate *host=[TaupeDelegate new];
 __block BOOL requested=NO;
 busy=YES;
 assert([host applicationShouldTerminate:nil]==0);
 assert(![bridge updater:nil mayPerformUpdateCheck:SPUUpdateCheckUpdates error:NULL]);
 assert([bridge updater:nil shouldPostponeRelaunchForUpdate:nil untilInvokingBlock:^{requested=YES;}]);
 afterTask();assert(!requested&&!installing&&delayedInstall);
 busy=NO;pendingWrites=1;afterTask();assert(!installing&&delayedInstall);
 pendingWrites=0;afterTask();assert(installing&&!delayedInstall);
 assert([host applicationShouldTerminate:nil]==1);
 installing=NO;
 assert([bridge updater:nil willInstallUpdateOnQuit:nil immediateInstallationBlock:^{requested=YES;}]);
 assert(queued&&!requested&&!installing);
 busy=YES;assert([host applicationShouldTerminate:nil]==0);
 busy=NO;assert([host applicationShouldTerminate:nil]==1);
#endif
 puts("macOS migration test OK");return 0;
}}
