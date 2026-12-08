// Bakes the world data the Godot project loads at startup (run: node tools/bake.js).
// Terrain generation is identical to the web version, so both games share one world.
// Outputs (in data/):
//   h.f32        terrain height per grid vertex (256x256 float32, metres, + is up)
//   color.rgba8  terrain colour per vertex (sRGB) + rockiness in alpha
//   noise.r8     256x256 tileable lattice for the small-scale relief (shared by CPU and GPU)
//   lakes.bin    the drainage tree: how basins nest, so lakes can drain and split cheaply
//   meta.json    trench vertex, total sea volume, hypsometry curve, initial lakes
const fs=require('fs'),path=require('path');
const OUT=path.join(__dirname,'..','data');
const clamp=(v,a,b)=>v<a?a:v>b?b:v,lerp=(a,b,t)=>a+(b-a)*t,smooth=t=>{t=clamp(t,0,1);return t*t*(3-2*t)};
let seed=1;const rnd=()=>{seed=(seed*1664525+1013904223)>>>0;return seed/4294967296};
const GN=256,CELL=24,NV=GN*GN,HALF=(GN-1)*CELL/2,WIDE=(GN-1)*CELL,A=CELL*CELL,MAXD_M=10935;
const SHORE_Z=60;// the island's south beach: EZ(d) is d metres in from it (EZ(44) is the waterline)
const EZ=d=>SHORE_Z-d,vX=v=>(v%GN)*CELL-HALF,vZ=v=>Math.floor(v/GN)*CELL-HALF;
const WRAP=(a,p)=>a-p*Math.round(a/p);// shortest signed difference on a loop of length p
function hash(x,y){let n=(Math.imul(x,374761393)+Math.imul(y,668265263)+1013)|0;n=Math.imul(n^(n>>>13),1274126177);return ((n^(n>>>16))>>>0)/4294967295}
// tileable value noise: lattice coordinates wrap at period P (so u,v in [0,1] tile when the frequency is a whole number)
function vnoiseT(x,y,P){const xi=Math.floor(x),yi=Math.floor(y),xf=x-xi,yf=y-yi,u=xf*xf*(3-2*xf),v=yf*yf*(3-2*yf);const m=a=>((a%P)+P)%P;
  return lerp(lerp(hash(m(xi),m(yi)),hash(m(xi+1),m(yi)),u),lerp(hash(m(xi),m(yi+1)),hash(m(xi+1),m(yi+1)),u),v)*2-1}
