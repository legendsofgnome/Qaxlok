# Pack .gltf -> slim .gltf for the cel-shaded Godot port: keeps only the base colour texture (resized),
# drops normal/roughness maps, and keeps normal maps, stores smoothed normals in COLOR_0 for the ink outline shader.
import json,sys,os,struct,numpy as np
from PIL import Image
argv=[a for a in sys.argv[1:] if not a.startswith('--')];FLAGS={a[2:] for a in sys.argv[1:] if a.startswith('--')}
src_dir,dst_dir,tex_size=argv[0],argv[1],int(argv[2]);names=argv[3:]
UV2=('uv2normal' in FLAGS)   # nature kit: keep its own vertex colours (soft shading), put the smoothed normal in UV2
def oct_enc(n):
    n=n/np.abs(n).sum(1,keepdims=True);o=n[:,:2].copy();neg=n[:,2]<0
    o[neg]=(1-np.abs(o[neg][:,::-1]))*np.where(o[neg]>=0,1,-1)
    return (o*0.5+0.5).astype(np.float32)
os.makedirs(dst_dir+'/tex',exist_ok=True)
CT={5126:np.float32,5123:np.uint16,5125:np.uint32,5121:np.uint8};NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def acc_read(J,buf,i):
    a=J['accessors'][i];bv=J['bufferViews'][a['bufferView']];dt=CT[a['componentType']];n=NC[a['type']]
    off=bv.get('byteOffset',0)+a.get('byteOffset',0);stride=bv.get('byteStride',0)
    isz=np.dtype(dt).itemsize*n
    if stride and stride!=isz:
        raw=np.frombuffer(buf,np.uint8,count=stride*(a['count']-1)+isz,offset=off)
        return np.stack([np.frombuffer(raw[k*stride:k*stride+isz].tobytes(),dt) for k in range(a['count'])])
    return np.frombuffer(buf,dt,count=a['count']*n,offset=off).reshape(a['count'],n).copy()
