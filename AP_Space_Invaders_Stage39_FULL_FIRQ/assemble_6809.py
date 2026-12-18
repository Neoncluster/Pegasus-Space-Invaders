#!/usr/bin/env python3
"""Independent, deliberately limited two-pass 6809 assembler for this listing.
No dependency on build.py, reference binary, or generated symbol map.
Indexed offsets: << forces 5-bit, < forces 8-bit, > forces 16-bit.
Not a general-purpose assembler. Default indexed constants use shortest encoding.
"""
import re,sys
from pathlib import Path
BASE=0xB000
DP=0xB0
import ast
INTERNAL = True
INH={'RTS':0x39,'ABX':0x3a,'MUL':0x3d,'SEX':0x1d,'NOP':0x12,'SYNC':0x13,'NEGA':0x40,'INCA':0x4c,'INCB':0x5c}
for reg,base in [('A',0x40),('B',0x50)]:
 for name,lo in [('COM',3),('LSR',4),('ROR',6),('ASR',7),('ASL',8),('ROL',9),('DEC',10),('INC',12),('TST',13),('CLR',15)]:INH[name+reg]=base+lo
BR={'BRA':0x20,'BHI':0x22,'BLS':0x23,'BCC':0x24,'BHS':0x24,'BCS':0x25,'BLO':0x25,'BNE':0x26,'BEQ':0x27,'BPL':0x2a,'BMI':0x2b,'BSR':0x8d}
# (prefix, immediate opcode, operand size); direct/indexed/extended add 0x10/20/30.
OPS={}
for reg,base in [('A',0x80),('B',0xc0)]:
 for name,lo in [('SUB',0),('CMP',1),('AND',4),('BIT',5),('LD',6),('ST',7),('EOR',8),('OR',10),('ADD',11)]:OPS[name+reg]=(b'',base+lo,1)
for name,prefix,base in [('SUBD',0,0x83),('ADDD',0,0xc3),('CMPD',0x10,0x83),('CMPX',0,0x8c),('CMPY',0x10,0x8c),('LDD',0,0xcc),('STD',0,0xcd),('LDX',0,0x8e),('STX',0,0x8f),('LDY',0x10,0x8e),('STY',0x10,0x8f),('LDU',0,0xce),('LDS',0x10,0xce),('STS',0x10,0xcf)]:OPS[name]=(bytes([prefix]) if prefix else b'',base,2)
REG={'D':0,'X':1,'Y':2,'U':3,'S':4,'PC':5,'A':8,'B':9,'CC':10,'DP':11}
STACK={'CC':1,'A':2,'B':4,'D':6,'DP':8,'X':16,'Y':32,'U':64,'S':64,'PC':128}
LEA={'LEAX':0x30,'LEAY':0x31,'LEAU':0x33}
UNARY={'CLR':15,'TST':13,'INC':12,'DEC':10,'ASL':8,'ROL':9,'JMP':14}
def num(s,sym,unknown=False):
 s=re.sub(r"'([^'])'",lambda m:str(ord(m[1])),s.strip())
 s=re.sub(r'\$([0-9A-Fa-f]+)',r'0x\1',s)
 def ev(n):
  if isinstance(n,ast.Constant) and isinstance(n.value,int):return n.value
  if isinstance(n,ast.Name):
   if n.id in sym:return sym[n.id]
   if unknown:return 0
   raise KeyError(n.id)
  if isinstance(n,ast.UnaryOp) and isinstance(n.op,ast.USub):return -ev(n.operand)
  if isinstance(n,ast.BinOp):
   a,b=ev(n.left),ev(n.right)
   if isinstance(n.op,ast.Add):return a+b
   if isinstance(n.op,ast.Sub):return a-b
   if isinstance(n.op,ast.Mult):return a*b
  raise ValueError(s)
 return ev(ast.parse(s,mode='eval').body)

def word(v,n):return (v&((1<<(8*n))-1)).to_bytes(n,'big')
def indexed(s,sym,unknown=False,force=None):
 off,reg=s.split(',');off=off.strip();reg=reg.strip();base={'X':0,'Y':32,'U':64,'S':96}[reg[0]]
 if off=='':return bytes([base+{ '':0x84,'+':0x80,'++':0x81}[reg[1:]]])
 if off=='-' or reg.startswith('-'):raise ValueError(s)
 if off in ('A','B','D'):return bytes([base+{'A':0x86,'B':0x85,'D':0x8b}[off]])
 if off.startswith('<<'):force=5;off=off[2:]
 elif off.startswith('<'):force=8;off=off[1:]
 elif off.startswith('>'):force=16;off=off[1:]
 v=num(off,sym,unknown);v=((v+32768)&65535)-32768
 if force is None:force=5 if -16<=v<=15 else 8 if -128<=v<=127 else 16
 if force==5:
  if not -16<=v<=15:raise ValueError('5-bit offset range')
  return bytes([base|(v&31)])
 if force==8:
  if not -128<=v<=127:raise ValueError('8-bit offset range')
  return bytes([base|0x88,v&255])
 return bytes([base|0x89])+word(v,2)