function vnoise(x,y){const xi=Math.floor(x),yi=Math.floor(y),xf=x-xi,yf=y-yi,u=xf*xf*(3-2*xf),v=yf*yf*(3-2*yf);return lerp(lerp(hash(xi,yi),hash(xi+1,yi),u),lerp(hash(xi,yi+1),hash(xi+1,yi+1),u),v)*2-1}
// fbm over u,v in [0,1] that tiles: base frequency F must be a whole number (offsets are whole numbers too)
function fbmT(u,v,F,ox=0,oy=0){let s=0,a=1,f=1;for(let o=0;o<4;o++){s+=vnoiseT(u*F*f+ox*f,v*F*f+oy*f,F*f)*a;a*=.5;f*=2;}return s/1.875}
function fbm(x,y){let s=0,a=1,f=1;for(let o=0;o<4;o++){s+=vnoise(x*f,y*f)*a;a*=.5;f*=2;}return s/1.875}
const h=new Float32Array(NV),depM=new Float32Array(NV);let TRENCH=0;
// ---- the island: a rounded rectangle whose flat south side is the old beach (the shack, the depot,
// the deck and the biggest depot all sit on it), with a wobbly north coast and a low hill inland
const ISL={x:25,z:150,bx:300,bz:134,rr:120};
function islandSD(x,z){// signed distance (m) outside the island's coast, on the looping world
  const dx=Math.abs(WRAP(x-ISL.x,WIDE)),dz=Math.abs(WRAP(z-ISL.z,WIDE));
  const qx=dx-ISL.bx+ISL.rr,qz=dz-ISL.bz+ISL.rr;
  let sd=Math.hypot(Math.max(qx,0),Math.max(qz,0))+Math.min(Math.max(qx,qz),0)-ISL.rr;
  // the coast wobbles everywhere except along the beach in front of the shack
  const south=WRAP(z-ISL.z,WIDE)<0&&dx<210;
  if(!south&&sd>-120&&sd<300)sd+=(fbmT((x+HALF)/WIDE,(z+HALF)/WIDE,96)*38)*smooth(1-Math.abs(sd)/300);
  return sd;
}
// ---- terrain: the sea floor as real sea floors go, by distance from the island's coast:
//   the shelf: a shallow, gently sloping plain whose width changes round the island, with drowned
//     shorelines (old beaches, now flat benches), sand waves, and patch reefs in the shallows
//   the shelf break, then the continental slope: steep in some places, gentle in others, with benches
//     where it has slumped, and submarine canyons cut down it (they meander, and not every sector has one)
//   the rise and the abyssal plain: elongated abyssal hills, with sediment ponds smoothing some of it flat
//   and further out: seamounts (some flat-topped guyots), a mid-ocean ridge, trenches
// everything tiles, so the world loops at its edges. Also bakes a rockiness map (bare rock vs sediment).
const rockX=new Float32Array(NV);
const terr=(q,w)=>{const fl=Math.floor(q),f=q-fl;return fl+smooth((f-.5+w)/(2*w))};// soft steps: flats with risers
(function gen(){
  seed=1335;
  const mounts=[];for(let k=0;k<44;k++)mounts.push({u:.07+rnd()*.86,v:.07+rnd()*.6,a:700+rnd()*2600,r:.028+rnd()*.03,flat:hash(k,71)<.4,top:.5+hash(k,72)*.25});// (flat/top from a hash: the mounts stay where they always were)
  const tr=(u,v,cu,cv,ang,len,wid,amp)=>{const dx=WRAP(u-cu,1),dy=WRAP(v-cv,1),c=Math.cos(ang),s=Math.sin(ang),al=dx*c+dy*s,ac=-dx*s+dy*c;return amp*Math.exp(-al*al/(2*len*len)-ac*ac/(2*wid*wid))};
  const NCAN=26,canOn=[];for(let k=0;k<NCAN;k++)canOn.push(hash(k,91)<.6?.6+hash(k,92)*.8:0);
  for(let j=0;j<GN;j++)for(let i=0;i<GN;i++){
    const u=i/(GN-1),v=j/(GN-1),x=u*WIDE-HALF,z=v*WIDE-HALF;
    const sd=islandSD(x,z),s=44+sd;let d,rk=0,slopeZone=0;
    if(s<0){// inland: dunes rising to a low grassy hill
      const inl=-s;d=-3.5-16*smooth(inl/160)-fbmT(u,v,180,3,5)*2.2*smooth(inl/40);}
    else if(s<40)d=lerp(-3.5,-.5,s/40);
    else if(s<60)d=lerp(-.5,2,(s-40)/20);
    else{
      const sh=s-60;
      // how wide the shelf is, how deep its edge, how long the slope: all vary round the island
      // (and the beach in front of the shack always gets a good wide shallows)
      const nearBeach=smooth((260-Math.hypot(WRAP(x-6,WIDE),Math.max(0,WRAP(z-EZ(44),WIDE)+0)))/260);
      const W=lerp(Math.max(240,520+420*fbmT(u,v,5,11,3)),600,nearBeach);
      const brk=125+45*fbmT(u,v,4,2,9);
      const L2=1750+650*fbmT(u,v,4,5,1);
      if(sh<W){// ---- the shelf
        const t=sh/W;
        d=2+(brk-2)*(.62*t+.38*t*t);
        const tm=smooth((fbmT(u,v,9,4,4)+.05)/.35);// drowned shorelines: flat benches at old sea levels
        if(tm>0){const lv=[18,40,70,105];let best=d,bd=1e9;for(const L of lv){const q=Math.abs(d-L);if(q<bd){bd=q;best=L}}d=lerp(d,lerp(d,best,smooth(1-bd/9)),tm*.85);}
        d+=fbmT(u,v,70,1,2)*2.5*smooth(sh/50);// sand waves
        // patch reefs: knolls of rock and coral in the warm shallows, in groups (some reaches are bare sand)
        const reefM=smooth((fbmT(u,v,11,8,8)+.02)/.28)*smooth((d-4)/4)*(1-smooth((d-42)/12));
        const knoll=Math.max(0,fbmT(u,v,120,3,7)*1.6-.12);
        d-=reefM*knoll*14;rk=Math.max(rk,reefM*smooth(knoll*3)*.85);
        // rocky outcrops poking through the sand here and there
        rk=Math.max(rk,smooth((fbmT(u,v,34,6,2)-.28)/.2)*.7*smooth(sh/80));
      }else{// ---- the slope, the rise and the plain
        const sl=sh-W,t=clamp(sl/L2,0,1);
        const bot=4250+350*fbmT(u,v,3,6,6);
        // the slope's shape varies: an even ramp in some places, steep in the middle and gentle at
        // either end in others (where it drops off hard), and a long gentle apron elsewhere
        const m=clamp(.5+.9*fbmT(u,v,5,1,8),0,1),ap=clamp(.5+.9*fbmT(u,v,4,3,3),0,1);
        const f=lerp(lerp(t,smooth(t),m),Math.pow(t,1.6),ap*.6);
        d=lerp(brk,bot,f);
        slopeZone=(1-smooth((t-.85)/.3))*smooth(sl/40);
        // slump benches: in some sectors the slope steps down in terraces of uneven height
        const bm=smooth((fbmT(u,v,6,9,1)+.05)/.3)*slopeZone;
        if(bm>0){const H=320+160*fbmT(u,v,8,2,2),q=d/H+fbmT(u,v,30,4,4)*.55;d=lerp(d,terr(q,.24)*H,bm*.8);rk=Math.max(rk,bm*.35);}
        // submarine canyons: meandering grooves cut down the slope, some sectors without
        const ang=Math.atan2(WRAP(z-ISL.z,WIDE),WRAP(x-ISL.x,WIDE));
        const ca=(ang/(2*Math.PI)+.5)*NCAN+fbmT(u,v,10,7,5)*.9;
        const ci=((Math.floor(ca+.5)%NCAN)+NCAN)%NCAN,cf=Math.abs(ca-Math.round(ca));
        const cw=.07+.05*smooth(t*2);// narrow at the head, wider lower down
        const groove=Math.pow(Math.max(0,1-cf/cw),1.6)*canOn[ci];
        const cdep=lerp(60,420,smooth(t*2.5))*(1-smooth((t-.75)/.35));
        const head=smooth((sl+120)/120);
        d+=groove*cdep*head;rk=Math.max(rk,groove*.6*(1-smooth((t-.6)/.4)));
        // rough rock on the upper slope, mud lower down
        rk=Math.max(rk,slopeZone*smooth((fbmT(u,v,25,5,5)+.1)/.3)*.5*(1-t));
        // the rise and plain: abyssal hills (elongated, like real ones, parallel to the ridge), sediment ponds
        const plain=smooth((sl-L2*.75)/500);
        if(plain>0){
          const hu=u*.55+v*.2,hv=v*.9-u*.35;// stretched
          const hills=(1-Math.abs(fbmT(hu-Math.floor(hu),hv-Math.floor(hv),18,3,1)))*2-1;
          const pond=smooth((fbmT(u,v,6,8,8)-.08)/.25);
          d+=plain*(hills*110*(1-pond*.85)+fbmT(u,v,60,2,2)*25*(1-pond));
        }
      }
    }
    // ---- rough ground everywhere below the shallows: warped ridges and knolls at the 100-250 m scale,
    // bigger the deeper it gets and patchy from region to region, so no shelf, slope or plain is a clean ramp
    if(s>=60){
      const rough=smooth((d-30)/80);
      if(rough>0){
        const wu=u+.018*fbmT(u,v,6,3,3),wv=v+.018*fbmT(u,v,6,8,1);
        const r1=1-Math.abs(fbmT(wu,wv,30,12,4)),r2=fbmT(wu,wv,64,13,9);
        const amp=lerp(6,120,smooth((d-150)/2500))*(.5+.5*smooth((fbmT(u,v,5,14,2)+.1)/.4));
        d+=rough*amp*(r1*r1*1.4-.45+r2*.5);
        rk=Math.max(rk,rough*smooth((r1-.78)/.18)*.5);
      }
    }
    // ---- the deep ocean's big features (they start where the slope ends)
    const sh2=s-60,deep=s<60?0:smooth((sh2-1700)/900);
    d+=deep*(fbmT(u,v,7)*300+fbmT(u,v,24,7,3)*80)+fbmT(u,v,40)*lerp(.4,6,smooth(Math.max(s,0)/900))*(s<60?1:.5);
    for(const m of mounts){const q=(WRAP(u-m.u,1)**2+WRAP(v-m.v,1)**2)/(2*m.r*m.r);if(q<9){let c=m.a*Math.exp(-q);if(m.flat){const tp=m.a*m.top;c=c<tp?c:tp+(c-tp)*.08;}// guyots: planed flat tops
      c*=1+.12*fbmT(u,v,50,m.u*10|0,m.v*10|0);d-=deep*c;if(q<3)rk=Math.max(rk,deep*(m.flat?.4:.7)*smooth(1-q/3));}}
    const rd=WRAP(u-(.52+.07*Math.sin(v*Math.PI*2*2)),1);d-=deep*1800*Math.exp(-rd*rd/.005);d+=deep*650*Math.exp(-rd*rd/(2*.01*.01));
    rk=Math.max(rk,deep*.6*Math.exp(-rd*rd/.002));
    const ad=Math.hypot(WRAP(u-.33,1),WRAP(v-.62,1));d=lerp(d,2300+fbmT(u,v,30,1,1)*40,smooth((.04-ad)/.013)*deep);
    d+=(tr(u,v,.22,.36,.6,.13,.016,3300)+tr(u,v,.8,.26,-.4,.16,.02,6600)+tr(u,v,.62,.18,1.1,.08,.014,2600))*smooth((s-500)/700);// (the trenches' far tails would sink the island)
    if(d<140){const xx=(140-d)/160;d=lerp(d,140-160*(1-Math.exp(-xx)),deep);}
    // the Titanic lies on a gentle stretch of plain about 3,800 m down
    const td=Math.hypot(WRAP(x+456,WIDE),WRAP(z-2328,WIDE));if(td<700){const tw=smooth((700-td)/250);d=lerp(d,3800+fbmT(u,v,40,9,9)*25,tw);rk*=1-tw;}
    // Atlantis: a broad level platform about 2,600 m down, west of the island, with a low hill (the acropolis)
    // in the middle; the game builds the city on it (scripts/atlantis.gd: G.ATLANTIS must match)
    const atd=Math.hypot(WRAP(x+1900,WIDE),WRAP(z+700,WIDE));if(atd<900){const aw=smooth((900-atd)/380);d=lerp(d,2600-45*smooth((170-atd)/120)+fbmT(u,v,40,3,3)*4,aw);rk*=1-aw;}
    depM[j*GN+i]=d;rockX[j*GN+i]=clamp(rk,0,1);
  }
  let mx=-1e9;for(let k=0;k<NV;k++)if(depM[k]>mx){mx=depM[k];TRENCH=k;}
  for(let k=0;k<NV;k++){if(depM[k]>6000)depM[k]=6000+(depM[k]-6000)*(MAXD_M-6000)/(mx-6000);h[k]=-depM[k];}
  // the pad the shack, deck and depot stand on (big enough for the largest depot)
  for(let k=0;k<NV;k++){if(h[k]<0)continue;const x=vX(k),z=vZ(k);const b=smooth((z-EZ(36))/6)*smooth((EZ(-40)-z)/10)*smooth((x+48)/8)*smooth((80-x)/8);if(b>0){h[k]=lerp(h[k],2.2,b);depM[k]=-h[k];}}
  // the far edges are the same place (the world loops): make the last row and column match the first
  for(let j=0;j<GN;j++){h[j*GN+GN-1]=h[j*GN];depM[j*GN+GN-1]=depM[j*GN];rockX[j*GN+GN-1]=rockX[j*GN];}
  for(let i=0;i<GN;i++){h[(GN-1)*GN+i]=h[i];depM[(GN-1)*GN+i]=depM[i];rockX[(GN-1)*GN+i]=rockX[i];}
})();
// ---- colours: depth tint, rock on steep ground, a little noise (as in the web version) ----
const CSTOPS=[[-300,[.5,.68,.36]],[-35,[.62,.72,.4]],[-8,[.93,.85,.63]],[0,[.95,.87,.66]],[200,[.88,.74,.5]],[1000,[.78,.6,.42]],[2500,[.64,.48,.38]],[4000,[.5,.4,.38]],[5000,[.42,.36,.42]],[6500,[.32,.28,.42]],[11000,[.16,.13,.28]]];
function depthColor(d){for(let k=1;k<CSTOPS.length;k++)if(d<=CSTOPS[k][0]){const [d0,c0]=CSTOPS[k-1],[d1,c1]=CSTOPS[k],t=clamp((d-d0)/(d1-d0),0,1);return c0.map((c,i)=>lerp(c,c1[i],t));}return CSTOPS[CSTOPS.length-1][1]}
const nrmY=new Float32Array(NV);{const nx=new Float64Array(NV),ny=new Float64Array(NV),nz=new Float64Array(NV);const P=k=>[vX(k),h[k],vZ(k)];
  const addF=(a,b,c)=>{const pa=P(a),pb=P(b),pc=P(c),e1=[pb[0]-pa[0],pb[1]-pa[1],pb[2]-pa[2]],e2=[pc[0]-pa[0],pc[1]-pa[1],pc[2]-pa[2]];const n=[e1[1]*e2[2]-e1[2]*e2[1],e1[2]*e2[0]-e1[0]*e2[2],e1[0]*e2[1]-e1[1]*e2[0]];for(const v of[a,b,c]){nx[v]+=n[0];ny[v]+=n[1];nz[v]+=n[2];}};
  for(let j=0;j<GN-1;j++)for(let i=0;i<GN-1;i++){const a=j*GN+i,b=a+1,c=a+GN,d=c+1;addF(a,c,b);addF(b,c,d);}
  for(let k=0;k<NV;k++){const l=Math.hypot(nx[k],ny[k],nz[k])||1;nrmY[k]=Math.abs(ny[k]/l);}}
