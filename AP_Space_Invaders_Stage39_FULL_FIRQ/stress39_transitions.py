from verify_native import *
import copy
class Watch(Sim):
 def step(self):
  p=self.r[5];was=self.in_irq;old=self.cc&64;prior=self.protected_start
  super().step()
  if hasattr(self,'masks') and not was and not self.in_irq and old and not self.cc&64 and prior is not None:self.masks.append(self.next-self.t)
  if hasattr(self,'sym') and not was and not self.in_irq and p in (self.sym['DELAY'],self.sym['INITWAVE']):assert self.mem[self.sym['BHFREE']]==0
results=[]
for folder,stem,base in [('RAM','stage',0xb000),('ROM','invaders',0x1000)]:
 a,t,_=assemble((P/folder/(stem+'38.asm')).read_text());b,s,_=assemble((P/folder/(stem+'39.asm')).read_text())
 for mon in [MONS[0],MONS[-1]]:
  rom=(P/'monitor_refs'/mon).read_bytes();r=Sim(a,base,rom);r.until(t['MAIN']);c=Watch(b,base,rom);c.until(s['MAIN'])
  for case in ['ship_hit','game_over_yes','new_wave','same_cell']:
   old=copy.deepcopy(r);q=copy.deepcopy(c);q.sym=s;q.masks=[]
   for v,sy in [(old,t),(q,s)]:
    data={'ETIMER':2,'BULLET_ACTIVE':1,'BDIV':1,'BROW':13,'BCOL':4,'BGLYPH':0x1c,'BOMB_ACTIVE':0,'FBOMB_ACTIVE':0,'PCOL':4,'PHALF':0,'LIVES':1 if case=='game_over_yes' else 3}
    v.mem[0xbe00+13*32+4]=0x1c
    if case in ('ship_hit','game_over_yes'):
     data.update(FBOMB_ACTIVE=1,FBOMBDIV=1,FBOMBROW=13,FBOMBCOL=4)
    if case=='new_wave':
     data['ENEMYCOUNT']=0;v.mem[sy['ALIVE']:sy['ALIVE']+24]=bytes(24)
    if case=='same_cell':
     data.update(BOMB_ACTIVE=1,BOMBDIV=1,BOMBROW=11,BOMBCOL=4,FBOMB_ACTIVE=1,FBOMBDIV=1,FBOMBROW=11,FBOMBCOL=4)
    for k,w in data.items():v.mem[sy[k]]=w
    v.yn=True;v.key=0
   q.step();q.until(s['MAIN'],8000000);old.step();old.until(t['MAIN'],8000000)
   assert snap(q,s)==snap(old,t),(folder,mon,case)
   assert q.mem[s['BHFREE']]==0
   results.append(dict(build=folder,monitor=mon,case=case,minimum_margin=min(q.masks),frames=q.firqs-c.firqs));print(results[-1],flush=True)
(P/'stress39_transition_results.json').write_text(json.dumps(results,indent=2)+'\n')