def encode(line,pc,sym,unknown=False,force=None):
 p=line.strip().split(None,1);m=p[0];a=p[1].strip() if len(p)>1 else ''
 if m in ('ORG','SETDP','END'):return b''
 if m=='FCC':return a.strip(chr(34)).encode('ascii')
 if m=='RMB':return bytes(num(a,sym,unknown))
 if m in ('ORCC','ANDCC'):return bytes([0x1a if m=='ORCC' else 0x1c,num(a[1:],sym,unknown)])
 if m=='LBNE':return b'\x10\x26'+word(num(a,sym,unknown)-pc-4,2)
 if m in ('FCB','FDB'):return b''.join(word(num(v,sym,unknown),1 if m=='FCB' else 2) for v in a.split(','))
 if m in INH:return bytes([INH[m]])
 if m in BR:
  v=num(a,sym,unknown)-pc-2
  if not unknown and not -128<=v<=127:raise ValueError('branch range '+a)
  return bytes([BR[m],v&255])
 if m=='TFR':return bytes([0x1f,(REG[a.split(',')[0]]<<4)|REG[a.split(',')[1]]])
 if m in ('PSHS','PULS','PSHU','PULU'):
  mask=0
  for r in a.split(','):mask|=STACK[r]
  return bytes([{'PSHS':0x34,'PULS':0x35,'PSHU':0x36,'PULU':0x37}[m],mask])
 # predecrement indexed syntax used in high score insert.
 if re.fullmatch(r',-[XYUS]',a):ix=bytes([0x82+{'X':0,'Y':32,'U':64,'S':96}[a[-1]]])
 elif ',' in a:ix=indexed(a,sym,unknown,force)
 else:ix=None
 if m in LEA:return bytes([LEA[m]])+ix
 if m in UNARY or m=='JSR':
  if m=='JSR':op=0x9d;ixop=0xad;exop=0xbd
  else:op=UNARY[m];ixop=0x60+op;exop=0x70+op
  if ix is not None:return bytes([ixop])+ix
  if a.startswith('<') or (not a.startswith('>') and DP is not None and (num(a,sym,unknown)>>8)==DP):return bytes([op])+word(num(a.lstrip('<'),sym,unknown),1)
  return bytes([exop])+word(num(a.lstrip('>'),sym,unknown),2)
 prefix,op,sz=OPS[m]
 if ix is not None:return prefix+bytes([op+0x20])+ix
 if a.startswith('#'):return prefix+bytes([op])+word(num(a[1:],sym,unknown),sz)
 if a.startswith('<') or (not a.startswith('>') and DP is not None and (num(a,sym,unknown)>>8)==DP):return prefix+bytes([op+0x10])+word(num(a.lstrip('<'),sym,unknown),1)
 return prefix+bytes([op+0x30])+word(num(a.lstrip('>'),sym,unknown),2)

def assemble(src):
 global BASE,DP
 lines=src.splitlines();sym={};pc=None;work=[];DP=None;listing=[]
 for n,raw in enumerate(lines,1):
  line=raw.split(';')[0].rstrip()
  if not line.strip():continue
  if not line[0].isspace():
   label,*parts=line.split(None,1);line=parts[0] if parts else ''
   if line.startswith('EQU '):sym[label]=num(line[4:],sym);continue
   sym[label]=pc
  line=line.strip()
  if not line:continue
  if line.startswith('ORG '):
   BASE=pc=num(line[4:],sym);continue
  if line.startswith('SETDP '):DP=num(line[6:],sym);continue
  if line.startswith('END '):continue
  try:b=encode(line,pc,sym,True)
  except Exception as e:raise ValueError(f'line {n}: {line}: {e}') from e
  work.append((n,line,pc,len(b),DP));pc+=len(b)
 out=bytearray()
 for n,line,pc,size,DP in work:
  try:b=encode(line,pc,sym)
  except Exception as e:raise ValueError(f'line {n}: {line}: {e}') from e
  if len(b)!=size:raise ValueError(f'line {n}: unstable size: {line} {size} {len(b)}')
  out+=b;listing.append(f'{pc:04X} {b.hex().upper():<32} {lines[n-1]}')
 return bytes(out),sym, '\n'.join(listing)+'\n'
if __name__=='__main__':
 if len(sys.argv)!=3:raise SystemExit('Usage: python assemble_6809.py input.asm output.bin')
 b,sym,lst=assemble(Path(sys.argv[1]).read_text());p=Path(sys.argv[2]);p.write_bytes(b);p.with_suffix('.lst').write_text(lst);print(f'Assembled {len(b)} bytes; {len(sym)} symbols; ${BASE:04X}-${BASE+len(b)-1:04X}')