const col=Buffer.alloc(NV*4);
for(let j=0;j<GN;j++)for(let i=0;i<GN;i++){const k=j*GN+i,d=depM[k],steep=1-nrmY[k];let c=depthColor(d);
  const band=.5+.5*Math.sin(d*.045+fbmT(i/(GN-1),j/(GN-1),61)*3),rock=[lerp(.5,.36,band)*(d>4000?.75:1),lerp(.42,.3,band)*(d>4000?.72:1),lerp(.36,.3,band)*(d>4000?.9:1)];
  const w=smooth((steep-.25)/.35);c=c.map((v,q)=>lerp(v,rock[q],w));
  const n=1+(hash(k,7)-.5)*.1+fbmT(i/(GN-1),j/(GN-1),306)*.06;
  const dx=(h[j*GN+Math.min(GN-1,i+1)]-h[j*GN+Math.max(0,i-1)])/(2*CELL),dz=(h[Math.min(GN-1,j+1)*GN+i]-h[Math.max(0,j-1)*GN+i])/(2*CELL),rk=Math.max(smooth((Math.hypot(dx,dz)-.25)/.5),h[k]<-2?rockX[k]:0);
  for(let q=0;q<3;q++)col[4*k+q]=Math.round(clamp(c[q]*n,0,1)*255);col[4*k+3]=Math.round(rk*255);}
