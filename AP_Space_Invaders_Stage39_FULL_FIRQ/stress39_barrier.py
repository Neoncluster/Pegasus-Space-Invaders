from verify_native import *
import copy
results=[]
for folder,stem,base in [('RAM','stage',0xb000),('ROM','invaders',0x1000)]:
 b,s,_=assemble((P/folder/(stem+'39.asm')).read_text())
 c=Sim(b,base,(P/'monitor_refs'/MONS[-1]).read_bytes());c.until(s['MAIN']);cell=0xbe00+11*32+4;glyph=c.mem[cell];assert glyph==0x6a
 for direction in [0,1]:
  for row in range(9):
   for crater in range(4):
    q=copy.deepcopy(c);seed=next(i for i in range(256) if ((((i*137+17)&255)>>3)&3)==crater);q.mem[s['RND']]=seed
    # Other rows have side pixels only, so the lane scan reaches the desired row or misses entirely.
    pix=[0xe7]*8
    if row<8:pix[row]=255
    q.pcg[glyph*16:glyph*16+16]=bytes((~v&255) for v in pix for _ in range(2))
    q.set(1,cell);q.set(8,glyph);q.set(9,direction);q.push(s['MAIN'],2);q.r[5]=s['BARRHIT'];q.max_mask=0
    q.until(s['MAIN']);got=q.get(9);expected=2 if row==8 else 1;assert got==expected,(folder,direction,row,crater,got)
    if row<8:
     for depth in range(3):
      target=row+depth*(1 if direction else -1)
      if 0<=target<8:pix[target]&=~q.mem[s['BITES']+3*crater+depth]&255
    assert bytes(q.pcg[glyph*16:glyph*16+16])==bytes((~v&255) for v in pix for _ in range(2)),(folder,direction,row,crater)
    results.append(dict(build=folder,direction=direction,row=row,crater=crater,cycles=q.max_mask))
print('cases',len(results),'max',max(r['cycles'] for r in results),'worst',[r for r in results if r['cycles']==max(t['cycles'] for t in results)])
print('min',min(r['cycles'] for r in results));(P/'stress39_barrier_results.json').write_text(json.dumps(results,indent=2)+'\n')
