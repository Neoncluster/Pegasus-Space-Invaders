"""Instruction-level game + actual monitor FIRQ test, NOT an electrical hardware emulator.
Models frame starts at 20,000 cycles, SYNC wake at next 64-cycle edge,
initialized PIA, conservative PAGE semantics and FIRQ deferred while masked.
CPU subset does not cover arbitrary 6809 programs. No real MAME or machine test.
"""
from pathlib import Path
from assemble_6809 import assemble
from cpu_subset import CPU
import json,random,sys
P=Path(__file__).resolve().parent
MONS=['MON10_2569(1).bin','MON11_2569(1).bin','MON22_2569(1).bin','MON23a_2569-2.bin']
# Cycle cost table for executed instruction subset. No bus wait states.
def cycle(c):
 p=c.r[5];o=c.mem[p];h=o>>4;m=o&15
 def ix(pos):
  post=c.mem[pos];return 1 if post<128 else {0:2,1:3,2:2,3:3,4:0,5:1,6:1,8:1,9:4,11:4}[post&31]
 if o in (0x34,0x35):return 5+sum((1 if j<4 else 2) for j in range(8) if c.mem[p+1]&(1<<j))
 if o in (0x39,0x3a,0x3d,0x1f,0x12,0x13,0x1a,0x1c,0x3b):return {0x39:5,0x3a:3,0x3d:11,0x1f:6,0x12:2,0x13:4,0x1a:3,0x1c:3,0x3b:6}[o]
 if 0x20<=o<=0x2f:return 3
 if o==0x8d:return 7
 if o in (0x30,0x31,0x33):return 4+ix(p+1)
 if o==0x10:
  op=c.mem[p+1]
  if 0x20<=op<=0x2f:return 5+(int(bool(c.cc&4)==(op==0x27)) if op in (0x26,0x27) else 1)
  mode=((op>>4)-8)%4
  cost=(3,5,5,6)[mode]+1
  if op&15==3:cost+=1
  if mode==2:cost+=ix(p+2)
  return cost
 if h in (4,5):return 2
 if h==0:return 6
 if h==6:return (3 if m==14 else 6)+ix(p+1)
 if h==7:return 4 if m==14 else 7
 if o==0xbd:return 8
 if o==0xad:return 7+ix(p+1)
 if o==0x9d:return 7
 if h>=8:
  mode=(h-8)%4;group=h>=12
  wide=(m in (3,12,14,15) or (m==13 and group));cost=(2,4,4,5)[mode]+int(wide)
  if m==3 or (m==12 and not group):cost+=1
  if mode==2:cost+=ix(p+1)
  return cost
 raise ValueError(('cycle',hex(p),hex(o)))
