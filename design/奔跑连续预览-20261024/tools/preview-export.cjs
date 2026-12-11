'use strict';
// Composite complete authored sprites only. No character drawing or limb edits.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto'),{execFileSync}=require('node:child_process');
const {createCanvas,loadImage}=require(path.resolve(__dirname,'../../../_tools/node_modules/@napi-rs/canvas'));
const root=path.resolve(__dirname,'..'),out=path.join(root,'exports'),meta=JSON.parse(fs.readFileSync(path.join(root,'assets/run.json'),'utf8'));
const runtime=JSON.parse(fs.readFileSync('E:/Environment/media-runtime/runtime.json','utf8'));
(async()=>{
fs.mkdirSync(path.join(out,'gif-frames'),{recursive:true});const sheet=createCanvas(2048,1104),sc=sheet.getContext('2d');sc.fillStyle='#eef1ed';sc.fillRect(0,0,2048,1104);const frames=[];
for(let i=0;i<meta.frames.length;i++){
 const f=meta.frames[i],p=path.join(root,f.file.startsWith('assets/')?f.file:'assets/'+f.file),im=await loadImage(p);if(im.width!==512||im.height!==512)throw Error('Unexpected frame size');
 const raw=createCanvas(512,512),rc=raw.getContext('2d');rc.drawImage(im,0,0);const rgba=rc.getImageData(0,0,512,512).data;let left=512,top=512,right=-1,bottom=-1;
 for(let y=0;y<512;y++)for(let x=0;x<512;x++)if(rgba[(y*512+x)*4+3]){left=Math.min(left,x);right=Math.max(right,x);top=Math.min(top,y);bottom=Math.max(bottom,y)}
 const c=createCanvas(512,512),cx=c.getContext('2d');cx.fillStyle='#f7f8f3';cx.fillRect(0,0,512,512);cx.fillStyle='#e8eddf';cx.fillRect(0,meta.groundY,512,512-meta.groundY);cx.fillStyle='#bdcbb5';cx.fillRect(0,meta.groundY,512,1);cx.drawImage(im,0,0);
 fs.writeFileSync(path.join(out,'gif-frames',`frame-${String(i+1).padStart(2,'0')}.png`),c.toBuffer('image/png'));
 const x=i%4*512,y=Math.floor(i/4)*552;sc.drawImage(c,x,y);sc.fillStyle='#345e49';sc.font='16px sans-serif';sc.fillText(`${String(i+1).padStart(2,'0')}   ${f.durationMs} ms`,x+16,y+536);
 frames.push({file:f.file,sha256:crypto.createHash('sha256').update(fs.readFileSync(p)).digest('hex'),alphaBbox:[left,top,right+1,bottom+1],touchesEdge:left===0||top===0||right===511||bottom===511});
}
fs.writeFileSync(path.join(out,'完整八帧联系表.png'),sheet.toBuffer('image/png'));
for(const [label,fps] of [['原速',12.5],['半速',6.25]])execFileSync(runtime.ffmpeg,['-hide_banner','-loglevel','error','-y','-framerate',String(fps),'-i',path.join(out,'gif-frames/frame-%02d.png'),'-filter_complex','[0:v]split[a][b];[a]palettegen=stats_mode=full[p];[b][p]paletteuse=dither=sierra2_4a','-loop','0',path.join(out,`奔跑循环-${label}.gif`)],{stdio:'inherit'});
const probe=JSON.parse(execFileSync(runtime.ffprobe,['-v','error','-show_frames','-show_streams','-of','json',path.join(out,'奔跑循环-原速.gif')],{encoding:'utf8'}));
if(probe.frames.length!==8||probe.frames.some(f=>Math.abs(Number(f.duration_time||f.pkt_duration_time)-.08)>.001))throw Error('GIF timing mismatch');
const report={revision:meta.revision,frameCount:8,loopMs:640,gifFrames:probe.frames.length,gifFrameDurationMs:probe.frames.map(f=>Math.round(Number(f.duration_time||f.pkt_duration_time)*1000)),frames,anyEdgeContact:frames.some(f=>f.touchesEdge),limitations:'Bounds prove canvas containment, not anatomy completeness or motion quality. Full sprites composited unchanged; GIF palette quantization affects colors.'};
fs.writeFileSync(path.join(out,'frame-validation.json'),JSON.stringify(report,null,2));console.log(JSON.stringify(report));
})().catch(e=>{console.error(e);process.exitCode=1});
