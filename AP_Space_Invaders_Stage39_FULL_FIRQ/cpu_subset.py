# Lightweight instruction-level 6809 subset for startup regression only.
# Does not emulate FIRQ delivery, PIA timing or actual video electrical behavior.
from pathlib import Path
import sys,re
R=Path(__file__).resolve().parent;sys.path.insert(0,str(R));from assemble_6809 import assemble
class CPU:
 def __init__(self,bin,base):
  self.mem=bytearray(65536);self.mem[base:base+len(bin)]=bin;self.pcg=bytearray(2048);self.r=[0]*16;self.r[5]=base;self.r[4]=0xbdbf;self.ddra=self.ddrb=0xff;self.cra=self.crb=4;self.pa=0;self.pb=0;self.cc=0x50;self.steps=0
 def read(self,a):
  a&=65535
  if 0xe200<=a<=0xe3ff:return self.pcg[(self.mem[0xbe00+a-0xe200]&127)*16+(~self.pa&15)]
  if a==0xe602:return self.pb|0xf0 if self.crb&4 else self.ddrb
  if a==0xe600:return self.pa if self.cra&4 else self.ddra
  return self.mem[a]
 def write(self,a,v):
  a&=65535;v&=255
  if a==0xe601:self.cra=v
  elif a==0xe603:self.crb=v
  elif a==0xe600:
   if self.cra&4:self.pa=v&self.ddra
   else:self.ddra=v
  elif a==0xe602:
   if self.crb&4:self.pb=v&self.ddrb
   else:self.ddrb=v
  elif 0xe200<=a<=0xe3ff:self.pcg[(self.mem[0xbe00+a-0xe200]&127)*16+(~self.pa&15)]=v
  else:self.mem[a]=v
 def get(self,i):return self.r[8]*256+self.r[9] if i==0 else self.cc if i==10 else self.r[i]
 def set(self,i,v):
  v&=255 if i>=8 else 65535
  if i==0:self.r[8]=v>>8;self.r[9]=v&255
  elif i==10:self.cc=v
  else:self.r[i]=v
 def fetch(self):a=self.r[5];self.r[5]=(a+1)&65535;return self.read(a)
 def fw(self):return self.fetch()*256+self.fetch()
 def rw(self,a):return self.read(a)*256+self.read(a+1)
 def ww(self,a,v):self.write(a,v>>8);self.write(a+1,v)
 def push(self,v,n):
  self.r[4]-=n
  if n==2:self.ww(self.r[4],v)
  else:self.write(self.r[4],v)
 def pop(self,n):
  a=self.r[4];self.r[4]+=n;return self.rw(a) if n==2 else self.read(a)
 def nz(self,v,n=8):
  v&=(1<<n)-1;self.cc=(self.cc&~14)|(8 if v&(1<<(n-1)) else 0)|(4 if not v else 0);return v
 def sub(self,a,b,n=8):
  v=a-b;self.nz(v,n);self.cc=(self.cc&~1)|(v<0);return v&((1<<n)-1)
 def add(self,a,b,n=8):
  v=a+b;self.nz(v,n);self.cc=(self.cc&~1)|(v>>n!=0);return v&((1<<n)-1)
 def sx(self,v,n):return v-(1<<n) if v&(1<<(n-1)) else v
 def ix(self):
  p=self.fetch();i=[1,2,3,4][(p>>5)&3];x=self.r[i]
  if p<128:return (x+self.sx(p&31,5))&65535
  m=p&31
  if m==0:self.r[i]+=1;return x
  if m==1:self.r[i]+=2;return x
  if m==2:self.r[i]-=1;return self.r[i]
  if m==4:return x
  if m==5:return (x+self.sx(self.r[9],8))&65535
  if m==6:return (x+self.sx(self.r[8],8))&65535
  if m==8:return (x+self.sx(self.fetch(),8))&65535
  if m==9:return (x+self.sx(self.fw(),16))&65535
  if m==11:return (x+self.sx(self.get(0),16))&65535
  raise ValueError(('ix',p))
 def step(self):
  pc=self.r[5];o=self.fetch();self.steps+=1;pre=0
  if o==0x10:pre=o;o=self.fetch()
  z=bool(self.cc&4);n=bool(self.cc&8);c=bool(self.cc&1)
  if o in (0x20,0x22,0x23,0x24,0x25,0x26,0x27,0x2a,0x2b,0x8d):
   d=self.sx(self.fw(),16) if pre else self.sx(self.fetch(),8)
   if o==0x8d:self.push(self.r[5],2)
   if {0x20:True,0x22:not(c or z),0x23:c or z,0x24:not c,0x25:c,0x26:not z,0x27:z,0x2a:not n,0x2b:n,0x8d:True}[o]:self.r[5]=(self.r[5]+d)&65535
   return
  if o==0x1a:self.cc|=self.fetch();return
  if o==0x1c:self.cc&=self.fetch();return
  if o==0x1f:p=self.fetch();self.set(p&15,self.get(p>>4));return
  if o in (0x34,0x35):
   m=self.fetch();regs=[10,8,9,11,1,2,3,5]
   for j in (range(7,-1,-1) if o==0x34 else range(8)):
    if m&(1<<j):
     i=regs[j];sz=1 if j<4 else 2
     if o==0x34:self.push(self.get(i),sz)
     else:self.set(i,self.pop(sz))
   return
  if o==0x39:self.r[5]=self.pop(2);return
  if o==0x3a:self.r[1]=(self.r[1]+self.r[9])&65535;return
  if o==0x3d:self.set(0,self.r[8]*self.r[9]);self.nz(self.get(0),16);return
  if o in (0x30,0x31,0x33):i={0x30:1,0x31:2,0x33:3}[o];self.r[i]=self.ix();self.nz(self.r[i],16);return
  if o==0x12:return
  if o>>4 in (0,4,5,6,7):
   h=o>>4;m=o&15;i=8 if h==4 else 9 if h==5 else None
   a=None if i else ((self.r[11]<<8)|self.fetch() if h==0 else self.ix() if h==6 else self.fw())
   if m==14:self.r[5]=a;return
   v=self.get(i) if i else self.read(a)
   if m==15:w=0;self.nz(w);self.cc&=~1
   elif m==0:w=self.nz(-v);self.cc=(self.cc&~1)|(v!=0)
   elif m==12:w=self.nz(v+1)
   elif m==10:w=self.nz(v-1)
   elif m==3:w=self.nz(~v);self.cc|=1
   elif m==8:w=self.nz(v<<1);self.cc=(self.cc&~1)|(v>>7)
   elif m==4:w=self.nz(v>>1);self.cc=(self.cc&~1)|(v&1)
   elif m==13:self.nz(v);return
   else:raise ValueError(('unary',hex(pc),hex(o)))
   if i:self.set(i,w)
   else:self.write(a,w)
   return
  if o>=0x80:
   h=o>>4;m=o&15;group=h>=12;mode=(h-8)%4;i=9 if group else 8
   if m in (12,13,14,15) and (m!=13 or group):
    if group:i=0 if m in (12,13) else 4 if pre else 3
    else:i=2 if pre else 1
   if m==3:i=0
   sz=2 if i<8 else 1
   if mode==0:a=None;v=self.fw() if sz==2 else self.fetch()
   else:
    a=((self.r[11]<<8)|self.fetch()) if mode==1 else self.ix() if mode==2 else self.fw()
    if m==13 and not group:self.push(self.r[5],2);self.r[5]=a;return
    v=self.rw(a) if sz==2 else self.read(a)
   if m in (6,14) or (m==12 and group):self.set(i,self.nz(v,sz*8))
   elif m in (7,15) or (m==13 and group):
    v=self.nz(self.get(i),sz*8);self.ww(a,v) if sz==2 else self.write(a,v)
   elif m in (1,12):self.sub(self.get(i),v,sz*8)
   elif m==0:self.set(i,self.sub(self.get(i),v))
   elif m==4:self.set(i,self.nz(self.get(i)&v))
   elif m==5:self.nz(self.get(i)&v)
   elif m==8:self.set(i,self.nz(self.get(i)^v))
   elif m==10:self.set(i,self.nz(self.get(i)|v))
   elif m==11:self.set(i,self.add(self.get(i),v))
   elif m==3:self.set(0,self.add(self.get(0),v,16) if group else self.sub(self.get(0),v,16))
   else:raise ValueError(('op',hex(pc),hex(o),i,sz))
   return
  raise ValueError(('unknown',hex(pc),hex(o)))

def run(p,base):
 b,s,_=assemble(p.read_text());cpu=CPU(b,base)
 # The RAM header jumps to START; ROM header branches to START.
 # Stop at countdown store, before any frame delay. No FIRQ injection.
 while cpu.r[5]!=s['CD1']:
  assert cpu.steps<300000,(p,hex(cpu.r[5]))
  cpu.step()
 return cpu