class Sim(CPU):
 def __init__(self,b,base,mon=None,phase=0):
  super().__init__(b,base);self.ddra=255;self.ddrb=15;self.cra=0x2c;self.crb=0x3e;self.pb=5;self.pa=0;self.key=0;self.yn=False;self.t=0;self.next=phase+20000;self.pending=False;self.in_irq=False;self.saved=None;self.firqs=0;self.min_s=0xffff;self.mon=mon;self.start_of_irq=0;self.last_end=0;self.irq_times=[];self.protected_start=None;self.max_mask=0;self.max_game_since_irq=0;self.after_first=False;self.pcg_access=0;self.events={}
  if mon:
   self.mem[0xf000:]=mon
   template=bytes.fromhex("ce0000"+"8100"*13+"6ea412")
   assert all(mon[o:o+32]==template for o in range(0x600,0x800,32))
 def read(self,a):
  a&=65535
  if a==0xe602 and self.crb&4:
   data=255
   if not self.in_irq:
    if self.pa==0xbf:
     if self.key&1:data&=~2 # A, upper bank
     if self.key&4:data&=~16 # SPACE, lower bank
    if self.pa==0x7f and self.key&2:data&=~2
    if self.yn and self.pa==0xf7:data&=~128
   if self.pb&8:data=(data<<4)&255
   return (self.pb&15)|(data&0xf0)
  if 0xe200<=a<=0xe3ff and self.mon:
   assert self.pb&4==0 and self.cc&0x40 and not self.in_irq,('unsafe PCG read',hex(a),hex(self.r[5]),self.pb,self.cc)
   self.pcg_access+=1
  return super().read(a)
 def write(self,a,v):
  a&=65535
  if 0xe200<=a<=0xe3ff and self.mon:
   assert self.pb&4==0 and self.cc&0x40 and not self.in_irq,('unsafe PCG write',hex(a),hex(self.r[5]),self.pb,self.cc)
   self.pcg_access+=1
  if 0xbe00<=a<0xc000 and self.mon:
   assert self.pb&4,('screen write while PAGE low',hex(a),hex(self.r[5]))
  super().write(a,v)
 def interrupt(self):
  self.saved=([self.get(i) for i in (0,1,2,3,4,5,10,11)],self.pb)
  self.start_of_irq=self.t;self.in_irq=True;self.pending=False
  self.push(self.r[5],2);self.push(self.cc&0x7f,1);self.cc|=0x50;self.r[5]=self.rw(0xfff6);self.t+=10
 def step(self):
  if self.mon and not self.in_irq:
   while self.t>=self.next:
    self.pending=True;self.next+=20000
   if self.pending and not self.cc&0x40:
    self.interrupt()
  p=self.r[5];o=self.mem[p];cost=cycle(self);oldcc=self.cc;was_irq=self.in_irq
  if self.in_irq and 0xf600<=p<0xf800 and p%32==0 and "--full-instructions" not in sys.argv:
   # Exact register/flag/cycle effect of verified scan template. No electrical address-bus model.
   self.set(3,self.nz(0,16));self.sub(self.get(8),0);self.r[5]=self.r[2];self.t+=32;self.steps+=15;return
  if o==0x13:
   assert self.in_irq
   # assume next horizontal edge, not a synthetic frame counter increment
   cost+=(-((self.t+cost)-self.start_of_irq))%64
   self.r[5]+=1;self.steps+=1
  elif o==0x21:
   self.r[5]+=2;self.steps+=1
  elif o==0x3b:
   assert self.in_irq;self.cc=self.pop(1);assert not self.cc&0x80;self.r[5]=self.pop(2);self.steps+=1;self.in_irq=False;self.firqs+=1;self.after_first=True
   assert [self.get(i) for i in (0,1,2,3,4,5,10,11)]==self.saved[0],('register mismatch',hex(p),self.saved[0],[self.get(i) for i in (0,1,2,3,4,5,10,11)])
   assert self.pb&7==7,('monitor altered PCG/PAGE/blank',self.pb)
   self.irq_times.append(self.t+cost-self.start_of_irq);self.last_end=self.t+cost
  elif o==0x10 and self.mem[p+1] in (0x83,0x93,0xa3,0xb3):
   self.r[5]+=2;self.steps+=1;mode=(self.mem[p+1]>>4)-8;val=self.fw() if mode==0 else self.rw((self.r[11]<<8)|self.fetch()) if mode==1 else self.rw(self.ix()) if mode==2 else self.rw(self.fw());self.sub(self.get(0),val,16)
  else:super().step()
  self.t+=cost;self.min_s=min(self.min_s,self.r[4]);
  if self.mon and not was_irq:
   if not oldcc&0x40 and self.cc&0x40 and self.after_first:self.protected_start=self.t
   if oldcc&0x40 and not self.cc&0x40 and self.protected_start is not None:
    self.max_mask=max(self.max_mask,self.t-self.protected_start)
    assert self.t<self.next,('masked transaction crossed frame deadline',self.t,self.next,hex(p));self.protected_start=None
 def until(self,addr,limit=3000000):
  start=self.steps
  while self.r[5]!=addr or self.in_irq:
   self.step();assert self.steps-start<limit,('timeout',hex(addr),hex(self.r[5]),self.t,self.firqs)

