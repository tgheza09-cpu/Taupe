// SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <stdbool.h>
#include <string.h>
#include <stdint.h>
// Stable triplet. Reject suffixes, signs, aliases, overflow and leading zeros.
static inline bool stableTriplet(const char *p,unsigned *v){
 if(!p)return false;
 for(int i=0;i<3;i++){
  if(*p<'0'||*p>'9'||(*p=='0'&&p[1]>='0'&&p[1]<='9'))return false;
  unsigned value=0;
  while(*p>='0'&&*p<='9'){
   value=10*value+(*p++-'0');if(value>9999)return false;
  }
  v[i]=value;
  if(i<2&&*p++!='.')return false;
 }
 return !*p;
}
static inline bool newerStable(const char *have,const char *candidate){
 unsigned a[3],b[3];if(!stableTriplet(have,a)||!stableTriplet(candidate,b))return false;
 for(int i=0;i<3;i++)if(a[i]!=b[i])return b[i]>a[i];
 return false;
}
static inline bool mayCheck(bool manual,bool automatic,bool busy,bool guard,bool installing){
 return (manual||automatic)&&!busy&&!guard&&!installing;
}
static inline bool holdTermination(bool job,bool guard,unsigned writes){return job||guard||writes>0;}
