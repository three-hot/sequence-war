(function(scope){
const PI=Math.PI,C=3.8,D=20;
const names=['斜劈','反撩','转腰横扫','回身下劈','沉身上挑','落刀重砸'];
// t, hipX, hipY, chestLean, wristX, wristY, bladeAngle(degrees), yaw
const keys=[
 [0,0,-16,-.04,-40,20,-222,0],
 [.16,-9,4,-.16,-33,-130,-125,0],
 [.32,12,10,.20,55,-40,42,.16],
 [.51,18,13,.22,63,-6,72,.20],
 [.64,9,18,.04,48,-5,65,.14],
 [.81,17,0,-.16,58,-93,-48,0],
 [.99,9,-2,-.18,22,-135,-100,-.15],
 [1.15,-9,7,-.14,-44,-75,-165,-.45],
 [1.35,20,8,.26,65,-55,0,.40],
 [1.51,25,12,.22,70,-27,25,.75],
 [1.72,5,2,-.18,-41,-120,-143,1.45],
 [1.97,-17,16,-.27,-65,-25,-220,2.85],
 [2.13,-13,27,-.14,-33,16,-252,3.14],
 [2.36,-6,30,.28,13,11,-330,2.50],
 [2.60,18,-3,.14,57,-100,-422,1.10],
 [2.82,9,-3,-.14,12,-141,-450,.20],
 [3.13,7,-3,-.16,-4,-138,-455,0],
 [3.43,21,27,.63,58,-34,-292,0],
 [3.49,21,27,.63,58,-34,-292,0],
 [3.66,8,13,.28,-18,-24,-244,0],
 [3.80,0,-16,-.04,-40,20,-222,0]
];
const hits=[.32,.81,1.35,1.97,2.60,3.43];
const rounds=[{s:0,r:1},{s:3.8,r:1},{s:7.6,r:.45},{s:16.045,r:1}];
const clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
const mix=(a,b,t)=>a+(b-a)*t;
function curve(t){t=clamp(t,0,C);let i=keys.findIndex(k=>k[0]>t)-1;if(i<0)i=t>=C?keys.length-2:0;const a=keys[i],b=keys[i+1],p=keys[Math.max(0,i-1)],q=keys[Math.min(keys.length-1,i+2)],dt=b[0]-a[0],u=(t-a[0])/dt;return a.map((v,j)=>{if(!j)return t;const m0=(b[j]-p[j])/(b[0]-p[0]),m1=(q[j]-a[j])/(q[0]-a[0]);return(2*u**3-3*u*u+1)*v+(u**3-2*u*u+u)*dt*m0+(-2*u**3+3*u*u)*b[j]+(u**3-u*u)*dt*m1;});}
function ik(a,b,L1,L2,bend){let dx=b.x-a.x,dy=b.y-a.y,d=Math.hypot(dx,dy),cd=clamp(d,8,L1+L2-.01);const ang=Math.atan2(dy,dx),c=Math.acos(clamp((L1*L1+cd*cd-L2*L2)/(2*L1*cd),-1,1));return{x:a.x+Math.cos(ang+bend*c)*L1,y:a.y+Math.sin(ang+bend*c)*L1};}
// IK solves the authored key poses. Interpolating the solved joint angles avoids
// the elbow flipping branch when the wrist passes close to the shoulder.
const armKeys=keys.map(k=>{const w=.68+.32*Math.abs(Math.cos(k[7])),a={x:k[1]+k[3]*65-28*w,y:k[2]-57};let b={x:k[1]+k[4],y:k[2]+k[5]},dx=b.x-a.x,dy=b.y-a.y,d=Math.hypot(dx,dy);if(d>86){b={x:a.x+dx*86/d,y:a.y+dy*86/d};}const e=ik(a,b,43,44,1);return[k[0],Math.atan2(e.y-a.y,e.x-a.x),Math.atan2(b.y-e.y,b.x-e.x)];});
for(let i=1;i<armKeys.length;i++)for(let j=1;j<3;j++){while(armKeys[i][j]-armKeys[i-1][j]>PI)armKeys[i][j]-=PI*2;while(armKeys[i][j]-armKeys[i-1][j]<-PI)armKeys[i][j]+=PI*2;}
function armCurve(t){let i=armKeys.findIndex(k=>k[0]>t)-1;if(i<0)i=t>=C?armKeys.length-2:0;const a=armKeys[i],b=armKeys[i+1],p=armKeys[Math.max(0,i-1)],q=armKeys[Math.min(armKeys.length-1,i+2)],dt=b[0]-a[0],u=clamp((t-a[0])/dt,0,1);return [1,2].map(j=>{const m0=i===0?0:(b[j]-p[j])/(b[0]-p[0]),m1=i===armKeys.length-2?0:(q[j]-a[j])/(q[0]-a[0]);return(2*u**3-3*u*u+1)*a[j]+(u**3-2*u*u+u)*dt*m0+(-2*u**3+3*u*u)*b[j]+(u**3-u*u)*dt*m1;});}
function skeleton(t){if(t>=3.43&&t<=3.49)t=3.43;const k=curve(t),hx=k[1],hy=k[2],lean=k[3],yaw=k[7],width=.68+.32*Math.abs(Math.cos(yaw));
 const hip={x:hx,y:hy},chest={x:hx+lean*65,y:hy-76},neck={x:chest.x-lean*8,y:chest.y-7};
 const shoulderR={x:chest.x-28*width,y:chest.y+19},shoulderL={x:chest.x+28*width,y:chest.y+19};
 const aa=armCurve(t),elbowR={x:shoulderR.x+Math.cos(aa[0])*43,y:shoulderR.y+Math.sin(aa[0])*43},handR={x:elbowR.x+Math.cos(aa[1])*44,y:elbowR.y+Math.sin(aa[1])*44};
 const handL={x:chest.x+57+Math.sin(yaw)*7,y:chest.y+47+Math.sin(t*4)*6};
 const elbowL=ik(shoulderL,handL,42,42,1);
 const hipR={x:hx+18*width,y:hy},hipL={x:hx-18*width,y:hy};
 // Front foot is the pivot; rear foot takes one short airborne arc for turn 4.
 const step=clamp((t-1.60)/.35,0,1),ret=clamp((t-3.55)/.25,0,1),smooth=v=>v*v*(3-2*v);
 const footR={x:39,y:107},footL={x:-39-20*smooth(step)+20*smooth(ret),y:107-10*Math.sin(PI*step)**2-10*Math.sin(PI*ret)**2};
 const ankleR={x:footR.x-6,y:footR.y-15},ankleL={x:footL.x-4,y:footL.y-15};
 const kneeR=ik(hipR,ankleR,58,59,-1),kneeL=ik(hipL,ankleL,58,59,1);
 const angle=k[6]*PI/180,tip={x:handR.x+Math.cos(angle)*123,y:handR.y+Math.sin(angle)*123};
 return{hip,chest,neck,shoulderR,shoulderL,handR,handL,elbowR,elbowL,hipR,hipL,footR,footL,ankleR,ankleL,kneeR,kneeL,tip,angle,lean,yaw,width,back:Math.cos(yaw)<0};}
function state(t){let round=null,local=0;for(const r of rounds){if(t>=r.s&&t<r.s+C/r.r){round=r;local=(t-r.s)*r.r;break;}}const s=skeleton(local);return{...s,local,round,move:round?Math.min(5,hits.findIndex(h=>local<h+.16)<0?5:hits.findIndex(h=>local<h+.16)):-1};}
function ellipse(c,x,y,rx,ry,col){c.fillStyle=col;c.beginPath();c.ellipse(x,y,rx,ry,0,0,PI*2);c.fill();}
function line(c,a,b,col,w){c.strokeStyle=col;c.lineWidth=w;c.lineCap='round';c.beginPath();c.moveTo(a.x,a.y);c.lineTo(b.x,b.y);c.stroke();}
function drawCharacter(c,s,img,rig,debug){
 function cap(a,name){const r=rig?.parts[name];if(!r)return;c.save();c.translate(a.x,a.y);c.beginPath();c.ellipse(0,0,12,13,0,0,PI*2);c.clip();c.drawImage(img,r.x+20,r.y+55,80,80,-12,-13,24,26);c.restore();}
 function part(name,x,y,w,h,angle=0,flip=1){const r=rig?.parts[name];if(!r)return; c.save();c.translate(x,y);c.rotate(angle);c.scale(flip,1);c.drawImage(img,r.x,r.y,r.w,r.h,-w/2,-h,w,h);c.restore();}
 function bone(name,a,b,width){const r=rig?.parts[name];if(!r){line(c,a,b,'#546172',width);return;}const srcA=r.prox,srcB=r.dist;const sa=Math.atan2(srcB[1]-srcA[1],srcB[0]-srcA[0]),L=Math.hypot(srcB[0]-srcA[0],srcB[1]-srcA[1]),scale=Math.hypot(b.x-a.x,b.y-a.y)/L;c.save();c.translate(a.x,a.y);c.rotate(Math.atan2(b.y-a.y,b.x-a.x)-sa);c.scale(scale,scale);c.drawImage(img,r.x,r.y,r.w,r.h,-srcA[0],-srcA[1],r.w,r.h);c.restore();}
 const cape=s.back?'capeBack':'cape';const r=rig?.parts[cape];if(r){const lag=curve(Math.max(0,s.local-.11));const bend=clamp((s.hip.x-lag[1])*.9,-24,24);c.save();c.translate(s.chest.x-7,s.chest.y+6);c.rotate(-.14+s.lean*.4);for(let i=0;i<8;i++){const v=i/8,y=v*r.h,hh=r.h/8;const off=-22-v*(26+bend)+Math.sin(v*3+s.local*13)*5*v;c.drawImage(img,r.x,r.y+y,r.w,hh,off,-6+v*117,97,117/8+1);}c.restore();}
 bone('thighL',s.hipL,s.kneeL,27);bone('shinL',s.kneeL,s.ankleL,29);part('bootL',s.footL.x,s.footL.y+1,43,29);
 bone('upperL',s.shoulderL,s.elbowL,22);bone('foreL',s.elbowL,s.handL,22);
 bone('thighR',s.hipR,s.kneeR,29);bone('shinR',s.kneeR,s.ankleR,31);part('bootR',s.footR.x,s.footR.y+1,46,29);
 part('pelvis',s.hip.x,s.hip.y+27,75*s.width,59,s.lean*.45);
 part(s.back?'torsoBack':'torso',s.hip.x+s.lean*12,s.hip.y-7,77*s.width,76,s.lean*.70);
 // Closed shoulder covers hide the source's black attachment end faces.
 cap(s.shoulderL,'upperL');
 bone('upperL',s.shoulderL,s.elbowL,22);bone('foreL',s.elbowL,s.handL,22);
 // Head is an independent neck child, with small counter-rotation.
 part(s.back?'headBack':'head',s.neck.x+Math.max(0,s.lean)*19,s.neck.y+5+Math.max(0,s.lean)*15,114*(.80+.20*Math.abs(Math.cos(s.yaw))),104,s.lean*.65);
 cap(s.shoulderR,'upperR');
 bone('upperR',s.shoulderR,s.elbowR,23);bone('foreR',s.elbowR,s.handR,24);
 const sword=rig?.parts.sword;if(sword){const a=sword.grip,b=sword.tip,L=Math.hypot(b[0]-a[0],b[1]-a[1]),sc=123/L;c.save();c.translate(s.handR.x,s.handR.y);c.rotate(s.angle-Math.atan2(b[1]-a[1],b[0]-a[0]));c.scale(sc,sc);c.drawImage(img,sword.x,sword.y,sword.w,sword.h,-a[0],-a[1],sword.w,sword.h);c.restore();}else line(c,s.handR,s.tip,'#e0e9ef',8);
 if(debug){for(const [a,b]of [['shoulderR','elbowR'],['elbowR','handR'],['shoulderL','elbowL'],['elbowL','handL'],['hipR','kneeR'],['kneeR','footR'],['hipL','kneeL'],['kneeL','footL']])line(c,s[a],s[b],'#68e0d5',2);for(const k of ['shoulderR','elbowR','handR','hipR','kneeR','footR','hipL','kneeL','footL'])ellipse(c,s[k].x,s[k].y,3,3,'#fff1ac');}
}
const hitPoints=hits.map(h=>skeleton(h).tip);
function draw(c,t,img,rig,opts={}){const st=state(t);c.fillStyle='#26333e';c.fillRect(0,0,1280,720);c.fillStyle='#34434c';c.fillRect(0,567,1280,153);line(c,{x:40,y:567},{x:1240,y:567},'#60707b',1);const ox=569,oy=460;
 c.fillStyle='#e3eaee';c.font='22px "Microsoft YaHei", sans-serif';c.fillText(t<7.6?'六连刀 · 原速':t<16.045?'六连刀 · 0.45× 慢放':'六连刀 · 原速',62,63);c.font='16px "Microsoft YaHei", sans-serif';c.fillStyle='#bdcbd4';c.fillText(st.move>=0?`${st.move+1} / 6  ${names[st.move]}`:'收势',63,91);
 // Virtual targets occupy the actual six blade-contact positions.
 for(let i=0;i<6;i++){const p=hitPoints[i],age=st.round?(st.local-hits[i])/st.round.r:-9;if(opts.noFX||age<0||age>.14)continue;c.save();c.translate(ox+p.x,oy+p.y);c.globalAlpha=.32*(1-age/.14);c.strokeStyle='#f5d59a';c.lineWidth=1.5;c.beginPath();c.arc(0,0,11+age*35,0,PI*2);c.stroke();c.restore();}
 ellipse(c,ox,oy+109,83,12,'#1e2b33');
 c.save();c.translate(ox,oy);drawCharacter(c,st,img,rig,opts.debug);c.restore();
 if(st.round&&!opts.noFX){for(let j=0;j<6;j++){const age=(st.local-hits[j])/st.round.r;
  // Six different blade ribbons, all sampled from the accepted blade history.
  // The ribbon starts beyond 65% of the blade, keeping hand and face readable.
  const win=[.095,.065,.135,.070,.105,.085][j],inner=[.88,.93,.68,.79,.82,.83][j];
  if(age>=0&&age<.18){const end=Math.min(st.local,hits[j]+.025),a=Math.max(0,1-age/.18);let outer=[],inside=[];
   for(let k=0;k<=18;k++){const sk=skeleton(clamp(end-win+k*win/18,0,C));outer.push(sk.tip);inside.push({x:mix(sk.handR.x,sk.tip.x,inner),y:mix(sk.handR.y,sk.tip.y,inner)});}
   c.save();c.translate(ox,oy);c.globalAlpha=a*.88;c.fillStyle=j===3?'#8ec5ec':'#82c9f6';c.beginPath();outer.forEach((p,k)=>k?c.lineTo(p.x,p.y):c.moveTo(p.x,p.y));inside.reverse().forEach(p=>c.lineTo(p.x,p.y));c.closePath();c.fill();c.strokeStyle='#d8f1ff';c.lineWidth=j===2?3.5:j===3?3:2;c.lineJoin='round';c.beginPath();outer.forEach((p,k)=>k?c.lineTo(p.x,p.y):c.moveTo(p.x,p.y));c.stroke();
   c.globalAlpha=a*.95;c.strokeStyle='#f2fbff';c.lineWidth=j===2?2.5:1.3;c.beginPath();for(let k=0;k<=18;k++){const sk=skeleton(clamp(end-win*.64+k*win*.64/18,0,C)),p={x:mix(sk.handR.x,sk.tip.x,(1+inner)/2),y:mix(sk.handR.y,sk.tip.y,(1+inner)/2)};k?c.lineTo(p.x,p.y):c.moveTo(p.x,p.y);}c.stroke();c.restore();
  }
  if(age>=0&&age<.16&&j!==5){const p=hitPoints[j],q=1-age/.16;c.save();c.translate(ox+p.x,oy+p.y);c.globalAlpha=q;for(let k=0;k<6;k++){const aa=k*PI/3,r=(j===3?15:11)+(1-q)*12;line(c,{x:Math.cos(aa)*3,y:Math.sin(aa)*3},{x:Math.cos(aa)*r,y:Math.sin(aa)*r},'#ffe4ad',j===3?2.6:1.7);}ellipse(c,0,0,3.6,3.6,'#fff5da');c.restore();}
  if(j===5&&age>=0&&age<.28){const p=hitPoints[5],q=1-age/.28;c.save();c.translate(ox+p.x,oy+p.y);
   c.globalAlpha=q*.8;c.strokeStyle='#e7d5b2';c.lineWidth=2.4;c.beginPath();c.ellipse(0,1,15+age*175,3+age*33,0,0,PI*2);c.stroke();
   c.globalAlpha=q*.30;ellipse(c,0,2,15+age*160,5+age*26,'#c9bc9f');
   for(let k=0;k<11;k++){const side=k%2?1:-1,vx=side*(55+(k*37)%119),vy=63+(k*29)%103,x=vx*age,y=-vy*age+270*age*age;c.globalAlpha=q*(k%3===0?.9:.65);ellipse(c,x,y,1.6+(k%3)*.65,1.2+(k%2)*.7,k%3===0?'#e1d3b8':'#b7aa91');}
   if(age<.075){const flash=1-age/.075;c.globalAlpha=flash;ellipse(c,0,-2,9*flash+3,5*flash+2,'#fff1cb');line(c,{x:-19*flash,y:0},{x:19*flash,y:0},'#ffe5a3',2.5);line(c,{x:0,y:-24*flash},{x:0,y:9*flash},'#fff6dc',3);}
   c.restore();
  }
 }}
 c.fillStyle='#202d36';c.fillRect(994,488,225,176);c.strokeStyle='#596b77';c.strokeRect(994,488,225,176);c.font='14px "Microsoft YaHei", sans-serif';c.fillStyle='#c4d1d9';c.fillText('游戏尺寸 · 约94px',1008,513);c.save();c.translate(1102,602);c.scale(.313,.313);drawCharacter(c,st,img,rig,false);c.restore();
 c.font='14px "Microsoft YaHei", sans-serif';c.fillStyle='#b6c6d0';c.fillText('斜劈 → 反撩 → 横扫 → 回身下劈 → 上挑 → 重砸',63,654);c.fillStyle='#4d606d';c.fillRect(63,682,1150,2);c.fillStyle='#afc5d3';c.fillRect(63,682,1150*t/D,2);
}
scope.ComboScene={draw,skeleton,state,keys,hits,hitPoints,rounds,C,D,names,curve};
})(typeof module!=='undefined'?module.exports:window);