// ---- tileable lattice for the fine relief ----
const noise=Buffer.alloc(256*256);for(let j=0;j<256;j++)for(let i=0;i<256;i++)noise[j*256+i]=Math.floor(hash(i+5000,j+9000)*255.999);
// ---- hypsometry: what fraction of the sea is left at each level (drives the sea-level curve) ----
const HYP=512;let V0=0;const hs=[];for(let k=0;k<NV;k++)if(h[k]<0){V0+=-h[k]*A;hs.push(h[k]);}hs.sort((a,b)=>a-b);
const pre=new Float64Array(hs.length+1);for(let i=0;i<hs.length;i++)pre[i+1]=pre[i]+hs[i];
const hypF=[];for(let q=0;q<HYP;q++){const y=-q/(HYP-1)*MAXD_M;let lo=0,hi=hs.length;while(lo<hi){const m=(lo+hi)>>1;if(hs[m]<y)lo=m+1;else hi=m;}const rem=(lo*y-pre[lo])*A;hypF.push(1-rem/V0);}
// ---- drainage tree (merge tree): add vertices from lowest to highest; basins merge at saddles ----
const order=Array.from({length:NV},(_,k)=>k).sort((a,b)=>h[a]-h[b]||a-b);
const uf=new Int32Array(NV).fill(-1),top=new Int32Array(NV).fill(-1),cellNode=new Int32Array(NV).fill(-1);
const find=a=>{while(uf[a]!==a){uf[a]=uf[uf[a]];a=uf[a];}return a};
const nodes=[];// {parent,mergeH,children:[],own:[]}
const done=new Uint8Array(NV);const initialTops=new Set();let passedZero=false;
const snapshot=()=>{for(let k=0;k<NV;k++)if(done[k])initialTops.add(top[find(k)]);};
for(const c of order){
  if(!passedZero&&h[c]>=0){passedZero=true;snapshot();}
  const i=c%GN,roots=new Set();
  const jj=Math.floor(c/GN);// neighbours wrap round the edges (column/row GN-1 is the same place as 0)
  for(const nb of[i>0?c-1:c+GN-2,i<GN-1?c+1:c-GN+2,jj>0?c-GN:c+(GN-2)*GN,jj<GN-1?c+GN:c-(GN-2)*GN])if(nb>=0&&nb<NV&&done[nb])roots.add(find(nb));
  uf[c]=c;done[c]=1;
  if(roots.size===0){const id=nodes.length;nodes.push({parent:-1,mergeH:h[c],children:[],own:[c]});top[c]=id;cellNode[c]=id;}
  else if(roots.size===1){const r=[...roots][0];uf[c]=r;const id=top[r];nodes[id].own.push(c);cellNode[c]=id;}
  else{const id=nodes.length,kids=[...roots].map(r=>top[r]);nodes.push({parent:-1,mergeH:h[c],children:kids,own:[c]});for(const k of kids)nodes[k].parent=id;let r0=null;for(const r of roots){if(r0===null)r0=r;else uf[r]=r0;}uf[c]=r0;top[r0]=id;cellNode[c]=id;}
}
if(!passedZero)snapshot();
// depth-first order: each node's subtree is one contiguous run (children first, then its own vertices, lowest first)
const N=nodes.length,subLo=new Int32Array(N),subHi=new Int32Array(N),ownLo=new Int32Array(N),dfs=new Int32Array(NV);let pos=0;
const roots=nodes.map((n,i)=>i).filter(i=>nodes[i].parent<0);
for(const rt of roots){const st=[[rt,0]];while(st.length){const fr=st[st.length-1],nd=nodes[fr[0]];if(fr[1]===0)subLo[fr[0]]=pos;if(fr[1]<nd.children.length){st.push([nd.children[fr[1]++],0]);continue;}ownLo[fr[0]]=pos;for(const c of nd.own)dfs[pos++]=c;subHi[fr[0]]=pos;st.pop();}}
const hD=new Float32Array(NV),preD=new Float64Array(NV+1);for(let p=0;p<NV;p++){hD[p]=h[dfs[p]];preD[p+1]=preD[p]+hD[p];}
// initial lakes: basins below sea level, at level 0, big enough to count
const init=[...initialTops].filter(id=>{let cnt=ownLo[id]-subLo[id],sum=preD[ownLo[id]]-preD[subLo[id]];for(let p=ownLo[id];p<subHi[id]&&hD[p]<0;p++){cnt++;sum+=hD[p];}return (cnt*0-sum)*A>=A*.3;});
// ---- small textures (same recipes as the web version's canvases) ----
// water ripple normal map (256², RGBA)
const nmap=Buffer.alloc(256*256*4);{const S=256;const ht=(i,j)=>{let v=0;for(let o=1;o<=4;o++){const f=o*2;v+=Math.sin((i*f*6.283)/S+o*1.7)*Math.cos((j*f*6.283)/S+o*2.3)/o+vnoise(i/16*o,j/16*o)/o*.6;}return v};
  for(let j=0;j<S;j++)for(let i=0;i<S;i++){const dx=ht((i+1)%S,j)-ht((i-1+S)%S,j),dy=ht(i,(j+1)%S)-ht(i,(j-1+S)%S),p=4*(j*S+i);nmap[p]=Math.round(clamp(128-dx*40,0,255));nmap[p+1]=Math.round(clamp(128-dy*40,0,255));nmap[p+2]=255;nmap[p+3]=255;}}
