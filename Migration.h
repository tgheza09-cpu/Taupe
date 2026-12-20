// SPDX-License-Identifier: GPL-3.0-only
// The session lock must precede recovery. Only settings change in 0 -> 1.
// activity.json (including all counters) is snapshotted but never rewritten here.
#pragma once
#include "Safety.h"
#define TAUPE_SCHEMA 1
typedef struct { int settings, logs, backups; } TStore;
static int dataDir(int base,const char *name){
 int fd=openat(base,name,O_RDONLY|O_NOFOLLOW|O_DIRECTORY|O_CLOEXEC);
 struct stat s;
 if(fd>=0&&(fstat(fd,&s)||s.st_uid!=getuid()||(s.st_mode&0022))){close(fd);errno=EPERM;return -1;}
 return fd;
}
static void closeStore(TStore s){
 if(s.settings>=0)close(s.settings);
 if(s.logs>=0)close(s.logs);
 if(s.backups>=0)close(s.backups);
}
static bool openStore(const char *rootPath,TStore *dst){
 if(!anchored(rootPath))return false;
 int r=dataDir(AT_FDCWD,rootPath);if(r<0)return false;
 if(mkdirat(r,"Backups",0700)&&errno!=EEXIST){close(r);return false;}
 TStore s={dataDir(r,"Settings"),dataDir(r,"Logs"),dataDir(r,"Backups")};close(r);
 if(s.settings<0||s.logs<0||s.backups<0){closeStore(s);return false;}
 *dst=s;return true;
}
static bool sendBytes(int fd,const void *buf,size_t size){
 const char *p=buf;
 while(size){ssize_t n=write(fd,p,size);if(n<0&&errno==EINTR)continue;if(n<=0)return false;p+=n;size-=n;}
 return true;
}
static bool durableDir(int fd){
 // Some macOS volumes do not implement fsync on directories.
 return !fsync(fd)||errno==EINVAL||errno==ENOTSUP;
}
static bool persist(int fd){
 bool ok=fsync(fd)==0;return close(fd)==0&&ok;
}
static bool uniqueFile(int dir,const char *name,const void *data,size_t size){
 int f=openat(dir,name,O_CREAT|O_EXCL|O_NOFOLLOW|O_WRONLY|O_CLOEXEC,0600);
 if(f<0)return false;
 bool ok=sendBytes(f,data,size);return persist(f)&&ok;
}
static bool dataFile(int fd){
 struct stat st;return !fstat(fd,&st)&&S_ISREG(st.st_mode)&&st.st_uid==getuid()&&st.st_nlink==1;
}
static bool streamCopy(int src,int dst,const char *name,unsigned char out[32]){
 int to=openat(dst,name,O_CREAT|O_EXCL|O_NOFOLLOW|O_WRONLY|O_CLOEXEC,0600);
 if(to<0)return false;
 CC_SHA256_CTX ctx;bool ok=CC_SHA256_Init(&ctx);unsigned char b[32768];
 while(ok){
  ssize_t n=read(src,b,sizeof b);
  if(n<0&&errno==EINTR)continue;
  if(n<=0){ok=n==0;break;}
  ok=sendBytes(to,b,n)&&CC_SHA256_Update(&ctx,b,(unsigned)n);
 }
 return persist(to)&&ok&&CC_SHA256_Final(out,&ctx);
}
static bool snapshotPart(int dir,int backup,const char *name){
 unsigned char mark[33]={0};
 int in=openat(dir,name,O_RDONLY|O_CLOEXEC|O_NOFOLLOW|O_NONBLOCK);
 if(in<0&&errno!=ENOENT)return false;
 if(in>=0){
  mark[0]=1;bool ok=dataFile(in)&&streamCopy(in,backup,name,mark+1);close(in);
  if(!ok)return false;
 }
 char check[64];snprintf(check,sizeof check,"%s.sha256",name);
 return uniqueFile(backup,check,mark,sizeof mark);
}
static bool archivePending(TStore s,const char *uuid,bool restored){
 char name[96];
 if(!uuid||strlen(uuid)!=36||strspn(uuid,"0123456789abcdefABCDEF-")!=36)return false;
 snprintf(name,sizeof name,"v0-v1-%s-%s",restored?"restored":"saved",uuid);
 if(renameat(s.backups,"pending",s.backups,name))return false;
 // The rename is the commit point. A reappearing pending journal is recoverable.
 (void)durableDir(s.backups);return true;
}
static bool recoverStore(TStore s,const char *uuid){
 int b=dataDir(s.backups,"pending");
 if(b<0)return errno==ENOENT;
 int check=openat(b,"preferences.json.sha256",O_RDONLY|O_NOFOLLOW|O_NONBLOCK|O_CLOEXEC);
 unsigned char mark[34],digest[32];bool ok=check>=0&&dataFile(check)&&read(check,mark,sizeof mark)==33;
 if(check>=0)close(check);
 if(ok&&mark[0]==0){
  struct stat st;
  unsigned char zeros[32]={0};
  ok=!memcmp(mark+1,zeros,32)&&fstatat(b,"preferences.json",&st,AT_SYMLINK_NOFOLLOW)<0&&errno==ENOENT;
  if(ok)ok=!unlinkat(s.settings,"preferences.json",0)||errno==ENOENT;
 }else if(ok&&mark[0]==1){
  int in=openat(b,"preferences.json",O_RDONLY|O_CLOEXEC|O_NOFOLLOW|O_NONBLOCK);
  (void)unlinkat(s.settings,".restore-taupe",0);
  ok=in>=0&&dataFile(in)&&streamCopy(in,s.settings,".restore-taupe",digest)&&!memcmp(mark+1,digest,32);
  if(in>=0)close(in);
  if(ok)ok=!renameat(s.settings,".restore-taupe",s.settings,"preferences.json");
  if(!ok)(void)unlinkat(s.settings,".restore-taupe",0);
 }else ok=false;
 close(b);
 if(!ok||!durableDir(s.settings))return false;
 (void)unlinkat(s.settings,".migrate-taupe",0);
 return archivePending(s,uuid,true);
}
typedef bool (*TValidate)(const void *context);
enum TMigration { TCommit,TBeforeWrite,TRollback,TNeedsRecovery };
// Before touching preferences publish a complete backup as a write-ahead journal.
static enum TMigration migrateV1(TStore s,const char *uuid,const void *bytes,size_t size,TValidate validate,const void *context){
 if(!bytes||!size||!validate||!uuid||strlen(uuid)!=36||strspn(uuid,"0123456789abcdefABCDEF-")!=36)return TBeforeWrite;
 struct stat st;
 if(!fstatat(s.backups,"pending",&st,AT_SYMLINK_NOFOLLOW)||errno!=ENOENT)return TNeedsRecovery;
 if(mkdirat(s.backups,uuid,0700))return TBeforeWrite;
 int b=dataDir(s.backups,uuid);if(b<0)return TBeforeWrite;
 bool ok=snapshotPart(s.settings,b,"preferences.json")&&snapshotPart(s.logs,b,"activity.json")&&durableDir(b);
 close(b);
 if(!ok||renameat(s.backups,uuid,s.backups,"pending"))return TBeforeWrite;
 if(durableDir(s.backups)&&uniqueFile(s.settings,".migrate-taupe",bytes,size)&&
    !renameat(s.settings,".migrate-taupe",s.settings,"preferences.json")&&durableDir(s.settings)&&
    validate(context)&&archivePending(s,uuid,false))return TCommit;
 return recoverStore(s,uuid)?TRollback:TNeedsRecovery;
}
