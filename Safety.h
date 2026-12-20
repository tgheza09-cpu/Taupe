// Shared by the macOS app and the isolated filesystem tests.
#include <stdlib.h>
#include <stdbool.h>
#include <string.h>
#include <stdint.h>
#include <stdio.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <limits.h>
#include <errno.h>
#include <time.h>
#include <dirent.h>
#ifdef __APPLE__
#include <CommonCrypto/CommonDigest.h>
#define MT st_mtimespec
#define CT st_ctimespec
#else
#include <openssl/sha.h>
typedef SHA256_CTX CC_SHA256_CTX;
#define CC_SHA256_Init SHA256_Init
#define CC_SHA256_Update SHA256_Update
#define CC_SHA256_Final SHA256_Final
#define MT st_mtim
#define CT st_ctim
#endif
static bool anchored(const char *p){
 if(!p||p[0]!='/'||!p[1])return false;
 char buf[PATH_MAX];
 size_t n=strlen(p);
 if(n>=sizeof buf || p[n-1]=='/')return false;
 memcpy(buf,p,n+1);
 for(char *q=buf+1,*s=q;;q++){
  if(*q && (unsigned char)*q<32)return false;
  if(*q && *q!='/')continue;
  char end=*q; *q=0;
  if(!*s||!strcmp(s,".")||!strcmp(s,".."))return false;
  struct stat st;
  if(lstat(buf,&st)||S_ISLNK(st.st_mode))return false;
  if(!end)return S_ISDIR(st.st_mode)||S_ISREG(st.st_mode);
  if(!S_ISDIR(st.st_mode))return false;
  *q='/'; s=q+1;
 }
}
static bool signFile(const char *p,char key[200]){
 struct stat st;
 if(!anchored(p)||lstat(p,&st)||(!S_ISREG(st.st_mode)&&!S_ISDIR(st.st_mode)))return false;
 int n=snprintf(key,200,"%llu:%llu:%llu:%llu:%ld:%llu:%ld",(unsigned long long)st.st_dev,(unsigned long long)st.st_ino,(unsigned long long)st.st_size,(unsigned long long)st.MT.tv_sec,st.MT.tv_nsec,(unsigned long long)st.CT.tv_sec,st.CT.tv_nsec);
 return n>0&&n<200;
}
static bool hashFile(const char *p,unsigned char out[32]){
 if(!anchored(p))return false;
 int fd=open(p,O_RDONLY|O_NOFOLLOW|O_NONBLOCK|O_CLOEXEC);
 if(fd<0)return false;
 struct stat st;bool ok=fstat(fd,&st)==0&&S_ISREG(st.st_mode);
 unsigned char buf[32768];CC_SHA256_CTX c;
 if(ok)ok=CC_SHA256_Init(&c);
 while(ok){
  ssize_t n=read(fd,buf,sizeof buf);
  if(n==-1&&errno==EINTR)continue;
  if(n<=0){ok=n==0;break;}
  ok=CC_SHA256_Update(&c,buf,(unsigned)n);
 }
 close(fd);
 return ok&&CC_SHA256_Final(out,&c);
}
static bool safeCopy(const char *p,const char *keep){
 unsigned char a[32],b[32];struct stat s,t;
 return !lstat(p,&s)&&!lstat(keep,&t)&&s.st_size==t.st_size&&
  (s.st_dev!=t.st_dev||s.st_ino!=t.st_ino)&&hashFile(p,a)&&hashFile(keep,b)&&!memcmp(a,b,32);
}
static bool packageDir(const char *s){
 const char *ext=strrchr(s,'.');
 if(!ext)return false;
 const char *exclude[]={".app",".photoslibrary",".photolibrary",".aplibrary",".bundle",".framework",".pages",".numbers",".key",".rtfd",".sparsebundle",".musiclibrary",".imovielibrary",".logicx",".band",".pkg",".xcodeproj",".playground",".xcworkspace",NULL};
 for(int i=0;exclude[i];i++)if(!strcasecmp(ext,exclude[i]))return true;
 return false;
}
static bool expired(double start,double now){return now<start||now-start>=600;}
static bool validID(const char *s){
 if(!s||!strchr(s,'.')||*s=='.'||strstr(s,"..")||!strncasecmp(s,"com.apple.",10)||(strlen(s)>=6&&!strcasecmp(s+strlen(s)-6,".Taupe")))return false;
 return strlen(s)==strspn(s,"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-.");
}
static bool browserClosed(const char *p){
 const char *suffix[]={"-wal","-shm","-journal",NULL};char path[PATH_MAX];struct stat st;
 for(int i=0;suffix[i];i++){
  if(snprintf(path,sizeof path,"%s%s",p,suffix[i])>=(int)sizeof path||lstat(path,&st)==0||errno!=ENOENT)return false;
 }
 return true;
}
static bool validBrewName(const char *s){
 return s&&*s&&*s!='-'&&*s!='.'&&strlen(s)==strspn(s,"abcdefghijklmnopqrstuvwxyz0123456789@+_.-");
}
