const fs=require('fs'),path=require('path');
const duration=+process.argv[2]||3.2,hit=+process.argv[3]||1.35,step=+process.argv[4]||.95;
const sr=48000,n=Math.ceil(sr*duration),a=new Float32Array(n);let state=42421,low=0;
function noise(){state=(Math.imul(state,1664525)+1013904223)>>>0;return state/2147483648-1;}
for(let i=0;i<n;i++){const t=i/sr;let v=0,u=t-(hit-.21);if(u>=0&&u<.27){let en=Math.sin(Math.PI*u/.27)**1.4;let q=noise();low=.86*low+.14*q;v+=(q-low)*.23*en;}
u=t-hit;if(u>=0&&u<.65){let q=noise();v+=.38*Math.exp(-19*u)*Math.sin(2*Math.PI*(85*u-27*u*u));v+=q*.20*Math.exp(-48*u);v+=.075*Math.exp(-14*u)*Math.sin(2*Math.PI*1260*u);}
u=t-step;if(u>=0&&u<.16)v+=(.12*Math.sin(2*Math.PI*105*u)+noise()*.055)*Math.exp(-32*u);
a[i]=Math.max(-.95,Math.min(.95,v));}
const b=Buffer.alloc(44+n*2);b.write('RIFF');b.writeUInt32LE(36+n*2,4);b.write('WAVE',8);b.write('fmt ',12);b.writeUInt32LE(16,16);b.writeUInt16LE(1,20);b.writeUInt16LE(1,22);b.writeUInt32LE(sr,24);b.writeUInt32LE(sr*2,28);b.writeUInt16LE(2,32);b.writeUInt16LE(16,34);b.write('data',36);b.writeUInt32LE(n*2,40);for(let i=0;i<n;i++)b.writeInt16LE(Math.round(a[i]*32767),44+i*2);
const out=path.join(__dirname,'renders','chop-sfx.wav');fs.mkdirSync(path.dirname(out),{recursive:true});fs.writeFileSync(out,b);console.log(out);

