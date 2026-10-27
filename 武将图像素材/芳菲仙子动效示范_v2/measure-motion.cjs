const fs=require('fs'),path=require('path');
const v1=require('../芳菲仙子动效示范_v1/motion.js'),v2=require('./motion.js');
const result={};
for(const variant of ['real','divine']){
 result[variant]={};
 for(const [name,m]of [['v1',v1],['v2',v2]]){
  const start=m.rigs[variant].tip,points=[],legs=[];
  for(let i=0;i<=1000;i++){const t=m.rigs[variant].duration*i/1000;points.push(m.tipAt(variant,t));legs.push(m.stateAt(variant,t).leg);}
  result[variant][name]={maxPenTipDisplacementPixels:+Math.max(...points.map(p=>Math.hypot(p[0]-start[0],p[1]-start[1]))).toFixed(2),penTipXRange:+(Math.max(...points.map(p=>p[0]))-Math.min(...points.map(p=>p[0]))).toFixed(2),penTipYRange:+(Math.max(...points.map(p=>p[1]))-Math.min(...points.map(p=>p[1]))).toFixed(2),maxKneeDegrees:+(Math.max(...legs)*180/Math.PI).toFixed(2)};
 }
}
fs.writeFileSync(path.join(__dirname,'evidence','motion-comparison.json'),JSON.stringify(result,null,2)+'\n');console.log(JSON.stringify(result,null,2));
