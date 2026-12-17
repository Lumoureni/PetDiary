const {readPNG,writePNG}=require('./dump_tex.js');
const fs=require('fs');
const [,,src,dst,x0,y0,cw,chh,scale]=process.argv;
const im=readPNG(fs.readFileSync(src));
const s=parseInt(scale||'2',10);
const X=parseInt(x0,10),Y=parseInt(y0,10),W=parseInt(cw,10),H=parseInt(chh,10);
const out=Buffer.alloc(W*s*H*s*4);
for(let y=0;y<H*s;y++)for(let x=0;x<W*s;x++){
 const sx=X+Math.floor(x/s),sy=Y+Math.floor(y/s);
 const si=(sy*im.w+sx)*im.ch,di=(y*W*s+x)*4;
 out[di]=im.data[si];out[di+1]=im.data[si+1];out[di+2]=im.data[si+2];out[di+3]=255;}
writePNG(dst,W*s,H*s,out);
console.log('ok',dst,W*s+'x'+H*s);
