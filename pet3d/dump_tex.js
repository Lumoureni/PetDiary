const fs=require('fs'),zlib=require('zlib');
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
function writePNG(file,w,h,rgba){
 const stride=w*4;const raw=Buffer.alloc((stride+1)*h);
 for(let y=0;y<h;y++){raw[y*(stride+1)]=0;rgba.copy(raw,y*(stride+1)+1,y*stride,(y+1)*stride);}
 const idat=zlib.deflateSync(raw,{level:6});
 const crcT=[];for(let n=0;n<256;n++){let c=n;for(let k=0;k<8;k++)c=c&1?0xEDB88320^(c>>>1):c>>>1;crcT[n]=c>>>0;}
 const crc=b=>{let c=0xFFFFFFFF;for(let i=0;i<b.length;i++)c=crcT[(c^b[i])&255]^(c>>>8);return (c^0xFFFFFFFF)>>>0;};
 const chunk=(t,d)=>{const len=Buffer.alloc(4);len.writeUInt32BE(d.length);const td=Buffer.concat([Buffer.from(t),d]);const cr=Buffer.alloc(4);cr.writeUInt32BE(crc(td));return Buffer.concat([len,td,cr]);};
 const ihdr=Buffer.alloc(13);ihdr.writeUInt32BE(w,0);ihdr.writeUInt32BE(h,4);ihdr[8]=8;ihdr[9]=6;
 fs.writeFileSync(file,Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',ihdr),chunk('IDAT',idat),chunk('IEND',Buffer.alloc(0))]));
}
module.exports={readPNG,writePNG};
if(require.main===module){
 const b=fs.readFileSync('adult/model_lite.glb');
 const jsonLen=b.readUInt32LE(12);const j=JSON.parse(b.slice(20,20+jsonLen).toString('utf8'));const binStart=20+jsonLen+8;
 console.log('textures',JSON.stringify(j.textures));
 console.log('images',JSON.stringify(j.images));
 const img=j.images[j.textures[1].source];const bv=j.bufferViews[img.bufferView];
 const im=readPNG(b.slice(binStart+(bv.byteOffset||0),binStart+(bv.byteOffset||0)+bv.byteLength));
 console.log('basecolor',im.w,im.h,'ch',im.ch);
 // find green
 const g=[];
 for(let y=0;y<im.h;y++)for(let x=0;x<im.w;x++){const i=(y*im.w+x)*im.ch;const r=im.data[i],gg=im.data[i+1],bb=im.data[i+2];
  if(gg>r+15&&gg>bb+15&&gg>55)g.push([x,y]);}
 console.log('green px',g.length);
 // cluster by x gaps
 g.sort((p,q)=>p[0]-q[0]);
 const cl=[];let cur=[g[0]];
 for(let i=1;i<g.length;i++){if(g[i][0]-cur[cur.length-1][0]>20){cl.push(cur);cur=[];}cur.push(g[i]);}
 cl.push(cur);
 cl.forEach((c,k)=>{let x0=1e9,x1=-1,y0=1e9,y1=-1;c.forEach(([x,y])=>{x0=Math.min(x0,x);x1=Math.max(x1,x);y0=Math.min(y0,y);y1=Math.max(y1,y);});
  console.log('cluster',k,'n',c.length,'bbox',x0,y0,x1,y1);});
 // 导出眼睛附近的裁剪放大图
 const c0=cl[0];let X0=1e9,X1=-1,Y0=1e9,Y1=-1;cl.forEach(c=>c.forEach(([x,y])=>{X0=Math.min(X0,x);X1=Math.max(X1,x);Y0=Math.min(Y0,y);Y1=Math.max(Y1,y);}));
 const pad=Math.round((X1-X0)*0.9);
 const cx0=Math.max(0,X0-pad),cx1=Math.min(im.w-1,X1+pad),cy0=Math.max(0,Y0-pad),cy1=Math.min(im.h-1,Y1+pad);
 const cw=cx1-cx0+1,chh=cy1-cy0+1;
 const out=Buffer.alloc(cw*chh*4);
 for(let y=0;y<chh;y++)for(let x=0;x<cw;x++){const si=((cy0+y)*im.w+(cx0+x))*im.ch,di=(y*cw+x)*4;
  out[di]=im.data[si];out[di+1]=im.data[si+1];out[di+2]=im.data[si+2];out[di+3]=255;}
 writePNG('shots/tex_eye_crop.png',cw,chh,out);
 console.log('crop',cx0,cy0,cw,chh,'->shots/tex_eye_crop.png');
 // 同时导出整张贴图的缩小版
 const S=512;const small=Buffer.alloc(S*S*4);
 for(let y=0;y<S;y++)for(let x=0;x<S;x++){const si=((Math.floor(y*im.h/S))*im.w+Math.floor(x*im.w/S))*im.ch,di=(y*S+x)*4;
  small[di]=im.data[si];small[di+1]=im.data[si+1];small[di+2]=im.data[si+2];small[di+3]=255;}
 writePNG('shots/tex_small.png',S,S,small);
}
