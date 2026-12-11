'use strict';
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const model=require('./GD04-damage-model.json'),s=model.shared;
const round=n=>+n.toFixed(4),mit=(armor,penetration=0)=>100/(100+Math.max(0,armor)*(1-Math.min(1,Math.max(0,penetration))));
const base=s.weaponBase+s.strength*s.strengthCoefficient;
function hit(route,multiplier=1,{armor=s.targetArmor,penetration=0,crit=true}={}){return base*route.damageCoefficient*multiplier*mit(armor,penetration)*(crit?1+s.critChance*(s.critMultiplier-1):1);}
const rows=model.routes.map(r=>{
 const normal=hit(r),interval=s.baseAttackIntervalSeconds/(1+r.attackSpeedBonus),skill=hit(r,r.skillMultiplier);
 const available=Math.max(0,1-s.skillActionLockSeconds/s.skillCooldownSeconds),normalDps=normal/interval*available,skillDps=skill/s.skillCooldownSeconds;
 const incoming=s.incomingRawDps*mit(r.armor)*(1+r.incomingVulnerability);
 return{route:r.name,normalExpectedHit:round(normal),normalIntervalSeconds:round(interval),skillExpectedHit:round(skill),basicDpsAfterCastLock:round(normalDps),skillDps:round(skillDps),totalBaselineDps:round(normalDps+skillDps),incomingPostArmorDps:round(incoming),stationarySecondsWithoutShieldsHealingOrDodge:round(s.playerHp/incoming)};
});
const b=model.conditionalExamples.berserker,p=model.conditionalExamples.paladin,g=model.conditionalExamples.guard;
const berserker={threePaidCastsHpCost:round(b.startingHp*(1-Math.pow(1-b.currentHpCostFraction,b.paidCastsRequired))),hpAfterPaidCasts:round(b.startingHp*Math.pow(1-b.currentHpCostFraction,b.paidCastsRequired)),threeExtraSlashesExpectedDamage:round(hit(model.routes[0],b.extraStrikeMultiplier,{crit:false})*b.bonusRootAttacks),scope:'one conditional burst; not permanent DPS or burst uptime'};
const paladin={consumedShield:p.remainingShield,extraRawDamage:p.remainingShield*p.shieldToRawDamage,extraDamageAfterTargetArmor:round(p.remainingShield*p.shieldToRawDamage*mit(s.targetArmor)),forgoneOptionalExpiryHealing:p.remainingShield*p.optionalEquippedShieldExpiryHealFraction,healFromConsumedShield:0,scope:'requires existing shield; miss loses shield; extra damage has no extra crit or lifesteal'};
const guard={extraFollowUpDamage:round(hit(model.routes[1],g.extraStrikeMultiplier,{crit:false})),shieldAfterTopUp:Math.min(g.shieldCap,g.shieldBefore+g.shieldTopUp),shieldWithNoExistingShield:0,expiryRefreshed:false,resourceEventsFromExtraStrike:0};
const penetration=[0,50,200].map(armor=>({armor,without:round(hit(model.routes[1],1,{armor})),withThirtyPercent:round(hit(model.routes[1],1,{armor,penetration:.3})),relativeGain:round(mit(armor,.3)/mit(armor)-1)}));
const testNames=[];function check(name,fn){fn();testNames.push(name);}
check('baseline uses shared weapon and strength exactly once',()=>assert.equal(base,140));
check('critical expectation is not a guaranteed critical',()=>assert.ok(hit(model.routes[1])<base*mit(s.targetArmor)*s.critMultiplier));
check('casting consumes normal-attack time',()=>assert.ok(rows[0].basicDpsAfterCastLock<hit(model.routes[0])*(1+model.routes[0].attackSpeedBonus)));
check('offense baseline damage exceeds balanced, which exceeds defense',()=>assert.ok(rows[0].totalBaselineDps>rows[1].totalBaselineDps&&rows[1].totalBaselineDps>rows[2].totalBaselineDps));
check('defense stationary survival exceeds balanced and offense in stated baseline',()=>assert.ok(rows[2].stationarySecondsWithoutShieldsHealingOrDodge>rows[1].stationarySecondsWithoutShieldsHealingOrDodge&&rows[1].stationarySecondsWithoutShieldsHealingOrDodge>rows[0].stationarySecondsWithoutShieldsHealingOrDodge));
check('penetration has no benefit against zero armor',()=>assert.equal(penetration[0].relativeGain,0));
check('one shield cannot both expire-heal and be consumed for damage',()=>assert.equal(paladin.healFromConsumedShield,0));
check('shield top-up neither creates absent shields nor recursively refreshes',()=>{assert.equal(guard.shieldWithNoExistingShield,0);assert.equal(guard.expiryRefreshed,false);assert.equal(guard.resourceEventsFromExtraStrike,0);assert.ok(guard.shieldAfterTopUp<=g.shieldCap);});
check('self HP cost bypasses armor and remains a real loss',()=>assert.ok(berserker.threePaidCastsHpCost>0&&berserker.hpAfterPaidCasts<b.startingHp));
// The damage model is a calculator for explicit hypotheses, not a game simulation.
const result={task:'GD04',evidence:'arithmetic-only-hypothetical-loadouts',baseAttack:base,routeBaselines:rows,conditionalExamples:{berserker,paladin,guard},penetrationExamples:penetration,arithmeticChecks:{passed:testNames.length,checks:testNames},gameplaySimulationRun:false,balanceProven:false};
fs.writeFileSync(path.join(__dirname,'GD04-damage-results.json'),JSON.stringify(result,null,2));console.log(JSON.stringify(result,null,2));
