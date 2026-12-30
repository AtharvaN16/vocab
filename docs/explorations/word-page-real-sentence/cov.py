import json,re,random
W=json.load(open('wt.json')); n=len(W); c={}
def en(t):
    m=re.search(r'^==English==\s*$(.*?)(?=^==[^=]|\Z)',t,re.M|re.S); return m.group(1) if m else ''
reg={"formal","informal","literary","poetic","archaic","obsolete","dated","rare","colloquial","slang","humorous","figurative","figuratively","uncommon","pejorative","derogatory"}
ex={}
def add(k,w,v=None): c.setdefault(k,[]).append(w); ex.setdefault(k,{})[w]=v
for w,t in W.items():
    e=en(t)
    if not e: add('no english',w); continue
    u=re.search(r'^=+Usage notes=+\s*$(.*?)(?=^=+[^=]|\Z)',e,re.M|re.S)
    if u: add('usage note',w,re.sub(r'\s+',' ',u.group(1)).strip()[:260])
    d=[l for l in e.split('\n') if re.match(r'# ',l)]
    lab=lambda l:{x.strip().lower() for m in re.findall(r'\{\{(?:lb|lbl|label)\|en\|([^}]*)\}\}',l) for x in m.split('|')}
    if d and lab(d[0])&reg: add('register on first meaning',w,lab(d[0])&reg)
    if d and lab(d[0]): add('any label on first',w,lab(d[0]))
    if any(lab(l)&reg for l in d): add('register on any meaning',w)
    if re.search(r'\{\{(quote-[a-z]+|RQ:|Q\|)',e): add('named quotation',w)
    # quotation under first meaning
    body=e.split('\n'); i=next((k for k,l in enumerate(body) if l.startswith('# ')),None)
    if i is not None:
        j=i+1; b=[]
        while j<len(body) and body[j].startswith('#') and not body[j].startswith('# '): b.append(body[j]); j+=1
        b='\n'.join(b)
        if re.search(r'\{\{(quote-[a-z]+|RQ:|Q\|)',b): add('named quotation first meaning',w)
        if re.search(r'\{\{(ux|uxi|usex|co|coi|collocation)',b): add('example first meaning',w)
        if re.search(r'\{\{(co|coi|collocation)\|',b): add('collocation first',w)
    if '{{+' in e: add('pattern template',w)
    if re.search(r'\{\{syndiff|Synonym discussion',e): add('syn diff',w)
    if re.search(r'^=+Etymology',e,re.M): add('etymology',w)
for k,v in sorted(c.items(),key=lambda x:-len(x[1])): print(f'{k:32}{len(v):4} {100*len(v)/n:.0f}%')
print('\nUSAGE'); [print('-',w,':',v) for w,v in ex['usage note'].items()]
print('\nREG',{w:sorted(v) for w,v in ex.get('register on first meaning',{}).items()})
print('PAT',c.get('pattern template'))
