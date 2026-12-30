import re,glob,json,random
W=json.load(open('wt.json')); rest=json.load(open('rest.json'))
common=set('ceil for down let map bad heavy big cold hot small old new good fast slow hard soft light prefix red blue green word book'.split())
S=[]; cnt={}
for f in glob.glob('novels/*.txt'):
    t=open(f,encoding='utf-8',errors='ignore').read().replace('\r','')
    ti=(re.search(r'^Title: (.+)',t,re.M) or [0,'?'])[1].strip(); au=(re.search(r'^Author: (.+)',t,re.M) or [0,'?'])[1].strip()
    b=t[t.find('*** START'):t.find('*** END')]
    for p in re.split(r'\n\s*\n',b):
        p=re.sub(r'\s+',' ',p).replace('_','').strip()
        for w in re.findall(r"[a-z]+",p.lower()): cnt[w]=cnt.get(w,0)+1
        for s in re.split(r'(?<=[.!?])["”’]*\s+(?=["“‘]*[A-Z])',p): S.append((s,ti,au))
idx={}
for i,(s,_,_) in enumerate(S):
    if 40<=len(s)<=150:
        for w in set(re.findall(r"[a-z]+",s.lower())): idx.setdefault(w,[]).append(i)
def clean(s):
    s=s.strip(' "“”'); 
    if re.search(r'[“”"\[\]_*]|—$|--|;$|:$| ’|’ ?said',s): return None
    if not re.match(r"[A-Z‘]",s) or s[-1] not in '.!?': return None
    if re.match(r'(And|But|Or|Nor|For|So|Yet|Which|That|Chapter|CHAPTER)\b',s): return None
    if re.search(r'\b(Mr|Mrs|Dr|St)\.$',s) or s.isupper(): return None
    return s
def best(w):
    out=[]
    for i in idx.get(w,[]):
        s=clean(S[i][0])
        if not s: continue
        ws=re.findall(r"[a-z’']+",s.lower()); rare=sum(cnt.get(x.strip("’'"),0)<60 for x in ws)
        score=abs(len(s)-85)/40+rare*.35+len(re.findall(r'(?<!^)\b[A-Z][a-z]+',s))*.5+s.count(',')*.2+(.6 if ws and ws[0] in('he','she','it','they','this','his','her') else 0)
        out.append((score,s,S[i][2],S[i][1]))
    return sorted(out)
V=[w for w in W if w not in common]; B={w:best(w) for w in V}
have=[w for w in V if B[w]]; n=len(V)
print(n,'words; at least one clean sentence',len(have),f'{100*len(have)/n:.0f}%','; from 3 books',sum(len({x[3] for x in B[w]})>=3 for w in V))
json.dump({w:B[w][:6] for w in V},open('best.json','w'))
random.seed(11)
import html
cl=lambda s:html.unescape(re.sub(r'<[^>]+>','',s)).strip()
def d1(w):
    v=rest.get(w); 
    if isinstance(v,list): return next((cl(d['definition']) for g in v for d in g['definitions'] if cl(d['definition'])),'')[:70]
    e=re.search(r'^# (.*)$',W[w][W[w].find('==English=='):],re.M); return re.sub(r'\{\{[^}]*\}\}|\[\[(?:[^|\]]*\|)?|\]\]','',e[1])[:80] if e else ''
for w in random.sample(V,45):
    b=B[w]; print(f'- {w} [{d1(w)}]'); [print('     ',x[1],'—',x[2]) for x in b[:2]]
