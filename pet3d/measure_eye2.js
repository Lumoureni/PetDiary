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
// sRGB -> linear
const lin=c=>{c/=255;return c<=0.04045?c/12.92:Math.pow((c+0.055)/1.055,2.4);};
const V=[];
for(let i=0;i<n;i++){
 const x=b.readFloatLE(poff+i*pstride),y=-b.readFloatLE(poff+i*pstride+8),z=b.readFloatLE(poff+i*pstride+4);
 if(z<0.18||y<0.57||y>0.76||x<-0.22||x>0.16)continue;
 const u=b.readFloatLE(uoff+i*ustride),v=b.readFloatLE(uoff+i*ustride+4);
 const [r,g,bl]=tex(u,v);
 const R=lin(r),G=lin(g),B=lin(bl);
 const lum=0.2126*R+0.7152*G+0.0722*B;
 const green=G>R*1.08&&G>B*1.08&&G>0.03;
 const dark=lum<0.035;
 V.push({x,y,z,r,g,bl,lum,green,dark});
}
const eye=V.filter(p=>p.green||p.dark);
console.log('verts in head-front',V.length,'eye-like',eye.length);
// 按 x 聚类（k=2，初始中心 -0.11 / 0.03）
let cA=-0.105,cB=0.035;
for(let it=0;it<12;it++){
 const A=eye.filter(p=>Math.abs(p.x-cA)<Math.abs(p.x-cB)),B=eye.filter(p=>Math.abs(p.x-cA)>=Math.abs(p.x-cB));
 cA=A.reduce((s,p)=>s+p.x,0)/A.length;cB=B.reduce((s,p)=>s+p.x,0)/B.length;
}
function rep(a,name){
 let x0=9,x1=-9,y0=9,y1=-9,z0=9,z1=-9,sx=0,sy=0,sz=0;
 a.forEach(p=>{x0=Math.min(x0,p.x);x1=Math.max(x1,p.x);y0=Math.min(y0,p.y);y1=Math.max(y1,p.y);z0=Math.min(z0,p.z);z1=Math.max(z1,p.z);sx+=p.x;sy+=p.y;sz+=p.z;});
 const cx=sx/a.length,cy=sy/a.length;
 let vx=0,vy=0,cxy=0;a.forEach(p=>{vx+=(p.x-cx)**2;vy+=(p.y-cy)**2;cxy+=(p.x-cx)*(p.y-cy);});
 vx/=a.length;vy/=a.length;cxy/=a.length;
 // 特征分解求主轴
 const th=0.5*Math.atan2(2*cxy,vx-vy);
 const c=Math.cos(th),s=Math.sin(th);
 let a1=0,a2=0;a.forEach(p=>{const dx=p.x-cx,dy=p.y-cy;const u=dx*c+dy*s,v=-dx*s+dy*c;a1+=u*u;a2+=v*v;});
 a1=Math.sqrt(a1/a.length);a2=Math.sqrt(a2/a.length);
 console.log(name,'n',a.length);
 console.log('  bbox x',x0.toFixed(4),x1.toFixed(4),'y',y0.toFixed(4),y1.toFixed(4),'z',z0.toFixed(4),z1.toFixed(4));
 console.log('  centroid',cx.toFixed(4),cy.toFixed(4),'z',(sz/a.length).toFixed(4));
 console.log('  bbox center',((x0+x1)/2).toFixed(4),((y0+y1)/2).toFixed(4),'half',((x1-x0)/2).toFixed(4),((y1-y0)/2).toFixed(4));
 console.log('  pca angle(deg)',(th*180/Math.PI).toFixed(1),'sigma',a1.toFixed(4),a2.toFixed(4));
 // 分位数
 const xs=a.map(p=>p.x).sort((p,q)=>p-q),ys=a.map(p=>p.y).sort((p,q)=>p-q);
 const q=(arr,f)=>arr[Math.min(arr.length-1,Math.floor(arr.length*f))];
 console.log('  x p2/p98',q(xs,0.02).toFixed(4),q(xs,0.98).toFixed(4),'y p2/p98',q(ys,0.02).toFixed(4),q(ys,0.98).toFixed(4));
 const g=a.filter(p=>p.green);
 if(g.length){let gx0=9,gx1=-9,gy0=9,gy1=-9,sx2=0,sy2=0;g.forEach(p=>{gx0=Math.min(gx0,p.x);gx1=Math.max(gx1,p.x);gy0=Math.min(gy0,p.y);gy1=Math.max(gy1,p.y);sx2+=p.x;sy2+=p.y;});
  console.log('  green n',g.length,'bbox',gx0.toFixed(4),gy0.toFixed(4),gx1.toFixed(4),gy1.toFixed(4),'center',(sx2/g.length).toFixed(4),(sy2/g.length).toFixed(4));}
}
const A=eye.filter(p=>Math.abs(p.x-cA)<Math.abs(p.x-cB)),B=eye.filter(p=>Math.abs(p.x-cA)>=Math.abs(p.x-cB));
rep(A,'LEFT');rep(B,'RIGHT');
// 眼眶外圈毛发色（紧邻眼睛一圈）
for(const [nm,cx,cy] of [['LEFT',cA,0.657],['RIGHT',cB,0.655]]){
 const ring=V.filter(p=>{const d=Math.hypot((p.x-cx)/0.075,(p.y-cy)/0.062);return d>1.05&&d<1.6&&!p.dark&&!p.green;});
 if(ring.length){let r=0,g=0,bl=0;ring.forEach(p=>{r+=p.r;g+=p.g;bl+=p.bl;});
  console.log(nm,'ring fur sRGB',(r/ring.length).toFixed(1),(g/ring.length).toFixed(1),(bl/ring.length).toFixed(1),'n',ring.length);}
 const up=V.filter(p=>Math.abs(p.x-cx)<0.05&&p.y>cy+0.05&&p.y<cy+0.085&&!p.dark&&!p.green);
 if(up.length){let r=0,g=0,bl=0;up.forEach(p=>{r+=p.r;g+=p.g;bl+=p.bl;});console.log(nm,'above sRGB',(r/up.length).toFixed(1),(g/up.length).toFixed(1),(bl/up.length).toFixed(1),'n',up.length);}
 const dn=V.filter(p=>Math.abs(p.x-cx)<0.05&&p.y<cy-0.05&&p.y>cy-0.085&&!p.dark&&!p.green);
 if(dn.length){let r=0,g=0,bl=0;dn.forEach(p=>{r+=p.r;g+=p.g;bl+=p.bl;});console.log(nm,'below sRGB',(r/dn.length).toFixed(1),(g/dn.length).toFixed(1),(bl/dn.length).toFixed(1),'n',dn.length);}
}
