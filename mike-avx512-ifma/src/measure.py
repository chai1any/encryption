"""Run warm, interleaved one-core comparisons and verify complete binary transcripts."""
import csv
import hashlib
import hmac
import itertools
import json
import os
from pathlib import Path
from statistics import median
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
WORK = Path(os.getenv('MIKE_WORK','/tmp/mike-round5b'))
CPU = os.getenv('MIKE_CPU','12')
RESULT = HERE/'results'
RESULT.mkdir(exist_ok=True)
fields=['keygen','nike_shared','dh_enc','dh_dec','dh_serial','fo_enc','fo_dec']
modes=['ref','broadwell','ifma']
sizes={'fast':(160,57,0x51),'conservative':(192,95,0x52)}

def run(exe,seed,count,path,field=False):
    env=os.environ.copy()
    if field: env['FIELD_TEST']='1'
    return subprocess.check_output(['taskset','-c',CPU,str(exe),str(seed),str(count),str(path)],
                                   env=env,text=True)

def verify(data,prime,count):
    p,s,suite_id=sizes[prime]
    size=3*p+2*s+160
    assert len(data)==size*count,(len(data),size*count)
    prefix=b'HPKE-v1KEM'+bytes([255,suite_id])
    for i in range(count):
        record=data[i*size:(i+1)*size]
        pk=record[:p]
        epk=record[p+s:2*p+s]
        k=2*(p+s)
        dh=record[k:k+32]
        prk=hmac.digest(bytes(64),prefix+b'eae_prk'+dh,'sha512')
        key=hmac.digest(prk,b'\0\x40'+prefix+b'shared_secret'+epk+pk+b'\x01','sha512')
        assert key==record[k+32:k+96]

rows=[]; run_stats=[]; digests=[]; micro=[]
with tempfile.TemporaryDirectory() as tmp:
    path=Path(tmp)/'transcript'
    for rep in range(5):
        for prime in sizes:
            # Rotate backends within each repetition. Each sees the same coin stream.
            order=modes[rep%3:]+modes[:rep%3]
            reference=None
            for mode in order:
                exe=WORK/(prime+'-'+mode+'.bin')
                output=run(exe,5000+rep,5,path)
                data=path.read_bytes()
                verify(data,prime,6)  # warmup also checked
                if reference is None: reference=data
                assert reference==data,(prime,mode,rep)
                trial_rows=[list(map(float,line.split(',')[1:])) for line in output.splitlines()]
                assert len(trial_rows)==5 and all(len(r)==len(fields) for r in trial_rows)
                for i,values in enumerate(trial_rows):
                    rows.append([prime,mode,rep,i,*values])
                run_stats.append([prime,mode,rep,*map(median,zip(*trial_rows))])
                digests.append([prime,mode,rep,len(data),hashlib.sha256(data).hexdigest()])
                if mode=='ifma':
                    micro.append([prime,rep,*run(exe,5000+rep,0,path,True).strip().split(',')])

def write(file,header,values):
    with (RESULT/file).open('w') as f:
        writer=csv.writer(f,lineterminator='\n')
        writer.writerow(header); writer.writerows(values)
write('trials.csv',['prime','backend','run','trial',*fields],rows)
write('runs.csv',['prime','backend','run',*fields],run_stats)
write('transcripts.csv',['prime','backend','run','bytes','sha256'],digests)
write('field.csv',['prime','run','fp2_ifma_ns_per_8','fp2_scalar_ns_per_8'],micro)
summary={}
for prime,mode in itertools.product(sizes,modes):
    group=[row[3:] for row in run_stats if row[:2]==[prime,mode]]
    summary[prime+'-'+mode]={name:[round(f(col),3) for f in (median,min,max)]
                              for name,col in zip(fields,zip(*group))}
(RESULT/'summary.json').write_text(json.dumps(summary,indent=2)+'\n')
print(json.dumps(summary,indent=1))
