// Taupe — GPL-3.0-only. Apple Silicon, macOS 13+.
#ifdef T_CROSS
#import "aux/ABI.h"
#else
#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#import <ApplicationServices/ApplicationServices.h>
#endif
#include <dispatch/dispatch.h>
#include <mach/mach.h>
#include <sys/sysctl.h>
#include <sys/mount.h>
#include <sys/file.h>
#include <signal.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <net/route.h>
#if TAUPE_SPARKLE
#ifdef T_CROSS
#import "aux/SparkleABI.h"
#else
#import <Sparkle/Sparkle.h>
#endif
#endif
#include "Migration.h"
#include "UpdatePolicy.h"
#include ".objects/Checksum.h"
#define S NSString
#define D NSDictionary
#define A NSArray
#define MD NSMutableDictionary
#define MA NSMutableArray
#define NUM NSNumber
#define FM [NSFileManager defaultManager]
#define fmt(...) [NSString stringWithFormat:__VA_ARGS__]
#define eq(a,b) [(a) isEqual:(b)]
#define is(a,b) [(a) isKindOfClass:[b class]]
#define str(p) [NSString stringWithUTF8String:(p)]
#define fs(p) [(NSString *)(p) fileSystemRepresentation]
#define null [NSNull null]
static S *home,*root,*res,*ui,*version;
static MD *prefs;
static MA *history;
static WKWebView *web;
static NSWindow *window;
static dispatch_queue_t serial;
static BOOL busy;
static unsigned pendingWrites;
static void fail(S *s) __attribute__((noreturn));
static void fail(S *s){@throw [NSException exceptionWithName:@"Taupe" reason:s?:@"Erreur inconnue" userInfo:nil];}
static S *join(S *p,S *q){return [p stringByAppendingPathComponent:q];}
static S *local(S *p){return join(root,p);}
static S *uuid(void){return [[NSUUID UUID] UUIDString];}
static S *stamp(S *p){char b[200];return signFile(fs(p),b)?str(b):nil;}
static BOOL under(S *p,S *dir){return [p hasPrefix:[dir stringByAppendingString:@"/"]]&&[p length]>[dir length]+1;}
static S *trim(S *s){return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];}
static S *now(void){return [[NSISO8601DateFormatter new] stringFromDate:[NSDate date]];}
static double uptime(void){return [[NSProcessInfo processInfo] systemUptime];}
static double elapsedClock(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+t.tv_nsec/1e9;}
static S *asString(NSData *d){return d?[[S alloc] initWithData:d encoding:NSUTF8StringEncoding]:nil;}
static NSData *json(id obj){return [NSJSONSerialization dataWithJSONObject:obj options:0 error:NULL];}
static id decode(NSData *data){return data?[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]:nil;}
static id readJSON(S *p){S *path=local(p);return anchored(fs(path))?decode([NSData dataWithContentsOfFile:path]):nil;}
static void save(S *p,id obj){
 S *path=local(p);
 if(!anchored(fs([path stringByDeletingLastPathComponent]))||![json(obj) writeToFile:path atomically:YES])fail(@"Impossible d’enregistrer les données de Taupe.");
}
static void folder(S *p){
 if((mkdir(fs(p),0700)&&errno!=EEXIST)||!anchored(fs(p)))fail(fmt(@"Dossier indisponible ou lié à un autre emplacement\n%@",p));
 struct stat st;if(lstat(fs(p),&st)||!S_ISDIR(st.st_mode)||st.st_uid!=getuid())fail(@"Dossier privé invalide.");
}
#include "Data.inc"
static void initData(void){
 home=NSHomeDirectory();root=join(home,@"Library/Application Support/Taupe");
 res=[[NSBundle mainBundle] resourcePath];ui=join(res,@"ui/index.html");
 version=[[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
 folder(root);
 for(S *name in @[@"Settings",@"Settings/Mole",@"Logs",@"Logs/Mole",@"Caches",@"Caches/Mole",@"Temporary"])folder(local(name));
 sessionLock=open(fs(local(@"Settings/session.lock")),O_CREAT|O_RDWR|O_CLOEXEC|O_NOFOLLOW,0600);
 if(sessionLock<0||!dataFile(sessionLock)||flock(sessionLock,LOCK_EX|LOCK_NB))fail(@"Une autre instance utilise les données de Taupe ou le verrou est inaccessible.");
 readAndMigrate();
 S *list=local(@"Settings/Mole/whitelist");
 int fd=open(fs(list),O_CREAT|O_EXCL|O_WRONLY|O_NOFOLLOW,0600);
 if(fd>=0){const char *s="# Taupe keeps upstream defaults\n";write(fd,s,strlen(s));close(fd);}
 if(!anchored(fs(list)))fail(@"Liste de protection inaccessible.");

}
static void emit(S *name,id value){
 S *text=asString(json(@[name,value?:null]));
 if(text)dispatch_async(dispatch_get_main_queue(),^{[web evaluateJavaScript:fmt(@"window.taupeEvent(...%@)",text) completionHandler:nil];});
}
static MD *result(S *type){return [@{@"type":type,@"date":now(),@"bytes":@0,@"moved":@0,@"items":[MA new],@"failed":[MA new]} mutableCopy];}
static D *record(MD *r){
 [history insertObject:r atIndex:0];
 @try{save(HistoryFile,history);}@catch(NSException *e){emit(@"notice",@"Historique non enregistré.");}
 return r;
}
static BOOL confirm(S *title,S *detail,S *action){
 __block BOOL ok=NO;
 dispatch_sync(dispatch_get_main_queue(),^{
 NSAlert *a=[NSAlert new];[a setMessageText:title];[a setInformativeText:detail];
 [a addButtonWithTitle:@"Annuler"];[a addButtonWithTitle:action];ok=[a runModal]==1001;});
 return ok;
}
// Separate arguments, no shell interpolation. Each task has a bounded lifespan.
static S *run(S *exe,A *args,D *extra,double timeout,int *status){
 S *tmp=local(@"Temporary");folder(tmp);
 S *output=join(tmp,uuid()),*err=join(tmp,uuid());
 NSTask *t=[NSTask new];[t setExecutableURL:[NSURL fileURLWithPath:exe]];[t setArguments:args];[t setCurrentDirectoryURL:[NSURL fileURLWithPath:home]];
 MD *env=[@{@"HOME":home,@"PATH":@"/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin",@"TMPDIR":[tmp stringByAppendingString:@"/"],@"LANG":@"en_US.UTF-8",@"LC_ALL":@"C",@"HOMEBREW_NO_AUTO_UPDATE":@"1",@"HOMEBREW_NO_ANALYTICS":@"1",@"NONINTERACTIVE":@"1",@"MOLE_SKIP_UPDATE_CHECK":@"1",@"TAUPE_DATA_ROOT":root,@"MOLE_DELETE_LOG":local(@"Logs/Mole/deletions.log")} mutableCopy];
 D *base=[[NSProcessInfo processInfo] environment];
 for(S *k in @[@"USER",@"LOGNAME",@"__CF_USER_TEXT_ENCODING",@"SHELL"])if(base[k])env[k]=base[k];
 for(S *k in extra)env[k]=extra[k];
 [t setEnvironment:env];[t setStandardInput:[NSFileHandle fileHandleWithNullDevice]];
 @try{
  for(S *name in @[output,err]){
   int f=open(fs(name),O_WRONLY|O_CREAT|O_EXCL,0600);if(f<0)fail(@"Fichier temporaire indisponible.");close(f);
   NSFileHandle *h=[NSFileHandle fileHandleForWritingAtPath:name];if(!h)fail(@"Écriture impossible.");
   if(eq(name,output))[t setStandardOutput:h];else [t setStandardError:h];
  }
  NSError *e=nil;if(![t launchAndReturnError:&e])fail([e localizedDescription]);
  double start=uptime();
  while([t isRunning]){
   if(uptime()-start>timeout){[t terminate];usleep(200000);if([t isRunning])kill([t processIdentifier],SIGKILL);[t waitUntilExit];fail(@"Délai dépassé. Réessaie dans quelques instants.");}
   usleep(30000);
  }
  [t waitUntilExit];int rc=[t terminationStatus];
  S *out=asString([NSData dataWithContentsOfFile:output])?:@"";
  S *error=trim(asString([NSData dataWithContentsOfFile:err])?:@"");
  if(status)*status=rc;
  if(rc&&!status)fail([error length]?[error substringToIndex:MIN((NSUInteger)400,[error length])]:fmt(@"Échec de %@ (%d).",[exe lastPathComponent],rc));
  return status&&[error length]?error:out;
 }@finally{unlink(fs(output));unlink(fs(err));}
}
// Native storage inventory. All filesystem walks are bounded and skip links.
typedef unsigned long long U64;
static U64 sizeOf(S *p,long *budget,BOOL *partial,int depth){
 struct stat st;
 if(--*budget<0||depth>110||lstat(fs(p),&st)){*partial=YES;return 0;}
 if(S_ISREG(st.st_mode))return st.st_size;
 if(!S_ISDIR(st.st_mode))return 0;
 DIR *d=opendir(fs(p));if(!d){*partial=YES;return 0;}
 U64 sum=0;struct dirent *e;
 while((e=readdir(d))){
  if(!strcmp(e->d_name,".")||!strcmp(e->d_name,".."))continue;
  @autoreleasepool{
   S *name=str(e->d_name);
   if(name)sum+=sizeOf(join(p,name),budget,partial,depth+1);else *partial=YES;
  }
  if(*budget<0)break;
 }
 closedir(d);return sum;
}
static U64 measure(S *p,long limit,BOOL *partial){return sizeOf(p,&limit,partial,0);}
static void sortRows(MA *arr,S *key){
 [arr sortUsingComparator:^NSInteger(D *a,D *b){return [b[key] compare:a[key]];}];
}
static BOOL appPath(S *p){
 return is(p,S)&&[p hasSuffix:@".app"]&&([@[@"/Applications",join(home,@"Applications")] containsObject:[p stringByDeletingLastPathComponent]])&&anchored(fs(p));
}
static D *storage(S *p){
 if(!is(p,S)||![p hasPrefix:@"/"])fail(@"Choisis un dossier.");
 NSArray *names=[FM contentsOfDirectoryAtPath:p error:NULL];if(!names)fail(@"Dossier inaccessible. Vérifie les autorisations de Taupe.");
 MA *entries=[MA new];U64 total=0;BOOL partial=NO;long budget=800000;
 for(S *name in names)@autoreleasepool{
  S *f=join(p,name);struct stat st;BOOL missed=NO;
  if(lstat(fs(f),&st)){partial=YES;continue;}
  if(S_ISLNK(st.st_mode))continue;
  U64 size=sizeOf(f,&budget,&missed,0);total+=size;partial|=missed;
  [entries addObject:@{@"name":name,@"path":f,@"size":@(size),@"is_dir":@(S_ISDIR(st.st_mode)!=0?YES:NO),@"scan_status":missed?@"partial":@"complete"}];
  if(budget<0||[entries count]>=5000){partial=YES;break;}
 }
 sortRows(entries,@"size");
 return @{@"entries":entries,@"path":p,@"total_size":@(total),@"scan_status":partial?@"partial":@"complete"};
}
static A *apps(void){
 MA *out=[MA new];
 for(S *p in @[@"/Applications",join(home,@"Applications")])for(S *name in [FM contentsOfDirectoryAtPath:p error:NULL])@autoreleasepool{
  S *f=join(p,name);if(!appPath(f))continue;
  BOOL partial=NO;U64 size=measure(f,35000,&partial);
  [out addObject:@{@"path":f,@"name":[name stringByDeletingPathExtension],@"bytes":@(size),@"partial":@(partial)}];
 }
 sortRows(out,@"bytes");return out;
}
// All destructive actions are bound to the most recent preview. No path is taken from the client.
static A *plan;
static S *planID,*planType;
static double planTime;
static void forget(void){plan=nil;planID=nil;planType=nil;}
static MD *candidate(S *p,U64 n,S *label){
 S *key=stamp(p);if(!key)return nil;
 return [@{@"id":uuid(),@"path":p,@"name":[p lastPathComponent],@"label":label,@"bytes":@(n),@"stamp":key} mutableCopy];
}
static D *preview(MA *a,S *type,BOOL partial){
 sortRows(a,@"bytes");while([a count]>500){[a removeLastObject];partial=YES;}
 plan=[a copy];planID=uuid();planType=type;planTime=elapsedClock();
 MA *publicRows=[MA new];
 for(D *item in plan){MD *row=[item mutableCopy];[row removeObjectForKey:@"stamp"];[row removeObjectForKey:@"keptStamp"];[publicRows addObject:row];}
 return @{@"id":planID,@"items":publicRows,@"partial":@(partial)};
}
static S *bundleID(S *p){
 if(!appPath(p)||eq(p,[[NSBundle mainBundle] bundlePath]))fail(@"Application protégée ou introuvable.");
 S *bid=[D dictionaryWithContentsOfFile:join(p,@"Contents/Info.plist")][@"CFBundleIdentifier"];
 if(!is(bid,S)||!validID([bid UTF8String]))fail(@"Application protégée ou identifiant invalide.");
 return bid;
}
static D *uninstall(S *p){
 S *bid=bundleID(p);
 if([[NSRunningApplication runningApplicationsWithBundleIdentifier:bid] count])fail(@"Ferme cette application avant de la désinstaller.");
 MA *items=[MA new];BOOL partial=NO;
 for(S *f in @[p,join(home,fmt(@"Library/Caches/%@",bid)),join(home,fmt(@"Library/Preferences/%@.plist",bid)),join(home,fmt(@"Library/Saved Application State/%@.savedState",bid)),join(home,fmt(@"Library/Logs/%@",bid))]){
  if(!anchored(fs(f)))continue;
  MD *i=candidate(f,measure(f,150000,&partial),eq(f,p)?@"Application":@"Fichier associé");
  if(i){i[@"bundle"]=bid;i[@"app"]=p;if(!eq(p,f))i[@"group"]=@"related";[items addObject:i];}
 }
 return preview(items,@"Désinstallation",partial);
}
static D *privacy(void){
 MA *items=[MA new];
 for(S *browser in @[@"com.google.Chrome",@"org.mozilla.firefox"]){
  if([[NSRunningApplication runningApplicationsWithBundleIdentifier:browser] count])continue;
  BOOL chrome=eq(browser,@"com.google.Chrome");
  S *base=join(home,chrome?@"Library/Application Support/Google/Chrome":@"Library/Application Support/Firefox/Profiles");
  if(!anchored(fs(base)))continue;
  for(S *profile in [FM contentsOfDirectoryAtPath:base error:NULL]){
   if(chrome&&!eq(profile,@"Default")&&![profile hasPrefix:@"Profile "])continue;
   for(S *leaf in (chrome?@[@"History",@"Cookies",@"Network/Cookies"]:@[@"cookies.sqlite"])){
    S *f=join(join(base,profile),leaf);struct stat st;
    if(!anchored(fs(f))||lstat(fs(f),&st)||!S_ISREG(st.st_mode)||!browserClosed(fs(f)))continue;
    MD *item=candidate(f,st.st_size,fmt(@"%@ · %@",chrome?@"Chrome":@"Firefox",profile));
    if(item){item[@"browser"]=browser;[items addObject:item];}
   }
  }
 }
 return preview(items,@"Confidentialité",NO);
}
static BOOL marker(S *p,S *name){
 S *m=join(p,name);struct stat st;return !lstat(fs(m),&st)&&S_ISREG(st.st_mode);
}
static BOOL project(S *dir,S *name){
 return (eq(name,@"node_modules")&&marker(dir,@"package.json"))||
  (eq(name,@".build")&&marker(dir,@"Package.swift"))||
  (eq(name,@"target")&&(marker(dir,@"Cargo.toml")||marker(dir,@"pom.xml")||marker(dir,@"build.sbt")));
}
static BOOL installer(S *name){return [@[@"dmg",@"pkg",@"zip"] containsObject:[[name pathExtension] lowercaseString]];}
static D *files(S *type,S *p){
 D *labels=@{@"large":@"Gros fichiers",@"old":@"Anciens fichiers",@"duplicates":@"Doublons exacts",@"photos":@"Photos identiques",@"development":@"Projets de développement",@"installers":@"Installateurs"};
 if(!is(type,S)||!labels[type]||!is(p,S)||!eq([p stringByDeletingLastPathComponent],home)||![@[@"Downloads",@"Documents",@"Desktop",@"Pictures"] containsObject:[p lastPathComponent]]||!anchored(fs(p)))fail(@"Choisis un dossier personnel accessible.");
 MA *items=[MA new],*stack=[@[p] mutableCopy];MD *sizes=[MD new];
 BOOL partial=NO,dev=eq(type,@"development"),dupes=eq(type,@"duplicates")||eq(type,@"photos");
 long limit=50000;
 while([stack count]&&limit>0){
  S *dir=[stack lastObject];[stack removeLastObject];
  NSArray *names=[FM contentsOfDirectoryAtPath:dir error:NULL];if(!names){partial=YES;continue;}
  for(S *name in names)@autoreleasepool{
   if(--limit<=0){partial=YES;break;}
   if([name hasPrefix:@"."]&&!(dev&&eq(name,@".build")))continue;
   S *f=join(dir,name);struct stat st;
   if(lstat(fs(f),&st)){partial=YES;continue;}
   if(S_ISLNK(st.st_mode))continue;
   if(S_ISDIR(st.st_mode)){
    if(packageDir([name UTF8String])||eq(name,@"Library"))continue;
    if(dev&&project(dir,name)){
     if(marker(f,@".git")||anchored(fs(join(f,@".git"))))continue;
     BOOL incomplete=NO;U64 n=measure(f,100000,&incomplete);
     if(incomplete){partial=YES;continue;}
     MD *r=candidate(f,n,labels[type]);if(r){r[@"project"]=@YES;[items addObject:r];}
    }else if(!eq(name,@"node_modules"))[stack addObject:f];
    continue;
   }
   if(dev||!S_ISREG(st.st_mode))continue;
   long age=(time(NULL)-st.st_mtime)/86400;
   if(eq(type,@"old")&&age<90)continue;
   if(eq(type,@"installers")&&(age<30||!installer(name)))continue;
   if(eq(type,@"large")&&st.st_size<100000000)continue;
   if(eq(type,@"photos")&&![@[@"jpg",@"jpeg",@"png",@"heif",@"heic",@"tif",@"tiff",@"webp",@"gif"] containsObject:[[name pathExtension] lowercaseString]])continue;
   if(dupes&&(st.st_size==0||st.st_nlink!=1))continue;
   MD *i=candidate(f,st.st_size,labels[type]);if(!i)continue;
   if(dupes){
    NUM *k=i[@"bytes"];if(!sizes[k])sizes[k]=[MA new];[sizes[k] addObject:i];
   }else [items addObject:i];
  }
 }
 if(dupes)for(A *group in [sizes allValues])@autoreleasepool{
  if([group count]<2)continue;
  MD *seen=[MD new];
  for(MD *i in group){
   unsigned char hash[32];S *f=i[@"path"];
   if(!hashFile(fs(f),hash)||!eq(i[@"stamp"],stamp(f))){partial=YES;continue;}
   NSData *key=[NSData dataWithBytes:hash length:32];D *first=seen[key];
   if(!first){seen[key]=i;continue;}
   i[@"keep"]=first[@"path"];i[@"keptStamp"]=first[@"stamp"];[items addObject:i];
  }
 }
 return preview(items,labels[type],partial);
}
static void extraClean(MA *items,BOOL *partial){
 for(S *name in @[@"Downloads",@"Library/Developer/Xcode/DerivedData"]){
  S *base=join(home,name);BOOL dl=eq(name,@"Downloads");
  if(!anchored(fs(base)))continue;
  NSArray *rows=[FM contentsOfDirectoryAtPath:base error:NULL];if(!rows)*partial=YES;
  for(S *leaf in rows)@autoreleasepool{
   if([leaf hasPrefix:@"."]||(dl&&!installer(leaf)))continue;
   S *p=join(base,leaf);struct stat st;
   if(lstat(fs(p),&st)||(dl?!S_ISREG(st.st_mode):!S_ISDIR(st.st_mode))||time(NULL)-st.st_mtime<(dl?30:1)*86400)continue;
   BOOL skip=NO;U64 n=measure(p,100000,&skip);
   if(skip){*partial=YES;continue;}
   MD *it=candidate(p,n,dl?@"Ancien installateur":@"Compilation Xcode");
   if(it){it[@"group"]=dl?@"installers":@"xcode";[items addObject:it];}
  }
 }
}
static D *clean(S *mode){
 if(!eq(mode,@"quick")&&!eq(mode,@"full"))fail(@"Mode inconnu.");
 MA *items=[MA new];BOOL partial=NO;
 folder(local(@"Temporary"));
 S *work=local(join(@"Temporary",uuid()));folder(work);
 S *ledger=join(work,@"candidates.bin");
 @try{
  // Expand only for the preview. The install never needs Node or an external Mole.
  unsigned char digest[32];
  NSData *packed=[NSData dataWithContentsOfFile:join(res,@"Mole.tar.xz")];
  if(!packed||[packed length]>1024*1024||!CC_SHA256([packed bytes],(CC_LONG)[packed length],digest))fail(@"Le moteur de nettoyage est incomplet ou modifié. Réinstalle Taupe.");
  for(unsigned j=0;j<32;j++)if(digest[j]!=moleHash[j])fail(@"Le moteur de nettoyage a changé. Réinstalle Taupe.");
  S *copy=join(work,@"Mole.tar.xz");
  if(![packed writeToFile:copy atomically:YES])fail(@"Impossible de préparer le moteur de nettoyage.");
  run(@"/usr/bin/tar",@[@"-xf",copy,@"-C",work],nil,20,NULL);
  unlink(fs(copy));
  run(@"/bin/bash",@[join(work,@"Engine/bin/clean.sh"),@"--dry-run"],@{@"MOLE_DRY_RUN":@"1",@"TAUPE_MOLE_LEDGER":ledger,@"TMPDIR":[work stringByAppendingString:@"/"]},300,NULL);
  NSData *raw=[NSData dataWithContentsOfFile:ledger];
  if(!raw||[raw length]>32*1024*1024)fail(@"Aperçu de Mole incomplet. Vérifie les autorisations.");
  const char *data=[raw bytes];NSUInteger start=0,field=0;S *row[6]={nil};
  for(NSUInteger pos=0;pos<[raw length];pos++)if(!data[pos])@autoreleasepool{
   row[field++]=[[S alloc] initWithBytes:data+start length:pos-start encoding:NSUTF8StringEncoding];start=pos+1;
   if(field<6)continue;
   field=0;S *p=row[5];long long kb=[row[1] longLongValue];
   if(!eq(row[3],@"true")||kb<=0||kb>LLONG_MAX/1024||!p)continue;
   BOOL cache=under(p,join(home,@"Library/Caches"));
   if(!cache&&!under(p,join(home,@"Library/Logs")))continue;
   S *base=join(home,cache?@"Library/Caches":@"Library/Logs");
   S *rel=[[[p substringFromIndex:[base length]+1] componentsSeparatedByString:@"/"] firstObject];
   S *ownID=[[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleIdentifier"];
   if([[rel lowercaseString] hasPrefix:[ownID lowercaseString]]||[[rel lowercaseString] hasPrefix:@"org.sparkle-project."])continue;
   if(![rel length]||[rel hasPrefix:@"."]||eq([rel lowercaseString],@"taupe")||([[rel lowercaseString] hasPrefix:@"com.apple."]&&!eq(rel,@"com.apple.Safari")))continue;
   BOOL overlap=NO;
   for(D *i in items)if(eq(p,i[@"path"])||under(p,i[@"path"])||under(i[@"path"],p)){overlap=YES;break;}
   if(overlap)continue;
   MD *it=candidate(p,(U64)kb*1024,cache?@"Cache · Mole":@"Journal · Mole");
   if(it)[items addObject:it];else partial=YES;
   if([items count]>=500){partial=YES;break;}
  }
  if([items count]<500&&(field||start!=[raw length]))fail(@"La liste de Mole est incomplète. Relance l’analyse.");
 }@finally{[FM removeItemAtPath:work error:NULL];}
 if(eq(mode,@"full"))extraClean(items,&partial);
 return preview(items,@"Nettoyage",partial);
}
static D *apply(S *key,A *ids){
 if(!plan||!eq(key,planID)||expired(planTime,elapsedClock())||!is(ids,A)||![ids count]||[ids count]>[plan count])fail(@"Sélection expirée ou invalide. Relance l’analyse.");
 MA *selection=[MA new];NSMutableSet *seen=[NSMutableSet new];
 for(S *idx in ids){
  if(!is(idx,S)||[seen containsObject:idx])fail(@"Sélection invalide.");
  [seen addObject:idx];
  for(D *i in plan)if(eq(idx,i[@"id"])){[selection addObject:i];break;}
 }
 if([selection count]!=[ids count])fail(@"Sélection inconnue.");
 MD *r=result(planType);forget();
 U64 total=0;NSUInteger done=0;BOOL appFailed=NO;
 // If removal of the bundle fails, leave its preferences intact.
 [selection sortUsingComparator:^NSInteger(D *a,D *b){return (NSInteger)eq(b[@"app"],b[@"path"])-(NSInteger)eq(a[@"app"],a[@"path"]);}];
 for(D *item in selection)@autoreleasepool{
  S *p=item[@"path"],*keep=item[@"keep"],*app=item[@"app"],*browser=item[@"browser"];
  @try{
   if(app&&(appFailed||[[NSRunningApplication runningApplicationsWithBundleIdentifier:item[@"bundle"]] count]))fail(@"Application encore présente ou ouverte.");
   if(app&&eq(app,p)&&!eq(bundleID(app),item[@"bundle"]))fail(@"Identifiant modifié.");
   if(browser&&([[NSRunningApplication runningApplicationsWithBundleIdentifier:browser] count]||!browserClosed(fs(p))))fail(@"Le navigateur utilise encore ce fichier.");
   if(item[@"project"]&&(!project([p stringByDeletingLastPathComponent],[p lastPathComponent])||anchored(fs(join(p,@".git")))))fail(@"Le projet a changé.");
   if(keep&&(!eq(stamp(keep),item[@"keptStamp"])||!safeCopy(fs(p),fs(keep))||!eq(stamp(keep),item[@"keptStamp"])))fail(@"La copie à conserver a changé.");
   if(!eq(stamp(p),item[@"stamp"]))fail(@"Élément modifié depuis l’analyse.");
   NSError *e=nil;if(![FM trashItemAtURL:[NSURL fileURLWithPath:p] resultingItemURL:NULL error:&e])fail([e localizedDescription]);
   [r[@"items"] addObject:item[@"name"]];total+=[item[@"bytes"] unsignedLongLongValue];
  }@catch(NSException *e){
   if(eq(p,app))appFailed=YES;
   [r[@"failed"] addObject:@{@"name":item[@"name"],@"error":[e reason]?:@"Échec"}];
  }
  emit(@"progress",@{@"name":item[@"name"],@"done":@(++done),@"total":@([selection count])});
 }
 r[@"moved"]=@([r[@"items"] count]);r[@"bytes"]=@(total);return record(r);
}
static D *disk(void){
 struct statfs s;if(statfs(fs(home),&s)!=0)return nil;
 return @{@"free":@((U64)s.f_bavail*s.f_bsize),@"total":@((U64)s.f_blocks*s.f_bsize)};
}
static S *sysString(const char *key){char v[1024]={0};size_t n=sizeof v-1;return sysctlbyname(key,v,&n,NULL,0)?@"":(str(v)?:@"");}
static U64 ram(void){U64 n=0;size_t len=sizeof n;sysctlbyname("hw.memsize",&n,&len,NULL,0);return n;}
static D *monitor(void){
 host_cpu_load_info_data_t cpu={0};mach_msg_type_number_t cc=HOST_CPU_LOAD_INFO_COUNT;
 vm_statistics64_data_t vm={0};mach_msg_type_number_t vc=HOST_VM_INFO64_COUNT;
 mach_port_t host=mach_host_self();
 host_statistics(host,HOST_CPU_LOAD_INFO,(host_info_t)&cpu,&cc);
 host_statistics64(host,HOST_VM_INFO64,(host_info64_t)&vm,&vc);
 mach_port_deallocate(mach_task_self(),host);
 U64 total=0;for(int j=0;j<CPU_STATE_MAX;j++)total+=cpu.cpu_ticks[j];
 U64 rx=0,tx=0;id traffic=null;
 int mib[]={CTL_NET,PF_ROUTE,0,0,NET_RT_IFLIST2,0};size_t len=0;
 if(!sysctl(mib,6,NULL,&len,NULL,0)&&len>0&&len<16*1024*1024){
  char *buffer=malloc(len);
  if(buffer&&!sysctl(mib,6,buffer,&len,NULL,0)){
   for(size_t off=0;off+4<=len;){
    struct if_msghdr2 h={0};
    memcpy(&h,buffer+off,MIN(sizeof h,len-off));
    if(!h.ifm_msglen||off+h.ifm_msglen>len)break;
    if(h.ifm_type==RTM_IFINFO2&&h.ifm_msglen>=sizeof h&&!(h.ifm_flags&IFF_LOOPBACK)){
     rx+=h.ifm_data.ifi_ibytes;tx+=h.ifm_data.ifi_obytes;
    }
    off+=h.ifm_msglen;
   }
   traffic=@{@"sent":@(tx),@"received":@(rx)};
  }
  free(buffer);
 }
 id batt=null;
 @try{S *out=run(@"/usr/bin/pmset",@[@"-g",@"batt"],nil,5,NULL);
  const char *s=[out UTF8String],*q=strchr(s,'%');if(q){while(q>s&&q[-1]>='0'&&q[-1]<='9')q--;batt=@(atoi(q));}
 }@catch(NSException *e){}
 return @{@"memory":@{@"total":@(ram()),@"free":@((U64)vm.free_count*getpagesize())},@"cpu":@{@"idle":@(cpu.cpu_ticks[CPU_STATE_IDLE]),@"total":@(total)},@"traffic":traffic,@"disk":disk()?:null,@"battery":batt};
}
static D *health(void){
 MA *top=[MA new];S *ps=run(@"/bin/ps",@[@"-A",@"-o",@"%cpu=,comm="],nil,15,NULL);
 for(S *line in [ps componentsSeparatedByString:@"\n"]){
  const char *s=[line UTF8String];char *end;double cpu=strtod(s,&end);if(end==s)continue;
  [top addObject:@{@"name":[trim(str(end)) lastPathComponent]?:@"—",@"cpu":@(cpu)}];
 }
 sortRows(top,@"cpu");NSUInteger n=[top count];while([top count]>8)[top removeLastObject];
 S *condition=@"";
 @try{D *profile=decode([run(@"/usr/sbin/system_profiler",@[@"SPPowerDataType",@"-json"],nil,20,NULL) dataUsingEncoding:4]);
  for(D *unit in profile[@"SPPowerDataType"]){S *value=unit[@"sppower_battery_health_info"][@"sppower_battery_health"];if(is(value,S))condition=value;}
 }@catch(NSException *e){}
 long mins=(long)uptime()/60;
 return @{@"hardware":@{@"model":sysString("hw.model"),@"cpu_model":sysString("machdep.cpu.brand_string"),@"os_version":[[NSProcessInfo processInfo] operatingSystemVersionString],@"total_ram":fmt(@"%llu Go",ram()>>30)},@"uptime":fmt(@"%ld h %02ld min",mins/60,mins%60),@"procs":@(n),@"top_processes":top,@"batteries":@[@{@"health":condition}]};
}
static S *brewPath(void){
 for(S *p in @[@"/opt/homebrew/bin/brew",@"/usr/local/bin/brew"])if([FM isExecutableFileAtPath:p])return p;
 fail(@"Homebrew n’est pas installé sur ce Mac.");
}
static A *outdated(void){
 S *s=run(brewPath(),@[@"outdated",@"--cask",@"--json=v2"],nil,120,NULL);
 D *j=decode([s dataUsingEncoding:4]);MA *rows=[MA new];
 if(!is(j,D)||!is(j[@"casks"],A))fail(@"Réponse Homebrew invalide.");
 for(D *c in j[@"casks"]){
  S *name=c[@"name"]?:c[@"token"];
  if(is(name,S)&&validBrewName([name UTF8String]))[rows addObject:@{@"name":name,@"installed":c[@"installed_versions"]?:@"—",@"current":c[@"current_version"]?:@"—"}];
 }
 return rows;
}
static A *upgrade(A *names){
 if(!is(names,A)||![names count])fail(@"Sélection vide.");
 MA *allowed=[MA new],*out=[MA new];
 for(D *c in outdated())[allowed addObject:c[@"name"]];
 for(S *s in names)if(![allowed containsObject:s])fail(@"Liste de mises à jour périmée.");
 if(!confirm(@"Mettre à jour les applications ?",[names componentsJoinedByString:@", "],@"Mettre à jour"))return nil;
 MD *r=result(@"Mises à jour Homebrew");
 for(S *s in names){
  @try{run(brewPath(),@[@"upgrade",@"--cask",s],nil,900,NULL);[out addObject:@{@"ok":@YES,@"name":s}];[r[@"items"] addObject:s];}
  @catch(NSException *e){D *row=@{@"ok":@NO,@"error":[e reason],@"name":s};[out addObject:row];[r[@"failed"] addObject:row];}
 }
 record(r);return out;
}
static D *maintenance(A *ids){
 if(!is(ids,A)||![ids count])fail(@"Sélection vide.");
 for(S *s in ids)if(!eq(s,@"finder")&&!eq(s,@"previews")&&!(eq(s,@"network")&&eq(prefs[@"authorization"],@"system")))fail(@"Action indisponible avec les réglages actuels.");
 MD *r=result(@"Maintenance");NSMutableSet *done=[NSMutableSet new];
 for(S *s in ids){
  if([done containsObject:s])continue;[done addObject:s];
  @try{
   if(eq(s,@"finder"))run(@"/usr/bin/killall",@[@"Finder"],nil,15,NULL);
   else if(eq(s,@"previews"))run(@"/usr/bin/qlmanage",@[@"-r",@"cache"],nil,20,NULL);
   else run(@"/usr/bin/osascript",@[@"-e",@"do shell script \"/usr/bin/dscacheutil -flushcache && /usr/bin/killall -HUP mDNSResponder\" with administrator privileges"],nil,120,NULL);
   [r[@"items"] addObject:s];
  }@catch(NSException *e){[r[@"failed"] addObject:@{@"name":s,@"error":[e reason]}];}
 }
 return record(r);
}
static S *insights(void){
 D *m=monitor();S *summary=asString(json(@{@"memory":m[@"memory"],@"disk":m[@"disk"],@"battery":m[@"battery"]}));
 S *post=asString(json(@{@"model":@"llama3.2",@"stream":@NO,@"prompt":fmt(@"Donne trois conseils prudents pour ce Mac, en français. Les valeurs sont en octets et la batterie en pourcentage. %@",summary)}));
 int rc=0;S *s=run(@"/usr/bin/curl",@[@"-q",@"--noproxy",@"*",@"-fsS",@"--connect-timeout",@"3",@"--max-time",@"90",@"-H",@"Content-Type: application/json",@"--data-binary",post,@"http://127.0.0.1:11434/api/generate"],nil,95,&rc);
 id r=decode([s dataUsingEncoding:4]);if(rc||!is(r,D)||!is(r[@"response"],S))fail(@"Ollama local indisponible. Vérifie que le modèle llama3.2 est installé et démarré.");
 return r[@"response"];
}
static id background(S *cmd,id x,id y){
 if(eq(cmd,@"info"))return @{@"home":home,@"root":root,@"version":version,@"prefs":[prefs copy]};
 if(eq(cmd,@"setup-complete")||eq(cmd,@"settings")){
  MD *next=[prefs mutableCopy];
  if(eq(cmd,@"settings")){
   if(!is(x,D)||(!eq(x[@"authorization"],@"system")&&!eq(x[@"authorization"],@"standard")))fail(@"Réglage invalide.");
   next[@"authorization"]=x[@"authorization"];
  }else next[@"setupComplete"]=@YES;
  save(PrefsFile,next);prefs=next;return [prefs copy];
 }
 if(eq(cmd,@"history"))return [history copy];
 if(eq(cmd,@"monitor"))return monitor();
 if(eq(cmd,@"mole-status"))return health();
 if(eq(cmd,@"mole-analyze"))return storage(x);
 if(eq(cmd,@"apps"))return apps();
 if(eq(cmd,@"apply")||eq(cmd,@"extra-apply"))return apply(x,y);
 if([@[@"scan",@"app-plan",@"file-scan",@"privacy-plan"] containsObject:cmd])forget();
 if(eq(cmd,@"scan"))return clean(x);
 if(eq(cmd,@"app-plan"))return uninstall(x);
 if(eq(cmd,@"file-scan"))return files(x,y);
 if(eq(cmd,@"privacy-plan"))return privacy();
 if(eq(cmd,@"maintenance"))return maintenance(x);
 if(eq(cmd,@"assess-app")){
  if(!appPath(x))fail(@"Application invalide.");
  int rc;S *text=run(@"/usr/sbin/spctl",@[@"--assess",@"--type",@"execute",@"--verbose=2",x],nil,30,&rc);
  return @{@"accepted":@(rc==0?YES:NO),@"detail":text};
 }
 if(eq(cmd,@"storage-size")){BOOL part=NO;U64 n=measure(root,100000,&part);return @{@"bytes":@(n),@"partial":@(part)};}
 if(eq(cmd,@"clear-caches")){
  if(!confirm(@"Vider les caches de Taupe ?",@"Les réglages et l’historique sont conservés.",@"Vider"))return @NO;
  forget();
  for(S *part in @[@"Caches/Mole",@"Temporary"]){
   S *path=local(part);folder(path);
   if(![FM removeItemAtPath:path error:NULL])fail(@"Ce cache ne peut pas être vidé.");
   folder(path);
  }
  return @YES;
 }
 if(eq(cmd,@"empty-trash")){
  if(!confirm(@"Vider toute la Corbeille du Mac ?",@"La suppression est définitive, y compris pour les fichiers ajoutés en dehors de Taupe.",@"Vider définitivement"))return nil;
  D *before=disk();run(@"/usr/bin/osascript",@[@"-e",@"tell application \"Finder\" to empty trash"],nil,180,NULL);
  D *after=disk();U64 a=[before[@"free"] unsignedLongLongValue],b=[after[@"free"] unsignedLongLongValue];
  MD *r=result(@"Vidage de la Corbeille");r[@"recovered"]=@YES;r[@"bytes"]=@(before&&after&&b>a?b-a:0);return record(r);
 }
 if(eq(cmd,@"login-items"))return trim(run(@"/usr/bin/osascript",@[@"-e",@"tell application \"System Events\" to get the name of every login item"],nil,60,NULL));
 if(eq(cmd,@"updates"))return run(@"/usr/sbin/softwareupdate",@[@"--list"],nil,180,NULL);
 if(eq(cmd,@"brew-check"))return outdated();
 if(eq(cmd,@"brew-upgrade"))return upgrade(x);
 if(eq(cmd,@"insights"))return insights();
 fail(@"Action inconnue.");
}
// The event tap never records input. Escape, a timeout, or loss of the UI releases it.
static CFMachPortRef tap;
static CFRunLoopSourceRef source;
static BOOL restoreSize;
static unsigned generation;
#include "Updates.inc"
static void releaseInputs(void){
 if(!tap)return;
 generation++;CGEventTapEnable(tap,false);
 if(source){CFRunLoopRemoveSource(CFRunLoopGetMain(),source,kCFRunLoopCommonModes);CFRelease(source);source=NULL;}
 CFMachPortInvalidate(tap);CFRelease(tap);tap=NULL;
 if(restoreSize&&([window styleMask]&(1UL<<14)))[window toggleFullScreen:nil];
 emit(@"guard-ended",[D new]);afterTask();
}
static CGEventRef filterInput(CGEventTapProxy proxy,CGEventType type,CGEventRef event,void *unused){
 if(type==0xfffffffeu||type==0xffffffffu||(type==10&&CGEventGetIntegerValueField(event,9)==53)){
  if(tap)CGEventTapEnable(tap,false);
  dispatch_async(dispatch_get_main_queue(),^{releaseInputs();});
 }
 return NULL;
}
static void startGuard(void){
 if(tap||busy||![window isKeyWindow])fail(@"Reviens dans Taupe avant de démarrer.");
 if(!AXIsProcessTrusted())fail(@"Active l’accessibilité pour Taupe dans les réglages macOS.");
 U64 mask=0;int events[]={1,2,3,4,5,6,7,10,11,12,22,25,26,27};
 for(unsigned i=0;i<sizeof events/sizeof *events;i++)mask|=1ULL<<events[i];
 tap=CGEventTapCreate(1,0,0,mask,filterInput,NULL);
 if(!tap)fail(@"macOS a refusé le blocage. Vérifie les autorisations de Taupe.");
 source=CFMachPortCreateRunLoopSource(NULL,tap,0);
 if(!source){CFMachPortInvalidate(tap);CFRelease(tap);tap=NULL;fail(@"Le blocage est indisponible.");}
 CFRunLoopAddSource(CFRunLoopGetMain(),source,kCFRunLoopCommonModes);CGEventTapEnable(tap,true);
 restoreSize=NO;
 if(!CGEventTapIsEnabled(tap)){releaseInputs();fail(@"Clavier disponible. Le blocage a échoué.");}
 restoreSize=([window styleMask]&(1UL<<14))==0;
 if(restoreSize)[window toggleFullScreen:nil];
 unsigned token=++generation;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,90LL*NSEC_PER_SEC),dispatch_get_main_queue(),^{if(token==generation)releaseInputs();});
}
static BOOL isUI(NSURL *url){return [url isFileURL]&&eq([url path],ui);}
static void openURL(NSURL *url){if(!url||![[NSWorkspace sharedWorkspace] openURL:url])fail(@"Ouverture impossible. Vérifie les réglages du Mac.");}
static id foreground(S *cmd,id x){
 if(eq(cmd,@"update-state")||eq(cmd,@"update-check")||eq(cmd,@"update-auto"))return updateRequest(cmd,x);
 if(installing)fail(@"Une mise à jour est en cours d’installation.");
 if(eq(cmd,@"guard-stop")){releaseInputs();return @YES;}
 if(tap)fail(@"Termine le nettoyage du clavier avec Échap.");
 if(eq(cmd,@"guard-start")){startGuard();return @YES;}
 if(eq(cmd,@"permissions"))return @{@"accessibility":@(AXIsProcessTrusted()?YES:NO)};
 if(eq(cmd,@"permission-open")){
  D *panes=@{@"files":@"AllFiles",@"accessibility":@"Accessibility",@"input":@"ListenEvent",@"automation":@"Automation"};
  if(!is(x,S)||!panes[x])fail(@"Autorisation inconnue.");
  openURL([NSURL URLWithString:fmt(@"x-apple.systempreferences:com.apple.preference.security?Privacy_%@",panes[x])]);return @YES;
 }
 if(eq(cmd,@"open-login")||eq(cmd,@"open-updates")){
  openURL([NSURL URLWithString:eq(cmd,@"open-login")?@"x-apple.systempreferences:com.apple.LoginItems-Settings.extension":@"x-apple.systempreferences:com.apple.Software-Update-Settings.extension"]);return @YES;
 }
 if(eq(cmd,@"choose-root")){
  NSOpenPanel *p=[NSOpenPanel openPanel];[p setCanChooseFiles:NO];[p setCanChooseDirectories:YES];return [p runModal]==1?[[p URL] path]:null;
 }
 if(eq(cmd,@"storage")){openURL([NSURL fileURLWithPath:root]);return @YES;}
 if(eq(cmd,@"reveal")){
  if(!is(x,S)||![x hasPrefix:@"/"])fail(@"Chemin invalide.");
  [[NSWorkspace sharedWorkspace] activateFileViewerSelectingURLs:@[[NSURL fileURLWithPath:x]]];return @YES;
 }
 return nil;
}
typedef void (^Reply)(id,NSString*);
@interface TaupeDelegate : NSObject <NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKScriptMessageHandlerWithReply>
@end
@implementation TaupeDelegate
-(void)userContentController:(WKUserContentController*)controller didReceiveScriptMessage:(WKScriptMessage*)message replyHandler:(Reply)reply{
 @try{
  if([message webView]!=web||![[message frameInfo] isMainFrame]||!isUI([web URL]))fail(@"Accès refusé.");
  A *body=[message body];
  if(!is(body,A)||![body count]||[body count]>3||!is(body[0],S))fail(@"Message incorrect.");
  S *cmd=body[0];id x=[body count]>1?body[1]:nil,y=[body count]>2?body[2]:nil;
  id instant=foreground(cmd,x);if(instant){reply(instant,nil);return;}
  BOOL job=![@[@"history",@"settings",@"setup-complete",@"info",@"monitor",@"storage-size"] containsObject:cmd];
  if(job&&busy)fail(@"Une autre action est en cours.");
  BOOL writing=eq(cmd,@"settings")||eq(cmd,@"setup-complete");
  if(job)busy=YES;
  if(writing)pendingWrites++;
  dispatch_async(serial,^{@autoreleasepool{
   id result=nil;S *error=nil;
   @try{result=background(cmd,x,y);}@catch(NSException *e){error=[e reason]?:@"Action interrompue.";}
   dispatch_async(dispatch_get_main_queue(),^{if(job)busy=NO;if(writing)pendingWrites--;reply(error?nil:(result?:null),error);afterTask();});
  }});
 }@catch(NSException *e){reply(nil,[e reason]?:@"Action indisponible.");}
}
-(void)webView:(WKWebView*)view decidePolicyForNavigationAction:(WKNavigationAction*)action decisionHandler:(void (^)(WKNavigationActionPolicy))decision{
 decision(isUI([[action request] URL])?1:0);
}
-(void)webViewWebContentProcessDidTerminate:(WKWebView*)view{
 releaseInputs();[web loadFileURL:[NSURL fileURLWithPath:ui] allowingReadAccessToURL:[NSURL fileURLWithPath:[ui stringByDeletingLastPathComponent]]];
}
-(void)applicationDidResignActive:(NSNotification*)note{releaseInputs();}
-(void)applicationWillTerminate:(NSNotification*)note{releaseInputs();}
-(NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication*)app{
 if(holdTermination(busy,tap!=NULL,pendingWrites)){emit(@"notice",@"Patiente jusqu’à la fin de l’action en cours.");return 0;}
 return 1;
}
-(BOOL)windowShouldClose:(id)sender{return !holdTermination(busy,tap!=NULL,pendingWrites);}
-(BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)sender{return YES;}
-(void)applicationDidFinishLaunching:(NSNotification*)note{
 NSRect frame=NSMakeRect(0,0,1180,800);
 window=[[NSWindow alloc] initWithContentRect:frame styleMask:15 backing:2 defer:NO];
 [window setDelegate:self];[window setTitle:@"Taupe"];[window setReleasedWhenClosed:NO];[window setContentMinSize:NSMakeSize(950,645)];
 WKWebViewConfiguration *config=[WKWebViewConfiguration new];
 [config setWebsiteDataStore:[WKWebsiteDataStore nonPersistentDataStore]];
 [[config userContentController] addScriptMessageHandlerWithReply:self contentWorld:[WKContentWorld pageWorld] name:@"taupe"];
 web=[[WKWebView alloc] initWithFrame:frame configuration:config];
 [web setNavigationDelegate:self];[window setContentView:web];[window center];
 [web loadFileURL:[NSURL fileURLWithPath:ui] allowingReadAccessToURL:[NSURL fileURLWithPath:[ui stringByDeletingLastPathComponent]]];
 startUpdates();
 [window makeKeyAndOrderFront:nil];[[NSApplication sharedApplication] activateIgnoringOtherApps:YES];
}
@end
static TaupeDelegate *delegate;
int main(void){@autoreleasepool{
 umask(0077);
 NSApplication *app=[NSApplication sharedApplication];[app setActivationPolicy:0];
 @try{initData();}@catch(NSException *e){NSAlert *alert=[NSAlert new];[alert setMessageText:@"Ouverture de Taupe impossible"];[alert setInformativeText:[e reason]];[alert runModal];return 1;}
 serial=dispatch_queue_create("app.taupe.tasks",DISPATCH_QUEUE_SERIAL);
 delegate=[TaupeDelegate new];[app setDelegate:delegate];
 NSMenu *menu=[NSMenu new],*mainMenu=[[NSMenu alloc] initWithTitle:@"Taupe"],*edit=[[NSMenu alloc] initWithTitle:@"Édition"];
 [[menu addItemWithTitle:@"Taupe" action:NULL keyEquivalent:@""] setSubmenu:mainMenu];
 [mainMenu addItemWithTitle:@"Masquer Taupe" action:@selector(hide:) keyEquivalent:@"h"];
 [mainMenu addItemWithTitle:@"Quitter Taupe" action:@selector(terminate:) keyEquivalent:@"q"];
 [[menu addItemWithTitle:@"Édition" action:NULL keyEquivalent:@""] setSubmenu:edit];
 [edit addItemWithTitle:@"Couper" action:@selector(cut:) keyEquivalent:@"x"];
 [edit addItemWithTitle:@"Copier" action:@selector(copy:) keyEquivalent:@"c"];
 [edit addItemWithTitle:@"Coller" action:@selector(paste:) keyEquivalent:@"v"];
 [edit addItemWithTitle:@"Tout sélectionner" action:@selector(selectAll:) keyEquivalent:@"a"];
 [app setMainMenu:menu];[app run];close(sessionLock);return 0;
}}
