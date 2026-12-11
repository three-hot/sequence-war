const fs=require('fs'),path=require('path');
const {createCanvas,loadImage}=require(path.resolve(__dirname,'../../../_tools/node_modules/@napi-rs/canvas'));
async function main(){
const inp=process.argv[2]||'preview', out=process.argv[3]||'review/contact-sheet.png';
const files=fs.readdirSync(path.resolve(__dirname,inp)).filter(x=>/\.png$/i.test(x)).sort();
if(!files.length)throw Error('No frames');
const cols=4,w=400,h=248,rows=Math.ceil(files.length/cols);
const c=createCanvas(cols*w,rows*h),x=c.getContext('2d');
x.fillStyle='#111721';x.fillRect(0,0,c.width,c.height);
for(let i=0;i<files.length;i++){let im=await loadImage(path.resolve(__dirname,inp,files[i]));let col=i%cols,row=Math.floor(i/cols),sc=Math.min(w/im.width,(h-24)/im.height);let dw=im.width*sc,dh=im.height*sc;x.drawImage(im,col*w+(w-dw)/2,row*h,dw,dh);x.fillStyle='#d9e3ef';x.font='14px sans-serif';x.fillText(files[i],col*w+12,row*h+h-6);}
const p=path.resolve(__dirname,out);fs.mkdirSync(path.dirname(p),{recursive:true});fs.writeFileSync(p,c.toBuffer('image/png'));console.log(p);
}main().catch(e=>{console.error(e);process.exit(1)});

