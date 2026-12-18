"""Build into a separate directory; never overwrite recovered originals."""
from pathlib import Path
import subprocess, shutil
root=Path(__file__).resolve().parent
out=root/'rebuilt'; out.mkdir(exist_ok=True)
assembler=shutil.which('lwasm')
if not assembler:
    raise SystemExit('Install LWTOOLS (lwasm) and add it to PATH first.')
for folder, stem in [('RAM','stage36'),('ROM','invaders36')]:
    target=out/(stem+'.bin')
    subprocess.run([assembler,'-f','raw','-o',str(target),'--list='+str(out/(stem+'.lst')),str(root/folder/(stem+'.asm'))],check=True)
    reference=(root/folder/(stem+'.bin')).read_bytes()
    if target.read_bytes()!=reference:
        raise SystemExit(f'{stem}: rebuilt binary differs from recovered original')
    print(stem, 'byte-identical rebuild')
rom=(out/'invaders36.bin').read_bytes()
assert len(rom)<=4096
(out/'INVADERS36_4K.bin').write_bytes(rom.ljust(4096,b'\xff'))
