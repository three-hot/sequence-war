'use strict';
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto'),assert=require('node:assert/strict'),{execFileSync}=require('node:child_process');
const {createCanvas,loadImage}=require(path.resolve(__dirname,'../../../_tools/node_modules/@napi-rs/canvas'));
const root=path.resolve(__dirname,'..'),out=path.join(root,'exports'),runtime=JSON.parse(fs.readFileSync('E:/Environment/media-runtime/runtime.json','utf8'));
const hash=p=>crypto.createHash('sha256').update(fs.readFileSync(p)).digest('hex');
function ff(args){return execFileSync(runtime.ffmpeg,['-hide_banner','-loglevel','error',...args],{encoding:'utf8',maxBuffer:10*1024*1024})}
(async()=>{
 const mp=path.join(root,'assets/run.json'),m=JSON.parse(fs.readFileSync(mp,'utf8'));assert.equal(m.frames.length,8);assert(!String(m.revision).includes('v3'),'Never encode old v3');assert.equal(m.width,512);assert.equal(m.height,512);assert(m.frames.every(f=>f.durationMs===80));
 const ref=path.join(root,'assets/reference-approved.png');assert(fs.existsSync(ref));
 fs.mkdirSync(path.join(out,'render-frames'),{recursive:true});fs.mkdirSync(path.join(out,'decoded-evidence'),{recursive:true});
 const sheet=createCanvas(4*640,2*384),sc=sheet.getContext('2d');sc.fillStyle='#eee';sc.fillRect(0,0,sheet.width,sheet.height);const inputs=[];
 const scale=1.2,groundY=600,ox=640-256*scale,oy=groundY-Number(m.groundY??460)*scale;
 for(let i=0;i<8;i++){
  const f=m.frames[i],p=path.resolve(root,'assets',f.file);assert(p.startsWith(path.join(root,'assets')+path.sep));assert(!p.includes('v3'));const im=await loadImage(p);assert.equal(im.width,512);assert.equal(im.height,512);
  const raw=createCanvas(512,512),rc=raw.getContext('2d');rc.drawImage(im,0,0);const d=rc.getImageData(0,0,512,512).data;let l=512,t=512,r=-1,b=-1;for(let y=0;y<512;y++)for(let x=0;x<512;x++)if(d[(y*512+x)*4+3]>8){l=Math.min(l,x);r=Math.max(r,x);t=Math.min(t,y);b=Math.max(b,y)}assert(r>=l);assert(l>0&&t>0&&r<511&&b<511,'Source alpha touches edge');
  const bounds={left:ox+l*scale,top:oy+t*scale,right:ox+(r+1)*scale,bottom:oy+(b+1)*scale};assert(bounds.left>0&&bounds.top>0&&bounds.right<1280&&bounds.bottom<720);
  const c=createCanvas(1280,720),cx=c.getContext('2d');cx.fillStyle='#fafafa';cx.fillRect(0,0,1280,720);cx.fillStyle='#eee';cx.fillRect(0,groundY,1280,120);cx.fillStyle='#ddd';cx.fillRect(0,groundY,1280,1);cx.drawImage(im,ox,oy,512*scale,512*scale);
  fs.writeFileSync(path.join(out,'render-frames',`frame-${String(i+1).padStart(2,'0')}.png`),c.toBuffer('image/png'));const x=i%4*640,y=Math.floor(i/4)*384;sc.drawImage(c,x,y,640,360);sc.fillStyle='#333';sc.font='15px sans-serif';sc.fillText(`${i+1} / 8  —  ${i*80} ms`,x+10,y+379);inputs.push({file:f.file,sha256:hash(p),alphaBounds:[l,t,r+1,b+1],outputBounds:bounds});
 }
 fs.writeFileSync(path.join(out,'关键帧接触表.png'),sheet.toBuffer('image/png'));
 const video=path.join(out,'细长太刀-奔跑连续演示.mp4');
 ff(['-y','-framerate','12.5','-start_number','1','-i',path.join(out,'render-frames/frame-%02d.png'),'-vf','loop=loop=15:size=8:start=0,fps=50','-frames:v','512','-an','-c:v','libx264','-preset','medium','-crf','18','-pix_fmt','yuv420p','-movflags','+faststart',video]);
 const probe=JSON.parse(execFileSync(runtime.ffprobe,['-v','error','-count_frames','-show_streams','-show_format','-of','json',video],{encoding:'utf8'})),v=probe.streams.find(s=>s.codec_type==='video');assert.equal(v.codec_name,'h264');assert.equal(v.width,1280);assert.equal(v.height,720);assert.equal(v.pix_fmt,'yuv420p');assert.equal(v.r_frame_rate,'50/1');assert.equal(Number(v.nb_read_frames),512);assert(Math.abs(Number(probe.format.duration)-10.24)<.001);assert.equal(probe.streams.filter(s=>s.codec_type==='audio').length,0);
 ff(['-i',video,'-f','null','-']);
 if(process.argv.includes('--fast')){const report={revision:m.revision,manifestSHA256:hash(mp),reference:{file:'assets/reference-approved.png',sha256:hash(ref)},sourceCleanSHA256:hash(path.join(root,'assets/source-clean.png')),inputFrames:inputs,videoSHA256:hash(video),fullDecode:'PASS',encoding:{width:1280,height:720,codec:'h264',pixelFormat:'yuv420p',fps:50,outputFrames:512,durationSeconds:10.24,loops:16,poseDurationMs:80,outputFramesPerPose:4,audio:false,faststart:true},probe};fs.writeFileSync(path.join(out,'mp4-validation.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({pass:true,revision:m.revision,video,frames:v.nb_read_frames,duration:probe.format.duration}));return;}
 for(const n of [0,28,32,508])ff(['-y','-i',video,'-vf',`select=eq(n\\,${n})`,'-frames:v','1',path.join(out,'decoded-evidence',`frame-${String(n).padStart(3,'0')}.png`)]);
 const boundary=createCanvas(1280,768),bc=boundary.getContext('2d');bc.fillStyle='#eee';bc.fillRect(0,0,1280,768);for(const [i,n]of [0,28,32,508].entries()){const im=await loadImage(path.join(out,'decoded-evidence',`frame-${String(n).padStart(3,'0')}.png`)),x=i%2*640,y=Math.floor(i/2)*384;bc.drawImage(im,x,y,640,360);bc.fillStyle='#333';bc.font='15px sans-serif';bc.fillText(`output frame ${n} — pose ${Math.floor(n/4)%8+1} — ${(n/50).toFixed(2)}s`,x+10,y+379)}fs.writeFileSync(path.join(out,'首尾与8到1解码证据.png'),boundary.toBuffer('image/png'));
 ff(['-y','-framerate','12.5','-i',path.join(out,'render-frames/frame-%02d.png'),'-filter_complex','[0:v]scale=640:360,split[a][b];[a]palettegen[p];[b][p]paletteuse','-loop','0',path.join(out,'细长太刀-奔跑循环.gif')]);
 const clean=path.join(root,'assets/source-clean.png');const report={revision:m.revision,manifestSHA256:hash(mp),reference:{file:'assets/reference-approved.png',sha256:hash(ref)},sourceClean:fs.existsSync(clean)?{file:'assets/source-clean.png',sha256:hash(clean)}:null,inputFrames:inputs,encoding:{width:1280,height:720,codec:'h264',pixelFormat:'yuv420p',fps:50,outputFrames:512,durationSeconds:10.24,loops:16,poseDurationMs:80,outputFramesPerPose:4,audio:false,faststart:true},scale,origin:{x:ox,y:oy},outputGroundY:groundY,fullDecode:'PASS',videoSHA256:hash(video),probe,limitations:'User-approved poses retained; code verifies source hashes, timing, containment and decode. Visual quality requires viewing. No game integration.'};
 fs.writeFileSync(path.join(out,'mp4-validation.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({pass:true,revision:m.revision,video,frames:v.nb_read_frames,duration:probe.format.duration}));
})().catch(e=>{console.error(e);process.exitCode=1});

