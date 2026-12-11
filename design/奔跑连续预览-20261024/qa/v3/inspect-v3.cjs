const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const base=path.resolve(__dirname,'../..');
const {createCanvas,loadImage}=require(path.resolve(base,'../../_tools/node_modules/@napi-rs/canvas'));
const hash=b=>crypto.createHash('sha256').update(b).digest('hex');
(async()=>{
 const manifestBytes=fs.readFileSync(path.join(base,'assets/run.json')),m=JSON.parse(manifestBytes);
 const served=await (await fetch('http://127.0.0.1:52014/assets/run.json')).json();
 if(m.revision!=='run-tachi-v3'||JSON.stringify(m)!==JSON.stringify(served))throw Error('Selected HTTP revision mismatch');
 const frames=[];
 for(const f of m.frames){
  const file=path.join(base,'assets',f.file),bytes=fs.readFileSync(file),im=await loadImage(file),c=createCanvas(im.width,im.height),ctx=c.getContext('2d');ctx.drawImage(im,0,0);
  const d=ctx.getImageData(0,0,im.width,im.height).data,box=[im.width,im.height,-1,-1];let edge=0;
  for(let y=0;y<im.height;y++)for(let x=0;x<im.width;x++)if(d[(y*im.width+x)*4+3]>8){box[0]=Math.min(box[0],x);box[1]=Math.min(box[1],y);box[2]=Math.max(box[2],x);box[3]=Math.max(box[3],y);if(!x||!y||x===im.width-1||y===im.height-1)edge++;}
  const http=Buffer.from(await (await fetch('http://127.0.0.1:52014/assets/'+f.file)).arrayBuffer());
  if(hash(http)!==hash(bytes))throw Error('HTTP frame mismatch');
  frames.push({file:f.file,width:im.width,height:im.height,durationMs:f.durationMs,sha256:hash(bytes),httpHashMatches:true,alphaGt8BoundsInclusive:box,edgePixelsAlphaGt8:edge});
 }
 const b=JSON.parse(fs.readFileSync(path.join(base,'exports/browser-validation.json'))),h=b.originalTenLoops.history;
 if(b.originalTenLoops.revision!==m.revision)throw Error('Technical evidence revision mismatch');
 const r={task:'RUN-TACHI-QA-01-v3',reviewer:'player-experience',date:new Date().toISOString(),revision:m.revision,manifestSha256:hash(manifestBytes),servedManifestMatches:true,frames,technicalRecord:{executedBy:'tachi_run_preview',reviewerReadAndChecked:true,revision:b.originalTenLoops.revision,loops:b.originalTenLoops.loops,historyCount:h.length,allFramesSequential:h.every((x,i)=>x.frame===i%8+1),boundaryCount:h.filter((x,i)=>i&&h[i-1].frame===8&&x.frame===1).length,halfSpeed:b.halfSpeed,pauseStable:b.pauseStable,step8to1:b.step8to1,consoleErrors:b.consoleErrors,failedRequests:b.failedRequests},exports:['奔跑循环-原速.gif','奔跑循环-半速.gif','完整八帧联系表.png'].map(f=>({file:'exports/'+f,sha256:hash(fs.readFileSync(path.join(base,'exports',f)))})),limitations:'Static screenshots and a contact sheet visually reviewed. Ten loops were executed by technical lead and verified from logs, not uninterrupted video watched by reviewer.'};
 fs.writeFileSync(path.join(__dirname,'independent-evidence-v3.json'),JSON.stringify(r,null,2));console.log(JSON.stringify(r));
})().catch(e=>{console.error(e);process.exitCode=1});
