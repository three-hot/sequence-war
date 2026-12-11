const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto'),cp=require('node:child_process'),assert=require('node:assert/strict');
const root=path.resolve(__dirname,'..'),rt=JSON.parse(fs.readFileSync('E:/Environment/media-runtime/runtime.json','utf8'));
const reference='C:/Users/Administrator/AppData/Local/Temp/codex-clipboard-99365375-c307-4389-9f0c-cc1ea26a9fd8.png';
const hash=p=>crypto.createHash('sha256').update(fs.readFileSync(p)).digest('hex');
function ff(args){return cp.execFileSync(rt.ffmpeg,['-hide_banner','-loglevel','error',...args],{maxBuffer:40*1024*1024});}
const video=path.join(root,'exports/细长太刀-奔跑连续演示.mp4'),m=JSON.parse(fs.readFileSync(path.join(root,'assets/run.json'),'utf8'));
assert.equal(hash(reference),hash(path.join(root,'assets/reference-approved.png')),'Reference must be current user attachment');
assert(!String(m.revision).includes('v3'),'Not the previous v3 source');assert.equal(m.frames.length,8);assert(m.frames.every(f=>f.durationMs===80));
const probe=JSON.parse(cp.execFileSync(rt.ffprobe,['-v','error','-count_frames','-show_streams','-show_format','-of','json',video],{encoding:'utf8'})),v=probe.streams.find(s=>s.codec_type==='video');
assert.equal(v.codec_name,'h264');assert.equal(v.pix_fmt,'yuv420p');assert.equal(v.width,1280);assert.equal(v.height,720);assert.equal(v.r_frame_rate,'50/1');assert.equal(v.avg_frame_rate,'50/1');assert.equal(Number(v.nb_read_frames),512);assert(Math.abs(Number(probe.format.duration)-10.24)<0.001);
ff(['-xerror','-i',video,'-f','null','-']);
const rgb=ff(['-i',video,'-vf','scale=128:72:flags=area,format=rgb24','-f','rawvideo','pipe:1']),size=128*72*3;
assert.equal(rgb.length,size*512);
const targets=m.frames.map((f,i)=>ff(['-i',path.join(root,'exports/render-frames',`frame-${String(i+1).padStart(2,'0')}.png`),'-vf','scale=128:72:flags=area,format=rgb24','-frames:v','1','-f','rawvideo','pipe:1']));
const classification=[];
for(let n=0;n<512;n++){
 const frame=rgb.subarray(n*size,(n+1)*size),scores=targets.map((t,i)=>{let sum=0;for(let j=0;j<size;j++)sum+=Math.abs(frame[j]-t[j]);return {pose:i+1,meanAbsRgb:sum/size}}).sort((a,b)=>a.meanAbsRgb-b.meanAbsRgb);
 const expected=Math.floor(n/4)%8+1;assert.equal(scores[0].pose,expected,`Wrong pose at output frame ${n}`);
 classification.push({outputFrame:n,expectedPose:expected,nearestPose:scores[0].pose,meanAbsRgb:scores[0].meanAbsRgb,secondBestMargin:scores[1].meanAbsRgb-scores[0].meanAbsRgb});
}
fs.mkdirSync(path.join(__dirname,'decoded'),{recursive:true});
for(const n of [0,4,12,16,28,32])ff(['-y','-i',video,'-vf',`select=eq(n\\,${n})`,'-frames:v','1',path.join(__dirname,'decoded',`frame-${String(n).padStart(3,'0')}.png`)]);
const report={task:'RUN-USER-MP4-QA-02',date:new Date().toISOString(),revision:m.revision,referenceSha256:hash(reference),sourceCleanSha256:hash(path.join(root,'assets/source-clean.png')),manifestSha256:hash(path.join(root,'assets/run.json')),videoSha256:hash(video),inputFrames:m.frames.map(f=>({file:f.file,sha256:hash(path.join(root,'assets',f.file))})),probe,fullDecode:'PASS',sequenceCheck:{decodedOutputFrames:512,referenceRenderPoses:8,matchedExpectedFrames:512,framesPerPose:4,poseDurationMs:80,loops:16,maxMeanAbsRgb:Math.max(...classification.map(x=>x.meanAbsRgb)),minimumSecondBestMargin:Math.min(...classification.map(x=>x.secondBestMargin)),method:'All 512 decoded frames compared in RGB at128x72 to each of8 full-size rendered source poses; nearest pose must equal floor(frame/4)%8+1. Compression allowed; semantic/anatomical quality requires visual review.'},classification,limitations:'Offline decoding and still-image review, not claimed uninterrupted real-time video watching or real-player feedback.'};
fs.writeFileSync(path.join(__dirname,'independent-mp4-audit.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({pass:true,revision:m.revision,codec:v.codec_name,pixFmt:v.pix_fmt,frames:v.nb_read_frames,duration:probe.format.duration,sequenceCheck:report.sequenceCheck}));
