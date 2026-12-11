const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const {createCanvas,loadImage}=require(path.resolve(__dirname,'../../../_tools/node_modules/@napi-rs/canvas'));
const base=path.resolve(__dirname,'..');
const sha=f=>crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex');
(async()=>{
 const manifest=JSON.parse(fs.readFileSync(path.join(base,'assets/run.json'),'utf8'));
 const frames=[];
 for(const f of manifest.frames){
  const p=path.join(base,'assets',f.file),im=await loadImage(p),c=createCanvas(im.width,im.height),x=c.getContext('2d');x.drawImage(im,0,0);
  const d=x.getImageData(0,0,im.width,im.height).data;
  const box=[im.width,im.height,-1,-1];let edge=0;
  for(let y=0;y<im.height;y++)for(let z=0;z<im.width;z++)if(d[(y*im.width+z)*4+3]>8){box[0]=Math.min(box[0],z);box[1]=Math.min(box[1],y);box[2]=Math.max(box[2],z);box[3]=Math.max(box[3],y);if(!y||!z||y===im.height-1||z===im.width-1)edge++;}
  frames.push({file:f.file,width:im.width,height:im.height,durationMs:f.durationMs,sha256:sha(p),alphaGt8BoundsInclusive:box,edgePixelsAlphaGt8:edge});
 }
 const p=path.join(base,'exports/browser-validation.json'),b=JSON.parse(fs.readFileSync(p,'utf8')),h=b.originalTenLoops.history;
 const evidence={task:'RUN-TACHI-QA-01',reviewer:'player-experience',date:new Date().toISOString(),frames,sourceHashes:['preview.js','style.css','index.html','assets/run.json','assets/source-clean.png'].map(f=>({file:f,sha256:sha(path.join(base,f))})),technicalRecord:{file:'exports/browser-validation.json',sha256:sha(p),producer:'tachi_run_preview',independentlyInspected:true,executedByReviewer:false,loops:b.originalTenLoops.loops,historyCount:h.length,historyIsSequential:h.every((v,i)=>v.frame===i%8+1),boundaryCount:h.filter((v,i)=>i&&h[i-1].frame===8&&v.frame===1).length,halfSpeed:b.halfSpeed,pauseStable:b.pauseStable,step8to1:b.step8to1},limitations:'Pixel bounds prove containment only. Screenshot/static sequence review is not uninterrupted video observation or real player testing.'};
 fs.writeFileSync(path.join(__dirname,'independent-evidence.json'),JSON.stringify(evidence,null,2));console.log(JSON.stringify(evidence));
})().catch(e=>{console.error(e);process.exitCode=1});