// tileable foam noise (128², grey)
const foam=Buffer.alloc(128*128);{const S=128,P=16;const hT=(i,j)=>hash(((i%P)+P)%P,((j%P)+P)%P),vt=(u,v)=>{const i=Math.floor(u),j=Math.floor(v),a=u-i,b=v-j,fa=a*a*(3-2*a),fb=b*b*(3-2*b);return lerp(lerp(hT(i,j),hT(i+1,j),fa),lerp(hT(i,j+1),hT(i+1,j+1),fa),fb)};
  for(let j=0;j<S;j++)for(let i=0;i<S;i++){const u=i/S*P,v=j/S*P;const n=vt(u,v)*.55+vt(u*2,v*2)*.3+vt(u*4,v*4)*.15;foam[j*S+i]=Math.floor(n*255);}}
// footprint (64×128 alpha): a rounded sole with tread gaps
const foot=Buffer.alloc(64*128);for(let y=0;y<128;y++)for(let x=0;x<64;x++){const px=x+.5,py=y+.5;const qx=Math.max(Math.abs(px-32)-26+16,0),qy=Math.max(Math.abs(py-64)-60+16,0);let a=Math.hypot(qx,qy)<=16?1:0;
  for(let i=0;i<6;i++)if(px>=12&&px<52&&py>=14+i*18&&py<21+i*18)a=0;foot[y*64+x]=a*255;}
