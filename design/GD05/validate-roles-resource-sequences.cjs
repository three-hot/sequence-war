'use strict';
// Arithmetic thought experiments from GD05 fields and explicitly recorded effect coefficients.
// No game simulation, enemy AI, balance verdict, or assertion about real uptime is produced.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto'),assert=require('node:assert/strict');
const manifestPath=path.join(__dirname,'角色规则-manifest.json'),raw=fs.readFileSync(manifestPath,'utf8'),m=JSON.parse(raw),skills=new Map(m.skills.map(s=>[s.id,s]));
const output={inputSha256:crypto.createHash('sha256').update(raw).digest('hex'),kind:'bounded-resource-arithmetic-only',gameplaySimulationRun:false,balanceProven:false,assumptions:['120-second stationary target availability or explicitly missed attacks; no enemy movement/death/interrupt model.','Imported MP limits, hit gain cap, basic interval, action lock and skill CD from manifest.','Effect coefficients below are explicit transcriptions of current skill descriptions, not separately authoritative mechanics.','A cast pauses the basic attack countdown for its action lock; no simultaneous full-rate basics.','Mana/CD commit at accepted start; missed committed casts remain paid. Failed affordability attempts do not spend, lock or start CD.'],scenarios:[]};
output.sourceDocumentSha256=crypto.createHash('sha256').update(fs.readFileSync(path.join(__dirname,'策划主稿.md'))).digest('hex');
function rank(build,id){return build.allocations.find(a=>a.id===id)?.rank||0;}
function sequence(build,hitRatio,stationary=true){
 const a=skills.get(build.activeSkillId),r=m.resources.mage,has=id=>rank(build,id),baseCost=a.manaCost+(has('M_P01')*5)+(has('M_T01')*2)+(has('M_T03')*1),discount=has('M_P03')*4;
 let mana=r.manaMax,t=0,nextCast=0,basicProgress=0,lock=0,rootHits=0,marks=0,casts=0,denied=0,paid=0,minMana=mana,rootReturns=0,chargedCasts=0,second=-1,secondReturn=0;
 const dt=.01,horizon=120;
 while(t<horizon-1e-8){
  const sec=Math.floor(t+1e-7);if(sec!==second){second=sec;secondReturn=0;}
  const regen=r.passiveManaPerSecond+(stationary&&t>=1?has('M_P08')*.5:0);mana=Math.min(r.manaMax,mana+regen*dt);
  if(t+1e-8>=nextCast){const charged=build.classId==='M_H02'?rootHits>=3:build.classId==='M_H01'?marks>=3:false,cost=Math.max(r.minimumMergedActiveManaCost,baseCost-(rootHits>=3?discount:0))+(charged?8:0);const cd=Math.max(m.formulas.cooldownFloorSeconds,a.cooldownSeconds+(build.classId==='M_H03'||charged?1:0)-has('M_T03')*.3);
   if(mana+1e-9>=cost){mana-=cost;paid+=cost;casts++;if(charged)chargedCasts++;lock=a.actionLockSeconds;nextCast=t+cd;if(rootHits>=3)rootHits=0;if(build.classId==='M_H01'){if(charged)marks=0;if(hitRatio===1)marks++;}minMana=Math.min(minMana,mana);}else denied++;
  }
  if(lock>0)lock=Math.max(0,lock-dt);else{basicProgress+=dt;if(basicProgress+1e-8>=r.basicInterval){basicProgress-=r.basicInterval;if(hitRatio===1){rootHits=Math.min(3,rootHits+1);const gain=Math.min(r.rootBasicHitMana,Math.max(0,r.rootBasicHitManaPerSecondCap-secondReturn));secondReturn+=gain;rootReturns+=gain;mana=Math.min(r.manaMax,mana+gain);}}}
  assert.ok(mana>=-1e-8&&mana<=r.manaMax+1e-8);t+=dt;
 }
 return{buildId:build.id,classId:build.classId,seconds:horizon,rootHits:hitRatio===1?'all available root basic and active attacks hit':'all root basic and active attacks miss',stationary,casts,chargedCasts,affordabilityDeniedFrames:denied,totalManaPaid:paid,totalRootHitManaReturned:rootReturns,endingMana:+mana.toFixed(4),minimumMana:+minMana.toFixed(4),interpretation:denied?'not indefinitely sustainable at requested cooldown cadence in this scenario':'no affordability stall in this bounded scenario; not proof of permanent real combat uptime'};
}
for(const b of m.builds.filter(b=>b.baseClass==='mage')){output.scenarios.push(sequence(b,1,true));output.scenarios.push(sequence(b,0,false));}
const floor=m.resources.mage.minimumMergedActiveManaCost;assert.equal(floor,8);assert.equal(Math.max(floor,22-100)+8,16);output.manaFloorCheck={base:22,discount:100,chargedSurcharge:8,actual:16,rule:'floor merged base cost first, then charged-core surcharge'};
const shield={oldRemaining:200,consumeFraction:.8,consumed:200,remainingAfterConsume:0,rawDerived:160,healFromConsumed:0};assert.equal(shield.rawDerived,shield.consumed*shield.consumeFraction);output.shieldBudgetExample=shield;
// A finite DOT budget cannot be both cashed out and left to tick in full.
const dot={remainingBudget:120,cashoutFraction:.5,cashout:60,remainingAfter:60};assert.equal(dot.cashout+dot.remainingAfter,dot.remainingBudget);output.dotBudgetExample=dot;
const e=m.formulas.curseCashoutExample;if(e){const rawBudget=e.baseDotDpsMultiplier*e.extendedSeconds*e.dotTalentMultiplier,close=(x,y)=>assert.ok(Math.abs(x-y)<1e-9);close(rawBudget,e.remainingRawDotBudgetMultiplier);close(rawBudget*e.cashoutFraction,e.cashoutRawMultiplier);close(e.cashoutRawMultiplier+e.remainingRawAfterCashoutMultiplier,rawBudget);assert.ok(e.rootBasicHitTime<Math.min(...e.dotTickTimes));output.curseCashoutTiming={source:'manifest.formulas.curseCashoutExample',thirdRootActiveTime:e.thirdCastTime,nextRootBasicTime:e.rootBasicHitTime,firstNewDotTick:Math.min(...e.dotTickTimes),remainingRawBudget:rawBudget,cashoutRaw:e.cashoutRawMultiplier,afterCashoutRaw:e.remainingRawAfterCashoutMultiplier,oldFailureAvoided:'cashout is a root-basic window before first tick, not the next nine-second active cooldown',targetResistanceApplications:1};}
output.paladinTotalBudgetDistribution=[0,1,2,3].map(targets=>{const total=targets?200*.8:0,perTarget=targets?total/targets:0;assert.ok(targets===0?total===0:Math.abs(perTarget*targets-160)<1e-9);return{actuallyHitRootTargets:targets,consumedShield:200,totalRawDamage:total,perTargetRaw:perTarget,newTargetsSelected:0};});
output.magePerActualHitTarget=[1,2,3].map(targets=>{const panelS=m.resources.mage.weaponBase+2*(m.resources.mage.initialIntelligence+2*2),perTarget=.6*panelS;return{actuallyHitRootTargets:targets,panelS,perTargetRaw:perTarget,totalRaw:perTarget*targets,newTargetsSelected:0,scope:'M_H01/M_H02 same root actually hit set only; max3; no separate radius'};});
output.passedArithmeticBounds=true;fs.writeFileSync(path.join(__dirname,'validation-results-resource-sequences.json'),JSON.stringify(output,null,2)+'\n','utf8');console.log(JSON.stringify(output,null,2));
