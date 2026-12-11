const {createCanvas,loadImage,GlobalFonts}=require('@napi-rs/canvas'); GlobalFonts.registerFromPath('C:/Windows/Fonts/msyh.ttc','Microsoft YaHei'); const fs=require('fs'); const path=require('path');
const base=path.resolve('design/六连刀-分帧审查-20261024/v01');
const names=['斜劈','反撩','横扫','回身下劈','沉身上挑','落刀重砸'];
function label(n){if(n<15)return names[0];if(n<30)return names[1];if(n<48)return names[2];if(n<66)return names[3];if(n<85)return names[4];return names[5]}
async function main(){let all=[];for(let n=0;n<=114;n++){let im=await loadImage(path.join(base,'frames',`f${String(n).padStart(3,'0')}.png`));all.push({n,im})}
const crop={x:250,y:90,w:780,h:540};
async function page(items,cols,cellW,out,thumbs=false){let cellH=Math.round(cellW*crop.h/crop.w), labH=30, rows=Math.ceil(items.length/cols), c=createCanvas(cols*cellW,rows*(cellH+labH)),x=c.getContext('2d');x.fillStyle='#18202a';x.fillRect(0,0,c.width,c.height);for(let i=0;i<items.length;i++){let {n,im}=items[i],xx=(i%cols)*cellW,yy=Math.floor(i/cols)*(cellH+labH);x.drawImage(im,crop.x,crop.y,crop.w,crop.h,xx,yy,cellW,cellH);x.fillStyle='#111820';x.fillRect(xx,yy+cellH,cellW,labH);x.fillStyle='#fff';x.font='16px "Microsoft YaHei"';x.fillText(`F${String(n).padStart(3,'0')}｜${(n/30).toFixed(3)}s｜${label(n)}`,xx+8,yy+21)}fs.writeFileSync(out,c.toBuffer('image/png'))}
let sampled=all.filter(a=>a.n%3===0);await page(sampled,6,400,path.join(base,'overview.png'));
let cuts=[[0,14],[15,29],[30,47],[48,65],[66,84],[85,114]];for(let i=0;i<6;i++){let its=all.slice(cuts[i][0],cuts[i][1]+1);await page(its,4,480,path.join(base,`sheet-0${i+1}-${names[i]}.png`))}
}
main().catch(e=>{console.error(e);process.exit(1)});


