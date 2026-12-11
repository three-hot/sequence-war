'use strict';
const {chromium}=require('C:/Users/Administrator/.codex/skills/huashu-design/node_modules/playwright');
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({headless:true,executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe'});
 const page=await browser.newPage({viewport:{width:1280,height:1000},deviceScaleFactor:1});
 const errors=[],failed=[];page.on('pageerror',e=>errors.push(String(e)));page.on('requestfailed',r=>failed.push(r.url()));
 const url=process.argv[2]||'http://127.0.0.1:52014/';
 try{
  const response=await page.goto(url);assert.equal(response.status(),200);assert.equal(response.headers()['cache-control'],'no-store');
  await page.waitForFunction(()=>window.runPreview?.getState().ready,{timeout:120000});
  await page.waitForFunction(()=>window.runPreview.getState().loops>=10,{timeout:15000});
  const original=await page.evaluate(()=>window.runPreview.getState());assert.equal(original.revision,'run-tachi-v3');assert(original.playing&&original.speed===1&&original.frameCount===8&&original.loopMs===640);
  assert(original.history.some((h,i,a)=>i&&a[i-1].frame===8&&h.frame===1),'8 to 1 actual boundary');
  await page.screenshot({path:path.join(__dirname,'../exports/连续预览-运行截图.png')});
  await page.locator('#half').click();const halfStart=await page.evaluate(()=>window.runPreview.getState());await page.waitForTimeout(1350);const halfEnd=await page.evaluate(()=>window.runPreview.getState());
  const halfAdvance=halfEnd.elapsed-halfStart.elapsed;assert(halfAdvance>575&&halfAdvance<775,`half speed measured ${halfAdvance}`);
  await page.locator('#play').click();const paused=await page.evaluate(()=>window.runPreview.getState());await page.waitForTimeout(250);const still=await page.evaluate(()=>window.runPreview.getState());assert.equal(still.elapsed,paused.elapsed);assert.equal(still.playing,false);
  await page.locator('#timeline button').nth(7).click();assert.equal((await page.evaluate(()=>window.runPreview.getState())).frame,8);
  await page.locator('#next').click();assert.equal((await page.evaluate(()=>window.runPreview.getState())).frame,1);
  await page.locator('#prev').click();assert.equal((await page.evaluate(()=>window.runPreview.getState())).frame,8);
  await page.locator('#normal').click();await page.locator('#play').click();await page.waitForTimeout(200);const resumed=await page.evaluate(()=>window.runPreview.getState());assert(resumed.playing&&resumed.speed===1);
  await page.locator('#ground').uncheck();await page.locator('#ground').check();
  assert.deepEqual(errors,[]);assert.deepEqual(failed,[]);
  const report={url,date:new Date().toISOString(),browser:await browser.version(),originalTenLoops:original,halfSpeed:{wallWaitMs:1350,animationAdvanceMs:halfAdvance,start:halfStart.elapsed,end:halfEnd.elapsed},pauseStable:true,step8to1:true,previous1to8:true,resumed:true,consoleErrors:errors,failedRequests:failed,limitations:'Headless desktop browser/control verification; motion quality and anatomy require visual review. Not game integration, phone or real player acceptance.'};
  fs.writeFileSync(path.join(__dirname,'../exports/browser-validation.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({pass:true,loops:original.loops,halfAdvance,errors,failed}));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