def snap(c,s):
 keys='PCOL PHALF KEYS RND BULLET_ACTIVE BGLYPH BDIV BROW BCOL BOMB_ACTIVE BOMBROW BOMBCOL BOMBTIMER BOMBDIV FBOMB_ACTIVE FBOMBROW FBOMBCOL FBOMBDIV UFO_ACTIVE UFO_COL UFO_HALF UFO_FRAME UFO_DIR UFO_SPEED UFO_TIMER ETOP EFRAME ELEFT EDIR ETIMER ESPEEDV ENEMYCOUNT LIVES'.split()
 return bytes(c.mem[s[k]] for k in keys)+bytes(c.mem[s['ALIVE']:s['ALIVE']+24])+bytes(c.mem[s['SCORE']:s['SCORE']+4])+bytes(c.mem[s['HIDIG']:s['HIDIG']+4])+bytes(c.mem[0xbe00:0xc000])+bytes(c.pcg)

def main():
 res={};ref=P/'reference36R'
 for folder,stem,base in [('RAM','stage',0xb000),('ROM','invaders',0x1000)]:
  b,s,_=assemble((P/folder/(stem+'39.asm')).read_text());assert b==(P/folder/(stem+'39.bin')).read_bytes()
  rb,rs,_=assemble((ref/(stem+'36r.asm')).read_text());assert rb==(ref/(stem+'36r.bin')).read_bytes();assert b[s['PCGSPR']-base:]==rb[rs['PCGSPR']-base:]
  if "--ram-only" in sys.argv and folder!="RAM":continue
  if "--rom-only" in sys.argv and folder!="ROM":continue
  for i,n in enumerate(MONS):
   mon=(P/'monitor_refs'/n).read_bytes();c=Sim(b,base,mon,phase=i*1000);r=Sim(rb,base);r.until(rs['CD1']);c.until(s['CD1']);assert snap(c,s)==snap(r,rs),('startup mismatch',folder,n)
   # Skip Stage36R delays only, preserving original delay result (Y=0). Stage38 uses actual handler and timing.
   def rstep():
    if r.r[5]==rs['DELAY']:r.r[2]=0;r.nz(0,16);r.r[5]=r.pop(2);return
    r.step()
   while r.r[5]!=rs['MAIN']:rstep()
   c.until(s['MAIN']);assert snap(c,s)==snap(r,rs)
   rng=random.Random(3800+i);start=c.t;frames=c.firqs;N=100
   for j in range(N):
    key=(1 if (j//30)%2 else 2)|4 if j<75 else rng.choice([0,1,2,4,5,6]);c.key=r.key=key;c.yn=r.yn=True
    c.step();c.until(s['MAIN']);rstep()
    count=0
    while r.r[5]!=rs['MAIN']:
     rstep();count+=1;assert count<100000
    assert snap(c,s)==snap(r,rs),(folder,n,j,c.firqs)
   assert c.min_s>base+len(b) if folder=='RAM' else c.min_s>0xb05f
   k=folder+' '+n;res[k]={'updates':N,'elapsed_model_cycles':c.t-start,'frames':c.firqs-frames,'model_updates_per_s':round(N*1e6/(c.t-start),3),'actual_rom_interrupts_executed':c.firqs,'max_handler_model_cycles':max(c.irq_times),'min_stack':hex(c.min_s),'max_runtime_mask_cycles':c.max_mask,'pcg_accesses':c.pcg_access};print(k,res[k],flush=True)
 (P/('verification39_rom.json' if '--rom-only' in sys.argv else 'verification39_ram.json' if '--ram-only' in sys.argv else 'verification39.json')).write_text(json.dumps(res,indent=2)+'\n')
if __name__=='__main__':main()
