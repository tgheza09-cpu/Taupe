#include "../Safety.h"
#include <assert.h>
static unsigned num;
#define CHECK(expr) do{assert(expr);printf("%u %s\n",++num,#expr);}while(0)
static void put(const char *p,const char *v){FILE *f=fopen(p,"wb");assert(f);assert(fwrite(v,1,strlen(v),f)==strlen(v));assert(!fclose(f));}
int main(){
 char base[]="/tmp/taupe-check-XXXXXX";assert(mkdtemp(base));assert(chdir(base)==0);
 char dir[PATH_MAX],a[PATH_MAX+64],b[PATH_MAX+64],c[PATH_MAX+64],sign[200],other[200],missing[PATH_MAX+64];assert(getcwd(dir,sizeof dir));
 sprintf(a,"%s/a",dir);sprintf(b,"%s/b",dir);sprintf(c,"%s/c",dir);sprintf(missing,"%s/sub/../a",dir);
 put("a","abc");put("b","abc");mkdir("sub",0700);
 CHECK(anchored(a));CHECK(!anchored("/"));CHECK(!anchored(missing));CHECK(!anchored("a"));CHECK(!anchored(c));CHECK(!anchored("/tmp/\n"));
 CHECK(signFile(a,sign));CHECK(safeCopy(a,b));CHECK(!safeCopy(a,a));put("b","xyz");CHECK(!safeCopy(a,b));
 assert(link("a","c")==0);CHECK(!safeCopy(a,c));unlink("c");
 assert(symlink("a","c")==0);CHECK(!anchored(c));CHECK(!safeCopy(a,c));unlink("c");
 assert(symlink(dir,"c")==0);strcat(c,"/a");CHECK(!anchored(c));unlink("c");
 put("a","longer");CHECK(signFile(a,other)&&strcmp(sign,other));unlink("b");CHECK(!safeCopy(a,b));
 CHECK(!validID("com.apple.Finder"));CHECK(!validID("org.example.Taupe"));CHECK(!validID("../outside"));CHECK(validID("org.test.Exemple"));
 CHECK(!validBrewName("--help"));CHECK(!validBrewName("app;echo"));CHECK(validBrewName("app@2"));
 CHECK(browserClosed(a));put("a-wal","x");CHECK(!browserClosed(a));unlink("a-wal");
 CHECK(!expired(0,599.9));CHECK(expired(0,600));CHECK(expired(2,1));
 CHECK(packageDir("Photothèque.photoslibrary"));CHECK(packageDir("Test.PHOTOSLIBRARY"));CHECK(packageDir("Music.app"));CHECK(packageDir("archive.pages"));CHECK(!packageDir("vacances"));
 unlink("a");rmdir("sub");chdir("/");assert(!rmdir(dir));return 0;
}
