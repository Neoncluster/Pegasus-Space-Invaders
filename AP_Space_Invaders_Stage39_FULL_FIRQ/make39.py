from pathlib import Path
from assemble_6809 import assemble
for folder,stem in [('RAM','stage'),('ROM','invaders')]:
 p=Path(folder)/(stem+'38.asm'); src=p.read_text(); old=src
 src=src.replace('; Stage 38 native FIRQ integration candidate; full monitor scan retained.','; Stage 39 timing candidate: adjacent barrier contacts may share a proven fresh window.\n; Stage 38 full native monitor scan retained. No changes to artwork or collision rules.',1).replace('stage 38 (4K','stage 39 (4K',1)
 if folder=='RAM':
  src=src.replace('TICKPHASE       FCB 0','TICKPHASE       FCB 0\nBHSTAGE         FCB 0\nBHPREV          FCB 0\nBHFREE          FCB 0\nBHSTAMP         FCB 0',1)
 else:
  src=src.replace('VAREND          EQU $B05F', 'BHSTAGE         EQU $B05F\nBHPREV          EQU $B060\nBHFREE          EQU $B061\nBHSTAMP         EQU $B062\nVAREND          EQU $B063',1)
 src=src.replace('INITWAVE\n                LDX','INITWAVE\n                CLR BHFREE         ; no window survives a wave rebuild\n                LDX',1)
 src=src.replace('M4              JSR UPDATEBULLET\n                JSR UPDATEBOMB\n                JSR UPDATEFBOMB','M4              CLR BHFREE         ; new bounded projectile sequence\n                LDA #1\n                STA BHSTAGE\n                JSR UPDATEBULLET\n                INC BHSTAGE\n                JSR UPDATEBOMB\n                INC BHSTAGE\n                JSR UPDATEFBOMB',1)
 src=src.replace('M5              JSR DELAY','M5              JSR MAINDELAY',1)
 src=src.replace('BH_YES          JSR FRAMEWAIT\n                PSHS CC\n                ORCC #$50','''; Reuse only after an immediately preceding projectile stage contacted a
; barrier on a fresh frame. The direct contact-to-contact path is bounded;
; no third transaction shares the same window. A nested DELAY invalidates it.
BH_YES          PSHS CC
                LDA BHFREE
                BEQ BH_FRESH
                LDA BHSTAGE
                DECA
                CMPA BHPREV
                BNE BH_FRESH
                LDA MON_TICK
                CMPA BHSTAMP
                BNE BH_FRESH
                CLR BHFREE         ; spent: never reuse a third time
                BRA BH_LOCK
BH_FRESH        JSR FRAMEWAIT
                LDA MON_TICK
                STA BHSTAMP
                LDA #1
                STA BHFREE
BH_LOCK         LDA BHSTAGE
                STA BHPREV
                ORCC #$50''',1)
 a=src.index('; 2,2,2,3 frame cadence'); z=src.index('\n\nSHOWHI',a)
 src=src[:a]+''' ; 2,2,2,3 frame cadence = 22.22 game ticks/sec at native 50Hz.
; Ordinary delays still finish at a fresh frame boundary. MAINDELAY can
; avoid a redundant frame ONLY after a single fresh barrier transaction
; and bounded remaining projectile/explosion/UFO paths (not a shared pair).
; Ship-hit animation delays and wave rebuilds invalidate the token.
; This preserves the safe window for READKEYS at the start of MAIN.
DELAY
                CLR BHFREE         ; nested animation/countdown invalidates window
MAINDELAY
                PSHS A,B
                LDB #2
                INC TICKPHASE
                LDA TICKPHASE
                CMPA #4
                BLO DREADY
                CLR TICKPHASE
                INCB
DREADY          LDA BHFREE
                BEQ DWAIT
                LDA MON_TICK
                CMPA BHSTAMP
                BEQ DCHECK
DWAIT           JSR FRAMEWAIT
DCHECK          LDA MON_TICK
                SUBA TICKBASE
                PSHS B
                CMPA ,S+
                BLO DWAIT
                LDA MON_TICK
                STA TICKBASE
                CLR BHFREE
                PULS A,B,PC
''' +src[z:]
 # verify replacements (no silent misses)
 assert all(x in src for x in ['BH_LOCK','MAINDELAY','M4              CLR BHFREE','INITWAVE\n                CLR BHFREE','BHSTAMP'])
 src=src.replace(' ; 2,2,2,3','; 2,2,2,3')
 f=p.with_name(stem+'39.asm'); f.write_text(src); b,s,l=assemble(src); f.with_suffix('.bin').write_bytes(b); f.with_suffix('.lst').write_text(l); print(folder,len(b),hex(s['MAIN']),hex(s['BH_YES']),hex(s['PCGSPR']))
 if folder=='ROM': (f.parent/'INVADERS39_4K.bin').write_bytes(b.ljust(4096,b'\xff'))