for nm in names:
    J=json.load(open(f'{src_dir}/{nm}.gltf'));buf=open(f"{src_dir}/{J['buffers'][0]['uri']}",'rb').read()
    out=bytearray();bvs=[];accs=[]
    def add(arr,ctype,typ,target,mm=False):
        o=len(out);out.extend(arr.tobytes())
        while len(out)%4:out.append(0)
        bvs.append({'buffer':0,'byteOffset':o,'byteLength':arr.nbytes,'target':target})
        a={'bufferView':len(bvs)-1,'componentType':ctype,'count':len(arr),'type':typ}
        if mm:a['min']=arr.min(0).tolist();a['max']=arr.max(0).tolist()
        accs.append(a);return len(accs)-1
    meshes=[]
    for m in J['meshes']:
        prims=[]
        for p in m['primitives']:
            at=p['attributes'];P=acc_read(J,buf,at['POSITION']).astype(np.float32);N=acc_read(J,buf,at['NORMAL']).astype(np.float32)
            I=acc_read(J,buf,p['indices']).reshape(-1).astype(np.uint32)
            mname=J['materials'][p['material']]['name'] if 'material' in p else ''
            if UV2 and mname.startswith('Lea'):
                # foliage: point each leaf card's normal out from the middle of its clump, so a canopy shades
                # as one soft round mass instead of a noise of flat cards
                c=(P.min(0)+P.max(0))/2;c[1]=P[:,1].min()*0.3+P[:,1].max()*0.7
                d=P-c;d/=np.maximum(np.linalg.norm(d,axis=1,keepdims=True),1e-6);N=(d*0.85+N*0.15);N/=np.linalg.norm(N,axis=1,keepdims=True)
                N=N.astype(np.float32)
            k=np.round(P*2000).astype(np.int64);u,inv=np.unique(k,axis=0,return_inverse=True);inv=inv.reshape(-1)
            S=np.zeros((len(u),3));np.add.at(S,inv,N);S=S[inv];nn=np.linalg.norm(S,axis=1);S[nn<1e-6]=N[nn<1e-6]
            S/=np.maximum(np.linalg.norm(S,axis=1,keepdims=True),1e-9);T=np.hstack([S*0.5+0.5,np.ones((len(S),1))]).astype(np.float32)   # smoothed normal, packed into COLOR_0
            if UV2:
                na={'POSITION':add(P,5126,'VEC3',34962,True),'NORMAL':add(N,5126,'VEC3',34962),'TEXCOORD_1':add(oct_enc(S),5126,'VEC2',34962)}
                if 'COLOR_0' in at:
                    cc=acc_read(J,buf,at['COLOR_0']).astype(np.float32)
                    ca=J['accessors'][at['COLOR_0']]
                    if ca['componentType']==5123:cc/=65535
                    elif ca['componentType']==5121:cc/=255
                    if cc.shape[1]==3:cc=np.hstack([cc,np.ones((len(cc),1),np.float32)])
                    na['COLOR_0']=add(cc.astype(np.float32),5126,'VEC4',34962)
            else:
                na={'POSITION':add(P,5126,'VEC3',34962,True),'NORMAL':add(N,5126,'VEC3',34962),'COLOR_0':add(T,5126,'VEC4',34962)}
            if 'TEXCOORD_0' in at:na['TEXCOORD_0']=add(acc_read(J,buf,at['TEXCOORD_0']).astype(np.float32),5126,'VEC2',34962)
            q={'attributes':na,'indices':add(I,5125,'SCALAR',34963)}
            if 'material' in p:q['material']=p['material']
            prims.append(q)
        meshes.append({'name':m.get('name',nm),'primitives':prims})
    imgs=[];texs=[];mats=[]
    for mt in J.get('materials',[]):
        nmat={'name':mt['name'],'doubleSided':mt.get('doubleSided',False),'pbrMetallicRoughness':{'metallicFactor':0,'roughnessFactor':1}}
        pb=mt.get('pbrMetallicRoughness',{})
        if 'baseColorFactor' in pb:nmat['pbrMetallicRoughness']['baseColorFactor']=pb['baseColorFactor']
        if 'baseColorTexture' in pb:
            t=J['textures'][pb['baseColorTexture']['index']];im=J['images'][t['source']];fn=im['uri']
            dst=f'{dst_dir}/tex/{fn}'
            if not os.path.exists(dst):
                I0=Image.open(f'{src_dir}/{fn}' if os.path.exists(f'{src_dir}/{fn}') else f'{src_dir}/../Textures/{fn}');I0=I0.resize((min(tex_size,I0.width),min(tex_size,I0.height)),Image.LANCZOS);I0.save(dst)
            imgs.append({'uri':'tex/'+fn});texs.append({'source':len(imgs)-1})
            nmat['pbrMetallicRoughness']['baseColorTexture']={'index':len(texs)-1}
        if 'normalTexture' in mt:
            t=J['textures'][mt['normalTexture']['index']];fn=J['images'][t['source']]['uri']
            gd=f'{src_dir}/../Textures/Normals Godot-Unity/{fn}'
            if not os.path.exists(gd):gd=f'{src_dir}/../Textures/{fn}'
            srcn=gd if os.path.exists(gd) else f'{src_dir}/{fn}'
            dst=f'{dst_dir}/tex/{fn}'
            if not os.path.exists(dst):
                I0=Image.open(srcn);I0=I0.resize((min(tex_size,I0.width),min(tex_size,I0.height)),Image.LANCZOS);I0.save(dst)
            imgs.append({'uri':'tex/'+fn});texs.append({'source':len(imgs)-1});nmat['normalTexture']={'index':len(texs)-1}
        if mt.get('alphaMode'):nmat['alphaMode']=mt['alphaMode'];nmat['alphaCutoff']=mt.get('alphaCutoff',.5)
        mats.append(nmat)
    O={'asset':{'version':'2.0'},'scene':0,'scenes':J['scenes'],'nodes':J['nodes'],'meshes':meshes,'materials':mats,
       'accessors':accs,'bufferViews':bvs,'buffers':[{'uri':nm+'.bin','byteLength':len(out)}]}
    if imgs:O['images']=imgs;O['textures']=texs
    json.dump(O,open(f'{dst_dir}/{nm}.gltf','w'));open(f'{dst_dir}/{nm}.bin','wb').write(out)
    print(nm,len(out)//1024,'KB',[m['name'] for m in mats])
