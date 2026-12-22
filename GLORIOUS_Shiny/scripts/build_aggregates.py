import csv, re, pathlib, subprocess
# Rebuild CSVs from the original SAS reports. Requires Python 3 and pdftotext (Poppler).
app=pathlib.Path(__file__).resolve().parents[1]
def write(name, header, rows):
    with (app/'data'/f'{name}.csv').open('w',newline='',encoding='utf-8') as f:
        w=csv.writer(f);w.writerow(header);w.writerows(rows)
def doc(id):
    return subprocess.check_output(['pdftotext','-layout',str(app/'www/tlf'/f'{id}.pdf'),'-'],text=True)
def parts(line):
    return re.split(r'\s{2,}',line.strip())
def table_3(id, groups):
    rows=[];group=''
    for line in doc(id).splitlines():
        a=parts(line)
        if a[0] in groups and len(a)==1: group=a[0];continue
        if group and len(a)==4 and re.match(r'\d',a[1]):
            rows.append((group,*a))
    return rows
def npair(cell):
    m=re.fullmatch(r'(\d+)\s*\(([\d.]+)\)',cell)
    if not m: raise ValueError(cell)
    return int(m[1]),float(m[2])
arms=['Placebo','Methylcobalamin']
# Manifest and original figures are retained as supplied, independent of CSV rebuilding.
assert len(list((app/'www/tlf').glob('*.pdf')))==12
groups=['Analysis populations','Treatment compliance','Treatment modification']
disp=table_3('T14.1.1',groups)
assert len(disp)==9,disp
write('disposition',['section','statistic','placebo','methylcobalamin','total'],disp)
groups=['Age (years)','Age group','Menopausal status','TNM stage','Hormone receptor status','Previous chemotherapy','Study centre','Capecitabine dose (mg/day)','Capecitabine dose category (mg/day)']
base=table_3('T14.1.2',groups)
base.insert(next(i for i,r in enumerate(base) if r[0]=='Capecitabine dose (mg/day)' and r[1]=='Min, Max'),('Capecitabine dose (mg/day)','Median (Q1, Q3)','3000.0 (3000.0, 3500.0)','3000.0 (3000.0, 3500.0)','3000.0 (3000.0, 3500.0)'))
assert len(base)==29,base
write('baseline',['section','statistic','placebo','methylcobalamin','total'],base)
cats=[]
for g,cat,p,m,t in base:
    if g in ['Age (years)','Capecitabine dose (mg/day)']:continue
    for arm,cell in zip(arms,[p,m]):
        n,pct=npair(cell);cats.append((g,cat,arm,n,pct))
write('baseline_categories',['section','category','arm','n','percent'],cats)
# Exact displayed aggregate values copied from the source tables.
# Fail if source figures underlying transcription have changed.
for id, tokens in {
    'T14.2.1':['34 (29.1)', '17 (14.5)', '29.03','14.59','-14.45 (-24.72, -4.17)','0.502 (0.300, 0.840)','-14.53 (-24.94, -4.12)','0.500 (0.296, 0.843)','0.0033'],
    'T14.2.2':['34/115','17/115','29.51','14.86','-14.66','0.503','(-25.11, -4.21)','(0.301, 0.841)','-11.97','0.588','-15.38','0.486','-12.82','0.571'],
    'T14.2.4':['0.0114','0.1227'],
    'T14.1.2':['3000.0 (3000.0, 3500.0)'],
}.items():
    source=doc(id)
    assert all(token in source for token in tokens), f'Source report changed: {id}; review manual transcription'

write('primary_risks',['population','arm','events','n','observed_pct','standardized_pct','missing'],[
('ITT','Placebo',34,117,29.1,29.03,0),('ITT','Methylcobalamin',17,117,14.5,14.59,0),
('Reconstructed PP','Placebo',34,115,round(34/115*100,2),29.51,0),('Reconstructed PP','Methylcobalamin',17,115,round(17/115*100,2),14.86,0)])
write('effects',['population','method','measure','estimate','lower','upper','source'],[
('ITT','Adjusted','RD',-14.45,-24.72,-4.17,'T14.2.1'),('ITT','Adjusted','RR',.502,.300,.840,'T14.2.1'),
('ITT','Unadjusted','RD',-14.53,-24.94,-4.12,'T14.2.1'),('ITT','Unadjusted','RR',.500,.296,.843,'T14.2.1'),
('Reconstructed PP','Adjusted','RD',-14.66,-25.11,-4.21,'T14.2.2'),('Reconstructed PP','Adjusted','RR',.503,.301,.841,'T14.2.2')])
write('cmh',['p_value','method'],[(.0033,'One-sided, continuity-corrected stratified CMH')])
write('scenarios',['scenario','description','placebo_events','methyl_events','n_per_arm','rd_pp','rr'],[
('S0','Observed outcomes',34,17,117,-14.53,.500),('S1','Methylcobalamin non-events reassigned',34,20,117,-11.97,.588),
('S2','Placebo non-events reassigned',35,17,117,-15.38,.486),('S3','All affected non-events reassigned',35,20,117,-12.82,.571)])
hfs=[];cycles=[];onset=[];g=''
for line in doc('T14.2.3').splitlines():
    a=parts(line)
    if a[0] in ['Final HFS grade','HFS-related capecitabine modification','Observed onset time among grade 2+ HFS cases','Cycle-specific recorded HFS counts'] and len(a)==1:g=a[0];continue
    if len(a)!=3 or not g or not re.match(r'\d',a[1]):continue
    if g=='Cycle-specific recorded HFS counts':
        for arm,cell in zip(arms,a[1:]):
            nums=list(map(int,re.findall(r'\d+',cell)));assert len(nums)==4
            for kind,n in zip(['Any HFS','Grade 2+','Grade 2','Grade 3'],nums):cycles.append((int(a[0].split()[1]),arm,kind,n))
    elif g=='Observed onset time among grade 2+ HFS cases':
        onset.append(a)
    else:
        for arm,cell in zip(arms,a[1:]):
            n,pct=npair(cell);hfs.append((g,a[0],arm,n,pct))
