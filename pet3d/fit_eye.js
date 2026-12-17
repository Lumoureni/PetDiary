const {readPNG}=require('./dump_tex.js');
const fs=require('fs');
const b=fs.readFileSync('adult/model_lite.glb');
const jsonLen=b.readUInt32LE(12);const j=JSON.parse(b.slice(20,20+jsonLen).toString('utf8'));const binStart=20+jsonLen+8;
const pr=j.meshes[0].primitives[0];
const img=j.images[j.textures[1].source];const bv=j.bufferViews[img.bufferView];
const im=readPNG(b.slice(binStart+(bv.byteOffset||0),binStart+(bv.byteOffset||0)+bv.byteLength));
const ua=j.accessors[pr.attributes.TEXCOORD_0],ubv=j.bufferViews[ua.bufferView];
const uoff=binStart+(ubv.byteOffset||0)+(ua.byteOffset||0),ustride=ubv.byteStride||8,n=ua.count;
const pa=j.accessors[pr.attributes.POSITION],pbv=j.bufferViews[pa.bufferView];
const poff=binStart+(pbv.byteOffset||0)+(pa.byteOffset||0),pstride=pbv.byteStride||12;
function tex(u,v){const x=Math.min(im.w-1,Math.max(0,Math.round(u*im.w))),y=Math.min(im.h-1,Math.max(0,Math.round(v*im.h)));const i=(y*im.w+x)*im.ch;return [im.data[i],im.data[i+1],im.data[i+2]];}
const lin=c=>{c/=255;return c<=0.04045?c/12.92:Math.pow((c+0.055)/1.055,2.4);};
const P=[];
for(let i=0;i<n;i++){
 const x=b.readFloatLE(poff+i*pstride),y=-b.readFloatLE(poff+i*pstride+8),z=b.readFloatLE(poff+i*pstride+4);
 if(z<0.25||y<0.630||y>0.705||x<-0.16||x>0.11)continue;
 const [r,gg,bb]=tex(b.readFloatLE(uoff+i*ustride),b.readFloatLE(uoff+i*ustride+4));
 const R=lin(r),G=lin(gg),B=lin(bb);const lum=0.2126*R+0.7152*G+0.0722*B;
 const green=G>R*1.08&&G>B*1.08&&G>0.03, dark=lum<0.035;
 if(green||dark)P.push({x,y,z,green,dark,r,gg,bb});
}
console.log('eye verts',P.length);
// 2D 聚类：连通分量（网格 0.012）
const cell=new Map();const key=p=>Math.round(p.x/0.012)+','+Math.round(p.y/0.012);
P.forEach(p=>{const k=key(p);if(!cell.has(k))cell.set(k,[]);cell.get(k).push(p);});
const seen=new Set();const comps=[];
for(const k of cell.keys()){
 if(seen.has(k))continue;
 const stack=[k];const comp=[];seen.add(k);
 while(stack.length){const c=stack.pop();const arr=cell.get(c)||[];comp.push(...arr);
  const [cx,cy]=c.split(',').map(Number);
  for(let dx=-1;dx<=1;dx++)for(let dy=-1;dy<=1;dy++){const k2=(cx+dx)+','+(cy+dy);if(!seen.has(k2)&&cell.has(k2)){seen.add(k2);stack.push(k2);}}}
 comps.push(comp);
}
comps.sort((a,b)=>b.length-a.length);
comps.slice(0,4).forEach((c,i)=>{
 let x0=9,x1=-9,y0=9,y1=-9,z0=9,z1=-9,sx=0,sy=0,sz=0,ng=0;
 c.forEach(p=>{x0=Math.min(x0,p.x);x1=Math.max(x1,p.x);y0=Math.min(y0,p.y);y1=Math.max(y1,p.y);z0=Math.min(z0,p.z);z1=Math.max(z1,p.z);sx+=p.x;sy+=p.y;sz+=p.z;if(p.green)ng++;});
 const cx=(x0+x1)/2,cy=(y0+y1)/2;
 let vx=0,vy=0,cxy=0;c.forEach(p=>{vx+=(p.x-cx)**2;vy+=(p.y-cy)**2;cxy+=(p.x-cx)*(p.y-cy);});vx/=c.length;vy/=c.length;cxy/=c.length;
 const th=0.5*Math.atan2(2*cxy,vx-vy);const co=Math.cos(th),si=Math.sin(th);
 let a1=0,a2=0;c.forEach(p=>{const dx=p.x-cx,dy=p.y-cy;const u=dx*co+dy*si,v=-dx*si+dy*co;a1+=u*u;a2+=v*v;});
 a1=Math.sqrt(a1/c.length);a2=Math.sqrt(a2/c.length);
 console.log('comp',i,'n',c.length,'green',ng);
 console.log('   bbox x',x0.toFixed(4),x1.toFixed(4),'y',y0.toFixed(4),y1.toFixed(4),'z',z0.toFixed(4),z1.toFixed(4));
 console.log('   center',cx.toFixed(4),cy.toFixed(4),'half',((x1-x0)/2).toFixed(4),((y1-y0)/2).toFixed(4));
 console.log('   pca angle',(th*180/Math.PI).toFixed(1),'sigma',a1.toFixed(4),a2.toFixed(4));
});
// 眼眶外圈毛色（紧邻眼睛一圈，环形）
for(const [nm,cx,cy,rx,ry] of [['LEFT',-0.092,0.668,0.034,0.029],['RIGHT',0.042,0.668,0.039,0.029]]){
 const ring=P.filter(p=>false);
 // 用全量顶点取环形毛色
 const all=[];
 for(let i=0;i<n;i++){
  const x=b.readFloatLE(poff+i*pstride),y=-b.readFloatLE(poff+i*pstride+8),z=b.readFloatLE(poff+i*pstride+4);
  if(z<0.25)continue;
  const d=Math.hypot((x-cx)/rx,(y-cy)/ry);
  if(d<1.15||d>1.7)continue;
  const [r,gg,bb]=tex(b.readFloatLE(uoff+i*ustride),b.readFloatLE(uoff+i*ustride+4));
  const R=lin(r),G=lin(gg),B=lin(bb);const lum=0.2126*R+0.7152*G+0.0722*B;
  if(lum<0.035)continue; if(G>R*1.08&&G>B*1.08)continue;
  all.push([r,gg,bb]);
 }
 if(all.length){let r=0,g=0,bl=0;all.forEach(p=>{r+=p[0];g+=p[1];bl+=p[2];});
  console.log(nm,'ring fur sRGB',(r/all.length).toFixed(1),(g/all.length).toFixed(1),(bl/all.length).toFixed(1),'n',all.length);}
}
