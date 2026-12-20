#include "../Migration.h"
#include "../UpdatePolicy.h"
#include <assert.h>
#include <sys/wait.h>
static const char *uid="11111111-2222-3333-4444-555555555555";
static const char old[]="{\"setupComplete\":true,\"authorization\":\"system\"}";
static const char next[]="{\"schemaVersion\":1,\"setupComplete\":true,\"authorization\":\"system\"}";
static const char events[]="[{\"bytes\":12345,\"recovered\":true}]";
static bool matches(const char *path,const char *expect){
 char buf[512]={0};int f=open(path,O_RDONLY|O_NOFOLLOW);if(f<0)return false;
 ssize_t n=read(f,buf,sizeof buf);close(f);
 return n==(ssize_t)strlen(expect)&&!memcmp(buf,expect,n);
}
static bool validate(const void *ctx){
 assert(matches("Settings/preferences.json",next)&&matches("Logs/activity.json",events));
 assert(matches("Backups/pending/activity.json",events));
 int value=*(const int*)ctx;
 if(value>=3)_exit(42);
 return value==0;
}
static void scenario(int base,int mode){
 char leaf[32],p[PATH_MAX];snprintf(leaf,sizeof leaf,"case%d",mode);
 assert(!fchdir(base)&&!mkdir(leaf,0700)&&!chdir(leaf)&&getcwd(p,sizeof p));
 assert(!mkdir("Settings",0700)&&!mkdir("Logs",0700));
 TStore s;assert(openStore(p,&s)&&recoverStore(s,uid));
 assert(uniqueFile(s.logs,"activity.json",events,strlen(events)));
 if(mode!=2&&mode!=6)assert(uniqueFile(s.settings,"preferences.json",old,strlen(old)));
 if(mode==7||mode==8){
  assert(!unlink("Logs/activity.json"));
  if(mode==7)assert(!symlink("../Settings/preferences.json","Logs/activity.json"));
  else assert(!link("Settings/preferences.json","Logs/activity.json"));
  assert(migrateV1(s,uid,next,strlen(next),validate,&mode)==TBeforeWrite);
  assert(matches("Settings/preferences.json",old));
 }else if(mode==9){
  assert(!symlink("../Logs","Backups/pending"));
  assert(!recoverStore(s,uid)&&matches("Settings/preferences.json",old));
 }else if(mode<3){
  enum TMigration r=migrateV1(s,uid,next,strlen(next),validate,&mode);
  assert(r==(mode==0?TCommit:TRollback));
  if(!mode){
   assert(matches("Backups/v0-v1-saved-11111111-2222-3333-4444-555555555555/preferences.json",old));
   assert(matches("Backups/v0-v1-saved-11111111-2222-3333-4444-555555555555/activity.json",events));
  }
  assert(recoverStore(s,uid));
 }else{
  pid_t pid=fork();assert(pid>=0);
  if(!pid){migrateV1(s,uid,next,strlen(next),validate,&mode);_exit(99);}
  int rc;assert(waitpid(pid,&rc,0)==pid&&WIFEXITED(rc)&&WEXITSTATUS(rc)==42);
  closeStore(s);assert(openStore(p,&s));
  if(mode==4||mode==5||mode==6){
   const char *target=mode==4?"Backups/pending/preferences.json":"Backups/pending/preferences.json.sha256";
   int f=open(target,O_WRONLY);assert(f>=0&&pwrite(f,"X",1,1)==1);close(f);
   assert(!recoverStore(s,uid)&&matches("Settings/preferences.json",next));
   assert(!access("Backups/pending",F_OK));
  }else assert(recoverStore(s,uid)&&recoverStore(s,uid));
 }
 if(mode==2)assert(access("Settings/preferences.json",F_OK)&&errno==ENOENT);
 else if(mode<4||mode>6)assert(matches("Settings/preferences.json",mode?old:next));
 if(mode!=7&&mode!=8)assert(matches("Logs/activity.json",events));
 closeStore(s);
}
int main(int argc,char**argv){
 assert(argc==2);int base=open(argv[1],O_RDONLY|O_DIRECTORY);assert(base>=0);
 for(int i=0;i<10;i++)scenario(base,i);
 close(base);puts("10 transaction scenarios OK");
 const char *reject[]={"0.4.0","0.3.9","0.10.0-rc.1","0.5.0+dev","1.0","01.2.3","0.05.0","0.5.0.0","0.5.0 ","0.10000.0","v0.5.0","999999999999.0.0","","-1.0.1",NULL};
 for(size_t i=0;i<sizeof reject/sizeof *reject;i++)assert(!newerStable("0.4.0",reject[i]));
 assert(newerStable("0.4.0","0.4.1")&&newerStable("0.9.9","0.10.0")&&newerStable("1.9999.9","2.0.0"));
 for(int mask=0;mask<32;mask++){
  assert(mayCheck(mask&1,mask&2,mask&4,mask&8,mask&16)==((mask&3)&&!(mask&28)));
  assert(holdTermination(mask&1,mask&2,mask>>2)==(mask!=0));
 }
 puts("18 version cases and 32 combinations of update/termination state OK");
}
