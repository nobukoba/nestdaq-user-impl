#pragma once
#include <TH3D.h>
#include <TPolyLine3D.h>
#include <TPolyMarker3D.h>
#include <TCanvas.h>
#include <fstream>
#include <chrono>

// ROOT primitives in beam Z, transverse X, transverse Y order (mm).
struct TrackView {
    TCanvas canvas{"Tracks","TF 0",920,720};
    std::chrono::steady_clock::time_point last{};
    int tf=-1;
    double dx[6],dy[6];
    TrackView() {
        std::ifstream offsets("/src/offsets_mm.txt");
        for(int j=0;j<6;j++)
            if(!(offsets>>dx[j]>>dy[j])) throw std::runtime_error("Missing alignment offsets");
    }
    void update(const unsigned (&data)[6][12]) {
        auto now=std::chrono::steady_clock::now();
        if(tf==9500 || now-last<std::chrono::milliseconds(400)) return;
        last=now;
        std::ifstream in("/tmp/tracks.txt");
        int count,n;
        if(!(in>>count>>n) || count==tf) return;
        auto prev=gPad;
        canvas.cd();
        canvas.Clear();
        canvas.SetPhi(-24); canvas.SetTheta(27);
        canvas.SetTitle(Form("TF %d",count));
        auto add=[&](TObject* o) {
            o->SetBit(kCanDelete);
            canvas.GetListOfPrimitives()->Add(o);
        };
        auto axes=new TH3D("Beam",";Z [mm];X [mm];Y [mm]",10,-15,389,8,-12,12,8,-12,12);
        axes->SetDirectory(nullptr); axes->SetStats(false);
        add(axes);
        const double z[]={0,49,106,260,318,374};
        const int order[]={1,0,2,3,4,5};
        for(int j=0;j<6;j++) {
            const int p=order[j];
            // Pixel centres follow tracks.py. Tile edges extend half a pixel.
            auto box=[&](double x0,double x1,double y0,double y1,int uid,int color){
                auto line=new TPolyLine3D(5);
                for(int i=0;i<5;i++) line->SetPoint(i,z[j],
                    ((i==1||i==2)?x1:x0)*.0228-dx[j],
                    ((i==2||i==3)?y1:y0)*.0208-dy[j]);
                line->SetUniqueID(uid);
                line->SetLineColor(color);
                add(line);
            };
            box(-470.5,470.5,-447.5,447.5,100+p,15);
            for(int t=0;t<12;t++) {
                double x=157*(t%6)-470.5;
                box(x,x+156,t<6?3.5:-447.5,t<6?447.5:-3.5,
                    1000+12*p+t, count && !data[p][t]?800:18);
            }
        }
        for(int i=0;i<n;i++) {
            int id,w;
            double err,x,y;
            in>>id>>w>>err;
            auto hits=new TPolyMarker3D(6);
            hits->SetName(Form("%d %d %.2f",id,w,err));
            hits->SetMarkerStyle(20); hits->SetMarkerSize(.65); hits->SetMarkerColor(4);
            for(int j=0;j<6;j++) {
                in>>x>>y;
                hits->SetPoint(j,z[j],x,y);
            }
            auto fit=new TPolyLine3D(2);
            for(int j=0;j<2;j++) {
                in>>x>>y;
                fit->SetPoint(j,z[j*5],x,y);
            }
            fit->SetLineColor(38);
            add(fit); add(hits);
        }
        if(!in) throw std::runtime_error("Incomplete track snapshot");
        tf=count;
        canvas.Modified();
        if(prev) prev->cd();
        if(tf==9500) std::cout<<"JSROOT Tracks TF="<<tf<<" candidates="<<n<<std::endl;
    }
};
