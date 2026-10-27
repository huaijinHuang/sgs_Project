/* Rebuild embedded images for file:// preview without network or dependencies. */
const fs=require('fs'),path=require('path'),crypto=require('crypto');
const dir=__dirname,assets={};
const motion=require('./motion.js');
const manifest={canvas:[1024,1536],source:'two flat originals',eventBinding:false,assets:[],toeCandidateEnabledByDefault:false};
for(const name of fs.readdirSync(path.join(dir,'assets')).filter(n=>n.endsWith('.png')).sort()){
  const bytes=fs.readFileSync(path.join(dir,'assets',name));assets[name]='data:image/png;base64,'+bytes.toString('base64');
  manifest.assets.push({path:'assets/'+name,sha256:crypto.createHash('sha256').update(bytes).digest('hex'),bytes:bytes.length});
}
fs.writeFileSync(path.join(dir,'embedded-assets.js'),'window.FANGFEI_ASSETS='+JSON.stringify(assets)+';\n');
fs.writeFileSync(path.join(dir,'manifest.json'),JSON.stringify(manifest,null,2)+'\n');
fs.writeFileSync(path.join(dir,'rig.json'),JSON.stringify({canvas:[motion.W,motion.H],angleUnit:'radians',coordinateSystem:'top-left; y down',sourcePixels:true,variants:motion.rigs},null,2)+'\n');
console.log('Embedded '+manifest.assets.length+' source/cleanplate/keypose assets.');
