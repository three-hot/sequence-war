const fs=require('fs'),path=require('path');
const {createCanvas,loadImage}=require(path.resolve(__dirname,'../../../_tools/node_modules/@napi-rs/canvas'));
const a=path.resolve(__dirname,'../assets'),src=path.join(a,'v3'),out=path.join(a,'v3-grounded');
const specs=[
 {frame:1,contact:[367,452],roi:[330,465,410,470],dy:8,foot:'right-near stance sole'},
 {frame:2,contact:[279,460],roi:[200,330,410,470],dy:0,foot:'right-near support sole'},
 {frame:3,contact:[139,459],roi:[85,170,410,470],dy:1,foot:'right-near rear toe push-off'},
 {frame:4,contact:null,dy:5,foot:'airborne',neighbors:[3,5],basis:'(1+9)/2=5; preserve airborne height'},
 {frame:5,contact:[373,451],roi:[330,470,410,470],dy:9,foot:'left-far stance sole'},
 {frame:6,contact:[289,453],roi:[200,330,410,470],dy:7,foot:'left-far support sole'},
 {frame:7,contact:[177,454],roi:[100,180,410,470],dy:6,foot:'left-far rear toe push-off'},
 {frame:8,contact:null,dy:7,foot:'airborne',neighbors:[7,1],basis:'(6+8)/2=7; preserve airborne height'}
];
(async()=>{
 fs.mkdirSync(path.join(out,'frames'),{recursive:true});fs.mkdirSync(path.join(out,'before-v3raw/frames'),{recursive:true});
 const atlas=createCanvas(2048,1024),ac=atlas.getContext('2d'),sheet=createCanvas(2048,1120),sc=sheet.getContext('2d'),records=[];
 for(const spec of specs){const n=spec.frame,file=`run-${String(n).padStart(2,'0')}.png`,original=path.join(src,'frames',file);fs.copyFileSync(original,path.join(out,'before-v3raw/frames',file));
  const i=await loadImage(original),rawCanvas=createCanvas(512,512),rc=rawCanvas.getContext('2d');rc.drawImage(i,0,0);const raw=rc.getImageData(0,0,512,512);
  const c=createCanvas(512,512),cx=c.getContext('2d'),d=cx.createImageData(512,512);let lostPixels=0;
  for(let y=0;y<512;y++){const yy=y+spec.dy;if(yy<0||yy>=512){for(let x=0;x<512;x++)if(raw.data[(y*512+x)*4+3])lostPixels++;}else d.data.set(raw.data.subarray(y*512*4,(y+1)*512*4),yy*512*4);}
  if(lostPixels)throw Error('Vertical shift clips nontransparent pixels in frame '+n);cx.putImageData(d,0,0);fs.writeFileSync(path.join(out,'frames',file),c.toBuffer('image/png'));
  let beforeMax=-1,afterMax=-1;for(let y=0;y<512;y++)for(let x=0;x<512;x++){if(raw.data[(y*512+x)*4+3]>=128)beforeMax=Math.max(beforeMax,y);if(d.data[(y*512+x)*4+3]>=128)afterMax=Math.max(afterMax,y);}
  const contactAfter=spec.contact?[spec.contact[0],spec.contact[1]+spec.dy]:null;
  if(contactAfter&&contactAfter[1]!==460)throw Error('Invalid sole alignment '+n);
  const record={...spec,dx:0,scale:1,groundY:460,alphaThreshold:128,contactAfter,lostPixels,beforeSoleOrLowestY:beforeMax,afterSoleOrLowestY:afterMax,airGapPx:spec.contact?0:460-afterMax,basis:spec.basis||'User-authorized foot ROI; lowest alpha>=128 pixel in sole/toe region; dy=460-contact.y'};records.push(record);
  const ox=((n-1)%4)*512,oy=Math.floor((n-1)/4)*512;ac.drawImage(c,ox,oy);const sy=Math.floor((n-1)/4)*560;sc.fillStyle=n%2?'#243040':'#e3e6e8';sc.fillRect(ox,sy,512,560);sc.drawImage(c,ox,sy);sc.strokeStyle='#39a995';sc.beginPath();sc.moveTo(ox,sy+460);sc.lineTo(ox+512,sy+460);sc.stroke();sc.fillStyle=n%2?'#fff':'#17212b';sc.font='20px sans-serif';sc.fillText(`${String(n).padStart(2,'0')}  dy +${spec.dy}  ${spec.contact?'contact 460':'air gap '+record.airGapPx}`,ox+14,sy+540);
 }
 fs.writeFileSync(path.join(out,'run-atlas.png'),atlas.toBuffer('image/png'));fs.writeFileSync(path.join(out,'contact-sheet.png'),sheet.toBuffer('image/png'));
 const manifest=JSON.parse(fs.readFileSync(path.join(src,'run.json'),'utf8'));manifest.revision='run-tachi-v3-grounded';manifest.note='Whole character integer vertical translation only; explicit stance sole/toe contacts, airborne offsets interpolated; raw v3 retained.';fs.writeFileSync(path.join(out,'run.json'),JSON.stringify(manifest,null,2));
 fs.writeFileSync(path.join(out,'offsets-contact.json'),JSON.stringify({revision:manifest.revision,groundY:460,source:'../v3/frames/',sourceUnchanged:true,frames:records},null,2));
 const selected={...manifest,atlas:'v3-grounded/run-atlas.png',frames:manifest.frames.map((f,i)=>({...f,file:`v3-grounded/frames/run-${String(i+1).padStart(2,'0')}.png`}))};fs.writeFileSync(path.join(a,'run.json'),JSON.stringify(selected,null,2));
 console.log(JSON.stringify(records));
})();
