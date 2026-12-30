import json,re
W=json.load(open('wt.json')); n=len(W)
def en(t):
    m=re.search(r'^==English==\s*$(.*?)(?=^==[^=]|\Z)',t,re.M|re.S); return m.group(1) if m else ''
def temps(s):
    out=[];st=[];i=0
    while i<len(s):
        if s[i:i+2]=='{{': st.append(i); i+=2
        elif s[i:i+2]=='}}' and st:
            a=st.pop(); i+=2
            if not st: out.append(s[a+2:i-2])
        else: i+=1
    return out
def split(t):
    p=[];d=0;c=''
    for k in re.split(r'(\{\{|\}\}|\[\[|\]\]|\|)',t):
        if k in('{{','[['): d+=1
        if k in('}}',']]'): d-=1
        if k=='|' and d==0: p.append(c); c=''
        else: c+=k
    return p+[c]
def plain(s):
    s=re.sub(r'\{\{(?:\.\.\.|nb\.\.\.)[^}]*\}\}','…',s); s=re.sub(r'\{\{(?:w|l|m)\|(?:en\|)?([^|}]*)[^}]*\}\}',r'\1',s); s=re.sub(r'\{\{[^{}]*\}\}','',s)
    s=re.sub(r'\[\[(?:[^|\]]*\|)?([^\]]*)\]\]',r'\1',s); s=re.sub(r"'{2,}|<[^>]+>",'',s); return re.sub(r'\s+',' ',s).strip()
def quotes(block):
    for t in temps(block):
        p=split(t); nm=p[0].strip()
        if not(nm.startswith('quote-') or nm.startswith('RQ:')): continue
        kv={};pos=[]
        for x in p[1:]:
            m=re.match(r'\s*([\w-]+)\s*=(.*)',x,re.S)
            if m: kv[m[1]]=m[2].strip()
            else: pos.append(x.strip())
        text=kv.get('passage') or kv.get('text') or kv.get('quote') or (max(pos,key=len) if pos else '')
        yield nm,plain(kv.get('author') or ' '.join(filter(None,[kv.get('first'),kv.get('last')]))),plain(kv.get('title','')),re.search(r'\d{4}',kv.get('year','')+kv.get('date','')),plain(text)
def blocks(e):
    b=[];cur=None
    for l in e.split('\n'):
        if re.match(r'#+ ',l): cur=[l]; b.append(cur)
        elif cur is not None and l.startswith('#'): cur.append(l)
        elif cur is not None and not l.startswith('=') and l.strip(): cur.append(l)
        else: cur=None
    return ['\n'.join(x) for x in b]
def good(w,q,lo=30,hi=150,y0=1800,y1=2100,named=True):
    nm,a,t,y,s=q; stem=w[:max(4,len(w)-2)]
    if nm.startswith('RQ:'): return False if named else lo<=len(s)<=hi
    return lo<=len(s)<=hi and stem in s.lower() and a and y and y0<=int(y[0])<=y1
first=lambda w:(blocks(en(W[w])) or [''])[0]
R=lambda f,l:print(f'{l:66}{sum(map(bool,map(f,W))):4} {100*sum(map(bool,map(f,W)))/n:.0f}%')
F=lambda w:list(quotes(first(w))); A=lambda w:list(quotes('\n'.join(blocks(en(W[w])))))
R(lambda w:F(w),'first meaning: any quotation')
R(lambda w:any(good(w,q) for q in F(w)),'first meaning: named author, since 1800, 30-150 letters')
R(lambda w:any(good(w,q,hi=220) for q in F(w)),'first meaning: named, since 1800, 30-220')
R(lambda w:any(good(w,q,hi=220) for q in A(w)),'any meaning: named, since 1800, 30-220')
R(lambda w:any(good(w,q,hi=220,y1=1930) for q in F(w)),'first meaning: named, 1800-1930, 30-220')
R(lambda w:any(good(w,q,hi=220,y1=1930) for q in A(w)),'any meaning: named, 1800-1930, 30-220')
import random; random.seed(4)
for w in ['sanguine','laconic','ephemeral','alacrity']+random.sample(list(W),22):
    g=[q for q in F(w) if good(w,q,hi=220)]
    print('-',w,'|',(f'{g[0][4]} — {g[0][1]}, {g[0][2]}, {g[0][3][0]}' if g else 'NONE '+str(len(F(w)))))
