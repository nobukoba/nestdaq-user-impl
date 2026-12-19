#include <cstdio>
#include <vector>
#include <cassert>
#include <cstring>
#include <cstdint>
using namespace std;
unsigned u(unsigned char*p){return p[0]+256*p[1];}
unsigned l(unsigned char*p){return u(p)+(u(p+2)<<16);}
static unsigned char buf[230000000];
int main(){for(int m=0;m<6;m++){
 char path[255];sprintf(path,"/home/spadi/kobayash/data/0%d/run000060.mxcr",m);
 FILE*f=fopen(path,"rb");assert(f);size_t n=fread(buf,1,sizeof buf,f);fclose(f);
 assert(!memcmp(buf,"MXCRAW01",8)&&u(buf+8)==2);unsigned h=u(buf+10);
 vector<unsigned char*> ts(38002);vector<vector<unsigned char*>> data(13000);
 int prev=0,origin=0;
 for(unsigned j=h;j+32<n&&prev<38001;){
  auto p=buf+j;unsigned t=u(p),s=u(p+2);assert(t>=1&&t<=4);
  if(t==2){
   int id=l(p+4);assert(id==prev+1);ts[id]=p;prev=id;origin=s;
   if(id>25000)assert(uint16_t(s-u(ts[id-1]+2))==12);
  }else if(t==1&&prev>=24999){
   int w=int16_t(u(p+4)-origin)+12*(prev-25000);
   if(w>=0&&w<13000*12)data[w/12].push_back(p);
  }
  j+=t==2?20:t==3?16:28+2*s;
 }
 assert(prev==38001);
 sprintf(path,"run60/plane%d.mxcr",m);FILE*g=fopen(path,"wb");assert(g);fwrite(buf,1,h,g);fwrite(ts[25000],1,20,g);
 int hits=0,missing=0;
 for(int i=0;i<13000;i++){
  int seen[12][12]={};int origin=u(ts[i+25000]+2);
  unsigned char* pick[12][12]={};
  for(auto p:data[i]){
   unsigned tile=l(p+12),local=uint16_t(u(p+4)-origin);assert(tile<12&&local<12);
   auto &q=pick[tile][local];
   if(q&&u(p+2)>1)fprintf(stderr,"collision m=%d id=%d old=%d new=%d same=%d\n",m,i+25001,u(q+2),u(p+2),!memcmp(p,q,28+2*u(p+2)));
   if(!q||u(p+2)>1)q=p;
  }
  for(auto p:data[i]){
   unsigned tile=l(p+12),w=u(p+4),local=uint16_t(w-origin),s=u(p+2);
   assert(tile<12&&local<12&&(u(p+6)&1)&&l(p+8)==16*tile&&s>0);
   if(p!=pick[tile][local])continue;
   assert(!seen[tile][local]++);
   auto word=[&](int k){return u(p+28+2*k);};
   if(s==1){assert((word(0)&0xf000)==0xe000&&(word(0)&255)==(w&255));}
   else{
    unsigned a=word(0)&255;assert(s>=4&&(word(0)&0xff00)==0xa000&&(word(s-1)&0xf000)==0xb000&&6*(a&1)+3*(a>>3)+((a>>1)&3)==tile);
    int r=4;bool pixel=false;unsigned x[]={0,38,76,116,156};
    for(unsigned k=1;k+1<s;k++){unsigned v=word(k);
     if((v&0xfc00)==0xac00){assert((r==4||pixel)&&(v&255)==(w&255));r=(v>>8)&3;pixel=false;}
     else{assert(r<4&&(v>>6)<444&&x[r]+(v&63)<x[r+1]);pixel=true;hits++;}
    }assert(pixel);
   }
   fwrite(p,1,28+2*s,g);
  }
  if(data[i].size()!=12*(m==5?10:(m==1||m==4?11:12)))fprintf(stderr,"size m=%d id=%d n=%zu\n",m,i+25001,data[i].size());
  missing+=12*(m==5?10:(m==1||m==4?11:12))-int(data[i].size());
  fwrite(ts[i+25001],1,20,g);
 }
 printf("plane=%d hits=%d bytes=%ld missing=%d\n",m,hits,ftell(g),missing);fflush(stdout);assert(!fclose(g));
}}
