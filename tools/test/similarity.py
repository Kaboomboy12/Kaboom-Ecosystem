# Wie viele (nicht triviale) Zeilen einer Datei stehen wörtlich auch im Felsenblick-Original?
import re,sys,glob
norm=lambda l: re.sub(r'\s+',' ',l.strip())
orig=set()
for f in glob.glob('/tmp/orig/*.lua'):
    orig|=set(norm(l) for l in open(f).read().splitlines() if len(norm(l))>12)
for f in sys.argv[1:]:
    cl=[norm(l) for l in open(f).read().splitlines() if len(norm(l))>12]
    same=[l for l in cl if l in orig]
    print(f"{f.split('/')[-2]}/{f.split('/')[-1]}: {len(same)} von {len(cl)} Zeilen gleich ({100*len(same)//max(1,len(cl))}%)")
    if '-v' in sys.argv[0:1] or len(sys.argv)==2:
        for l in same: print('   ',l)
