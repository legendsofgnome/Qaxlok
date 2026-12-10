# Villagers dumped from the browser game (window.__dumpGnomes) -> one .glb each, with a node per body
# part (body, legL, legR, armL, armR, head, beard, hat) placed at its pivot so Godot can swing legs and arms.
import json,struct,sys,os,numpy as np
src,dst=sys.argv[1],sys.argv[2]
def srgb2lin(c):return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
for g in json.load(open(src)):
    S=np.array([1.12,.84,1.12])*g['gs']
    parts={}
    for p in g['parts']:
        if p['name'] not in parts:parts[p['name']]={'piv':np.array(p['piv'])*S,'a':[]}
        parts[p['name']]['a'].append(np.array(p['a'],np.float32).reshape(-1,13))
    bin=bytearray();bvs=[];acc=[];meshes=[];nodes=[]
    def add(arr,ct,typ,tg,mm=False):
        o=len(bin);bin.extend(arr.tobytes())
        while len(bin)%4:bin.append(0)
        bvs.append({'buffer':0,'byteOffset':o,'byteLength':arr.nbytes,'target':tg});x={'bufferView':len(bvs)-1,'componentType':ct,'count':len(arr),'type':typ}
        if mm:x['min']=arr.min(0).tolist();x['max']=arr.max(0).tolist()
        acc.append(x);return len(acc)-1
    for name,pt in parts.items():
        A=np.nan_to_num(np.concatenate(pt["a"]));P=A[:,0:3]*S-pt['piv'];N=A[:,3:6]/S;N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9
        C=srgb2lin(np.clip(A[:,6:9],0,1))
        key=np.round(np.hstack([P*2000,N*100,C*1000])).astype(np.int64);u,inv=np.unique(key,axis=0,return_inverse=True);inv=inv.reshape(-1)
        first=np.zeros(len(u),np.int64);first[inv[::-1]]=np.arange(len(inv))[::-1]
        VP=P[first].astype(np.float32);VN=N[first].astype(np.float32);VC=np.hstack([C[first],np.ones((len(first),1))]).astype(np.float32)
        T=inv.reshape(-1,3).copy();a,b,c=VP[T[:,0]],VP[T[:,1]],VP[T[:,2]]
        fl=(np.cross(b-a,c-a)*(VN[T[:,0]]+VN[T[:,1]]+VN[T[:,2]])).sum(1)<0;T[fl]=T[fl][:,[0,2,1]];I=T.reshape(-1).astype(np.uint32)
        pk=np.round(VP*2000).astype(np.int64);pu,pi=np.unique(pk,axis=0,return_inverse=True);pi=pi.reshape(-1)
        SN=np.zeros((len(pu),3));np.add.at(SN,pi,VN);SN=SN[pi];nn=np.linalg.norm(SN,axis=1);SN[nn<1e-6]=VN[nn<1e-6]
        SN/=np.maximum(np.linalg.norm(SN,axis=1,keepdims=True),1e-9);VT=np.hstack([SN,np.ones((len(SN),1))]).astype(np.float32)
        prim={'attributes':{'POSITION':add(VP,5126,'VEC3',34962,True),'NORMAL':add(VN,5126,'VEC3',34962),'COLOR_0':add(VC,5126,'VEC4',34962),'TANGENT':add(VT,5126,'VEC4',34962)},'indices':add(I,5125,'SCALAR',34963),'material':0}
        meshes.append({'name':name,'primitives':[prim]});nodes.append({'name':name,'mesh':len(meshes)-1,'translation':pt['piv'].tolist()})
    nm=g['n'].lower().replace(' ','_')
    nodes.append({'name':nm,'children':list(range(len(nodes)))})
    J={'asset':{'version':'2.0'},'buffers':[{'byteLength':len(bin)}],'bufferViews':bvs,'accessors':acc,'materials':[{'name':'paint','pbrMetallicRoughness':{'baseColorFactor':[1,1,1,1],'metallicFactor':0,'roughnessFactor':1}}],'meshes':meshes,'nodes':nodes,'scenes':[{'nodes':[len(nodes)-1]}],'scene':0}
    js=json.dumps(J).encode();js+=b' '*((4-len(js)%4)%4)
    open(f'{dst}/{nm}.glb','wb').write(struct.pack('<III',0x46546C67,2,28+len(js)+len(bin))+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(bin),0x004E4942)+bytes(bin))
    print(nm,list(parts))
