"""Compute animation correspondence vectors, without modifying source images."""
import json
from pathlib import Path
import base64
import cv2
import numpy as np

root=Path(__file__).resolve().parent
out={}
def initial_field(shape,points):
    h,w=shape
    a=np.array([p[0] for p in points],dtype=float)/[w,h]
    b=np.array([p[1] for p in points],dtype=float)
    def kernel(v):
        d=((v[:,None,:]-a[None,:,:])**2).sum(2)
        return d*np.log(d+1e-10)
    p=np.column_stack([np.ones(len(a)),a])
    k=kernel(a)+np.eye(len(a))*1e-5
    matrix=np.block([[k,p],[p.T,np.zeros((3,3))]])
    weights=np.linalg.solve(matrix,np.vstack([b,np.zeros((3,2))]))
    yy,xx=np.mgrid[:h,:w];coords=np.column_stack([xx.ravel()/w,yy.ravel()/h])
    values=np.column_stack([kernel(coords),np.ones(len(coords)),coords])@weights
    return values.reshape(h,w,2).astype(np.float32)
for variant,roi in [('real',(220,435,285,155)),('divine',(220,275,285,310))]:
    x,y,w,h=roi
    def read(name):
        image=cv2.imdecode(np.fromfile(root/'assets'/name,dtype=np.uint8),cv2.IMREAD_COLOR)
        return image[y:y+h,x:x+w]
    ca,cb=read(variant+'-original.png'),read(variant+'-write-key.png')
    a,b=cv2.cvtColor(ca,cv2.COLOR_BGR2GRAY),cv2.cvtColor(cb,cv2.COLOR_BGR2GRAY)
    if variant=='real':
        polys=[[(390,445),(430,446),(451,492),(450,536),(433,552),(401,550),(380,543),(330,547),(300,556),(270,554),(252,545),(247,522),(252,502),(270,490),(284,482),(302,486),(322,502),(350,500),(377,486)],
               [(387,445),(431,445),(458,494),(454,542),(433,553),(406,551),(386,562),(355,563),(337,554),(330,535),(335,519),(350,508),(367,503),(385,507),(401,510),(402,488)]]
        sure=[[(290,518),(345,524),(390,526),(412,488)],[(371,533),(422,529),(430,491)]]
        pens=[[(270,462),(311,559)],[(355,475),(392,570)]]
    else:
        polys=[[(343,435),(383,440),(405,482),(400,532),(369,551),(325,544),(302,536),(275,535),(253,527),(243,513),(242,492),(253,484),(271,476),(292,480),(308,484),(322,464)],
               [(342,433),(385,441),(405,477),(400,534),(360,546),(310,544),(271,535),(252,515),(259,472),(272,435),(276,416),(262,405),(254,388),(250,369),(255,351),(269,344),(283,343),(296,352),(303,372),(308,395),(319,424)]]
        sure=[[(271,504),(331,516),(358,490)],[(280,377),(314,438),(339,480),(314,512)]]
        pens=[[(247,418),(298,544)],[(263,294),(317,438)]]
    mattes=[]
    for ci,(image,poly,seeds,pen) in enumerate(zip([ca,cb],polys,sure,pens)):
        rough=np.zeros((h,w),np.uint8)
        cv2.fillPoly(rough,[np.array(poly,dtype=np.int32)-[x,y]],255)
        pa,pb=np.array(pen,dtype=np.int32)-[x,y]
        cv2.line(rough,tuple(pa),tuple(pb),255,10)
        search=cv2.dilate(rough,np.ones((27,27),np.uint8))
        labels=np.full((h,w),cv2.GC_BGD,np.uint8)
        labels[search>0]=cv2.GC_PR_BGD;labels[rough>0]=cv2.GC_PR_FGD
        for sx,sy in seeds:cv2.circle(labels,(sx-x,sy-y),4,cv2.GC_FGD,-1)
        cv2.line(labels,tuple(pa),tuple(pb),cv2.GC_FGD,2)
        cv2.grabCut(image,labels,None,np.zeros((1,65)),np.zeros((1,65)),6,cv2.GC_INIT_WITH_MASK)
        mask=np.where((labels==cv2.GC_FGD)|(labels==cv2.GC_PR_FGD),255,0).astype(np.uint8)
        # Matte labels are analysis data consumed by the animation renderer.
        mask=cv2.GaussianBlur(mask,(3,3),.6)
        mattes.append(base64.b64encode(mask.tobytes()).decode('ascii'))
    anchors=[([0,0],[0,0]),([w-1,0],[0,0]),([0,h-1],[0,0]),([w-1,h-1],[0,0]),([w//2,0],[0,0]),([w//2,h-1],[0,0]),([0,h//2],[0,0]),([w-1,h//2],[0,0])]
    if variant=='real':
        landmarks=[((270,462),(355,475)),((292,524),(374,535)),((311,559),(392,570)),((272,494),(355,509)),((252,524),(335,537)),((289,549),(370,559)),((330,525),(411,533)),((397,524),(438,525)),((391,455),(391,455)),((440,500),(440,500)),((445,545),(445,545))]
    else:
        landmarks=[((247,418),(263,294)),((276,493),(295,381)),((298,544),(317,438)),((270,481),(281,347)),((244,503),(255,374)),((270,528),(280,410)),((307,508),(310,416)),((367,519),(354,487)),((383,445),(383,445)),((399,490),(399,490)),((400,535),(400,535))]
    forward=list(anchors);backward=list(anchors)
    for s,t in landmarks:
        forward.append(([s[0]-x,s[1]-y],[t[0]-s[0],t[1]-s[1]]))
        backward.append(([t[0]-x,t[1]-y],[s[0]-t[0],s[1]-t[1]]))
    vectors=[]
    for first,second,controls in [(a,b,forward),(b,a,backward)]:
        method=cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
        method.setFinestScale(0)
        method.setGradientDescentIterations(35)
        method.setVariationalRefinementIterations(8)
        initial=initial_field(first.shape,controls)
        refined=method.calc(first,second,initial.copy())
        flow=initial+np.clip(refined-initial,-3,3)*.2
        pen_index=len(vectors)
        ps=np.array(pens[pen_index][0],dtype=float)-[x,y];pe=np.array(pens[pen_index][1],dtype=float)-[x,y]
        ts=np.array(pens[1-pen_index][0],dtype=float)-[x,y];te=np.array(pens[1-pen_index][1],dtype=float)-[x,y]
        v=pe-ps;u=te-ts
        yy,xx=np.mgrid[:h,:w];coords=np.stack([xx,yy],axis=-1).astype(float)
        delta=coords-ps;projection=np.clip((delta*v).sum(2)/(v@v),0,1)
        distance=np.linalg.norm(delta-projection[:,:,None]*v,axis=2)
        real=(u@v)/(v@v);imag=(v[0]*u[1]-v[1]*u[0])/(v@v)
        mapped=np.stack([real*delta[:,:,0]-imag*delta[:,:,1],imag*delta[:,:,0]+real*delta[:,:,1]],axis=-1)+ts
        weight=np.clip((16-distance)/8,0,1)[:,:,None]
        flow=flow*(1-weight)+(mapped-coords)*weight
        vectors.append(flow.astype(np.float32))
    step=4;cols=list(range(0,w,step))+[w-1];rows=list(range(0,h,step))+[h-1]
    fields=[]
    for flow in vectors:
        fields.append([[round(float(flow[yy,xx,0]),3),round(float(flow[yy,xx,1]),3)] for yy in rows for xx in cols])
    out[variant]={'roi':roi,'xs':cols,'ys':rows,'forward':fields[0],'backward':fields[1],'mattes':mattes,'pens':pens}
    print(variant,'grip flow',vectors[0][min(h-1,(524 if variant=='real' else 493)-y),min(w-1,(292 if variant=='real' else 276)-x)].tolist())
(root/'flow-data.js').write_text('window.FANGFEI_FLOW='+json.dumps(out,separators=(',',':'))+';\n',encoding='utf8')
