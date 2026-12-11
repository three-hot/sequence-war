'use strict';
(() => {
 const $=id=>document.getElementById(id), canvas=$('stage'),ctx=canvas.getContext('2d');
 let manifest,images=[],durations=[],total=640,elapsed=0,speed=1,playing=true,last=null,ready=false,loops=0;
 const history=[];let previousFrame=-1;
 function frameAt(t){let v=((t%total)+total)%total;for(let i=0;i<durations.length;i++){if(v<durations[i])return i;v-=durations[i]}return 0}
 function snapshot(){return {ready,revision:manifest?.revision,playing,speed,frame:ready?frameAt(elapsed)+1:0,elapsed,loopMs:total,loops,groundY:manifest?.groundY,frameCount:images.length,history:history.slice(-240)}}
 window.runPreview={getState:snapshot};
 function draw(){ctx.fillStyle='#f7f8f3';ctx.fillRect(0,0,1100,640);if(!ready){ctx.fillStyle='#889486';ctx.font='20px sans-serif';ctx.textAlign='center';ctx.fillText('等待完整奔跑素材',550,320);return}
  const idx=frameAt(elapsed), ground=Number(manifest.groundY??460),scale=1.12,x=(1100-manifest.width*scale)/2,y=554-ground*scale;
  if($('ground').checked){ctx.fillStyle='#e8eddf';ctx.fillRect(0,554,1100,86);ctx.strokeStyle='#bdcbb5';ctx.lineWidth=1;ctx.beginPath();ctx.moveTo(0,554.5);ctx.lineTo(1100,554.5);ctx.stroke();const offset=(elapsed*.09)%90;ctx.strokeStyle='#cdd7c3';for(let px=-90-offset;px<1100;px+=90){ctx.beginPath();ctx.moveTo(px,576);ctx.lineTo(px+25,576);ctx.stroke()}}
  ctx.imageSmoothingEnabled=true;ctx.drawImage(images[idx],x,y,manifest.width*scale,manifest.height*scale);
  $('frame').textContent=`第 ${idx+1} / ${images.length} 帧`;
  for(const b of $('timeline').children){const active=+b.dataset.frame===idx;b.classList.toggle('active',active);b.setAttribute('aria-current',active?'step':'false')}
  if(idx!==previousFrame){history.push({frame:idx+1,elapsed:Math.round(elapsed),loops});if(history.length>300)history.shift();previousFrame=idx}
 }
 function updateButtons(){$('play').textContent=playing?'暂停':'播放';$('normal').setAttribute('aria-pressed',String(speed===1));$('half').setAttribute('aria-pressed',String(speed===.5))}
 function setFrame(i){playing=false;elapsed=durations.slice(0,(i+images.length)%images.length).reduce((a,b)=>a+b,0);last=null;updateButtons();draw()}
 $('play').onclick=()=>{playing=!playing;last=null;updateButtons()};$('prev').onclick=()=>setFrame(frameAt(elapsed)-1);$('next').onclick=()=>setFrame(frameAt(elapsed)+1);
 $('normal').onclick=()=>{speed=1;last=null;updateButtons()};$('half').onclick=()=>{speed=.5;last=null;updateButtons()};$('ground').onchange=draw;
 document.addEventListener('visibilitychange',()=>{last=null});
 function tick(now){if(last!==null&&ready&&playing&&!document.hidden){const before=Math.floor(elapsed/total);elapsed+=(now-last)*speed;loops+=Math.floor(elapsed/total)-before}last=now;draw();requestAnimationFrame(tick)}requestAnimationFrame(tick);
 async function load(){try {const res=await fetch('assets/run.json',{cache:'no-store'});if(!res.ok)throw new Error('素材尚未就绪');const m=await res.json();if(m.frames?.length!==8)throw new Error('需要完整8帧');if(!(m.width>0&&m.height>0))throw new Error('缺少画布尺寸');
  const loaded=await Promise.all(m.frames.map(f=>new Promise((resolve,reject)=>{const im=new Image();im.onload=()=>im.naturalWidth===m.width&&im.naturalHeight===m.height?resolve(im):reject(new Error('帧尺寸不一致'));im.onerror=()=>reject(new Error('完整帧加载失败'));im.src=f.file.startsWith('assets/')?f.file:`assets/${f.file}`})));
  manifest=m;images=loaded;durations=m.frames.map(f=>Number(f.durationMs)||80);if(durations.some(d=>d<=0))throw new Error('动作时长无效');total=durations.reduce((a,b)=>a+b,0);ready=true;elapsed=0;last=null;
  images.forEach((_,i)=>{const b=document.createElement('button');b.textContent=String(i+1).padStart(2,'0');b.dataset.frame=i;b.setAttribute('aria-label',`查看第 ${i+1} 帧`);b.onclick=()=>setFrame(i);$('timeline').append(b)});
  document.querySelectorAll('.controls button').forEach(b=>b.disabled=false);$('status').textContent=`连续循环 · 原速 ${(1000/(total/8)).toFixed(1)} 帧/秒 · 面向右`;updateButtons();draw();
 }catch(e){$('status').textContent='完整动作素材准备中，页面会自动重试。';console.info(e.message);setTimeout(load,1800)}}load();
})();
