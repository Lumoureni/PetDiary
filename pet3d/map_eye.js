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
// x in [-0.20,0.14], y in [0.52,0.76]
const X0=-0.20,X1=0.14,Y0=0.52,Y1=0.76,W=68,H=30;
const g=Array.from({length:H},()=>new Array(W).fill(' '));
const cells=Array.from({length:H},()=>Array.from({length:W},()=>({g:0,d:0,f:0})));
for(let i=0;i<n;i++){
 const x=b.readFloatLE(poff+i*pstride),y=-b.readFloatLE(poff+i*pstride+8),z=b.readFloatLE(poff+i*pstride+4);
 if(z<0.20||x<X0||x>X1||y<Y0||y>Y1)continue;
 const [r,gg,bb]=tex(b.readFloatLE(uoff+i*ustride),b.readFloatLE(uoff+i*ustride+4));
 const R=lin(r),G=lin(gg),B=lin(bb);const lum=0.2126*R+0.7152*G+0.0722*B;
 const c=Math.min(W-1,Math.floor((x-X0)/(X1-X0)*W)),rr=Math.min(H-1,Math.floor((Y1-y)/(Y1-Y0)*H));
 if(G>R*1.08&&G>B*1.08&&G>0.03)cells[rr][c].g++;
 else if(lum<0.035)cells[rr][c].d++;
 else cells[rr][c].f++;
}
for(let r=0;r<H;r++){
 let line='';
 for(let c=0;c<W;c++){const k=cells[r][c];
  if(k.g>0)line+='G';else if(k.d>=3)line+='#';else if(k.d>0)line+='+';else if(k.f>0)line+='.';else line+=' ';
 }
 console.log((Y1-r*(Y1-Y0)/H).toFixed(3)+' '+line);
}
console.log('        x from '+X0+' to '+X1+'   G=green iris  #=dark(>=3)  +=dark  .=fur');
