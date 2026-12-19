#include <fstream>
#include <vector>
#include <cstring>
#include <TFile.h>
#include <TH1D.h>
#include <TTree.h>
#include <TSystem.h>
void MosaixCheck(const char* path) {
 std::ifstream f(path,std::ios::binary);
 auto require=[](bool ok){if(!ok) throw std::runtime_error("Invalid or unfinished NestDAQ v1 file");};
 auto read=[&](char* b,int n){require(bool(f.read(b,n)));};
 auto u=[](const char* b){unsigned a; memcpy(&a,b,4);return a;};
 char b[304];read(b,304);require(!memcmp(b,"FILESNK",8));
 std::string dst=std::string(path)+".root";
 TFile out(dst.c_str(),"CREATE"); require(!out.IsZombie());
 TTree tree("frames","MOSAIX time frames");
 UInt_t id, bytes, sources; tree.Branch("id",&id);tree.Branch("bytes",&bytes);tree.Branch("sources",&sources);
 TH1D sizes("size","TF size;Bytes;Frames",256,0,65536);
 unsigned last=0,count=0;
 for(;;){
  read(b,24);
  if(!memcmp(b,"FILETRL",8)){read(b+24,280);require(f.peek()==EOF);break;}
  require(!memcmp(b,"TIMEFRM",8)&&u(b+12)==24);
  id=u(b+16);bytes=u(b+8);sources=u(b+20);
  require((!count||id==last+1)&&sources>=1&&sources<=6); last=id;
  unsigned sum=24;
  for(unsigned j=0;j<sources;j++){
   read(b,64);unsigned n=u(b+8);
   require(!memcmp(b,"SUBTIME",8)&&u(b+16)==id&&n>=84&&n<=67108864&&!memcmp(b+48,"HRTBEAT",8)&&u(b+56)==n-48);
   f.seekg(n-84,std::ios::cur);read(b,20);require(b[0]==2&&u(b+4)==id);sum+=n;
  }
  require(bytes==sum);tree.Fill();sizes.Fill(bytes);count++;
 }
 require(count>0);out.Write();printf("ARTEMIS verified TF=%u last=%u\\n",count,last);
}
