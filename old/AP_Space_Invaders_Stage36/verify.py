from pathlib import Path
import re
root = Path(__file__).resolve().parent
for folder, name, base, size in [('RAM','stage36',0xB000,3200),('ROM','invaders36',0x1000,3149)]:
    stem = root / folder / name
    source = stem.with_suffix('.asm').read_text().splitlines()
    lines = stem.with_suffix('.lst').read_text().splitlines()
    binary = stem.with_suffix('.bin').read_bytes()
    assert len(binary) == size
    mem, listed_source, addr = {}, [], None
    for line in lines:
        m = re.match(r'^([0-9A-F]{4}) ([0-9A-F]+)\s', line)
        c = re.fullmatch(r'     ([0-9A-F]+)\s*', line)
        if m:
            addr, data = int(m[1],16), bytes.fromhex(m[2])
        elif c:
            data = bytes.fromhex(c[1])
        else:
            data = b''
        for value in data:
            assert addr not in mem
            mem[addr] = value
            addr += 1
        if not c:
            listed_source.append(line[22:].rstrip())
    assert [line.rstrip() for line in source] == listed_source
    assert all(base <= a < base+size for a in mem)
    missing = {base+i for i in range(size)} - set(mem)
    assert missing == (set(range(0xB040,0xB058)) if folder=='RAM' else set())
    assert all(mem.get(base+i,0)==v for i,v in enumerate(binary))
    print(folder, 'source/listing/binary match')
raw = (root/'ROM/invaders36.bin').read_bytes()
assert (root/'ROM/INVADERS36_4K.bin').read_bytes() == raw.ljust(4096,b'\xff')
print('Padded ROM matches original payload; all checks passed.')