assert len(hfs)==18 and len(cycles)==64 and len(onset)==3
write('hfs',['section','category','arm','n','percent'],hfs)
write('cycles',['cycle','arm','grade','n'],cycles)
write('onset',['statistic','placebo','methylcobalamin'],onset)
qol=[]; adjusted=[]; contrasts=[]; group=''
for line in doc('T14.2.4').splitlines():
    a=parts(line)
    if a[0] in ['Observed HF-QoL scores','Adjusted HF-QoL scores','Overall HF-QoL inference','QLQ-C30 source-reported total','QLQ-BR23 source-reported total'] and len(a)==1:group=a[0];continue
    if group in ['Observed HF-QoL scores','QLQ-C30 source-reported total','QLQ-BR23 source-reported total'] and len(a)==3 and a[0] in ['Baseline','End of cycle 4','End of treatment']:
        for arm,cell in zip(arms,a[1:]):
            v=list(map(float,re.findall(r'-?\d+\.\d+',cell)));assert len(v)==2
            qol.append((group,a[0],arm,*v))
    if group=='Adjusted HF-QoL scores' and len(a)==5:
        for arm,cell in zip(arms,a[1:3]):
            v=list(map(float,re.findall(r'-?\d+\.\d+',cell)));assert len(v)==3
            adjusted.append((a[0],arm,*v))
        v=list(map(float,re.findall(r'-?\d+\.\d+',a[3])));assert len(v)==3
        contrasts.append((a[0],*v,float(a[4])))
assert len(qol)==18 and len(adjusted)==4 and len(contrasts)==2
write('qol_observed',['instrument','visit','arm','mean','sd'],qol)
write('qol_adjusted',['visit','arm','mean','lower','upper'],adjusted)
write('qol_contrasts',['visit','estimate','lower','upper','p_value'],contrasts)
write('qol_tests',['test','p_value'],[('Joint treatment-profile test',.0114),('Treatment-by-visit interaction',.1227)])
surv=[]; events=[]; group=''
for line in doc('T14.2.5').splitlines():
    a=parts(line)
    if a[0] in ['Disease-free survival (DFS)','Overall survival (OS)'] and len(a)==1: group=a[0]; continue
    if not group or len(a)!=3 or not re.match(r'\d',a[1]):continue
    if 'survival, %' in a[0]:
        for arm,cell in zip(arms,a[1:]):
            v=list(map(float,re.findall(r'\d+\.\d+',cell)));assert len(v)==3
            surv.append((group,int(a[0][0]),arm,*v))
    else:
        for arm,cell in zip(arms,a[1:]):events.append((group,a[0],arm,int(cell)))
assert len(surv)==8 and len(events)==16
write('survival',['endpoint','year','arm','estimate','lower','upper'],surv)
write('survival_counts',['endpoint','statistic','arm','n'],events)
safe=[]
for line in doc('T14.3.1').splitlines():
    a=parts(line)
    if len(a)==5 and re.match(r'\d',a[1]):
        for arm,cells in zip(arms,[a[1:3],a[3:5]]):
            for grade,cell in zip(['Any recorded grade >0','Grade 3+'],cells):
                n,pct=npair(cell);safe.append((a[0],arm,grade,n,pct))
assert len(safe)==60
write('safety_category',['category','arm','threshold','n','percent'],safe)
sev=[];arm=''
for line in doc('T14.3.2').splitlines():
    a=parts(line)
    if a[0] in ['Placebo (N=117)','Methylcobalamin (N=117)']:arm=a[0].split()[0];continue
    if arm and len(a)==6 and re.match(r'\d',a[1]):
        for i,cell in enumerate(a[1:]):
            n,pct=npair(cell);sev.append((a[0],arm,i,n,pct))
assert len(sev)==160
write('safety_severity',['category','arm','grade','n','percent'],sev)
print('Built',len(list((app/'data').glob('*.csv'))),'CSV files and',len(list((app/'www/tlf').glob('*.pdf'))),'source PDFs')
