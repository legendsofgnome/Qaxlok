# Moffy (the artist's sculpt, as baked into the browser game's mf1.js) -> art/moffy.glb
# with three nodes, body / wingL / wingR, the wings placed at their hinges so Godot can flap them.
import re,json,base64,struct,sys,numpy as np
src,dst=sys.argv[1],sys.argv[2]
js=open(src).read()
B=base64.b64decode(re.search(r"B64='([^']+)'",js).group(1));NV=int(re.search(r"NV=(\d+)",js).group(1));NF=int(re.search(r"NF=(\d+)",js).group(1))
EX=np.array(json.loads(re.search(r"EX=(\[[^\]]+\])",js).group(1)));WI=json.loads(re.search(r"WI=(.*?);",js).group(1))
o=0;p=np.frombuffer(B,np.int16,NV*3,o).reshape(-1,3)/32767*EX;o+=NV*6
n=np.frombuffer(B,np.int8,NV*3,o).reshape(-1,3)/127.;o+=NV*3
c=np.frombuffer(B,np.uint8,NV*3,o).reshape(-1,3)/255.;o+=NV*3
k=np.frombuffer(B,np.uint8,NV,o);o+=NV
f=np.frombuffer(B,np.uint16,NF*3,o).reshape(-1,3).astype(np.int64)
c=np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
bin=bytearray();bvs=[];acc=[];meshes=[];nodes=[]
def add(arr,ct,typ,tg,mm=False):
    o=len(bin);bin.extend(arr.tobytes())
    while len(bin)%4:bin.append(0)
    bvs.append({'buffer':0,'byteOffset':o,'byteLength':arr.nbytes,'target':tg});x={'bufferView':len(bvs)-1,'componentType':ct,'count':len(arr),'type':typ}
    if mm:x['min']=arr.min(0).tolist();x['max']=arr.max(0).tolist()
    acc.append(x);return len(acc)-1
info={}
for q,name in [(0,'body'),(1,'wingL'),(2,'wingR')]:
    piv=np.array(WI[q-1][0]) if q else np.zeros(3)
    if q:info[name]={'rest':WI[q-1][1]}
    sel=f[k[f[:,0]]==q];used=np.unique(sel);rm=-np.ones(NV,np.int64);rm[used]=np.arange(len(used))
    P=(p[used]-piv).astype(np.float32);N=n[used].astype(np.float32);N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9
    C=np.hstack([c[used],np.ones((len(used),1))]).astype(np.float32);T=rm[sel]
    a,b,cc=P[T[:,0]],P[T[:,1]],P[T[:,2]];fl=(np.cross(b-a,cc-a)*(N[T[:,0]]+N[T[:,1]]+N[T[:,2]])).sum(1)<0;T[fl]=T[fl][:,[0,2,1]]
    pk=np.round(P*2000).astype(np.int64);pu,pi=np.unique(pk,axis=0,return_inverse=True);pi=pi.reshape(-1)
    S=np.zeros((len(pu),3));np.add.at(S,pi,N);S=S[pi];S/=np.maximum(np.linalg.norm(S,axis=1,keepdims=True),1e-9)
    VT=np.hstack([S,np.ones((len(S),1))]).astype(np.float32)
    prim={'attributes':{'POSITION':add(P,5126,'VEC3',34962,True),'NORMAL':add(N,5126,'VEC3',34962),'COLOR_0':add(C,5126,'VEC4',34962),'TANGENT':add(VT,5126,'VEC4',34962)},'indices':add(T.reshape(-1).astype(np.uint32),5125,'SCALAR',34963),'material':0}
    meshes.append({'name':name,'primitives':[prim]});nodes.append({'name':name,'mesh':len(meshes)-1,'translation':piv.tolist()})
nodes.append({'name':'moffy','children':[0,1,2]})
J={'asset':{'version':'2.0'},'buffers':[{'byteLength':len(bin)}],'bufferViews':bvs,'accessors':acc,'materials':[{'name':'paint','pbrMetallicRoughness':{'baseColorFactor':[1,1,1,1],'metallicFactor':0,'roughnessFactor':1}}],'meshes':meshes,'nodes':nodes,'scenes':[{'nodes':[3]}],'scene':0}
js_=json.dumps(J).encode();js_+=b' '*((4-len(js_)%4)%4)
open(dst,'wb').write(struct.pack('<III',0x46546C67,2,28+len(js_)+len(bin))+struct.pack('<II',len(js_),0x4E4F534A)+js_+struct.pack('<II',len(bin),0x004E4942)+bytes(bin))
print('wings',info,'ext',p.min(0).round(3),p.max(0).round(3))
