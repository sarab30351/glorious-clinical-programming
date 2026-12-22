"""Test the imported aggregate CSVs without refitting statistical models."""
import csv
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
def read(name):
    with (ROOT/'data'/f'{name}.csv').open(newline='', encoding='utf-8') as stream:
        return list(csv.DictReader(stream))
def groups(rows, *keys):
    result = defaultdict(list)
    for row in rows:
        result[tuple(row[k] for k in keys)].append(row)
    return result
def n(row):
    return int(row['n'])
def close(a,b,tol):
    assert abs(float(a)-float(b)) <= tol, (a,b)
expected = dict(disposition=9,baseline=29,baseline_categories=42,primary_risks=4,
                effects=6,cmh=1,scenarios=4,hfs=18,cycles=64,onset=3,qol_observed=18,
                qol_adjusted=4,qol_contrasts=2,qol_tests=2,survival=8,survival_counts=16,
                safety_category=60,safety_severity=160,manifest=12)
for name, size in expected.items():
    assert len(read(name)) == size, name
manifest=read('manifest')
assert len({r['id'] for r in manifest})==12
for row in manifest:
    assert (ROOT/'www/tlf'/row['file']).is_file()
for id in ('F14.2.1','F14.2.2','F14.2.3'):
    assert (ROOT/'www/figures'/f'{id}.webp').is_file()
risk=read('primary_risks')
for row in risk:
    assert n(row)==(117 if row['population']=='ITT' else 115)
    close(row['observed_pct'],100*int(row['events'])/n(row),0.051)
    assert int(row['missing'])==0
assert [int(r['events']) for r in risk if r['population']=='ITT']==[34,17]
for group,rows in groups(read('hfs'),'section','arm').items():
    if group[0]=='Final HFS grade':
        assert sum(map(n,rows))==117
        expected_n=34 if group[1]=='Placebo' else 17
        assert sum(n(r) for r in rows if r['category'] in ('Grade 2','Grade 3'))==expected_n
    for r in rows: close(r['percent'],n(r)*100/117,0.051)
for row in read('effects'):
    assert float(row['lower'])<=float(row['estimate'])<=float(row['upper'])
itt_rd=next(r for r in read('effects') if (r['population'],r['method'],r['measure'])==('ITT','Adjusted','RD'))
assert [float(itt_rd[k]) for k in ('estimate','lower','upper')]==[-14.45,-24.72,-4.17]
for r in read('scenarios'):
    p,m,den=map(int,(r['placebo_events'],r['methyl_events'],r['n_per_arm']))
    close(r['rd_pp'],100*(m-p)/den,.0051);close(r['rr'],m/p,.00051)
for key,rows in groups(read('cycles'),'cycle','arm').items():
    a={r['grade']:n(r) for r in rows}
    assert a['Grade 2+']==a['Grade 2']+a['Grade 3']
    assert a['Any HFS']>=a['Grade 2+']
for key,rows in groups(read('baseline_categories'),'section','arm').items():
    assert sum(map(n,rows))==117
severity=groups(read('safety_severity'),'category','arm')
for key,rows in severity.items():
    assert sum(map(n,rows))==117
    for r in rows: close(r['percent'],n(r)*100/117,.0051)
for r in read('safety_category'):
    limit=3 if r['threshold']=='Grade 3+' else 1
    assert n(r)==sum(n(z) for z in severity[(r['category'],r['arm'])] if int(z['grade'])>=limit)
    close(r['percent'],100*n(r)/117,.0051)
for key,rows in groups(read('survival_counts'),'endpoint','arm').items():
    assert sum(n(r) for r in rows if r['statistic'] in ('Observed events, n','Censored participants, n'))==117
for name,center in [('survival','estimate'),('qol_adjusted','mean'),('qol_contrasts','estimate')]:
    for r in read(name):assert float(r['lower'])<=float(r[center])<=float(r['upper'])
print('PASS: 19 CSV structures, 12 PDFs, 3 figures, aggregate consistency, and source-linked headline values.')
