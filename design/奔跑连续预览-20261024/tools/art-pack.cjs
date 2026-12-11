const fs=require('fs');
const path=require('path');
const {createCanvas,loadImage}=require(path.resolve(__dirname,'../../../_tools/node_modules/@napi-rs/canvas'));
const root=path.resolve(__dirname,'..');
const assets=process.argv[3]?path.resolve(process.argv[3]):path.join(root,'assets');
const input=process.argv[2];
(async()=>{
 fs.mkdirSync(path.join(assets,'frames'),{recursive:true});
 fs.copyFileSync(input,path.join(assets,'source-clean.png'));
 const src=await loadImage(input);
 const rawCanvas=createCanvas(src.width,src.height),rc=rawCanvas.getContext('2d');rc.drawImage(src,0,0);
 const raw=rc.getImageData(0,0,src.width,src.height),W=src.width,H=src.height,N=W*H,labels=new Int32Array(N),queue=new Int32Array(N),components=[];let label=0;
 for(let p=0;p<N;p++)if(!labels[p]&&raw.data[p*4+3]>8){let tail=1,head=0;queue[0]=p;labels[p]=++label;let count=0,sumX=0,sumY=0;while(head<tail){let q=queue[head++];count++;sumX+=q%W;sumY+=Math.floor(q/W);for(const nn of [q-1,q+1,q-W,q+W])if(nn>=0&&nn<N&&!labels[nn]&&raw.data[nn*4+3]>8&&Math.abs(nn%W-q%W)<=1){labels[nn]=label;queue[tail++]=nn;}}if(count>10000)components.push({label,count,x:sumX/count,y:sumY/count});}
 components.sort((l,r)=>Math.floor(l.y/(H/2))-Math.floor(r.y/(H/2))||l.x-r.x);if(components.length!==8)throw Error('Expected 8 complete characters, got '+components.length);
 const owner=new Uint8Array(N),ids=new Map(components.map((c,i)=>[c.label,i+1]));let tail=0,head=0;for(let p=0;p<N;p++)if(ids.has(labels[p])){owner[p]=ids.get(labels[p]);queue[tail++]=p;}while(head<tail){let q=queue[head++];for(const nn of [q-1,q+1,q-W,q+W])if(nn>=0&&nn<N&&!owner[nn]&&Math.abs(nn%W-q%W)<=1){owner[nn]=owner[q];queue[tail++]=nn;}}
 const atlas=createCanvas(2048,1024),ac=atlas.getContext('2d');
 const sheet=createCanvas(2048,1120),sc=sheet.getContext('2d');
 const report=[];
 const xs=[0,443,884,1328,1774],ys=[0,443,887];
 for(let n=0;n<8;n++){
  const col=n%4,row=Math.floor(n/4),sx=xs[col],sy=ys[row],sw=xs[col+1]-sx,sh=ys[row+1]-sy;
  const c=createCanvas(512,512),ctx=c.getContext('2d');
  // Uniform 1:1 source scale. Fixed slot placement, never fit individual bounds.
  const whole=createCanvas(W,H),wc=whole.getContext('2d'),d=wc.createImageData(W,H);for(let p=0;p<N;p++)if(owner[p]===n+1)d.data.set(raw.data.subarray(p*4,p*4+4),p*4);wc.putImageData(d,0,0);
  ctx.drawImage(whole,34-sx,46-sy);
  const rgba=ctx.getImageData(0,0,512,512).data;
  let box=[512,512,-1,-1],zero=0,partial=0,opaque=0,border=0;
  for(let y=0;y<512;y++)for(let x=0;x<512;x++){
   const a=rgba[(y*512+x)*4+3];
   if(a===0)zero++;else if(a<255)partial++;else opaque++;
   if(a>8){box=[Math.min(box[0],x),Math.min(box[1],y),Math.max(box[2],x),Math.max(box[3],y)];if(x===0||y===0||x===511||y===511)border++;}
  }
  const file=`frames/run-${String(n+1).padStart(2,'0')}.png`;
  fs.writeFileSync(path.join(assets,file),c.toBuffer('image/png'));
  ac.drawImage(c,col*512,row*512);
  const ox=col*512,oy=row*560;
  sc.fillStyle=n%2?'#e3e6e8':'#243040';sc.fillRect(ox,oy,512,560);
  sc.strokeStyle=n%2?'#c6cbd1':'#3e4b5b';
  for(let k=0;k<512;k+=32){sc.beginPath();sc.moveTo(ox+k,oy);sc.lineTo(ox+k,oy+512);sc.stroke();sc.beginPath();sc.moveTo(ox,oy+k);sc.lineTo(ox+512,oy+k);sc.stroke();}
  sc.drawImage(c,ox,oy);sc.strokeStyle='#53a89d';sc.beginPath();sc.moveTo(ox,oy+460);sc.lineTo(ox+512,oy+460);sc.stroke();
  sc.fillStyle=n%2?'#17212b':'#fff';sc.font='22px sans-serif';sc.fillText(`${String(n+1).padStart(2,'0')} / 80 ms`,ox+20,oy+540);
  report.push({frame:n+1,file,sourceRect:[sx,sy,sw,sh],translation:[34,46],scale:1,extraction:'whole connected character; fixed slot origin; nearest-owner alpha',boundsAlphaGt8:box,transparentPixels:zero,partialPixels:partial,opaquePixels:opaque,borderPixelsAlphaGt8:border});
 }
 fs.writeFileSync(path.join(assets,'run-atlas.png'),atlas.toBuffer('image/png'));
 fs.writeFileSync(path.join(assets,'contact-sheet.png'),sheet.toBuffer('image/png'));
 const manifest={width:512,height:512,columns:4,rows:2,fps:12.5,loopMs:640,loop:true,groundY:460,anchor:{x:256,y:460},scale:1,rootMotion:'in-place',atlas:'run-atlas.png',frames:report.map(x=>({file:x.file,durationMs:80})),note:'Fixed source-slot placement; intentional vertical motion retained; no limb assembly or individual fit-to-bounds scaling.'};
 fs.writeFileSync(path.join(assets,'run.json'),JSON.stringify(manifest,null,2));
 fs.writeFileSync(path.join(assets,'art-check.json'),JSON.stringify({source:{width:src.width,height:src.height,path:input},groundY:460,anchor:manifest.anchor,frames:report},null,2));
 console.log(JSON.stringify(report));
})();
