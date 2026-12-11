const fs=require('fs'),path=require('path');
const {createCanvas,loadImage}=require(path.resolve(__dirname,'../../../_tools/node_modules/@napi-rs/canvas'));
const a=path.resolve(__dirname,'../assets'),out=path.join(a,'v2');
(async()=>{
 fs.mkdirSync(path.join(out,'frames'),{recursive:true});
 const pair=await loadImage(path.join(out,'source-03-04.png'));
 const single=await loadImage(path.join(out,'source-05-complete.png'));
 const strip=await loadImage(path.join(out,'source-05-08-candidate.png'));
 // Identify the four complete connected characters before slicing. Sword tips
 // cross nominal equal columns; assigning whole components prevents clipped tips.
 const rawCanvas=createCanvas(strip.width,strip.height),rc=rawCanvas.getContext('2d');rc.drawImage(strip,0,0);
 const raw=rc.getImageData(0,0,strip.width,strip.height),W=strip.width,H=strip.height,N=W*H;
 const labels=new Int32Array(N),queue=new Int32Array(N),components=[];let label=0;
 for(let p=0;p<N;p++)if(!labels[p]&&raw.data[p*4+3]>8){let tail=1,head=0;queue[0]=p;labels[p]=++label;let count=0,sumX=0;
  while(head<tail){let q=queue[head++];count++;sumX+=q%W;for(const nn of [q-1,q+1,q-W,q+W])if(nn>=0&&nn<N&&!labels[nn]&&raw.data[nn*4+3]>8&&Math.abs(nn%W-q%W)<=1){labels[nn]=label;queue[tail++]=nn;}}
  if(count>10000)components.push({label,count,x:sumX/count});
 }
 components.sort((l,r)=>l.x-r.x);if(components.length!==4)throw new Error('Expected 4 complete character components, got '+components.length);
 const owner=new Uint8Array(N);let tail=0,head=0;const ids=new Map(components.map((c,i)=>[c.label,i+1]));for(let p=0;p<N;p++)if(ids.has(labels[p])){owner[p]=ids.get(labels[p]);queue[tail++]=p;}
 while(head<tail){let q=queue[head++];for(const nn of [q-1,q+1,q-W,q+W])if(nn>=0&&nn<N&&!owner[nn]&&Math.abs(nn%W-q%W)<=1){owner[nn]=owner[q];queue[tail++]=nn;}}
 const isolated=[];for(let i=0;i<4;i++){let c=createCanvas(W,H),cx=c.getContext('2d'),d=cx.createImageData(W,H);for(let p=0;p<N;p++)if(owner[p]===i+1)d.data.set(raw.data.subarray(p*4,p*4+4),p*4);cx.putImageData(d,0,0);isolated.push(c);}
 const atlas=createCanvas(2048,1024),sheet=createCanvas(2048,1120),ac=atlas.getContext('2d'),sc=sheet.getContext('2d');
 const records=[];
 for(let n=1;n<=8;n++){
  const c=createCanvas(512,512),x=c.getContext('2d');let provenance;
  if(n<=2){x.drawImage(await loadImage(path.join(a,'before-v1/frames',`run-0${n}.png`)),0,0);provenance={source:`before-v1/frames/run-0${n}.png`,scale:1,translation:[0,0]};}
  else if(n<=4){const sw=pair.width/2,s=512/pair.height;x.drawImage(pair,(n-3)*sw,0,sw,pair.height,0,0,sw*s,512);provenance={source:'source-03-04.png',sourceRect:[(n-3)*sw,0,sw,pair.height],scale:s,translation:[0,0]};}
  else if(n===5){const s=512/single.width;x.drawImage(single,0,0,single.width,single.height,0,0,512,single.height*s);provenance={source:'source-05-complete.png',scale:s,translation:[0,0]};}
  else {const sw=strip.width/4,s=.75,dx=39,dy=-5;x.drawImage(isolated[n-5],dx-(n-5)*sw*s,dy,strip.width*s,strip.height*s);provenance={source:'source-05-08-candidate.png',component:n-4,commonSlotOrigin:(n-5)*sw,scale:s,translation:[dx,dy],extraction:'whole connected character, nearest-owner alpha preservation'};}
  const d=x.getImageData(0,0,512,512).data;let box=[512,512,-1,-1],border=0,zero=0;
  for(let y=0;y<512;y++)for(let xx=0;xx<512;xx++){const alpha=d[(y*512+xx)*4+3];if(!alpha)zero++;if(alpha>8){box=[Math.min(box[0],xx),Math.min(box[1],y),Math.max(box[2],xx),Math.max(box[3],y)];if(xx===0||y===0||xx===511||y===511)border++;}}
  const file=`frames/run-0${n}.png`;fs.writeFileSync(path.join(out,file),c.toBuffer('image/png'));
  const ox=((n-1)%4)*512,oy=Math.floor((n-1)/4)*512;ac.drawImage(c,ox,oy);
  const sy=Math.floor((n-1)/4)*560;sc.fillStyle=n%2?'#243040':'#e3e6e8';sc.fillRect(ox,sy,512,560);sc.drawImage(c,ox,sy);sc.strokeStyle='#53a89d';sc.beginPath();sc.moveTo(ox,sy+460);sc.lineTo(ox+512,sy+460);sc.stroke();sc.fillStyle=n%2?'#fff':'#17212b';sc.font='22px sans-serif';sc.fillText(`0${n} / v2 candidate`,ox+20,sy+540);
  records.push({frame:n,file,...provenance,boundsAlphaGt8:box,borderPixelsAlphaGt8:border,transparentPixels:zero});
 }
 fs.writeFileSync(path.join(out,'run-atlas.png'),atlas.toBuffer('image/png'));fs.writeFileSync(path.join(out,'contact-sheet.png'),sheet.toBuffer('image/png'));
 fs.writeFileSync(path.join(out,'run.json'),JSON.stringify({width:512,height:512,columns:4,rows:2,fps:12.5,loopMs:640,loop:true,groundY:460,anchor:{x:256,y:460},atlas:'run-atlas.png',status:'candidate-not-approved',frames:records.map(r=>({file:r.file,durationMs:80}))},null,2));
 fs.writeFileSync(path.join(out,'art-check.json'),JSON.stringify(records,null,2));console.log(JSON.stringify(records));
})();
