'use strict';
const {chromium}=require('C:/Users/Administrator/.codex/skills/huashu-design/node_modules/playwright');
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({headless:true,executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe'});
 const out=path.resolve(__dirname,'../exports'),errors=[],failed=[];
 try{
  const page=await browser.newPage({viewport:{width:1265,height:712},deviceScaleFactor:1});
  page.on('pageerror',e=>errors.push(String(e)));page.on('requestfailed',r=>failed.push(r.url()));
  await page.goto('http://127.0.0.1:52014/');await page.waitForFunction(()=>window.runPreview?.getState().ready);
  const state=await page.evaluate(()=>window.runPreview.getState());assert.equal(state.revision,'run-tachi-v3-grounded');assert.equal(state.frameCount,8);assert.equal(state.loopMs,640);
  const positions=await page.evaluate(()=>Object.fromEntries(['stage','play','normal','half','timeline'].map(id=>{const r=document.getElementById(id).getBoundingClientRect();return [id,{x:r.x,y:r.y,width:r.width,height:r.height,bottom:r.bottom}]})));
  for(const id of ['stage','play','normal','half','timeline'])assert(positions[id].bottom<=712,`${id} below fold`);
  await page.locator('#timeline button').first().click();await page.screenshot({path:path.join(out,'连续预览-运行截图.png')});
  await page.locator('#timeline button').nth(2).click();await page.screenshot({path:path.join(out,'grounded-03-712px.png')});
  await page.locator('#timeline button').nth(6).click();await page.screenshot({path:path.join(out,'grounded-07-712px.png')});
  await page.locator('#play').click();await page.waitForTimeout(720);const later=await page.evaluate(()=>window.runPreview.getState());assert(later.playing&&later.elapsed>640);
  assert.deepEqual(errors,[]);assert.deepEqual(failed,[]);
  fs.writeFileSync(path.join(out,'grounded-validation.json'),JSON.stringify({date:new Date().toISOString(),browser:await browser.version(),viewport:{width:1265,height:712},state,positions,loadedAndPlaying:true,errors,failed,scope:'Focused grounded revision load, 640ms timing and one-screen layout check; previous v3 full playback/control results are historical, not rerun for grounded.'},null,2));console.log(JSON.stringify({pass:true,revision:state.revision,positions,errors,failed}));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
