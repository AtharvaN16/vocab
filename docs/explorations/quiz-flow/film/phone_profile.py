import sys,collections,statistics as st
import xml.etree.ElementTree as ET
p=sys.argv[1]; phase=sys.argv[2] if len(sys.argv)>2 else 'next'; lo=float(sys.argv[3]) if len(sys.argv)>3 else 0; hi=float(sys.argv[4]) if len(sys.argv)>4 else 450; N=int(sys.argv[5]) if len(sys.argv)>5 else 45
def rows(f):
    ids={}
    for e in ET.parse(f).getroot().iter():
        if 'id' in e.attrib: ids[e.attrib['id']]=e
    r=lambda e: ids[e.attrib['ref']] if 'ref' in e.attrib else e
    for row in ET.parse(f).getroot().iter('row'): yield row,r
starts=[]
for row,r in rows(p+'-os-signpost.xml'):
    n=[r(c) for c in row if c.tag=='signpost-name']; t=[r(c) for c in row if c.tag=='event-time']; ty=[r(c) for c in row if c.tag=='event-type']
    if n and n[0].text in('open','answer','next','results','close') and ty and ty[0].text=='Begin': starts.append((n[0].text,int(t[0].text)/1e6))
starts=sorted(set((n,round(t,3)) for n,t in starts),key=lambda x:x[1]); cnt=collections.Counter(n for n,_ in starts); print('phases',dict(cnt))
def where(t):
    for n,s in starts:
        if s<=t<s+600: return n,t-s
# render server
R=collections.defaultdict(list)
for row,r in rows(p+'-hitches-renders.xml'):
    c=[r(x) for x in row]; t=int(c[0].text)/1e6; w=where(t)
    if w and w[1]<=450: R[w[0]].append((int(c[1].text)/1e6,int(c[3].text)))
G=collections.defaultdict(list)
for row,r in rows(p+'-hitches-gpu.xml'):
    c=[r(x) for x in row]; t=int(c[0].text)/1e6; w=where(t)
    if w and w[1]<=450: G[w[0]].append(int(c[1].text)/1e6)
for k in cnt:
    if R[k]: print('%-8s render frames/run %.1f  worst %.1f ms med %.1f  offscreen max %d | gpu worst %.1f med %.1f'%(k,len(R[k])/cnt[k],max(x[0] for x in R[k]),st.median(x[0] for x in R[k]),max(x[1] for x in R[k]),max(G[k] or [0]),st.median(G[k] or [0])))
inc=collections.Counter(); self_=collections.Counter(); tot=0
for row,r in rows(p+'-time-profile.xml'):
    c={x.tag:r(x) for x in row}
    if 'Main Thread' not in c['thread'].attrib.get('fmt',''): continue
    w=where(int(c['sample-time'].text)/1e6)
    if not w or w[0]!=phase or not(lo<=w[1]<hi): continue
    ms=int(c['weight'].text)/1e6; tot+=ms
    bt=c.get('tagged-backtrace') if 'tagged-backtrace' in c else c.get('backtrace')
    if bt is None: continue
    fr=[r(f) for f in bt.iter('frame')]
    names=[]
    for f in fr:
        b=f.find('binary'); b=r(b).attrib.get('name','') if b is not None else ''
        names.append((b,f.attrib.get('name','')[:150]))
    if names: self_[names[0]]+=ms
    for x in set(names): inc[x]+=ms
print('main thread %.1f ms per %s (%g-%g ms)'%(tot/cnt[phase],phase,lo,hi))
for (b,n),v in inc.most_common(N): print('%6.1f  %-18s %s'%(v/cnt[phase],b[:18],n))
