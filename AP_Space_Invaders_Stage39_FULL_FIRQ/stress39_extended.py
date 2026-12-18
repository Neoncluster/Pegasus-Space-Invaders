from verify_native import *
import copy,itertools
class Watch(Sim):
 def step(self):
  p=self.r[5]; was=self.in_irq; old=self.cc&64; prior=self.protected_start
  # Check guard at true runtime PIA entry, not just when the mask ends.
  super().step()
  if hasattr(self,'measure') and not was and not self.in_irq:
   if old and not self.cc&64 and prior is not None:
    self.measure.append({'pc':hex(p),'frame':self.firqs,'duration':self.t-prior,'end_since_rti':self.t-self.last_end,'margin':self.next-self.t})
   if p==self.sym.get('BH_LOCK') and self.sym.get('BHFREE') is not None:
    self.contact_windows.append((self.firqs,self.mem[self.sym['BHFREE']]))

def inject(q,s,active,rows,shape,move,tail,phase):
 vals={'ETIMER':1 if move else 2,'BULLET_ACTIVE':int(active&1!=0),'BDIV':1,'BROW':13,'BCOL':4,'BGLYPH':0x1c,'BOMB_ACTIVE':int(active&2!=0),'BOMBDIV':1,'BOMBROW':10,'BOMBCOL':11,'FBOMB_ACTIVE':int(active&4!=0),'FBOMBDIV':1,'FBOMBROW':10,'FBOMBCOL':18,'TICKPHASE':phase,'RND':shape}
 if tail:
  vals.update({'EXP0_TMR':1,'EXP1_TMR':1,'EXP0_ROW':5,'EXP1_ROW':7,'EXP0_COL':0,'EXP1_COL':28,'UFO_ACTIVE':1,'UFO_COL':15,'UFO_HALF':1,'UFO_DIR':1,'UFO_SPEED':1})
 for k,v in vals.items():q.mem[s[k]]=v
 for i,(row,col,glyph) in enumerate([(13,4,0x1c),(10,11,0x1d),(10,18,0x1c)]):
  if active&(1<<i):
   q.mem[0xbe00+32*row+col]=glyph
   target=(12 if i==0 else 11);g=q.mem[0xbe00+32*target+col]&127
   pix=[0xe7]*8
   if rows[i]<8:pix[rows[i]]=255
   q.pcg[g*16:g*16+16]=bytes((~v&255) for v in pix for _ in range(2))
 q.key=2
 return q

results=[]
for folder,stem,base in [('RAM','stage',0xb000),('ROM','invaders',0x1000)]:
 b,s,_=assemble((P/folder/(stem+'39.asm')).read_text());a,t,_=assemble((P/folder/(stem+'38.asm')).read_text())
 # Four monitor variants for all contact subsets, both movement states, two cadence phases.
 for mon in MONS:
  rom=(P/'monitor_refs'/mon).read_bytes();c=Watch(b,base,rom);c.until(s['MAIN']);r=Watch(a,base,rom);r.until(t['MAIN'])
  for active,move,phase in itertools.product(range(1,8),[False,True],[0,3]):
   # Worst observed erosion directions/rows, heavy tail, plus some open lanes.
   rows=(2,5,5) if phase==0 else (8,8,8)
   q=inject(copy.deepcopy(c),s,active,rows,77,move,True,phase);old=inject(copy.deepcopy(r),t,active,rows,77,move,True,phase)
   q.sym=s;q.measure=[];q.contact_windows=[];start=q.t;frames=q.firqs
   old_start=old.t;old_frames=old.firqs
   q.step();q.until(s['MAIN']);old.step();old.until(t['MAIN']);assert snap(q,s)==snap(old,t),(folder,mon,active,move,phase)
   end=q.t;f=q.firqs-frames
   # Exercise immediate next keyboard scan too (including the late-delay bypass).
   q.step();q.until(s['READKEYS']);q.step();q.until(s['MAIN']+3);
   assert all(d['margin']>0 for d in q.measure)
   contacts=q.contact_windows;assert all(sum(1 for x in contacts if x[0]==i)<=2 for i,_ in contacts)
   results.append(dict(build=folder,monitor=mon,active=active,move=move,phase=phase,rows=rows,frames=f,old_frames=old.firqs-old_frames,elapsed=end-start,old_elapsed=old.t-old_start,masks=q.measure,windows=contacts))
  print(folder,mon,'passed',len(results),flush=True)
(P/'stress39_extended_results.json').write_text(json.dumps(results,indent=2)+'\n')
print('total',len(results),'minimum model margin',min(d['margin'] for r in results for d in r['masks']),flush=True)
