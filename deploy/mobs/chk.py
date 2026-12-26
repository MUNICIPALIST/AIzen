"""Сверяет вылепленные детали с тем, что попало в игру: у скольких деталей пропал край. python chk.py имена"""
import json,struct,pickle,sys
import numpy as np
RG=json.load(open('rig.json',encoding='utf8'))
for name in sys.argv[1:]:
    D=pickle.load(open('out/%s.pkl'%name,'rb')); b=open('../g15/assets/models/monsters/%s.glb'%name,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); bn=b[28+n:]; k=RG[name]['scale']; nodes={q['name']:q for q in RG[name]['nodes']}
    for p in D['parts']:
        x=[q for q in j['nodes'] if q['name']==p['node']][0]; P=[]
        for r in j['meshes'][x['mesh']]['primitives']:
            a=j['accessors'][r['attributes']['POSITION']]; v=j['bufferViews'][a['bufferView']]; P.append(np.frombuffer(bn,'<f4',a['count']*3,v.get('byteOffset',0)).reshape(-1,3)); 
        P=np.concatenate(P); G=np.array(nodes[p['node']]['g']); w=(P@G[:9].reshape(3,3)+G[9:])*np.array((k,abs(k),k)); m=p['main'][0]; d=np.maximum(np.abs(w.min(0)-m.min(0)),np.abs(w.max(0)-m.max(0))).max()
        if d>.02: print(name,p['node'],'край расходится на %.3f'%d,w.min(0).round(2),w.max(0).round(2),'лепка',m.min(0).round(2),m.max(0).round(2))
