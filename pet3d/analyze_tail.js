const fs=require('fs');
const b=fs.readFileSync('adult/model.glb');
const jsonLen=b.readUInt32LE(12);
const j=JSON.parse(b.slice(20,20+jsonLen).toString('utf8'));
const binStart=20+jsonLen+8;
const pr=j.meshes[0].primitives[0];
function acc(idx){const a=j.accessors[idx],bv=j.bufferViews[a.bufferView];
 const off=binStart+(bv.byteOffset||0)+(a.byteOffset||0),stride=bv.byteStride||(a.type==='VEC3'?12:a.type==='VEC2'?8:2);
 const n=a.count;const out=new Float32Array(n*3);
 for(let i=0;i<n;i++){out[i*3]=b.readFloatLE(off+i*stride);out[i*3+1]=b.readFloatLE(off+i*stride+4);out[i*3+2]=b.readFloatLE(off+i*stride+8);}
 return {out,n};}
const P=acc(pr.attributes.POSITION);const n=P.n;
const W=new Float32Array(n*3);
for(let i=0;i<n;i++){W[i*3]=P.out[i*3];W[i*3+1]=-P.out[i*3+2];W[i*3+2]=P.out[i*3+1];}
const ia=j.accessors[pr.indices],ibv=j.bufferViews[ia.bufferView];
const ioff=binStart+(ibv.byteOffset||0)+(ia.byteOffset||0);
const I=new Uint32Array(ia.count);
for(let i=0;i<ia.count;i++)I[i]=b.readUInt32LE(ioff+i*4);
// adjacency
const deg=new Uint32Array(n);
for(let i=0;i<I.length;i+=3){const a=I[i],c=I[i+1],d=I[i+2];deg[a]+=2;deg[c]+=2;deg[d]+=2;}
const start=new Uint32Array(n+1);for(let i=0;i<n;i++)start[i+1]=start[i]+deg[i];
const adj=new Uint32Array(start[n]);const fill=new Uint32Array(n);
for(let i=0;i<I.length;i+=3){const t=[I[i],I[i+1],I[i+2]];
 for(let k=0;k<3;k++){const a=t[k],c=t[(k+1)%3];adj[start[a]+fill[a]++]=c;adj[start[c]+fill[c]++]=a;}}
function nearest(tx,ty,tz){let best=-1,bd=1e9;for(let i=0;i<n;i++){const dx=W[i*3]-tx,dy=W[i*3+1]-ty,dz=W[i*3+2]-tz;const d=dx*dx+dy*dy+dz*dz;if(d<bd){bd=d;best=i;}}return best;}
function dijkstra(seed){const dist=new Float32Array(n).fill(1e9);dist[seed]=0;
 const heap=[[0,seed]];const push=(d,v)=>{heap.push([d,v]);let i=heap.length-1;while(i>0){const p=(i-1)>>1;if(heap[p][0]<=heap[i][0])break;[heap[p],heap[i]]=[heap[i],heap[p]];i=p;}};
 const pop=()=>{const top=heap[0];const last=heap.pop();if(heap.length){heap[0]=last;let i=0;for(;;){let l=2*i+1,r=l+1,m=i;if(l<heap.length&&heap[l][0]<heap[m][0])m=l;if(r<heap.length&&heap[r][0]<heap[m][0])m=r;if(m===i)break;[heap[m],heap[i]]=[heap[i],heap[m]];i=m;}}return top;};
 while(heap.length){const [d,v]=pop();if(d>dist[v])continue;
  for(let k=start[v];k<start[v+1];k++){const u=adj[k];const dx=W[u*3]-W[v*3],dy=W[u*3+1]-W[v*3+1],dz=W[u*3+2]-W[v*3+2];const nd=d+Math.sqrt(dx*dx+dy*dy+dz*dz);if(nd<dist[u]){dist[u]=nd;push(nd,u);}}}
 return dist;}
// seeds: tail tip candidates at front-right
const seeds=[[0.33,0.05,0.03],[0.34,0.06,-0.05],[0.32,0.05,0.06]];
seeds.forEach((s,si)=>{const v=nearest(...s);console.log('seed',si,s,'vertex',v,[W[v*3],W[v*3+1],W[v*3+2]].map(x=>x.toFixed(3)).join(','));
 const D=dijkstra(v);
 // histogram
 const h=new Array(20).fill(0);for(let i=0;i<n;i++){if(D[i]<2)h[Math.min(19,Math.floor(D[i]/0.05))]++;}
 console.log(' dist hist(0.05 bins):',h.join(' '));
 const Wd=64,Hd=22;
 const g=Array.from({length:Hd},()=>new Array(Wd).fill(-1));
 for(let i=0;i<n;i++){const x=W[i*3],y=W[i*3+1];if(y>0.45)continue;
  const c=Math.min(Wd-1,Math.max(0,Math.floor((x+0.31)/0.68*(Wd-1))));
  const r=Math.min(Hd-1,Math.max(0,Math.floor((0.45-y)/0.45*(Hd-1))));
  const d=D[i];if(d<1.2){const dg=Math.min(9,Math.floor(d/0.12*10));if(dg>g[r][c])g[r][c]=dg;}}
 console.log(' FRONT geodesic(0.12 per digit, cap 1.2) y<0.45');
 for(let r=0;r<Hd;r++)console.log((0.45-r*0.45/(Hd-1)).toFixed(2).padStart(6)+' '+g[r].map(c=>c<0?' ':String(c)).join(''));
 const g2=Array.from({length:Hd},()=>new Array(Wd).fill(-1));
 for(let i=0;i<n;i++){const x=W[i*3],y=W[i*3+1],z=W[i*3+2];if(y>0.45)continue;
  const c=Math.min(Wd-1,Math.max(0,Math.floor((x+0.31)/0.68*(Wd-1))));
  const r=Math.min(Hd-1,Math.max(0,Math.floor((0.38-z)/0.92*(Hd-1))));
  const d=D[i];if(d<1.2){const dg=Math.min(9,Math.floor(d/0.12*10));if(dg>g2[r][c])g2[r][c]=dg;}}
 console.log(' TOP geodesic (front at top)');
 for(let r=0;r<Hd;r++)console.log((0.38-r*0.92/(Hd-1)).toFixed(2).padStart(6)+' '+g2[r].map(c=>c<0?' ':String(c)).join(''));
});
// eye surface
for(const ex of [-0.110,0.064]){let bz=-9,bi=-1;for(let i=0;i<n;i++){const dx=W[i*3]-ex,dy=W[i*3+1]-0.639;if(dx*dx+dy*dy<0.0004&&W[i*3+2]>bz){bz=W[i*3+2];bi=i;}}
 console.log('eye x',ex,'surface z',bz.toFixed(3),'v',bi);}