// ---- write ----
fs.mkdirSync(OUT,{recursive:true});
fs.writeFileSync(path.join(OUT,'h.f32'),Buffer.from(h.buffer));
fs.writeFileSync(path.join(OUT,'color.rgba8'),col);
fs.writeFileSync(path.join(OUT,'noise.r8'),noise);
fs.writeFileSync(path.join(OUT,'water_n.rgba8'),nmap);fs.writeFileSync(path.join(OUT,'foam.r8'),foam);fs.writeFileSync(path.join(OUT,'foot.r8'),foot);
const parent=Int32Array.from(nodes.map(n=>n.parent)),mergeH=Float64Array.from(nodes.map(n=>n.mergeH));
const parts=[Buffer.from(Int32Array.from([N,NV]).buffer),Buffer.from(parent.buffer),Buffer.from(mergeH.buffer),Buffer.from(subLo.buffer),Buffer.from(subHi.buffer),Buffer.from(ownLo.buffer),Buffer.from(dfs.buffer),Buffer.from(cellNode.buffer),Buffer.from(preD.buffer)];
fs.writeFileSync(path.join(OUT,'lakes.bin'),Buffer.concat(parts));
fs.writeFileSync(path.join(OUT,'meta.json'),JSON.stringify({trench:TRENCH,V0,hypF,initialLakes:init},null,0));
console.log('nodes',N,'roots',roots.length,'initial lakes',init.length,'V0',V0.toExponential(3),'trench',TRENCH,h[TRENCH]);
