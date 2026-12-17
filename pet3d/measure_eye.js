const fs=require('fs'),zlib=require('zlib');
const b=fs.readFileSync('adult/model_lite.glb');
const jsonLen=b.readUInt32LE(12);
const j=JSON.parse(b.slice(20,20+jsonLen).toString('utf8'));
const binStart=20+jsonLen+8;
const pr=j.meshes[0].primitives[0];
function readPNG(buf){let o=8,idat=[],w,h,bd,ct;while(o<buf.length){const len=buf.readUInt32BE(o),type=buf.slice(o+4,o+8).toString();
 if(type==='IHDR'){w=buf.readUInt32BE(o+8);h=buf.readUInt32BE(o+12);bd=buf[o+16];ct=buf[o+17];}
 if(type==='IDAT')idat.push(buf.slice(o+8,o+8+len));if(type==='IEND')break;o+=12+len;}
const raw=zlib.inflateSync(Buffer.concat(idat));const ch=({0:1,2:3,3:1,4:2,6:4})[ct];const bpp=ch*(bd/8);const stride=w*bpp;
const out=Buffer.alloc(w*h*ch);let prev=Buffer.alloc(stride);
for(let y=0;y<h;y++){const ft=raw[y*(stride+1)];const line=Buffer.from(raw.slice(y*(stride+1)+1,(y+1)*(stride+1)));
 for(let x=0;x<stride;x++){const a=x>=bpp?line[x-bpp]:0,bb=prev[x],c=x>=bpp?prev[x-bpp]:0;let v=line[x];
  if(ft===1)v+=a;else if(ft===2)v+=bb;else if(ft===3)v+=(a+bb)>>1;else if(ft===4){const pp=a+bb-c,pa=Math.abs(pp-a),pb=Math.abs(pp-bb),pc=Math.abs(pp-c);v+=(pa<=pb&&pa<=pc)?a:(pb<=pc?bb:c);}
  line[x]=v&255;}
 line.copy(out,y*stride);prev=line;}
return {w,h,ch,data:out};}
const img=j.images[j.textures[1].source];
const bv=j.bufferViews[img.bufferView];
const im=readPNG(b.slice(binStart+(bv.byteOffset||0),binStart+(bv.byteOffset||0)+bv.byteLength));
const ua=j.accessors[pr.attributes.TEXCOORD_0],ubv=j.bufferViews[ua.bufferView];
const uoff=binStart+(ubv.byteOffset||0)+(ua.byteOffset||0),ustride=ubv.byteStride||8,n=ua.count;
const pa=j.accessors[pr.attributes.POSITION],pbv=j.bufferViews[pa.bufferView];
const poff=binStart+(pbv.byteOffset||0)+(pa.byteOffset||0),pstride=pbv.byteStride||12;
function tex(u,v){const x=Math.min(im.w-1,Math.max(0,Math.round(u*im.w))),y=Math.min(im.h-1,Math.max(0,Math.round(v*im.h)));const i=(y*im.w+x)*im.ch;return [im.data[i],im.data[i+1],im.data[i+2]];}
const pts=[];
for(let i=0;i<n;i++){
 const x=b.readFloatLE(poff+i*pstride),y=-b.readFloatLE(poff+i*pstride+8),z=b.readFloatLE(poff+i*pstride+4);
 if(z<0.15) continue;                 // 只要正面
 if(y<0.58||y>0.74) continue;
 if(x<-0.20||x>0.13) continue;
 const u=b.readFloatLE(uoff+i*ustride),v=b.readFloatLE(uoff+i*ustride+4);
 pts.push([x,y,z,u,v]);
}
console.log('candidates',pts.length);
// 分类：绿瞳 / 深色眼线 / 毛发
let green=[],dark=[],fur=[];
for(const p of pts){const [r,g,bl]=tex(p[3],p[4]);
 if(g>r+15&&g>bl+15&&g>55){green.push(p);}
 else if(r<95&&g<85&&bl<80){dark.push(p);}
 else fur.push(p);}
console.log('green',green.length,'dark',dark.length,'fur',fur.length);
function stat(a,name){if(!a.length){console.log(name,'none');return;}
 let x0=9,x1=-9,y0=9,y1=-9,sx=0,sy=0,sz=0;a.forEach(p=>{x0=Math.min(x0,p[0]);x1=Math.max(x1,p[0]);y0=Math.min(y0,p[1]);y1=Math.max(y1,p[1]);sx+=p[0];sy+=p[1];sz+=p[2];});
 console.log(name,'n',a.length,'x',x0.toFixed(4),x1.toFixed(4),'y',y0.toFixed(4),y1.toFixed(4),'center',(sx/a.length).toFixed(4),(sy/a.length).toFixed(4),'zavg',(sz/a.length).toFixed(4));}
stat(green,'green');stat(dark,'dark');
// 按 x 分左右
for(const [nm,lo,hi] of [['LEFT',-0.20,-0.03],['RIGHT',-0.03,0.13]]){
 const g=green.filter(p=>p[0]>=lo&&p[0]<hi), d=dark.filter(p=>p[0]>=lo&&p[0]<hi);
 stat(g,nm+' green'); stat(d,nm+' dark');
 const all=g.concat(d);
 if(all.length){let x0=9,x1=-9,y0=9,y1=-9;all.forEach(p=>{x0=Math.min(x0,p[0]);x1=Math.max(x1,p[0]);y0=Math.min(y0,p[1]);y1=Math.max(y1,p[1]);});
  console.log(nm,'EYE SOCKET bbox x',x0.toFixed(4),x1.toFixed(4),'y',y0.toFixed(4),y1.toFixed(4),'center',((x0+x1)/2).toFixed(4),((y0+y1)/2).toFixed(4),'rx',((x1-x0)/2).toFixed(4),'ry',((y1-y0)/2).toFixed(4));}
}
// 眼眶周围毛发平均色（环形采样，避开眼窝）
let sr=0,sg=0,sb=0,c=0;
for(const p of fur){if(Math.abs(p[0]+0.11)<0.09&&Math.abs(p[1]-0.655)<0.07)continue;if(Math.abs(p[0]-0.028)<0.09&&Math.abs(p[1]-0.659)<0.07)continue;
 const [r,g,bl]=tex(p[3],p[4]);sr+=r;sg+=g;sb+=bl;c++;}
console.log('surrounding fur avg',(sr/c).toFixed(1),(sg/c).toFixed(1),(sb/c).toFixed(1),'n',c);
// 上眼睑区域毛发色（眼睛上方）
for(const [nm,cx,cy] of [['L',-0.110,0.700],['R',0.028,0.703]]){
 let r2=0,g2=0,b2=0,c2=0;
 for(const p of fur){if(Math.abs(p[0]-cx)<0.035&&p[1]>cy-0.012&&p[1]<cy+0.012){const [r,g,bl]=tex(p[3],p[4]);r2+=r;g2+=g;b2+=bl;c2++;}}
 console.log('above '+nm,'color',(r2/c2).toFixed(1),(g2/c2).toFixed(1),(b2/c2).toFixed(1),'n',c2);
 // 眼睛下方
 r2=0;g2=0;b2=0;c2=0;
 for(const p of fur){if(Math.abs(p[0]-cx)<0.035&&p[1]>cy-0.085&&p[1]<cy-0.065){const [r,g,bl]=tex(p[3],p[4]);r2+=r;g2+=g;b2+=bl;c2++;}}
 console.log('below '+nm,'color',(r2/c2).toFixed(1),(g2/c2).toFixed(1),(b2/c2).toFixed(1),'n',c2);
}
