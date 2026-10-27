/* Animation rendering, with corresponding contours in original and authored pose.
   Each source remains untouched; face, scene and body outside these meshes stay fixed. */
(function(root){
 'use strict';
 const cross=(a,b,c)=>(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]);
 const inside=(p,a,b,c)=>cross(a,b,p)>=-1e-8&&cross(b,c,p)>=-1e-8&&cross(c,a,p)>=-1e-8;
 function triangulate(points){
  let ids=points.map((_,i)=>i),sum=0;
  for(let i=0;i<points.length;i++){const a=points[i],b=points[(i+1)%points.length];sum+=a[0]*b[1]-b[0]*a[1];}
  if(sum<0)ids.reverse();
  const out=[];let guard=0;
  while(ids.length>3&&guard++<1000){let found=false;
   for(let j=0;j<ids.length;j++){
    const a=ids[(j+ids.length-1)%ids.length],b=ids[j],c=ids[(j+1)%ids.length];
    if(cross(points[a],points[b],points[c])<1e-8)continue;
    if(ids.some(k=>k!==a&&k!==b&&k!==c&&inside(points[k],points[a],points[b],points[c])))continue;
    out.push([points[a],points[b],points[c]]);ids.splice(j,1);found=true;break;
   }
   if(!found)throw new Error('Invalid contour for animation mesh');
  }
  if(ids.length===3)out.push(ids.map(k=>points[k]));return out;
 }
 function subdivide(triangles,maxEdge=42){
  const out=[];
  function split(t,level){
   const d=t.map((p,i)=>Math.hypot(p[0]-t[(i+1)%3][0],p[1]-t[(i+1)%3][1]));
   if(Math.max(...d)<=maxEdge||level>=6){out.push(t);return;}
   const mid=t.map((p,i)=>[(p[0]+t[(i+1)%3][0])/2,(p[1]+t[(i+1)%3][1])/2]);
   split([t[0],mid[0],mid[2]],level+1);split([mid[0],t[1],mid[1]],level+1);
   split([mid[2],mid[1],t[2]],level+1);split([mid[0],mid[1],mid[2]],level+1);
  }
  triangles.forEach(t=>split(t,0));return out;
 }
 class PoseMesh {
  constructor(image,pose){
   this.canvas=document.createElement('canvas');this.canvas.width=1024;this.canvas.height=1536;
   const gl=this.canvas.getContext('webgl',{alpha:true,antialias:true,premultipliedAlpha:false,preserveDrawingBuffer:true});
   if(!gl)throw new Error('人物姿态插值需要浏览器 WebGL 支持');this.gl=gl;
   const shader=(type,src)=>{const s=gl.createShader(type);gl.shaderSource(s,src);gl.compileShader(s);if(!gl.getShaderParameter(s,gl.COMPILE_STATUS))throw new Error(gl.getShaderInfoLog(s));return s;};
   const p=gl.createProgram();
   gl.attachShader(p,shader(gl.VERTEX_SHADER,'attribute vec2 xy;attribute vec2 uvA;attribute vec2 uvB;varying vec2 a;varying vec2 b;void main(){gl_Position=vec4(xy.x/512.0-1.0,1.0-xy.y/768.0,0.,1.);a=uvA/vec2(1024.,1536.);b=uvB/vec2(1024.,1536.);}'));
   gl.attachShader(p,shader(gl.FRAGMENT_SHADER,'precision mediump float;uniform sampler2D texA;uniform sampler2D texB;uniform float blend;varying vec2 a;varying vec2 b;void main(){gl_FragColor=mix(texture2D(texA,a),texture2D(texB,b),blend);}'));
   gl.linkProgram(p);if(!gl.getProgramParameter(p,gl.LINK_STATUS))throw new Error(gl.getProgramInfoLog(p));gl.useProgram(p);this.program=p;
   this.buffer=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,this.buffer);
   for(const [n,offset]of [['xy',0],['uvA',8],['uvB',16]]){const loc=gl.getAttribLocation(p,n);gl.enableVertexAttribArray(loc);gl.vertexAttribPointer(loc,2,gl.FLOAT,false,24,offset);}
   for(const [i,img]of [image,pose].entries()){const t=gl.createTexture();gl.activeTexture(gl.TEXTURE0+i);gl.bindTexture(gl.TEXTURE_2D,t);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,img);gl.uniform1i(gl.getUniformLocation(p,i?'texB':'texA'),i);}
   this.blend=gl.getUniformLocation(p,'blend');gl.viewport(0,0,1024,1536);gl.clearColor(0,0,0,0);
  }
  draw(triangles,map,blend=0){
   const gl=this.gl;this.buffers??=new Map();let data=this.buffers.get(triangles);
   if(!data){data=new Float32Array(triangles.length*18);this.buffers.set(triangles,data);}let at=0;
   for(const tri of triangles)for(const v of tri){const a=v.a||v,b=v.b||a,p=map(a,b);data[at++]=p[0];data[at++]=p[1];data[at++]=a[0];data[at++]=a[1];data[at++]=b[0];data[at++]=b[1];}
   gl.clear(gl.COLOR_BUFFER_BIT);gl.uniform1f(this.blend,Math.max(0,Math.min(1,blend)));
   gl.bufferData(gl.ARRAY_BUFFER,data,gl.DYNAMIC_DRAW);gl.drawArrays(gl.TRIANGLES,0,data.length/6);
   return this.canvas;
  }
 }
 class PoseFlow {
  constructor(images,variant){
   this.field=globalThis.FANGFEI_FLOW[variant];
   const f=this.field,[rx,ry,w,h]=f.roi,masked=[];this.masks=[];
   for(const [i,image]of [images.original,images.pose].entries()){
    const mask=document.createElement('canvas');mask.width=1024;mask.height=1536;
    const mx=mask.getContext('2d'),data=mx.createImageData(w,h),raw=atob(f.mattes[i]);
    for(let j=0;j<raw.length;j++){data.data[j*4]=data.data[j*4+1]=data.data[j*4+2]=255;data.data[j*4+3]=raw.charCodeAt(j);}
    mx.putImageData(data,rx,ry);this.masks.push(mask);
    const c=document.createElement('canvas');c.width=1024;c.height=1536;const cx=c.getContext('2d');cx.drawImage(image,0,0);cx.globalCompositeOperation='destination-in';cx.drawImage(mask,0,0);
    masked.push(c);
   }
   this.masked=masked;this.mesh=new PoseMesh(masked[0],masked[1]);
   this.erase=document.createElement('canvas');this.erase.width=1024;this.erase.height=1536;
   const ex=this.erase.getContext('2d');ex.drawImage(images.empty,0,0);ex.globalCompositeOperation='destination-in';ex.drawImage(this.masks[0],0,0);
   // Matting can miss fingertips against similarly colored manuscript paper.
   // Clear the small original hand footprint in addition to the matte, rather
   // than leaving a stationary fragment behind the moving pose.
   const footprint=document.createElement('canvas');footprint.width=1024;footprint.height=1536;
   const fx=footprint.getContext('2d');fx.fillStyle='white';fx.beginPath();
   const box=variant==='real'?[242,479,98,82]:[236,471,87,70];fx.roundRect(...box,8);fx.fill();
   const pen=f.pens[0];fx.beginPath();fx.moveTo(...pen[0]);fx.lineTo(...pen[1]);fx.strokeStyle='white';fx.lineWidth=19;fx.lineCap='round';fx.stroke();
   fx.globalCompositeOperation='source-in';fx.drawImage(images.empty,0,0);ex.globalCompositeOperation='source-over';ex.drawImage(footprint,0,0);
   this.canvas=document.createElement('canvas');this.canvas.width=1024;this.canvas.height=1536;
   this.ctx=this.canvas.getContext('2d',{willReadFrequently:true});this.triangles=[];
   const grip=variant==='real'?[292,524]:[276,493],a0=f.pens[0][0],a1=f.pens[0][1],b0=f.pens[1][0],b1=f.pens[1][1];
   const av=[a1[0]-a0[0],a1[1]-a0[1]],bv=[b1[0]-b0[0],b1[1]-b0[1]],fraction=((grip[0]-a0[0])*av[0]+(grip[1]-a0[1])*av[1])/(av[0]**2+av[1]**2);
   this.pen={grips:[grip,[b0[0]+bv[0]*fraction,b0[1]+bv[1]*fraction]],lengths:[Math.hypot(...av),Math.hypot(...bv)],angles:[Math.atan2(av[1],av[0]),Math.atan2(bv[1],bv[0])]};
   const [x,y]=f.roi,cols=f.xs.length,rows=f.ys.length;
   for(const field of [f.forward,f.backward]){
    const points=[];
    for(let j=0;j<rows;j++)for(let i=0;i<cols;i++){
     const p=[x+f.xs[i],y+f.ys[j]];p.flow=field[j*cols+i];
     const edge=Math.min(f.xs[i],f.ys[j],f.roi[2]-1-f.xs[i],f.roi[3]-1-f.ys[j]);p.edge=Math.max(0,Math.min(1,edge/15));points.push(p);
    }
    const tris=[];for(let j=0;j<rows-1;j++)for(let i=0;i<cols-1;i++){
     const a=j*cols+i,b=a+1,c=a+cols,d=c+1;tris.push([points[a],points[b],points[d]],[points[a],points[d],points[c]]);
    }
    this.triangles.push(tris);
   }
  }
  draw(q,sweep=0,lift=0){
   const x=this.ctx;x.clearRect(0,0,1024,1536);x.globalCompositeOperation='lighter';
   for(let i=0;i<2;i++){
    x.globalAlpha=i?q:1-q;
    this.frameId=(this.frameId||0)+1;const frameId=this.frameId;
    const map=p=>{
     if(p.frameId===frameId)return p.cached;
     const save=value=>{p.frameId=frameId;p.cached=value;return value;};
     const amount=(i?1-q:q)*p.edge,motion=Math.min(1,Math.hypot(...p.flow)/35);
     const base=[p[0]+p.flow[0]*amount+sweep*motion*p.edge,p[1]+p.flow[1]*amount-lift*motion*p.edge];
     const pen=this.pen,source=this.field.pens[i],v=[source[1][0]-source[0][0],source[1][1]-source[0][1]],dx=p[0]-source[0][0],dy=p[1]-source[0][1];
     const fraction=Math.max(0,Math.min(1,(dx*v[0]+dy*v[1])/(v[0]**2+v[1]**2))),distance=Math.hypot(dx-v[0]*fraction,dy-v[1]*fraction),weight=Math.max(0,Math.min(1,(15-distance)/7));
     if(!weight)return save(base);
     const angle=(q-i)*(pen.angles[1]-pen.angles[0]),scale=i?pen.lengths[0]/pen.lengths[1]:1,c=Math.cos(angle),s=Math.sin(angle),u=p[0]-pen.grips[i][0],w=p[1]-pen.grips[i][1];
     const target=[pen.grips[0][0]+(pen.grips[1][0]-pen.grips[0][0])*q+sweep+(u*c-w*s)*scale,pen.grips[0][1]+(pen.grips[1][1]-pen.grips[0][1])*q-lift+(u*s+w*c)*scale];
     return save([base[0]*(1-weight)+target[0]*weight,base[1]*(1-weight)+target[1]*weight]);
    };
    x.drawImage(this.mesh.draw(this.triangles[i],map,i),0,0);
   }
   x.globalAlpha=1;const [rx,ry,w,h]=this.field.roi;
   const pixels=x.getImageData(rx,ry,w,h),normalizer=Math.max(.025,Math.min(q,1-q));
   for(let i=3;i<pixels.data.length;i+=4)pixels.data[i]=Math.min(255,pixels.data[i]/normalizer);
   x.putImageData(pixels,rx,ry);
   x.globalCompositeOperation='source-over';return this.canvas;
  }
 }
 function corresponding(a,b){
  if(a.length!==b.length)throw new Error('Key-pose contour mismatch');
  const tris=triangulate(a);return tris.map(t=>t.map(p=>({a:p,b:b[a.indexOf(p)]})));
 }
 const contours={
  real:{
   gripA:[292,524],gripB:[374,535],wristA:[330,525],wristB:[412,536],elbow:[397,524],pen:[270,462,311,559],penAngle:-.025,
   handA:[[335,507],[322,501],[308,495],[300,490],[294,486],[284,483],[271,485],[259,492],[251,504],[247,519],[251,536],[259,547],[272,551],[286,553],[300,550],[314,545],[326,543],[336,539]],
   handB:[[414,515],[400,506],[387,508],[382,513],[375,511],[368,509],[358,510],[348,511],[340,519],[334,528],[334,541],[342,552],[355,559],[370,562],[383,558],[392,551],[404,548],[416,540]],
   rootA:[399,525],rootB:[466,538],
   armA:[[326,506],[398,511],[402,539],[326,541]],
   armB:[[400,515],[435,513],[442,540],[401,546]],
   cuffA:[[392,485],[407,481],[424,481],[435,487],[440,521],[430,532],[420,539],[404,541],[399,521]],
   cuffB:[[397,478],[412,477],[430,482],[442,494],[452,523],[441,540],[428,546],[415,544],[413,520]],
  },
  divine:{
   gripA:[276,493],gripB:[295,381],wristA:[307,508],wristB:[312,416],elbow:[355,514],pen:[247,418,298,544],penAngle:.012,
   handA:[[316,489],[302,485],[289,481],[276,481],[269,484],[262,483],[254,485],[247,489],[242,499],[244,510],[252,521],[266,529],[281,533],[295,529],[310,526],[318,518]],
   handB:[[314,391],[305,379],[301,366],[291,352],[282,346],[273,346],[264,350],[257,357],[253,368],[255,381],[263,395],[277,407],[292,415],[303,419],[312,414],[318,405]],
   rootA:[367,519],rootB:[354,487],
   armA:[[307,490],[367,502],[372,535],[305,529]],
   armB:[[312,407],[356,478],[344,498],[300,425]],
   cuffA:[[315,462],[334,460],[353,469],[366,483],[380,505],[369,530],[350,514],[332,501],[315,494]],
   cuffB:[[333,438],[350,446],[365,462],[381,491],[390,521],[360,541],[330,530],[306,506],[304,476]],
  }
 };
 function path(points){return'M'+points.map(p=>p.join(' ')).join(' L')+' Z';}
 root.FangfeiPose={PoseMesh,PoseFlow,triangulate,subdivide,corresponding,contours,path};
})(globalThis);
