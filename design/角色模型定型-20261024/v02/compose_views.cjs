// Paste actual Blender renders without resizing or redrawing the character.
const path=require('path'),fs=require('fs');
const {createCanvas,loadImage}=require(path.resolve(__dirname,'../../../_tools/node_modules/@napi-rs/canvas'));
async function main(){
 const names=['front','side','back','hero'];
 const ims=await Promise.all(names.map(n=>loadImage(path.join(__dirname,n+'.png'))));
 const w=ims[0].width,h=ims[0].height,label=28;
 if(ims.some(i=>i.width!==w||i.height!==h))throw Error('Unequal view dimensions');
 const c=createCanvas(w*2,(h+label)*2),ctx=c.getContext('2d');
 ctx.fillStyle='#ebebe9';ctx.fillRect(0,0,c.width,c.height);ctx.font='14px sans-serif';
 for(let i=0;i<ims.length;i++){
  const x=i%2*w,y=Math.floor(i/2)*(h+label);
  ctx.fillStyle='#2d2f34';ctx.fillText(names[i].toUpperCase(),x+12,y+19);
  ctx.drawImage(ims[i],x,y+label);
 }
 fs.writeFileSync(path.join(__dirname,'views.png'),c.toBuffer('image/png'));
 console.log(path.join(__dirname,'views.png'));
}
main().catch(e=>{console.error(e);process.exit(1)});
