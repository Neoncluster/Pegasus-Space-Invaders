from pathlib import Path
import argparse
from assemble_6809 import assemble
p=Path(__file__).resolve().parent
a=argparse.ArgumentParser();a.add_argument("--origin",type=lambda s:int(s,0));a.add_argument("--machine-id",type=lambda s:int(s,0));a.add_argument("--scramble",action="store_true");args=a.parse_args()
for folder,stem in [("RAM","stage"),("ROM","invaders")]:
 f=p/folder/(stem+"39.asm");src=f.read_text()
 b,s,l=assemble(src);assert b==f.with_suffix(".bin").read_bytes();f.with_suffix(".lst").write_text(l)
 if folder=="ROM":
  (f.parent/"INVADERS39_4K.bin").write_bytes(b.ljust(4096,b"\xff"))
  if args.origin is not None:
   assert args.origin in (0,0x1000,0x2000,0xc000,0xd000)
   assert args.machine_id is not None and 0<=args.machine_id<=255
   new=src.replace("ORG $1000",f"ORG ${args.origin:04X}",1).replace("FCB $00,$40",f"FCB ${args.machine_id:02X},$40",1)
   d,_,_=assemble(new);d=d.ljust(4096,b"\xff")
   if args.scramble:
    out=bytearray(4096)
    for i,v in enumerate(d):out[(i&0xf00)|int(f"{i&255:08b}"[::-1],2)]=((v<<4)|(v>>4))&255
    d=bytes(out)
   (f.parent/f"INVADERS39_{args.origin:04X}_ID{args.machine_id:02X}{'_SCRAMBLED' if args.scramble else ''}.bin").write_bytes(d)
 print(folder,len(b),"verified")
