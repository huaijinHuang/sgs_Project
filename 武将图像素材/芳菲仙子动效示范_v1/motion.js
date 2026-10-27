/* Standalone presentation experiment. No game session, RNG, or event subscription. */
(function (root) {
  'use strict';
  const W = 1024, H = 1536;
  const clamp = x => Math.max(0, Math.min(1, x));
  const ease = x => { x = clamp(x); return x*x*x*(10+x*(-15+6*x)); };
  const ramp = (t,a,b) => ease((t-a)/(b-a));
  const pulse = (t,a,b,c,d) => ramp(t,a,b)*(1-ramp(t,c,d));
  const deg = x => x*Math.PI/180;
  const rigs = {
    real: {
      title:'灯下生花',duration:2.2,elbow:[397,524],wrist:[330,525],knee:[553,739],ankle:[477,1129],tip:[311,559],
      arm:'M407 507 C383 500 356 500 327 505 L322 541 C345 546 373 547 407 539 Z',
      hand:'M335 507 C321 499 310 498 300 502 L279 463 Q276 458 270 462 L285 505 C272 499 262 501 254 510 C247 516 248 533 253 541 C262 553 280 558 297 556 L306 552 L311 563 L314 562 L307 544 Q325 549 336 539 Z',
      leg:'M508 715 C499 748 492 801 480 856 C469 920 451 998 425 1068 L401 1120 C385 1155 361 1195 339 1225 Q326 1239 334 1245 Q344 1253 354 1245 Q363 1259 374 1248 Q383 1258 391 1247 Q401 1254 410 1240 Q423 1244 433 1225 L493 1167 C512 1143 515 1110 523 1077 L553 959 C576 862 607 787 606 741 Q582 722 548 716 Z',
      foot:'M418 1091 C407 1122 389 1155 365 1190 L339 1225 Q326 1239 334 1245 Q344 1253 354 1245 Q363 1259 374 1248 Q383 1258 391 1247 Q401 1254 410 1240 Q423 1244 433 1225 L493 1167 C507 1150 514 1124 517 1104 Z',
      cuff:'M392 485 C407 481 424 481 435 487 L440 521 C430 532 420 539 404 541 L399 521 Z',
      skirt:'M581 770 C588 824 576 880 563 922 L550 934 L552 984 C578 976 591 925 603 886 L618 813 Z',
      hair:'M397 196 Q381 216 395 250 Q400 263 404 270 L410 266 Q402 245 404 224 L407 204 Z',
      bloom:[[242,576],[219,556]], lotus:[391,1279], shoe:[700,1344], hairpin:[587,80],
      phases:[[0,'静定'],[.12,'缓慢书写'],[.78,'笔迹生花'],[1.12,'轻抬足'],[1.57,'余势收束'],[1.95,'恢复原位']],
    },
    divine: {
      title:'挥笔芳华',duration:1.6,elbow:[355,514],wrist:[307,508],knee:[538,696],ankle:[443,1075],tip:[298,544],
      arm:'M357 491 C339 484 321 483 302 491 L297 526 C320 538 342 538 363 530 Z',
      hand:'M316 489 C298 482 284 477 270 482 L253 419 Q251 415 246 418 L262 485 C251 480 245 487 243 496 C239 513 250 528 267 533 L288 536 L297 547 L301 545 L291 526 Q306 533 318 524 Z',
      leg:'M489 673 C477 715 467 765 455 816 C441 887 421 959 403 1014 L380 1073 C364 1111 337 1155 315 1180 Q307 1193 317 1200 Q328 1207 339 1200 Q350 1209 360 1201 Q373 1208 382 1197 Q393 1204 402 1190 Q416 1192 427 1174 L458 1126 C474 1107 482 1077 492 1039 L531 914 C552 842 581 764 584 714 Q562 692 536 686 Z',
      foot:'M388 1055 C373 1092 349 1136 326 1165 L315 1180 Q307 1193 317 1200 Q328 1207 339 1200 Q350 1209 360 1201 Q373 1208 382 1197 Q393 1204 402 1190 Q416 1192 427 1174 L458 1126 C473 1106 480 1084 485 1067 Z',
      cuff:'M318 463 C337 461 353 465 365 479 L385 512 L366 529 C351 510 337 501 315 494 Z',
      skirt:'M568 717 C590 742 594 797 586 844 L573 856 L574 905 Q598 899 610 868 L620 791 L593 730 Z',
      hair:'M675 304 C692 342 709 388 721 424 L733 419 C717 375 703 334 686 302 Z',
      ribbon:'M800 535 C846 530 891 519 921 496 Q948 469 961 454 Q958 490 932 519 C890 550 850 557 808 554 Z',
      bloom:[[217,544],[193,515]],lotus:[375,1236],shoe:[675,1338],hairpin:[586,86],
      phases:[[0,'静定'],[.1,'提笔'],[.28,'轻挥毛笔'],[.55,'花开与莲纹'],[.83,'轻抬足'],[1.13,'收笔与余势'],[1.43,'恢复原位']],
    }
  };
  const clips = ['full','write','bloom','foot'];
  function stateAt(variant, seconds, clip='full', mode='full') {
    const r=rigs[variant];
    if(!r || !clips.includes(clip)) throw new Error('Unknown variant or segment');
    const t=Math.max(0,Math.min(r.duration,Number(seconds)||0)), u=t/r.duration;
    const s={t,u,arm:0,wrist:0,leg:0,foot:0,cuff:0,skirt:0,hair:0,ribbon:0,bloom:0,lotus:0,trail:0,toes:0,glint:0,phase:'静定'};
    s.phase=r.phases.filter(p=>p[0]<=t).at(-1)[1];
    if(mode==='off'||t===0||t>=r.duration)return s;
    const write=clip==='full'||clip==='write', flower=clip==='full'||clip==='bloom', foot=clip==='full'||clip==='foot';
    if(write){
      if(variant==='real'){
        const a=pulse(t,.12,.33,1.20,1.85);
        const stroke=pulse(t,.2,.35,.92,1.12);
        s.arm=deg(.55*a + .48*Math.sin((t-.20)*8)*stroke);
        s.wrist=deg(.48*Math.sin((t-.20)*9+1)*stroke + .9*pulse(t,1.04,1.25,1.42,1.80));
      }else{
        s.arm=deg(2.9*pulse(t,.1,.52,.88,1.43));
        s.wrist=deg(-7.2*pulse(t,.21,.69,.9,1.39));
      }
      s.cuff=s.arm*.28*pulse(t,.26,.55,r.duration*.68,r.duration*.97);
      s.hair=deg(.13*pulse(t,.34,.7,r.duration*.6,r.duration*.96));
      s.ribbon=deg(.5*pulse(t,.39,.76,1.05,1.56));
      s.trail=variant==='divine'?pulse(t,.26,.68,.90,1.35):0;
    }
    if(flower){
      s.bloom=pulse(u,.29,.54,.68,.94);
      s.lotus=variant==='divine'?pulse(u,.44,.63,.73,.96):0;
    }
    if(foot){
      s.leg=deg((variant==='real'?.46:.48)*pulse(u,.5,.68,.72,.94));
      s.foot=deg(-.42*pulse(u,.55,.71,.76,.95));
      s.toes=pulse(u,.61,.72,.76,.91);
      s.skirt=s.leg*.22*pulse(u,.57,.73,.80,.985);
      s.glint=variant==='divine'?pulse(u,.60,.68,.73,.86):0;
    }
    if(mode==='reduced'){
      for(const k of ['arm','wrist','leg','foot','cuff','skirt','hair','ribbon','toes','glint','trail','lotus'])s[k]=0;
      s.bloom*=.4;
    }
    return s;
  }
  function rotate(p,pivot,a){const x=p[0]-pivot[0],y=p[1]-pivot[1],c=Math.cos(a),s=Math.sin(a);return[pivot[0]+x*c-y*s,pivot[1]+x*s+y*c];}
  function tipAt(variant,t){const r=rigs[variant],s=stateAt(variant,t,'write');return rotate(rotate(r.tip,r.wrist,s.wrist),r.elbow,s.arm);}
  // Only one active body pose and one optional pending segment. Repeated requests
  // merge; current time never jumps backwards. No unbounded effects/queues.
  class Player {
    constructor(variant){this.variant=variant;this.time=0;this.clip='full';this.mode='full';this.playing=false;this.pending=null;this.loop=false;this.hold=0;this.merged=0;this.dispatched=0;}
    get duration(){return rigs[this.variant].duration;}
    trigger(clip='full'){
      if(!clips.includes(clip))throw new Error('Unknown segment');
      if(this.mode==='off')return false;
      this.dispatched++;
      if(this.playing){
        this.merged++;
        if(this.clip!=='full' && clip!==this.clip)this.pending=clip==='full'?'full':(this.pending==='full'?'full':clip);
        return false;
      }
      this.clip=clip;this.time=0;this.hold=0;this.playing=true;return true;
    }
    setMode(mode){if(!['full','reduced','off'].includes(mode))throw new Error('Unknown mode');this.mode=mode;if(mode==='off')this.stop();}
    stop(){this.time=0;this.playing=false;this.pending=null;this.hold=0;}
    seek(time){this.time=Math.max(0,Math.min(this.duration,time));this.hold=0;}
    advance(delta){
      let remaining=Math.max(0,Math.min(10,Number(delta)||0));
      if(!this.playing)return;
      const next=this.time+remaining;
      if(next<this.duration){this.time=next;return;}
      this.time=this.duration;this.hold+=next-this.duration;
      if(this.hold<.5)return;
      if(this.pending){const p=this.pending;this.pending=null;this.playing=false;this.trigger(p);return;}
      if(this.loop){this.time=0;this.hold=0;}else this.playing=false;
    }
    state(){return stateAt(this.variant,this.time,this.clip,this.mode);}
  }
  function makeCanvas(){const c=document.createElement('canvas');c.width=W;c.height=H;return c;}
  function clipped(image,path){const c=makeCanvas(),x=c.getContext('2d');x.clip(new Path2D(path));x.drawImage(image,0,0,W,H);return c;}
  class Renderer {
    constructor(canvas,variant,images){
      this.canvas=canvas;this.ctx=canvas.getContext('2d',{willReadFrequently:true});this.variant=variant;this.rig=rigs[variant];this.images=images;this.layers={};
      for(const key of ['arm','hand','leg','foot','cuff','skirt','hair','ribbon'])if(this.rig[key])this.layers[key]=clipped(images.original,this.rig[key]);
      this.layers.toesCandidate=clipped(images.toes,this.rig.foot);
      // Remove the foot from the calf layer; the foot remains a rigid child.
      const x=this.layers.leg.getContext('2d');x.save();
      // A 30+ px proximal overlap stays under the calf. Cutting both sprites at
      // one shared line creates a visible ankle seam as soon as either rotates.
      x.beginPath();x.rect(0,this.rig.ankle[1]-4,W,H);x.clip();
      x.globalCompositeOperation='destination-out';x.fill(new Path2D(this.rig.foot));x.restore();
      this.lastState=stateAt(variant,0);
    }
    original(){this.ctx.drawImage(this.images.original,0,0,W,H);}
    clearRegion(path,image){const x=this.ctx;x.save();x.clip(new Path2D(path));x.drawImage(image,0,0,W,H);x.restore();}
    joint(p,a){const x=this.ctx;x.translate(p[0],p[1]);x.rotate(a);x.translate(-p[0],-p[1]);}
    draw(seconds,clip='full',mode='full',options={}){
      const x=this.ctx,r=this.rig,s=stateAt(this.variant,seconds,clip,mode);this.lastState=s;
      x.clearRect(0,0,W,H);this.original();
      if(mode==='off'||seconds<=0||seconds>=r.duration)return s;
      if(s.leg||s.foot){
        this.clearRegion(r.leg,this.images.legPlate||this.images.empty);
        x.save();this.joint(r.knee,s.leg);
        x.save();this.joint(r.ankle,s.foot);x.drawImage(this.layers.foot,0,0);
        // Candidates require approval. Never silently activate mismatched toe art.
        if(options.toeCandidate&&s.toes){x.globalAlpha=.22*s.toes;x.drawImage(this.layers.toesCandidate,0,0);}
        x.restore();x.drawImage(this.layers.leg,0,0);x.restore();
        // Fixed knee overlap hides the calf root without relocating the upper leg.
        x.save();x.beginPath();x.ellipse(r.knee[0],r.knee[1]-23,49,32,0,0,Math.PI*2);x.clip();x.drawImage(this.images.original,0,0,W,H);x.restore();
      }
      if(s.arm||s.wrist){
        this.clearRegion(r.arm,this.images.empty);this.clearRegion(r.hand,this.images.empty);
        x.save();this.joint(r.elbow,s.arm);x.drawImage(this.layers.arm,0,0);this.joint(r.wrist,s.wrist);x.drawImage(this.layers.hand,0,0);x.restore();
        x.save();x.beginPath();x.ellipse(r.elbow[0]+6,r.elbow[1],9,15,0,0,Math.PI*2);x.clip();x.drawImage(this.images.original,0,0,W,H);x.restore();
      }
      // Thin loose edges only: the fitted sleeve and skirt coverage remain fixed.
      for(const [name,pivot,a] of [['cuff',r.elbow,s.cuff],['skirt',r.knee,s.skirt],['hair',[r.hairpin[0],245],s.hair],['ribbon',[810,545],s.ribbon]]){
        if(a&&this.layers[name]){x.save();this.joint(pivot,a);x.drawImage(this.layers[name],0,0);x.restore();}
      }
      this.effects(s,clip,mode);
      if(options.joints)this.guides(s);
      return s;
    }
    effects(s,clip,mode){
      const x=this.ctx,r=this.rig,divine=this.variant==='divine';
      if(s.bloom>.001){
        r.bloom.forEach((p,i)=>this.flower(p,clamp(s.bloom*(i?1.06:1)),i));
        if(mode!=='reduced')for(let i=0;i<4;i++){
          const v=clamp((s.u-.35-i*.03)/.52);if(v<=0||v>=1)continue;
          const a=Math.sin(v*Math.PI)*.36*s.bloom;x.save();x.globalAlpha=a;
          x.fillStyle='#ddc7fa';x.beginPath();x.ellipse(r.bloom[0][0]+Math.sin(i*2.7+v)*24,r.bloom[0][1]-v*(26+i*9),1.4,2.6,i,0,7);x.fill();x.restore();
        }
      }
      if(s.trail>.001){
        const points=[];for(let t=.25;t<=Math.min(s.t,.92);t+=.012)points.push(tipAt(this.variant,t));
        if(points.length>1){x.save();x.strokeStyle=`rgba(208,179,247,${s.trail*.75})`;x.lineWidth=1.3;x.lineCap='round';x.shadowBlur=7;x.shadowColor='#c2a3e2';x.beginPath();points.forEach((p,i)=>i?x.lineTo(...p):x.moveTo(...p));x.stroke();x.restore();}
      }
      if(s.lotus>.001){
        x.save();x.translate(...r.lotus);x.scale(1,.30);x.globalAlpha=s.lotus*.27;x.strokeStyle='#d5bcf4';x.lineWidth=1.2;
        const radius=47+12*ramp(s.u,.44,.93);x.beginPath();x.ellipse(0,0,radius,34,0,0,7);x.stroke();
        for(let i=0;i<7;i++){x.save();x.rotate(i*Math.PI/3.5);x.beginPath();x.moveTo(0,0);x.bezierCurveTo(-15,-24,-12,-39,0,-49);x.bezierCurveTo(12,-39,15,-24,0,0);x.stroke();x.restore();}x.restore();
      }
      if(divine&&s.glint){x.save();x.globalAlpha=s.glint*.24;x.strokeStyle='#fff4dd';x.lineWidth=1.1;x.beginPath();x.moveTo(r.shoe[0]-15,r.shoe[1]-10);x.quadraticCurveTo(r.shoe[0],r.shoe[1]-19,r.shoe[0]+15,r.shoe[1]-11);x.stroke();x.restore();}
      if(divine&&s.trail){x.save();x.globalAlpha=s.trail*.08;const g=x.createRadialGradient(...r.hairpin,0,...r.hairpin,17);g.addColorStop(0,'#fff6e6');g.addColorStop(1,'transparent');x.fillStyle=g;x.fillRect(r.hairpin[0]-18,r.hairpin[1]-18,36,36);x.restore();}
    }
    flower(p,open,index){
      const x=this.ctx;const alpha=pulse(open,0,.3,.99,1.4); // open never exceeds 1
      x.save();x.translate(...p);x.globalAlpha=.62*alpha;
      x.strokeStyle='rgba(172,146,192,.6)';x.lineWidth=.9;x.beginPath();x.moveTo(0,14);x.quadraticCurveTo(-3,6,0,-1);x.stroke();
      // Petals pivot at their base; constant petal dimensions, no balloon scaling.
      for(let i=0;i<5;i++){
        x.save();x.rotate(-.60+1.2*i/4);x.rotate((i-2)*.28*open);x.translate(0,-2);
        const g=x.createLinearGradient(0,0,0,-14);g.addColorStop(0,'rgba(172,130,202,.3)');g.addColorStop(.65,'rgba(227,204,247,.72)');g.addColorStop(1,'rgba(246,231,255,.9)');
        x.fillStyle=g;x.strokeStyle='rgba(242,220,255,.5)';x.lineWidth=.6;
        x.beginPath();x.moveTo(0,0);x.bezierCurveTo(-5,-4,-5,-10,0,-14-index*2);x.bezierCurveTo(5,-10,5,-4,0,0);x.fill();x.stroke();x.restore();
      }
      x.restore();
    }
    guides(s){const x=this.ctx,r=this.rig;x.save();x.fillStyle='#71f7dd';x.strokeStyle='#71f7dd';x.lineWidth=1.2;for(const p of [r.elbow,r.wrist,r.knee,r.ankle,tipAt(this.variant,s.t)]){x.beginPath();x.arc(...p,5,0,7);x.stroke();}x.restore();}
    exportLayer(name){return this.layers[name];}
  }
  const api={W,H,rigs,clips,ease,pulse,stateAt,tipAt,rotate,Player,Renderer};
  if(typeof module!=='undefined'&&module.exports)module.exports=api;root.FangfeiMotion=api;
})(typeof globalThis!=='undefined'?globalThis:this);
