const assert=require('assert/strict');
const {rigs,stateAt,tipAt,Player}=require('./motion.js');
let checks=0;
const check=(truth,message)=>{assert.ok(truth,message);checks++;};
const channels=['arm','wrist','leg','foot','cuff','skirt','hair','ribbon','bloom','lotus','trail','toes','glint','poseQ','clothQ','sweep','lift'];
for(const variant of ['real','divine']){
 const d=rigs[variant].duration;
 for(const clip of ['full','write','bloom','foot']){
  for(const t of [0,d,d+10])for(const ch of channels)check(stateAt(variant,t,clip)[ch]===0,variant+' restores '+ch);
  let previous=stateAt(variant,0,clip);
  for(let i=1;i<=2000;i++){
   const s=stateAt(variant,d*i/2000,clip);
   for(const k of channels){check(Number.isFinite(s[k]),'finite channel');check(Math.abs(s[k]-previous[k])<(['sweep','lift'].includes(k)?.25:.03),'continuous channel '+k);}
   previous=s;
  }
 }
 const p=new Player(variant);p.trigger('full');p.advance(.5);const before=p.time;
 for(let i=0;i<1000;i++)p.trigger('full');
 check(p.time===before,'burst cannot reset age');check(p.pending===null,'equivalent requests merge');check(p.merged===1000,'all repeated requests accounted');
 p.trigger('foot');check(p.pending===null,'full body clip covers smaller requests');
 p.advance(d);p.advance(.6);check(!p.playing,'finite finish');check(p.time===d,'finish is exact original');
 p.trigger('write');p.advance(.3);p.trigger('full');check(p.pending==='full','important request coalesces to one pending clip');
 for(let i=0;i<50;i++)p.trigger('bloom');check(p.pending==='full','important pending cannot be downgraded');
 p.setMode('off');check(!p.playing&&p.time===0&&p.pending===null,'disable clears poses immediately');check(!p.trigger(),'disabled ignores triggers');
 p.setMode('full');p.loop=true;p.trigger();
 for(let i=0;i<10000;i++)p.advance(1/60);
 check(p.time>=0&&p.time<=d,'long repeat stays bounded');
 for(const t of [.2,.7,1]){const s=stateAt(variant,t,'full','reduced');check(s.poseQ===0&&s.sweep===0&&s.leg===0&&s.trail===0&&s.lotus===0,'reduced has no body motion or trails');}
 const tip=tipAt(variant,0);check(tip[0]===rigs[variant].tip[0]&&tip[1]===rigs[variant].tip[1],'tip starts on source pen');
 check(stateAt(variant,d*.15).leg===0,'primary motion precedes leg');
}
console.log(JSON.stringify({status:'passed',checks,scope:'timeline, merge, bounds, reduction, exact numeric restoration; visual QA is separate'},null,2));
