# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Edmund P. Valdez
import sqlite3,re,collections,csv,unicodedata,sys
TV2KJV={'Gen':1,'Exo':2,'Lev':3,'Num':4,'Deu':5,'Jos':6,'Jdg':7,'Rut':8,'1Sa':9,'2Sa':10,'1Ki':11,'2Ki':12,'1Ch':13,'2Ch':14,'Ezr':15,'Neh':16,'Est':17,'Job':18,'Psa':19,'Pro':20,'Ecc':21,'Sng':22,'Isa':23,'Jer':24,'Lam':25,'Ezk':26,'Dan':27,'Hos':28,'Jol':29,'Amo':30,'Oba':31,'Jon':32,'Mic':33,'Nam':34,'Hab':35,'Zep':36,'Hag':37,'Zec':38,'Mal':39}
def norm(w):
    w=unicodedata.normalize('NFD',w.lower()); w=''.join(c for c in w if unicodedata.category(c)[0]=='L')
    return w.replace('ς','σ')
words={}
for l in open('words.csv',encoding='utf-8-sig'):
    p=l.rstrip('\n').split('\t')
    if len(p)>=3: words[int(p[0])]=norm(p[2])
rows=[l.rstrip('\n').split('\t') for l in open('catss_verses.csv',encoding='utf-8-sig')]
starts={r[0]:int(r[1]) for r in rows}; order=[r[0] for r in rows]
nxt={order[i]:(int(rows[i+1][1]) if i+1<len(rows) else 10**9) for i in range(len(rows))}
def rw(ref): return [words[i] for i in range(starts[ref],nxt[ref]) if i in words]
c=sqlite3.connect('file:/mnt/user-data/uploads/Argon_LXXBrenton_Eng.bib?mode=ro',uri=True)
src={}
for pid,t in c.execute("select pare_id,pare_texto_origem from pares"):
    t=re.sub(r'<[^>]*>',' ',t or '')
    src[tuple(map(int,pid.split(',')))]=set(norm(w) for w in re.findall(r'\w+',t))
out=[]
for r in csv.reader(open('rahlfs_kjv.tsv'),delimiter='\t'):
    tb,ch,lab,catss,tv,std,act=r
    m=re.match(r'([1-4]?[A-Za-z]+)\.(\d+):(\d+)',std)
    W=rw(catss)
    if not m or m.group(1) not in TV2KJV or not W:
        out.append((catss,std,act,None)); continue
    t=(TV2KJV[m.group(1)],int(m.group(2)),int(m.group(3)))
    S=src.get(t,set())
    sc=sum(1 for w in W if w in S)/len(W)
    out.append((catss,std,act,sc))
import pickle; pickle.dump(out,open('scores.pkl','wb'))
sc=[o[3] for o in out if o[3] is not None]
print('scored',len(sc),'none',sum(1 for o in out if o[3] is None))
for th in (0.3,0.5,0.7): print(th,sum(1 for s in sc if s<th))
low=collections.Counter(o[0].split('.')[0] for o in out if o[3] is not None and o[3]<0.5)
print(low.most_common(40))
