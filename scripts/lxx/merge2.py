# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Edmund P. Valdez
# Final Rahlfs -> KJV(A) table for TBM 2.0.0.034.
#  shipped  = table in 2.0.0.011-033 (its TVTMS tests did not fire for Jeremiah,
#             Exodus 35-40, 3 Kingdoms ..., and it has no KJV verse for lettered
#             verses, additions and deuterocanon)
#  tvtms    = my table: TVTMS rules that fired, plus Greek-content matches where
#             no rule fired
# Rule: a TVTMS rule that fired wins; otherwise the Greek of the verse decides.
exec(open('refine.py').read().split("changed=0")[0])
import csv, collections, pickle
inc=open('lxx_rahlfs_data.inc').read()
def arr(name):
    body=inc.split(name+':')[1].split('= (',1)[1].split(');',1)[0]
    return [int(x.strip()[1:],16) for x in body.split(',')]
K=arr('LXX_KJV')
verses=list(csv.reader(open('rahlfs_verses.tsv'),delimiter='\t'))
acts={r[3]:r[6] for r in csv.reader(open('rahlfs_kjv.tsv'),delimiter='\t')}
ov=set(l.split('\t')[0] for l in open('content_overrides.tsv') if not l.startswith('#') and l.rstrip('\n').split('\t')[-1]!='1')
# shipped, by position inside each chapter
shipped=collections.defaultdict(list)
for l in open('/tmp/claude-0/chk2/theirs.tsv'):
    b,ch,lab,ref=l.rstrip('\n').split('\t'); shipped[(int(b),int(ch))].append((lab,ref))
def score(cat,ref):
    if not ref: return 0
    t=tuple(map(int,ref.split(',')))
    if t not in src: return 0
    W=rw(cat); S=src[t]
    return sum(1 for w in W if w in S)/len(W) if W else 0
pos=collections.Counter(); out=[]; why=collections.Counter(); labmis=0
for (tb,ch,v,sub,lab,cat),k in zip(verses,K):
    tb,ch=int(tb),int(ch)
    idx=pos[(tb,ch)]; pos[(tb,ch)]+=1
    slab,sref=shipped[(tb,ch)][idx]
    if slab!=lab: labmis+=1
    mine='' if k==0 else '%d,%d,%d'%(((k&0x7fffffff)>>24)&0x7f,(k>>16)&0xff,k&0xffff)
    part=bool(k&(1<<31))
    act=acts[cat]
    if tb==20 and ch>=32:                 # CATSS Proverbs 32-36 = KJV 25-29
        best=max(((score(cat,'20,%d,%d'%(ch-7,vv)),vv) for vv in range(1,40)))
        fin=('20,%d,%d'%(ch-7,best[1])) if best[0]>=0.4 else ''
        why['Proverbs 32-36 by Greek']+=1; part=False
    elif mine==sref:
        fin=mine; why['same']+=1
    elif not act.startswith('Keep verse (default)') or cat in ('Mal.3.22','Mal.3.23','Mal.3.24'):
        fin=mine; why['TVTMS rule']+=1
    elif not sref:
        fin=mine; why['shipped had none']+=1
    elif not mine:
        fin=sref; why['mine had none']+=1; part=False
    else:
        sm,st=score(cat,mine),score(cat,sref)
        if st>=sm: fin=sref; part=False; why['Greek: shipped']+=1
        else: fin=mine; why['Greek: mine']+=1
    out.append((tb,ch,idx+1,lab,cat,fin,int(part),sref))
print(why,'label mismatches',labmis)
pickle.dump(out,open('final2.pkl','wb'))
# checks
chk={('Num.10.34'):'4,10,35',('Mal.3.22'):'39,4,5',('Jer.32.15'):'24,25,15',('Exod.36.8'):'2,39,1',('Prov.24.23'):'20,24,23',('DanTh.3.91'):'27,3,24',('Ps.17.2'):'19,18,1',('DanTh.4.1'):'27,4,1',('Prov.32.1'):'20,25,1','Exod.20.13':'2,20,14'}
for r in out:
    if r[4] in chk: print(r[4],r[5],'ok' if r[5]==chk[r[4]] else 'EXPECTED '+chk[r[4]])
# coverage: KJV OT slots with no Rahlfs verse
cov=collections.Counter(r[5] for r in out if r[5])
miss=[k for k in src if '%d,%d,%d'%k not in cov]
print('KJV OT verses with no Rahlfs verse:',len(miss),'; KJV verses taken by >1 non-part Rahlfs verse:',sum(1 for r,n in collections.Counter(r[5] for r in out if r[5] and not r[6]).items() if n>1))
