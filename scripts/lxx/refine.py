# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Edmund P. Valdez
import pickle,re,collections,csv,sqlite3,unicodedata
exec(open('score_map.py').read().split("out=[]")[0])   # reuse loaders
rows_map=list(csv.reader(open('rahlfs_kjv.tsv'),delimiter='\t'))
bybook=collections.defaultdict(list)
for k in src: bybook[k[0]].append(k)
CATSS2KJV={'Gen':[1],'Exod':[2],'Lev':[3],'Num':[4],'Deut':[5],'JoshB':[6],'JudgB':[7],'Ruth':[8],'1Sam':[9],'2Sam':[10],'1Kgs':[11],'2Kgs':[12],'1Chr':[13],'2Chr':[14],'2Esdr':[15,16],'Esth':[17],'Job':[18],'Ps':[19],'Prov':[20],'Eccl':[21],'Song':[22],'Isa':[23],'Jer':[24],'Lam':[25],'Ezek':[26],'DanTh':[27],'Hos':[28],'Joel':[29],'Amos':[30],'Obad':[31],'Jonah':[32],'Mic':[33],'Nah':[34],'Hab':[35],'Zeph':[36],'Hag':[37],'Zech':[38],'Mal':[39]}
def score(W,S): return sum(1 for w in W if w in S)/len(W) if W else 0
changed=0; still=[]
res=[]
for r in rows_map:
    tb,ch,lab,catss,tv,std,act=r
    bk=catss.split('.')[0]
    W=rw(catss)
    m=re.match(r'([1-4]?[A-Za-z]+)\.(\d+):(\d+)',std)
    cur=None; cs=0
    if m and m.group(1) in TV2KJV:
        cur=(TV2KJV[m.group(1)],int(m.group(2)),int(m.group(3))); cs=score(W,src.get(cur,set()))
    if bk in CATSS2KJV and W and cs<0.5 and len(W)>=3:
        best=max(((score(W,src[k]),k) for b in CATSS2KJV[bk] for k in bybook[b]),default=(0,None))
        if best[0]>=0.6 and best[0]>cs+0.2:
            changed+=1; res.append((catss,std,cur,best)); continue
        still.append((catss,std,round(cs,2),best))
print('changed',changed,'still low',len(still))
print(collections.Counter(s[0].split('.')[0] for s in still).most_common())
for s in still[:30]: print(s)
pickle.dump(res,open('refined.pkl','wb'))
