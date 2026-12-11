(function(scope){
const DURATION=14,FPS=30;
// Frame durations are animation timing only, not game combat data.
const holds=[.10,.08,.07,1/30,1/30,1/30,2/30,1/30,.05,.08,.10,.12];
const bounds=holds.reduce((a,v)=>(a.push((a.at(-1)||0)+v),a),[]);
const attacks=[{start:.5,rate:1,fx:true},{start:2,rate:1,fx:true},{start:3.5,rate:1,fx:true},{start:5.5,rate:.28,fx:true},{start:10.5,rate:1,fx:false},{start:12.1,rate:1,fx:false}];
const contact=bounds[5];
function stateAt(t){let attack=null,local=0;for(const a of attacks){const u=(t-a.start)*a.rate;if(u>=0&&u<bounds.at(-1)){attack=a;local=u;break;}}let frame=0;if(attack){frame=bounds.findIndex(b=>local<b);if(frame<0)frame=11;}return{frame,attack,local,hit:attack?local-contact:-99,slow:t>=5&&t<10,fx:!!attack?.fx};}
function ellipse(c,x,y,rx,ry,color){c.fillStyle=color;c.beginPath();c.ellipse(x,y,rx,ry,0,0,Math.PI*2);c.fill();}
function draw(ctx,t,sheet,cfg){
 const s=stateAt(t);ctx.fillStyle='#25323c';ctx.fillRect(0,0,1280,720);
 ctx.fillStyle='#303f48';ctx.fillRect(0,510,1280,210);ctx.strokeStyle='#41505a';ctx.lineWidth=1;
 for(let i=0;i<7;i++){ctx.beginPath();ctx.moveTo(0,550+i*29);ctx.lineTo(1280,550+i*29);ctx.stroke();}
 ctx.strokeStyle='#52616a';ctx.beginPath();ctx.moveTo(55,510);ctx.lineTo(1225,510);ctx.stroke();
 ctx.font='22px "Microsoft YaHei", sans-serif';ctx.fillStyle='#e0e7eb';ctx.fillText(t<5?'横斩 · 正常速度':t<10?'横斩 · 0.28× 慢放':'横斩 · 人物无特效',64,67);
 ctx.font='15px "Microsoft YaHei", sans-serif';ctx.fillStyle='#b8c4cb';ctx.fillText('动作与打击反馈演示',65,96);
 const sx=cfg.scale,px=cfg.x,py=cfg.y;
 function sprite(x,y,scale){const f=cfg.frames[s.frame];ctx.imageSmoothingEnabled=true;ctx.drawImage(sheet,f.x,f.y,f.w,f.h,x+(f.x-f.anchorX)*scale,y+(f.y-f.anchorY)*scale,f.w*scale,f.h*scale);}
 ellipse(ctx,px,py+3,100,14,'#1c282e');
 const hit=s.fx&&s.hit>=0&&s.hit<.20;
 const shake=hit?Math.sin(s.hit*150)*4*Math.max(0,1-s.hit/.2):0;
 const tx=cfg.targetX,ty=cfg.targetY;
 ellipse(ctx,tx+27,py+5,68,13,'#1c282e');
 ctx.save();ctx.translate(shake,0);ctx.fillStyle=hit&&s.hit<.075?'#eed3a1':'#98764d';ctx.fillRect(tx,ty-77,56,py-ty+77);
 ctx.fillStyle='#715339';ctx.fillRect(tx+43,ty-77,13,py-ty+77);ellipse(ctx,tx+28,ty-77,28,10,'#b18b5b');
 ctx.strokeStyle='#bd9568';ctx.lineWidth=2;for(let i=0;i<4;i++){ctx.beginPath();ctx.moveTo(tx+9+i*10,ty-65);ctx.lineTo(tx+9+i*10,py-8);ctx.stroke();}
 ctx.fillStyle='#5d6668';ctx.fillRect(tx-3,ty-48,62,9);ctx.fillRect(tx-3,ty+69,62,9);ctx.restore();
 sprite(px,py,sx);
 // Blade path is only visible during active pose samples; never a body-sized flash.
 if(s.fx&&s.frame>=5&&s.frame<=8){const a=[.45,.75,.42,.12][s.frame-5];const tips=[[2125,210],[360,548],[754,570],[1098,623]];const f=cfg.frames[s.frame],tip=tips[s.frame-5];const bx=px+(tip[0]-f.anchorX)*sx,by=py+(tip[1]-f.anchorY)*sx;ctx.save();ctx.globalAlpha=a;ctx.strokeStyle='#99d6ff';ctx.lineWidth=7;ctx.beginPath();ctx.moveTo(bx-112,by+8);ctx.quadraticCurveTo(bx-54,by-24,bx,by);ctx.stroke();ctx.strokeStyle='#e0f5ff';ctx.lineWidth=2.3;ctx.stroke();ctx.restore();}
 if(hit){const q=1-s.hit/.2;ctx.save();ctx.translate(tx,ty);ctx.globalAlpha=q;ctx.strokeStyle='#ffd483';ctx.lineWidth=2.3;for(let i=0;i<8;i++){let a=i*Math.PI/4;let r=9+20*(1-q);ctx.beginPath();ctx.moveTo(Math.cos(a)*4,Math.sin(a)*4);ctx.lineTo(Math.cos(a)*r,Math.sin(a)*r);ctx.stroke();}ellipse(ctx,0,0,5,5,'#fff0bb');ctx.restore();}
 ctx.fillStyle='#202c34';ctx.fillRect(961,478,261,189);ctx.strokeStyle='#56656f';ctx.strokeRect(961,478,261,189);
 ctx.fillStyle='#c9d4da';ctx.font='15px "Microsoft YaHei", sans-serif';ctx.fillText('游戏尺寸 · 人物约94px',979,504);
 ellipse(ctx,1082,637,35,5,'#17232a');sprite(1082,637,cfg.smallScale);
 ctx.fillStyle='#a5b5bf';ctx.font='14px "Microsoft YaHei", sans-serif';ctx.fillText('姿态 '+String(s.frame+1).padStart(2,'0')+'/12',65,662);
 ctx.fillStyle='#52616b';ctx.fillRect(65,684,1150,2);ctx.fillStyle='#bacbd6';ctx.fillRect(65,684,1150*t/DURATION,2);
}
scope.SlashScene={draw,stateAt,DURATION,FPS,attacks,holds,bounds,contact};
})(typeof module!=='undefined'?module.exports:window);
