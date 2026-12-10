# OBJ + MTL (flat material colours) -> .glb with linear vertex colours, smoothed normals in TANGENT
# (for the ink outline), triangles wound to face their normals.
# usage: obj2glb.py in.obj out.glb [scale] [--only=substr] [--skip=substr] [--center]   (--center: move bbox centre to origin, print it)
import sys,os,json,struct,numpy as np
args=[a for a in sys.argv[1:] if not a.startswith('--')];opts=dict((a[2:].split('=')+[''])[:2] for a in sys.argv[1:] if a.startswith('--'))
src,dst=args[0],args[1];scale=float(args[2]) if len(args)>2 else 1.0
kd={};cur=None
mtl=os.path.splitext(src)[0]+'.mtl'
for l in open(mtl,errors='ignore'):
    t=l.split()
    if not t:continue
    if t[0]=='newmtl':cur=t[1]
    elif t[0]=='Kd':kd[cur]=[float(x) for x in t[1:4]]
V=[];VN=[];P=[];N=[];C=[];obj='';col=[1,1,1]
for l in open(src,errors='ignore'):
    t=l.split()
    if not t:continue
    if t[0]=='v':V.append([float(x) for x in t[1:4]])
    elif t[0]=='vn':VN.append([float(x) for x in t[1:4]])
    elif t[0]=='o':obj=t[1]
    elif t[0]=='usemtl':col=kd.get(t[1],[1,1,1])
    elif t[0]=='f':
        if 'only' in opts and opts['only'] not in obj:continue
        if 'skip' in opts and opts['skip'] in obj:continue
        idx=[x.split('/') for x in t[1:]]
        for k in range(1,len(idx)-1):
            for q in (idx[0],idx[k],idx[k+1]):
                P.append(V[int(q[0])-1]);N.append(VN[int(q[2])-1] if len(q)>2 and q[2] else [0,1,0]);C.append(col)
P=np.array(P,np.float32)*scale;N=np.array(N,np.float32);C=np.array(C,np.float32)
# brighten and enrich the packs' dark material colours a little for the cel look (in sRGB, by HSV value/saturation)
import colorsys
boost=float(opts.get('boost','1.5'));sat=float(opts.get('sat','1.15'))
def fix(c):
    srgb=[(12.92*x if x<=.0031308 else 1.055*x**(1/2.4)-.055) for x in c]
    h,s_,v=colorsys.rgb_to_hsv(*srgb);v=min(1,v*boost);s_=min(1,s_*sat);r=colorsys.hsv_to_rgb(h,s_,v)
    return [(x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4) for x in r]
uc,ui=np.unique(C,axis=0,return_inverse=True);C=np.array([fix(c) for c in uc],np.float32)[ui.reshape(-1)]
if 'center' in opts:
    c=(P.min(0)+P.max(0))/2;P-=c;print('center',json.dumps(c.round(4).tolist()))
key=np.round(np.hstack([P*2000,N*100,C*1000])).astype(np.int64)
u,inv=np.unique(key,axis=0,return_inverse=True);inv=inv.reshape(-1)
first=np.zeros(len(u),np.int64);first[inv[::-1]]=np.arange(len(inv))[::-1]
VP=P[first];VNN=N[first];VC=np.hstack([C[first],np.ones((len(first),1))]).astype(np.float32)
T=inv.reshape(-1,3).copy();a,b,c=VP[T[:,0]],VP[T[:,1]],VP[T[:,2]]
fl=(np.cross(b-a,c-a)*(VNN[T[:,0]]+VNN[T[:,1]]+VNN[T[:,2]])).sum(1)<0;T[fl]=T[fl][:,[0,2,1]];I=T.reshape(-1).astype(np.uint32)
pk=np.round(VP*2000).astype(np.int64);pu,pi=np.unique(pk,axis=0,return_inverse=True);pi=pi.reshape(-1)
S=np.zeros((len(pu),3));np.add.at(S,pi,VNN);S=S[pi];nn=np.linalg.norm(S,axis=1);S[nn<1e-6]=VNN[nn<1e-6]
S/=np.maximum(np.linalg.norm(S,axis=1,keepdims=True),1e-9);VT=np.hstack([S,np.ones((len(S),1))]).astype(np.float32)
bin=bytearray();bvs=[];acc=[]
def add(arr,ct,typ,tg,mm=False):
    o=len(bin);bin.extend(arr.tobytes())
    while len(bin)%4:bin.append(0)
    bvs.append({'buffer':0,'byteOffset':o,'byteLength':arr.nbytes,'target':tg});x={'bufferView':len(bvs)-1,'componentType':ct,'count':len(arr),'type':typ}
    if mm:x['min']=arr.min(0).tolist();x['max']=arr.max(0).tolist()
    acc.append(x);return len(acc)-1
prim={'attributes':{'POSITION':add(VP.astype(np.float32),5126,'VEC3',34962,True),'NORMAL':add(VNN.astype(np.float32),5126,'VEC3',34962),'COLOR_0':add(VC,5126,'VEC4',34962),'TANGENT':add(VT,5126,'VEC4',34962)},'indices':add(I,5125,'SCALAR',34963),'material':0}
nm=os.path.basename(dst).split('.')[0]
J={'asset':{'version':'2.0'},'buffers':[{'byteLength':len(bin)}],'bufferViews':bvs,'accessors':acc,'materials':[{'name':nm,'pbrMetallicRoughness':{'baseColorFactor':[1,1,1,1],'metallicFactor':0,'roughnessFactor':1}}],'meshes':[{'name':nm,'primitives':[prim]}],'nodes':[{'name':nm,'mesh':0}],'scenes':[{'nodes':[0]}],'scene':0}
js=json.dumps(J).encode();js+=b' '*((4-len(js)%4)%4)
open(dst,'wb').write(struct.pack('<III',0x46546C67,2,28+len(js)+len(bin))+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(bin),0x004E4942)+bytes(bin))
print(nm,len(I)//3,'tris ext',VP.min(0).round(2).tolist(),VP.max(0).round(2).tolist())
