import sys,collections
import xml.etree.ElementTree as ET
p=sys.argv[1]
def rows(f):
    ids={}; root=ET.parse(f).getroot()
    for e in root.iter():
        if 'id' in e.attrib: ids[e.attrib['id']]=e
    r=lambda e: ids[e.attrib['ref']] if 'ref' in e.attrib else e
    for row in root.iter('row'): yield [r(c) for c in row]
st=set()
for c in rows(p+'-os-signpost.xml'):
    d={x.tag:x for x in c}
    if d.get('signpost-name') is not None and d['signpost-name'].text in('open','answer','next','results','close') and d['event-type'].text=='Begin': st.add((round(int(d['event-time'].text)/1e6,2),d['signpost-name'].text))
st=sorted(st)
def where(t):
    k=[s for s in st if s[0]<=t]
    return ('%s#%d'%(k[-1][1],len([x for x in k if x[1]==k[-1][1]])),t-k[-1][0]) if k else ('-',t)
print('HITCHES'); 
for c in rows(p+'-hitches.xml'):
    w=where(int(c[0].text)/1e6); print('  %-10s +%6.0f ms  %5.1f ms  %s'%(w[0],w[1],int(c[1].text)/1e6,(c[-1].text or '')[:70]))
def series(f,ph,n):
    out=[]
    for c in rows(p+f):
        w=where(int(c[0].text)/1e6)
        if w[0]=='%s#%d'%(ph,n) and w[1]<650: out.append('%d:%.1f%s'%(w[1],int(c[1].text)/1e6,('/'+c[3].text) if 'renders' in f else ''))
    return ' '.join(out)
import statistics as Q
def peak(f):
    d=collections.defaultdict(list)
    for c in rows(p+f):
        w=where(int(c[0].text)/1e6)
        if w[0]!='-' and w[1]<650: d[w[0]].append((int(c[1].text)/1e6,int(c[3].text) if 'renders' in f else 0))
    out={}
    for k,v in d.items(): out.setdefault(k.split('#')[0],[]).append((max(x[0] for x in v),sum(x[0]>11 for x in v),max(x[1] for x in v)))
    return out
g,r=peak('-hitches-gpu.xml'),peak('-hitches-renders.xml')
for k in g: print('%-8s runs %2d  GPU worst per run: median %.1f max %.1f, frames over 11 ms per run %.1f | render worst median %.1f, passes max %d'%(k,len(g[k]),Q.median(x[0] for x in g[k]),max(x[0] for x in g[k]),sum(x[1] for x in g[k])/len(g[k]),Q.median(x[0] for x in r[k]),max(x[2] for x in r[k])))
if len(sys.argv)>2:
    for ph,n in (('next',2),('next',4)): print('GPU   ',ph,n,series('-hitches-gpu.xml',ph,n))
