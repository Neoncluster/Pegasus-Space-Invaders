from verify_native import *
import copy
class Stress(Sim):
 def interrupt(self):
  if hasattr(self,'irq_pc'):self.irq_pc.append(self.r[5])
  super().interrupt()
 def step(self):
  p=self.r[5];was=self.in_irq;old=self.cc&64;prior=self.protected_start
  super().step()
  if hasattr(self,'irq_pc') and not was and not self.in_irq:
   if p==self.sym['BH_YES']:self.hits+=1
   if old and not self.cc&64 and prior is not None:self.masks.append(self.t-prior)
res=[]
for folder,stem,base in [('RAM','stage',0xb000),('ROM','invaders',0x1000)]:
 b,s,_=assemble((P/folder/(stem+'39.asm')).read_text())
 for monname in MONS:
  c=Stress(b,base,(P/'monitor_refs'/monname).read_bytes());c.until(s['MAIN']);
  for n,move,holes in [(0,True,False),(1,True,False),(2,True,False),(3,True,False),(3,True,True),(3,False,True)]:
   q=copy.deepcopy(c);q.sym=s;q.irq_pc=[];q.hits=0;q.masks=[]
   vals={'ETIMER':1 if move else 2,'BULLET_ACTIVE':int(n>=1),'BDIV':1,'BROW':13,'BCOL':4,'BGLYPH':0x1c,'BOMB_ACTIVE':int(n>=2),'BOMBDIV':1,'BOMBROW':10,'BOMBCOL':11,'FBOMB_ACTIVE':int(n>=3),'FBOMBDIV':1,'FBOMBROW':10,'FBOMBCOL':18}
   for k,v in vals.items():q.mem[s[k]]=v
   for row,col,glyph in [(13,4,0x1c),(10,11,0x1d),(10,18,0x1c)][:n]:q.mem[0xbe00+32*row+col]=glyph
   if holes:
    for row,col in [(12,4),(11,11),(11,18)][:n]:
     g=q.mem[0xbe00+32*row+col]&127;q.pcg[g*16:g*16+16]=b'\xff'*16
   q.key=2;start=q.t;frames=q.firqs;q.step();q.until(s['MAIN']);d={'build':folder,'monitor':monname,'contacts':n,'move':move,'holes':holes,'frames':q.firqs-frames,'elapsed_cycles':q.t-start,'barrier_calls':q.hits,'runtime_masks':q.masks,'interrupt_addresses':[hex(a) for a in q.irq_pc]};res.append(d);print(d,flush=True)
(P/'stress39_results.json').write_text(json.dumps(res,indent=2)+'\n')
