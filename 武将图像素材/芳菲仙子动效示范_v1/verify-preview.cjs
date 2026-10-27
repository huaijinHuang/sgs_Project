/* Local-artifact renderer and visual evidence; no external browsing. */
const fs=require('fs'),path=require('path');
const {pathToFileURL}=require('url');
const {chromium}=require('playwright');
(async()=>{
 const browser=await chromium.launch({headless:true,channel:'msedge'});
 const page=await browser.newPage({viewport:{width:1320,height:1280},deviceScaleFactor:1});
 const errors=[];page.on('pageerror',e=>errors.push(e.message));
 await page.goto(pathToFileURL(path.join(__dirname,'index.html')).href);
 await page.waitForFunction(()=>window.motionPreview?.ready);
 await page.locator('#pause').click();
 await page.screenshot({path:path.join(__dirname,'evidence','preview-rest.png'),fullPage:true});
 const result=await page.evaluate(async()=>{
  const {renderers}=window.motionPreview,{rigs}=FangfeiMotion;
  const output={};
  function pixels(v,t){renderers[v].draw(t);return renderers[v].ctx.getImageData(0,0,1024,1536).data;}
  for(const v of ['real','divine']){
   const first=pixels(v,0).slice(),end=pixels(v,rigs[v].duration),r=renderers[v];let different=0;
   for(let i=0;i<first.length;i++)if(first[i]!==end[i])different++;
   output[v]={endpointDifferentBytes:different,canvas:[r.canvas.width,r.canvas.height]};
  }
  for(const v of ['real','divine']){const p=window.motionPreview.players[v];p.seek(rigs[v].duration*.65);}
  window.motionPreview.update();return{output};
 });
 for(const v of ['real','divine']){
  const names=await page.evaluate(v=>Object.keys(window.motionPreview.renderers[v].layers),v);
  for(const name of names){
   const data=await page.evaluate(({v,name})=>window.motionPreview.renderers[v].layers[name].toDataURL('image/png').split(',')[1],{v,name});
   fs.writeFileSync(path.join(__dirname,'layers',v,name+'.png'),Buffer.from(data,'base64'));
  }
  for(const name of ['bloom-halfopen','lotus','pen-trail']){
   const data=await page.evaluate(({v,name})=>{
    const r=window.motionPreview.renderers[v],d=r.rig.duration,c=document.createElement('canvas');c.width=1024;c.height=1536;
    const old=r.ctx;r.ctx=c.getContext('2d');
    const s=FangfeiMotion.stateAt(v,name==='pen-trail'?d*.5:d*.65,name==='pen-trail'?'write':'bloom');
    if(name==='lotus')s.bloom=0;if(name==='bloom-halfopen')s.lotus=0;r.effects(s,'full','full');r.ctx=old;
    return c.toDataURL('image/png').split(',')[1];
   },{v,name});
   fs.writeFileSync(path.join(__dirname,'layers',v,name+'.png'),Buffer.from(data,'base64'));
  }
  const frameDir=path.join(__dirname,'evidence',v+'-frames');fs.mkdirSync(frameDir,{recursive:true});
  for(let i=0;i<=44;i++){
   const data=await page.evaluate(({v,i})=>{const r=window.motionPreview.renderers[v];r.draw(i/44*r.rig.duration);const c=document.createElement('canvas');c.width=512;c.height=768;c.getContext('2d').drawImage(r.canvas,0,0,512,768);return c.toDataURL('image/png').split(',')[1];},{v,i});
   fs.writeFileSync(path.join(frameDir,String(i).padStart(3,'0')+'.png'),Buffer.from(data,'base64'));
  }
 }
 await page.evaluate(()=>{for(const p of Object.values(window.motionPreview.players))p.seek(p.duration*.65);window.motionPreview.update();});
 await page.screenshot({path:path.join(__dirname,'evidence','preview-active.png'),fullPage:true});
 // Real UI controls, including burst and disabled state.
 await page.locator('#reset').click();await page.locator('#burst').click();
 const burst=await page.evaluate(()=>Object.fromEntries(Object.entries(window.motionPreview.players).map(([v,p])=>[v,{time:p.time,merged:p.merged,pending:p.pending}])));
 await page.locator('#mode').selectOption('off');
 const off=await page.evaluate(()=>Object.values(window.motionPreview.players).every(p=>!p.playing&&p.time===0));
 result.output.ui={errors,burst,disabledResets:off};
 if(errors.length||!off||Object.values(result.output).some(v=>v.endpointDifferentBytes>0))throw new Error('Preview invariant failed');
 fs.writeFileSync(path.join(__dirname,'evidence','verification.json'),JSON.stringify(result.output,null,2)+'\n');
 console.log(JSON.stringify(result.output,null,2));await browser.close();
})().catch(e=>{console.error(e);process.exit(1);});
