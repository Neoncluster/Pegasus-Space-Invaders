; Space Invaders for the Aamber Pegasus - stage 31 + fixed 4x2 arch barriers
; A / S = move left / right      SPACE or M = fire
;
; Screen is 32 x 16 characters at $BE00-$BFFF
;   row 0      score and lives
;   row 1      UFO
;   rows 3+    alien formation (3 rows x 8 aliens)
;   rows 11-12 3 destructible 4x2 arch barriers
;   row 14     player (row 15 is left unused)

                ORG $B000

SCREEN          EQU $BE00
BOTTOMROW       EQU $BFC0
SHIP_L0         EQU $01
SHIP_R0         EQU $02
SHIP_L1         EQU $03
SHIP_M1         EQU $04
SHIP_R1         EQU $05
EXP_A_L         EQU $06
EXP_A_R         EQU $07
SHIP_EXP1_L     EQU $08
SHIP_EXP1_R     EQU $09
SHIP_EXP2_L     EQU $0A
SHIP_EXP2_R     EQU $0B
BAR_SOLID       EQU $0C
BAR_GREY        EQU $0D

; Aliens
ALIEN0          EQU $10
ALIENEND        EQU $1C

BULLETCH        EQU $1C
BULLETCH_HALF   EQU $1F
BOMBCH          EQU $1D

; UFO Graphics (Safely at $60)
UFO_L0          EQU $60
UFO_R0          EQU $61
UFO_L1          EQU $62
UFO_M1          EQU $63
UFO_R1          EQU $64
UFO_F1_L0       EQU $65
UFO_F1_R0       EQU $66
UFO_F1_L1       EQU $67
UFO_F1_M1       EQU $68
UFO_F1_R1       EQU $69

; Barrier geometry: 3 barriers, each 4 cols wide x 2 rows tall (rows 11..12)
BAR_TOP         EQU 11
BAR_ROWS        EQU 2
BAR_COLS        EQU 4
BAR_COUNT       EQU 3
BAR_CELLS       EQU 24             ; 3 * 4 * 2

PMOVEDELAY      EQU 1
BDIV_MAX        EQU 3
FBOMBDIV_MAX    EQU 2
BOMBSTEP        EQU 2
EXP_DUR         EQU 5
FRAMEDELAY      EQU $1800

;==========================================================
START
                STS SAVEDS

                LDA #$00
                STA $E601
                STA $E603
                LDA #$FF
                STA $E600
                LDA #$0F
                STA $E602
                LDA #$04
                STA $E601
                STA $E603
                LDA #$02
                STA $E602

                JSR LOADPCG

                LDX #SCREEN
                LDA #$20
CLEARALL        STA ,X+
                CMPX #$C000
                LBNE CLEARALL

INITGAME
                LDS SAVEDS
                LDA #$30
                STA SCORE
                STA SCORE+1
                STA SCORE+2
                STA SCORE+3
                LDA #3
                STA LIVES
                CLR ESPEEDV
                JSR INITWAVE

;==========================================================
MAIN
                JSR READKEYS

                LDA PMOVETMR
                BEQ MCHKKEYS
                DEC PMOVETMR
                LBRA M2

MCHKKEYS        LDA KEYS
                BITA #1
                BEQ M1
                JSR MOVELEFT
                LDA #PMOVEDELAY
                STA PMOVETMR
                LBRA M2
M1              LDA KEYS
                BITA #2
                BEQ M2
                JSR MOVERIGHT
                LDA #PMOVEDELAY
                STA PMOVETMR
M2              LDA KEYS
                BITA #4
                BEQ M3
                JSR FIREBULLET

M3              DEC ETIMER
                LBNE M4
                JSR SETTIMER
                JSR ENEMYSTEP

M4              JSR UPDATEBULLET
                JSR UPDATEBOMB
                JSR UPDATEFBOMB
                JSR UPDATEEXPLOSIONS
                JSR UPDATEUFO

                LDA ENEMYCOUNT
                LBNE M5
                JSR NEXTWAVE

M5              JSR DELAY
                LBRA MAIN

;==========================================================
INITWAVE
                LDX #SCREEN+32
                LDA #$20
CLRLOOP         STA ,X+
                CMPX #$C000
                LBNE CLRLOOP

                LDX #ALIVE
                LDA #1
                LDB #24
SETALIVE        STA ,X+
                DECB
                LBNE SETALIVE

                LDA #24
                STA ENEMYCOUNT
                CLR ELEFT
                CLR EFRAME
                LDA #3
                STA ETOP
                LDA #1
                STA EDIR
                JSR SETTIMER

                CLR BULLET_ACTIVE
                LDA #BDIV_MAX
                STA BDIV
                CLR BOMB_ACTIVE
                CLR FBOMB_ACTIVE
                LDA #FBOMBDIV_MAX
                STA FBOMBDIV
                JSR SETBOMBTIMER
                LDA #BOMBSTEP
                STA BOMBDIV

                JSR CLEAREXPLOSIONS
                JSR INITBARRIERS
                JSR DRAWBARRIERS

                LDA #14
                STA PCOL
                CLR PHALF
                CLR PMOVETMR
                JSR DRAWPLAYER

                CLR UFO_ACTIVE
                LDA #255
                STA UFO_TIMER

                JSR SHOWSCORE
                JSR SHOWLIVES

                LDA #1
                JSR DRAWE
                RTS

NEXTWAVE
                LDA ESPEEDV
                CMPA #4
                BHS NW1
                INCA
NW1             STA ESPEEDV
                JSR INITWAVE
                RTS

;----- Frames until the next alien step -----
SETTIMER
                LDA ENEMYCOUNT
                LSRA
                INCA
                CMPA ESPEEDV
                BHI ST1
                LDA #1
                LBRA ST2
ST1             SUBA ESPEEDV
ST2             STA ETIMER
                RTS

;----- Alien bomb firing interval -----
SETBOMBTIMER
                LDA #5
                LDB ENEMYCOUNT
                LSRB
                LSRB
                LSRB
                PSHS B
                SUBA ,S+
                SUBA ESPEEDV
                CMPA #2
                BHS SBT_OK
                LDA #2
SBT_OK          STA BOMBTIMER
                RTS

;==========================================================
;----- Destructible 4x2 Arch Barriers -----
; Each barrier is 4 cols wide x 2 rows tall (8 bytes):
;   bytes 0..3 (top row):    2, 2, 2, 2
;   bytes 4..7 (bottom row): 2, 0, 0, 2   (center arch open)
; Index formula: idx = b*8 + r*4 + c  (b in 0..2, r in 0..1, c in 0..3)

INITBARRIERS
                LDX #BARRIER_HP
                LDB #BAR_COUNT     ; 3 barriers
IB_NEXT_BAR
                LDA #2
                STA ,X+
                STA ,X+
                STA ,X+
                STA ,X+            ; top row: 4 solid cells (HP=2)

                LDA #2
                STA ,X+            ; bottom-left leg (HP=2)
                CLR ,X+            ; bottom-mid-left arch gap (HP=0)
                CLR ,X+            ; bottom-mid-right arch gap (HP=0)
                LDA #2
                STA ,X+            ; bottom-right leg (HP=2)

                DECB
                BNE IB_NEXT_BAR
                RTS

BAR_CHAR_FOR_HP
                TSTA
                BEQ BCH_ZERO
                CMPA #1
                BEQ BCH_ONE
                LDA #BAR_SOLID
                RTS
BCH_ONE         LDA #BAR_GREY
                RTS
BCH_ZERO        LDA #$20
                RTS

DRAWBARRIERS
                CLR BAR_TMP_B      ; b = 0..2
DB_BAR_LOOP
                ; Screen address of top-left cell (BAR_TOP, BAR_COLS_TAB[b])
                LDX #BAR_COLS_TAB
                LDB BAR_TMP_B
                LDB B,X            ; B = left col
                LDA #BAR_TOP       ; A = row 11
                JSR SCRADDR        ; X = screen addr
                TFR X,Y            ; Y = top-left screen addr

                ; X -> BARRIER_HP[b * 8]
                LDA BAR_TMP_B
                ASLA
                ASLA
                ASLA
                LDX #BARRIER_HP
                LEAX A,X

                ; Top row (4 cells)
                LDA ,X
                JSR BAR_CHAR_FOR_HP
                STA ,Y
                LDA 1,X
                JSR BAR_CHAR_FOR_HP
                STA 1,Y
                LDA 2,X
                JSR BAR_CHAR_FOR_HP
                STA 2,Y
                LDA 3,X
                JSR BAR_CHAR_FOR_HP
                STA 3,Y

                ; Bottom row (1 screen row = 32 bytes below)
                LEAY 32,Y
                LDA 4,X
                JSR BAR_CHAR_FOR_HP
                STA ,Y
                LDA 5,X
                JSR BAR_CHAR_FOR_HP
                STA 1,Y
                LDA 6,X
                JSR BAR_CHAR_FOR_HP
                STA 2,Y
                LDA 7,X
                JSR BAR_CHAR_FOR_HP
                STA 3,Y

                INC BAR_TMP_B
                LDA BAR_TMP_B
                CMPA #BAR_COUNT
                BNE DB_BAR_LOOP
                RTS

; Maps (A = row, B = col) to BARRIER_HP pointer in X.
; Carry = 1 if inside a barrier's 4x2 box, Carry = 0 otherwise.
; Preserves A, B, Y.
FIND_BARRIER_CELL
                PSHS A,B,Y
                CMPA #BAR_TOP
                BLO FBC_MISS
                CMPA #BAR_TOP+BAR_ROWS
                BHS FBC_MISS

                SUBA #BAR_TOP
                STA BAR_TMP_R      ; r = 0 or 1

                CLR BAR_TMP_B      ; b = 0..2
FBC_LOOP        LDX #BAR_COLS_TAB
                LDB BAR_TMP_B
                LDA B,X            ; left_col
                CMPA 1,S           ; left_col > col?
                BHI FBC_NEXT
                ADDA #BAR_COLS-1   ; right_col = left_col + 3
                CMPA 1,S           ; right_col < col?
                BLO FBC_NEXT
                BRA FBC_FOUND
FBC_NEXT        INC BAR_TMP_B
                LDA BAR_TMP_B
                CMPA #BAR_COUNT
                BNE FBC_LOOP
                BRA FBC_MISS

FBC_FOUND       LDX #BAR_COLS_TAB
                LDB BAR_TMP_B
                LDA B,X            ; left_col
                LDB 1,S            ; col
                PSHS A
                SUBB ,S+           ; B = c (0..3)
                STB BAR_TMP_C

                LDA BAR_TMP_B
                ASLA
                ASLA
                ASLA               ; b * 8
                LDB BAR_TMP_R
                ASLB
                ASLB               ; r * 4
                PSHS B
                ADDA ,S+           ; b*8 + r*4
                ADDA BAR_TMP_C     ; b*8 + r*4 + c
                LDX #BARRIER_HP
                LEAX A,X           ; X -> BARRIER_HP[idx]

                PULS A,B,Y
                ORCC #$01          ; Carry = 1
                RTS

FBC_MISS        PULS A,B,Y
                ANDCC #$FE         ; Carry = 0
                RTS

; Checks if (A = row, B = col) hits an intact barrier cell (HP > 0).
; If hit: decrements HP (2->1->0), redraws cell, returns Carry = 1.
; Preserves A, B, X, Y.
CHECK_BARRIER_HIT
                PSHS A,B,X,Y
                JSR FIND_BARRIER_CELL
                BCC CB_MISS

                LDA ,X
                BEQ CB_MISS        ; HP == 0 (arch gap or destroyed) -> pass through

                DECA
                STA ,X
                JSR BAR_CHAR_FOR_HP
                STA BAR_TMP_C

                LDA ,S             ; original row
                LDB 1,S            ; original col
                JSR SCRADDR
                LDA BAR_TMP_C
                STA ,X

                PULS A,B,X,Y
                ORCC #$01          ; Carry = 1 (hit)
                RTS

CB_MISS         PULS A,B,X,Y
                ANDCC #$FE         ; Carry = 0 (no hit)
                RTS

; Clears BARRIER_HP at (A = row, B = col) when a descending alien steps on it.
; Preserves A, B, X, Y.
CLEAR_BARRIER_CELL
                PSHS A,B,X,Y
                JSR FIND_BARRIER_CELL
                BCC CBC_DONE
                CLR ,X
CBC_DONE        PULS A,B,X,Y
                RTS

;==========================================================
CLEAREXPLOSIONS
                CLR EXP0_TMR
                CLR EXP1_TMR
                RTS

SPAWN_ALIEN_EXP
                PSHS A,B,X
                LDB EXP0_TMR
                LBEQ SAE_SLOT0
                LDB EXP1_TMR
                LBNE SAE_DONE

                STA EXP1_ROW
                LDA 1,S
                STA EXP1_COL
                LDA #EXP_DUR
                STA EXP1_TMR
                LDA ,S
                LDB EXP1_COL
                JSR SCRADDR
                LDA #EXP_A_L
                STA ,X
                LDA #EXP_A_R
                STA 1,X
                LBRA SAE_DONE

SAE_SLOT0
                STA EXP0_ROW
                LDA 1,S
                STA EXP0_COL
                LDA #EXP_DUR
                STA EXP0_TMR
                LDA ,S
                LDB EXP0_COL
                JSR SCRADDR
                LDA #EXP_A_L
                STA ,X
                LDA #EXP_A_R
                STA 1,X

SAE_DONE        PULS A,B,X
                RTS

UPDATEEXPLOSIONS
                LDA EXP0_TMR
                LBEQ UE_CHK1
                DECA
                STA EXP0_TMR
                LBNE UE_CHK1
                LDA EXP0_ROW
                LDB EXP0_COL
                JSR SCRADDR
                LDA #$20
                STA ,X
                STA 1,X

UE_CHK1         LDA EXP1_TMR
                LBEQ UE_DONE
                DECA
                STA EXP1_TMR
                LBNE UE_DONE
                LDA EXP1_ROW
                LDB EXP1_COL
                JSR SCRADDR
                LDA #$20
                STA ,X
                STA 1,X
UE_DONE         RTS

ANIMATE_SHIP_EXPLOSION
                PSHS A,B,X
                LDB #3
ASE_LOOP        PSHS B

                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #SHIP_EXP1_L
                STA ,X
                LDA #SHIP_EXP1_R
                STA 1,X
                JSR DELAY
                JSR DELAY

                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #SHIP_EXP2_L
                STA ,X
                LDA #SHIP_EXP2_R
                STA 1,X
                JSR DELAY
                JSR DELAY

                PULS B
                DECB
                LBNE ASE_LOOP

                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #$20
                STA ,X
                STA 1,X
                LDA PCOL
                CMPA #30
                BHS ASE_END
                STA 2,X

ASE_END         PULS A,B,X
                RTS

;==========================================================
READKEYS
                CLRB
                LDA #$BF
                STA $E600
                LDA #$0A
                STA $E602
                LDA $E602
                ANDA #$20
                BNE RK1
                ORB #1
RK1             LDA #$7F
                STA $E600
                LDA #$0A
                STA $E602
                LDA $E602
                ANDA #$20
                BNE RK2
                ORB #2
RK2             LDA #$BF
                STA $E600
                LDA #$02
                STA $E602
                LDA $E602
                ANDA #$10
                BNE RK3
                ORB #4
RK3             LDA #$DF
                STA $E600
                LDA #$02
                STA $E602
                LDA $E602
                ANDA #$20
                BNE RK4
                ORB #4
RK4             STB KEYS
                RTS

;==========================================================
SCRADDR
                PSHS B
                LDB #32
                MUL
                ADDD #SCREEN
                TFR D,X
                PULS B
                ABX
                RTS

;==========================================================
DRAWPLAYER
                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA PHALF
                LBNE DP_HALF
                LDA #SHIP_L0
                STA ,X
                LDA #SHIP_R0
                STA 1,X
                LDA PCOL
                CMPA #30
                BHS DP_DONE
                LDA #$20
                STA 2,X
DP_DONE         RTS
DP_HALF
                LDA #SHIP_L1
                STA ,X
                LDA #SHIP_M1
                STA 1,X
                LDA #SHIP_R1
                STA 2,X
                RTS

MOVELEFT
                LDA PHALF
                LBEQ ML_FULLSTEP
                CLR PHALF
                JSR DRAWPLAYER
                RTS
ML_FULLSTEP
                LDA PCOL
                LBEQ MLDONE
                DEC PCOL
                LDA #1
                STA PHALF
                JSR DRAWPLAYER
MLDONE          RTS

MOVERIGHT
                LDA PHALF
                LBNE MR_FULLSTEP
                LDA PCOL
                CMPA #29
                LBHI MRDONE
                LDA #1
                STA PHALF
                JSR DRAWPLAYER
                RTS
MR_FULLSTEP
                LDA PCOL
                CMPA #29
                LBHS MRDONE
                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #$20
                STA ,X
                INC PCOL
                CLR PHALF
                JSR DRAWPLAYER
MRDONE          RTS

;==========================================================
;----- Player bullet -----
FIREBULLET
                LDA BULLET_ACTIVE
                LBNE FBDONE

                LDA #13
                STA BROW

                LDA PCOL
                INCA
                STA BCOL

                LDA #BULLETCH
                LDB PHALF
                BEQ FB_GLYPH_DONE
                LDA #BULLETCH_HALF
FB_GLYPH_DONE
                STA BGLYPH

                LDA #1
                STA BULLET_ACTIVE
                LDA #BDIV_MAX
                STA BDIV

                LDA BROW
                LDB BCOL
                JSR SCRADDR
                LDA BGLYPH
                STA ,X
FBDONE          RTS

UPDATEBULLET
                LDA BULLET_ACTIVE
                LBEQ UBDONE

                DEC BDIV
                LBNE UBDONE
                LDA #BDIV_MAX
                STA BDIV

                LDA BROW
                LDB BCOL
                JSR SCRADDR
                LDA ,X

                ; Check for UFO hit
                CMPA #UFO_L0
                LBLO UB0
                CMPA #UFO_F1_R1+1
                LBHS UB0
                JMP UFO_HIT

UB0             CMPA #ALIEN0
                LBLO UB1
                CMPA #ALIENEND
                LBLO UBHIT
UB1             CMPA BGLYPH
                LBNE UBMOVE
                LDA #$20
                STA ,X

UBMOVE          LDA BROW
                DECA
                LBEQ UBREMOVE
                STA BROW

                LDB BCOL
                JSR CHECK_BARRIER_HIT
                BCS UB_BARRIER_HIT

                LDA BROW
                LDB BCOL
                JSR SCRADDR
                LDA ,X

                ; Check for UFO hit on new position
                CMPA #UFO_L0
                LBLO UB2
                CMPA #UFO_F1_R1+1
                LBHS UB2
                JMP UFO_HIT

UB2             CMPA #ALIEN0
                LBLO UB3
                CMPA #ALIENEND
                LBLO UBHIT
UB3             LDA BGLYPH
                STA ,X
UBDONE          RTS

UB_BARRIER_HIT
                CLR BULLET_ACTIVE
                RTS

UBREMOVE        CLR BULLET_ACTIVE
                RTS

UBHIT           JSR KILLENEMY
                RTS

KILLENEMY
                LDA BROW
                SUBA ETOP
                LBMI KMISS
                BITA #1
                LBNE KMISS
                LSRA
                CMPA #3
                LBHS KMISS
                STA TMPR

                LDA BCOL
                SUBA ELEFT
                LBMI KMISS
                LSRA
                CMPA #8
                LBHS KMISS
                STA TMPC

                LDA TMPR
                ASLA
                ASLA
                ASLA
                ADDA TMPC
                LDX #ALIVE
                LEAX A,X
                TST ,X
                LBEQ KMISS
                CLR ,X

                DEC ENEMYCOUNT
                CLR BULLET_ACTIVE

                LDB TMPC
                ASLB
                ADDB ELEFT
                LDA BROW
                JSR SPAWN_ALIEN_EXP

                LDB #3
                SUBB TMPR
KS1             PSHS B
                JSR ADDSCORE
                PULS B
                DECB
                LBNE KS1
KMISS           RTS

;==========================================================
ENEMYSTEP
                CLRA
                JSR DRAWE
                JSR FINDCOLS

                LDA EDIR
                LBMI ESLEFT

                LDA MAXC
                ASLA
                ADDA ELEFT
                CMPA #30
                LBHS ESEDGE
                LBRA ESMOVE

ESLEFT          LDA MINC
                ASLA
                ADDA ELEFT
                LBEQ ESEDGE

ESMOVE          LDA ELEFT
                ADDA EDIR
                STA ELEFT
                LBRA ESDRAW

ESEDGE          INC ETOP
                LDA EDIR
                NEGA
                STA EDIR

ESDRAW          LDA EFRAME
                EORA #2
                STA EFRAME
                LDA #1
                JSR DRAWE
                JSR DRAWPLAYER

                LDA #2
                STA TMPR
LR1             LDA TMPR
                ASLA
                ASLA
                ASLA
                LDX #ALIVE
                LEAX A,X
                LDB #8
LR2             TST ,X+
                LBNE LRFOUND
                DECB
                LBNE LR2
                DEC TMPR
                LBPL LR1
                LBRA ESDONE

LRFOUND         LDA TMPR
                ASLA
                ADDA ETOP
                CMPA #14
                LBLO ESDONE
                JMP GAMEOVER
ESDONE          RTS

FINDCOLS
                LDA #8
                STA MINC
                CLR MAXC
                CLR TMPC
FC1             LDX #ALIVE
                LDB TMPC
                ABX
                TST ,X
                LBNE FCALIVE
                TST 8,X
                LBNE FCALIVE
                TST 16,X
                LBEQ FCNEXT
FCALIVE         LDA TMPC
                STA MAXC
                LDB MINC
                CMPB #8
                LBNE FCNEXT
                STA MINC
FCNEXT          INC TMPC
                LDA TMPC
                CMPA #8
                LBNE FC1
                LDA MINC
                CMPA #8
                LBNE FCEND
                CLR MINC
FCEND           RTS

DRAWE
                STA TMPCH
                CLR TMPR
DRROW           CLR TMPC
DRCOL           LDA TMPR
                ASLA
                ASLA
                ASLA
                ADDA TMPC
                LDX #ALIVE
                LEAX A,X
                TST ,X
                LBEQ DRNEXT
                LDA TMPR
                ASLA
                ADDA ETOP
                LDB TMPC
                ASLB
                ADDB ELEFT
                PSHS A,B
                JSR SCRADDR
                LDA TMPCH
                LBEQ DRERASE
                PULS A,B
                JSR CLEAR_BARRIER_CELL
                INCB
                JSR CLEAR_BARRIER_CELL
                LDA TMPR
                ASLA
                ASLA
                ADDA #ALIEN0
                ADDA EFRAME
                STA ,X
                INCA
                STA 1,X
                LBRA DRNEXT
DRERASE         LEAS 2,S
                LDA #$20
                STA ,X
                STA 1,X
DRNEXT          INC TMPC
                LDA TMPC
                CMPA #8
                LBNE DRCOL
                INC TMPR
                LDA TMPR
                CMPA #3
                LBNE DRROW
                RTS

;==========================================================
;----- UFO -----
UPDATEUFO
                LDA UFO_ACTIVE
                BNE UFO_MOVE

                ; Countdown timer
                DEC UFO_TIMER
                BNE UFO_DONE

                ; Reset timer for next spawn
                LDA #255
                STA UFO_TIMER

                ; Spawn it! Random direction
                LDA #1
                STA UFO_ACTIVE
                CLR UFO_HALF
                CLR UFO_FRAME

                JSR RANDOM
                ANDA #1
                BNE UFO_SPAWN_LEFT

                ; Start Right, move Left
                LDA #28
                STA UFO_COL
                LDA #$FF
                STA UFO_DIR
                BRA UFO_DRAW
UFO_SPAWN_LEFT
                ; Start Left, move Right
                LDA #1
                STA UFO_COL
                LDA #1
                STA UFO_DIR
                BRA UFO_DRAW

UFO_MOVE
                ; Move every 2 frames for speed
                INC UFO_SPEED
                LDA UFO_SPEED
                CMPA #2
                BLO UFO_ANIM
                CLR UFO_SPEED

                JSR UFO_ERASE

                LDA UFO_HALF
                EORA #1
                STA UFO_HALF
                BNE UFO_NEWHALF1

                ; New half = 0 (aligned)
                LDA UFO_DIR
                BMI UFO_STEP_COL
                BRA UFO_MOVECOL

UFO_NEWHALF1
                ; New half = 1 (shifted +4px)
                LDA UFO_DIR
                BPL UFO_STEP_COL

UFO_MOVECOL
                LDA UFO_COL
                ADDA UFO_DIR
                STA UFO_COL

                CMPA #28
                BHI UFO_DESPAWN

UFO_STEP_COL
UFO_ANIM
                LDA UFO_FRAME
                EORA #1
                STA UFO_FRAME
                JSR UFO_DRAW
UFO_DONE        RTS

UFO_DESPAWN
                CLR UFO_ACTIVE
                RTS

UFO_ERASE
                LDA #1
                LDB UFO_COL
                JSR SCRADDR
                LDA #$20
                STA ,X
                STA 1,X
                LDA UFO_HALF
                BEQ UFO_ERASE_DONE
                LDA #$20
                STA 2,X
UFO_ERASE_DONE  RTS

UFO_DRAW
                LDA #1
                LDB UFO_COL
                JSR SCRADDR

                LDA UFO_FRAME
                BEQ UFO_DRAW_F0

                ; Frame 1
                LDA UFO_HALF
                BNE UFO_F1_HALF
                LDA #UFO_F1_L0
                STA ,X
                LDA #UFO_F1_R0
                STA 1,X
                RTS
UFO_F1_HALF
                LDA #UFO_F1_L1
                STA ,X
                LDA #UFO_F1_M1
                STA 1,X
                LDA #UFO_F1_R1
                STA 2,X
                RTS

UFO_DRAW_F0
                LDA UFO_HALF
                BNE UFO_F0_HALF
                LDA #UFO_L0
                STA ,X
                LDA #UFO_R0
                STA 1,X
                RTS
UFO_F0_HALF
                LDA #UFO_L1
                STA ,X
                LDA #UFO_M1
                STA 1,X
                LDA #UFO_R1
                STA 2,X
                RTS

UFO_HIT
                JSR UFO_ERASE
                LDA #1
                LDB UFO_COL
                JSR SPAWN_ALIEN_EXP

                LDB #5
UFO_HIT_SCORE   PSHS B
                JSR ADDSCORE
                PULS B
                DECB
                BNE UFO_HIT_SCORE

                CLR UFO_ACTIVE
                CLR BULLET_ACTIVE
                RTS

;==========================================================
;----- Slow alien bombs -----
UPDATEBOMB
                LDA BOMB_ACTIVE
                LBNE UBMOVEB

                DEC BOMBTIMER
                LBNE UBBX
                JSR SETBOMBTIMER

                JSR RANDOM
                ANDA #3
                LBNE UB_SLOWPATH
                LDA FBOMB_ACTIVE
                LBNE UB_SLOWPATH
                JSR SPAWN_FBOMB
                LDA FBOMB_ACTIVE
                LBNE UBBX

UB_SLOWPATH     JSR RANDOM
                ANDA #7
                STA TMPC

                LDA #2
                STA TMPR
FINDB           LDA TMPR
                ASLA
                ASLA
                ASLA
                ADDA TMPC
                LDX #ALIVE
                LEAX A,X
                TST ,X
                LBNE FOUNDB
                DEC TMPR
                LBPL FINDB
                LDA #2
                STA BOMBTIMER
                RTS

FOUNDB          LDA TMPR
                ASLA
                ADDA ETOP
                INCA
                STA BOMBROW
                LDA TMPC
                ASLA
                ADDA ELEFT
                STA BOMBCOL
                LDA #1
                STA BOMB_ACTIVE
                RTS

UBMOVEB
                DEC BOMBDIV
                LBNE UBBX
                LDA #BOMBSTEP
                STA BOMBDIV

                LDA BOMBROW
                LDB BOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #BOMBCH
                LBNE UBB_ADV
                LDA #$20
                STA ,X

UBB_ADV         LDA BOMBROW
                CMPA #14
                LBHS UBB_ON_ROW14
                INCA
                STA BOMBROW
                CMPA #14
                LBEQ UBB_HIT_ROW14

                LDB BOMBCOL
                JSR CHECK_BARRIER_HIT
                BCS UBB_BARRIER_HIT

                LDB BOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #$20
                LBNE UB_BLOCKED
                LDA #BOMBCH
                STA ,X
UBBX            RTS

UBB_BARRIER_HIT
                CLR BOMB_ACTIVE
                JSR SETBOMBTIMER
                RTS

UBB_ON_ROW14
                CLR BOMB_ACTIVE
                JSR SETBOMBTIMER
                RTS

UBB_HIT_ROW14
                LDA BOMBCOL
                CMPA PCOL
                LBEQ UBB_SHIP_HIT
                LDB PCOL
                INCB
                CMPB BOMBCOL
                LBEQ UBB_SHIP_HIT
                TST PHALF
                LBEQ UBB_DRAW_MISS
                LDB PCOL
                ADDB #2
                CMPB BOMBCOL
                LBEQ UBB_SHIP_HIT

UBB_DRAW_MISS   LDA BOMBROW
                LDB BOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #$20
                LBNE UB_BLOCKED
                LDA #BOMBCH
                STA ,X
                RTS

UB_BLOCKED      CLR BOMB_ACTIVE
                JSR SETBOMBTIMER
                RTS

UBB_SHIP_HIT    CLR BOMB_ACTIVE
                JSR SETBOMBTIMER
                JSR PLAYERHIT
                RTS

;==========================================================
;----- Fast alien bullet -----
SPAWN_FBOMB
                JSR RANDOM
                ANDA #7
                STA TMPC

                LDA #2
                STA TMPR
FINDF           LDA TMPR
                ASLA
                ASLA
                ASLA
                ADDA TMPC
                LDX #ALIVE
                LEAX A,X
                TST ,X
                LBNE FOUNDF
                DEC TMPR
                LBPL FINDF
                RTS

FOUNDF          LDA TMPR
                ASLA
                ADDA ETOP
                INCA
                STA FBOMBROW
                LDA TMPC
                ASLA
                ADDA ELEFT
                STA FBOMBCOL
                LDA #1
                STA FBOMB_ACTIVE
                LDA #FBOMBDIV_MAX
                STA FBOMBDIV
                RTS

UPDATEFBOMB
                LDA FBOMB_ACTIVE
                LBEQ UFB_DONE

                DEC FBOMBDIV
                LBNE UFB_DONE
                LDA #FBOMBDIV_MAX
                STA FBOMBDIV

                LDA FBOMBROW
                LDB FBOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #BULLETCH
                LBNE UFB_ADV
                LDA #$20
                STA ,X

UFB_ADV         LDA FBOMBROW
                CMPA #14
                LBHS UFB_ON_ROW14
                INCA
                STA FBOMBROW
                CMPA #14
                LBEQ UFB_HIT_ROW14

                LDB FBOMBCOL
                JSR CHECK_BARRIER_HIT
                BCS UFB_BARRIER_HIT

                LDB FBOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #$20
                LBNE UFB_BLOCKED
                LDA #BULLETCH
                STA ,X
UFB_DONE        RTS

UFB_BARRIER_HIT
                CLR FBOMB_ACTIVE
                RTS

UFB_ON_ROW14
                CLR FBOMB_ACTIVE
                RTS

UFB_HIT_ROW14
                LDA FBOMBCOL
                CMPA PCOL
                LBEQ UFB_SHIP_HIT
                LDB PCOL
                INCB
                CMPB FBOMBCOL
                LBEQ UFB_SHIP_HIT
                TST PHALF
                LBEQ UFB_DRAW_MISS
                LDB PCOL
                ADDB #2
                CMPB FBOMBCOL
                LBEQ UFB_SHIP_HIT

UFB_DRAW_MISS   LDA FBOMBROW
                LDB FBOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #$20
                LBNE UFB_BLOCKED
                LDA #BULLETCH
                STA ,X
                RTS

UFB_BLOCKED     CLR FBOMB_ACTIVE
                RTS

UFB_SHIP_HIT    CLR FBOMB_ACTIVE
                JSR PLAYERHIT
                RTS

;==========================================================
PLAYERHIT
                JSR ANIMATE_SHIP_EXPLOSION
                DEC LIVES
                JSR SHOWLIVES
                LDA LIVES
                LBEQ GAMEOVER
                CLR PHALF
                CLR PMOVETMR
                JSR DRAWPLAYER
                RTS

RANDOM
                LDA RND
                LDB #137
                MUL
                ADDB #17
                STB RND
                TFR B,A
                LSRA
                LSRA
                LSRA
                RTS

;==========================================================
ADDSCORE
                LDX #SCORE+2
ASLOOP          INC ,X
                LDA ,X
                CMPA #$3A
                LBNE ASDONE
                LDA #$30
                STA ,X
                LEAX -1,X
                CMPX #SCORE
                LBHS ASLOOP
ASDONE          JSR SHOWSCORE
                RTS

SHOWSCORE
                LDX #SCREEN
                LDY #SCORETXT
                JSR PRINT
                LDY #SCORE
                LDB #4
SS1             LDA ,Y+
                STA ,X+
                DECB
                LBNE SS1
                RTS

SHOWLIVES
                LDX #SCREEN+24
                LDY #LIVESTXT
                JSR PRINT
                LDA LIVES
                ADDA #$30
                STA ,X
                RTS

;==========================================================
GAMEOVER
                LDX #SCREEN+6*32+11
                LDY #GOTEXT
                JSR PRINT
                LDX #SCREEN+8*32+7
                LDY #PLAYTEXT
                JSR PRINT

GO2             JSR READYN
                LDA KEYS
                BITA #1
                LBNE GOYES
                BITA #2
                LBEQ GO2
                LDA #$00
                STA $E602
                LDX $FFFE
                JMP ,X
GOYES           JMP INITGAME

READYN
                CLRB
                LDA #$F7
                STA $E600
                LDA #$02
                STA $E602
                LDA $E602
                ANDA #$80
                BNE RY1
                ORB #1
RY1             LDA #$DF
                STA $E600
                LDA #$02
                STA $E602
                LDA $E602
                ANDA #$80
                BNE RY2
                ORB #2
RY2             STB KEYS
                RTS

;==========================================================
LOADPCG
                LDY #PCGDATA
LP1             LDA ,Y+
                LBEQ LPEND
                STA SCREEN
                LDA ,Y+
                STA TMPCH
                STY GLYPHPTR
                CLR TMPR
LP2             LDA TMPR
                COMA
                STA $E600
                LDA TMPCH
                LBNE LPDBL
                LDA TMPR
                SUBA #4
                CMPA #8
                LBHS LPZERO
                LBRA LPGET
LPDBL           LDA TMPR
                LSRA
LPGET           LDX GLYPHPTR
                LDA A,X
                LBRA LPPUT
LPZERO          CLRA
LPPUT           STA $E200
                INC TMPR
                LDA TMPR
                CMPA #16
                LBNE LP2
                LDY GLYPHPTR
                LEAY 8,Y
                LBRA LP1
LPEND           LDA #$FF
                STA $E600
                RTS

DELAY
                LDY #FRAMEDELAY
WAIT            LEAY -1,Y
                LBNE WAIT
                RTS

PRINT           LDA ,Y+
                LBEQ PRINTDONE
                STA ,X+
                LBRA PRINT
PRINTDONE       RTS

;==========================================================
;----- Variables -----
SAVEDS          FDB 0
PCOL            FCB 14
PHALF           FCB 0
PMOVETMR        FCB 0
KEYS            FCB 0
RND             FCB 77

BULLET_ACTIVE   FCB 0
BGLYPH          FCB 0
BDIV            FCB 3
BROW            FCB 0
BCOL            FCB 0

BOMB_ACTIVE     FCB 0
BOMBROW         FCB 0
BOMBCOL         FCB 0
BOMBTIMER       FCB 5
BOMBDIV         FCB 2

FBOMB_ACTIVE    FCB 0
FBOMBROW        FCB 0
FBOMBCOL        FCB 0
FBOMBDIV        FCB 2

EXP0_TMR        FCB 0
EXP0_ROW        FCB 0
EXP0_COL        FCB 0
EXP1_TMR        FCB 0
EXP1_ROW        FCB 0
EXP1_COL        FCB 0

UFO_ACTIVE      FCB 0
UFO_COL         FCB 0
UFO_HALF        FCB 0
UFO_FRAME       FCB 0
UFO_DIR         FCB 1
UFO_SPEED       FCB 0
UFO_TIMER       FCB 255

BAR_COLS_TAB    FCB 3,14,25
BARRIER_HP      RMB BAR_CELLS
BAR_TMP_R       FCB 0
BAR_TMP_B       FCB 0
BAR_TMP_C       FCB 0

ETOP            FCB 3
EFRAME          FCB 0
GLYPHPTR        FDB 0
ELEFT           FCB 0
EDIR            FCB 1
ETIMER          FCB 10
ESPEEDV         FCB 0
ENEMYCOUNT      FCB 24
LIVES           FCB 3

MINC            FCB 0
MAXC            FCB 0
TMPR            FCB 0
TMPC            FCB 0
TMPCH           FCB 0

SCORE           FCC "0000"
ALIVE           RMB 24

SCORETXT        FCC "SCORE "
                FCB 0
LIVESTXT        FCC "LIVES "
                FCB 0
GOTEXT          FCC "GAME OVER"
                FCB 0
PLAYTEXT        FCC "PLAY AGAIN? (Y/N)"
                FCB 0

;==========================================================
PCGDATA
                ; Ships
                FCB $01,1,$00,$00,$01,$07,$1F,$3F,$7F,$7F
                FCB $02,1,$00,$00,$80,$E0,$F8,$FC,$FE,$FE
                FCB $03,1,$00,$00,$00,$00,$01,$03,$07,$07
                FCB $04,1,$00,$00,$18,$7E,$FF,$FF,$FF,$FF
                FCB $05,1,$00,$00,$00,$00,$80,$C0,$E0,$E0
                ; Explosions
                FCB $06,1,$00,$44,$22,$10,$80,$10,$22,$44
                FCB $07,1,$00,$22,$44,$08,$01,$08,$44,$22
                FCB $08,1,$24,$08,$5A,$3C,$FF,$7E,$5A,$24
                FCB $09,1,$24,$10,$5A,$3C,$FF,$7E,$5A,$24
                FCB $0A,1,$81,$24,$00,$3C,$66,$42,$99,$24
                FCB $0B,1,$81,$24,$00,$3C,$66,$42,$99,$24
                ; Barriers (2-hit erosion)
                FCB $0C,1,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
                FCB $0D,1,$AA,$55,$AA,$55,$AA,$55,$AA,$55
                ; Aliens
                FCB $10,1,$01,$03,$07,$0D,$0F,$02,$05,$0A
                FCB $11,1,$80,$C0,$E0,$B0,$F0,$40,$A0,$50
                FCB $12,1,$01,$03,$07,$0D,$0F,$05,$08,$04
                FCB $13,1,$80,$C0,$E0,$B0,$F0,$A0,$10,$20
                FCB $14,1,$08,$04,$0F,$1B,$3F,$2F,$28,$06
                FCB $15,1,$20,$40,$E0,$B0,$F8,$E8,$28,$C0
                FCB $16,1,$08,$24,$2F,$3B,$3F,$1F,$08,$10
                FCB $17,1,$20,$48,$E8,$B8,$F8,$F0,$20,$10
                FCB $18,1,$03,$1F,$3F,$39,$3F,$06,$0D,$30
                FCB $19,1,$C0,$F8,$FC,$9C,$FC,$60,$B0,$0C
                FCB $1A,1,$03,$1F,$3F,$39,$3F,$0E,$19,$0C
                FCB $1B,1,$C0,$F8,$FC,$9C,$FC,$70,$98,$30
                ; Player bullet
                FCB $1C,1,$00,$00,$80,$80,$80,$80,$00,$00
                ; Slow bomb
                FCB $1D,1,$10,$08,$10,$08,$10,$08,$10,$08
                ; Player bullet half-step
                FCB $1F,1,$00,$00,$08,$08,$08,$08,$00,$00
                ; Blank space character
                FCB $20,0,$00,$00,$00,$00,$00,$00,$00,$00
                ; Font
                FCB $30,0,$38,$44,$4C,$54,$64,$44,$38,$00
                FCB $31,0,$10,$30,$10,$10,$10,$10,$38,$00
                FCB $32,0,$38,$44,$04,$08,$10,$20,$7C,$00
                FCB $33,0,$38,$44,$04,$18,$04,$44,$38,$00
                FCB $34,0,$08,$18,$28,$48,$7C,$08,$08,$00
                FCB $35,0,$7C,$40,$78,$04,$04,$44,$38,$00
                FCB $36,0,$18,$20,$40,$78,$44,$44,$38,$00
                FCB $37,0,$7C,$04,$08,$10,$20,$20,$20,$00
                FCB $38,0,$38,$44,$44,$38,$44,$44,$38,$00
                FCB $39,0,$38,$44,$44,$3C,$04,$08,$30,$00
                FCB $41,0,$38,$44,$44,$7C,$44,$44,$44,$00
                FCB $43,0,$38,$44,$40,$40,$40,$44,$38,$00
                FCB $45,0,$7C,$40,$40,$78,$40,$40,$7C,$00
                FCB $47,0,$38,$44,$40,$5C,$44,$44,$38,$00
                FCB $49,0,$38,$10,$10,$10,$10,$10,$38,$00
                FCB $4C,0,$40,$40,$40,$40,$40,$40,$7C,$00
                FCB $4D,0,$44,$6C,$54,$54,$44,$44,$44,$00
                FCB $4E,0,$44,$64,$54,$4C,$44,$44,$44,$00
                FCB $4F,0,$38,$44,$44,$44,$44,$44,$38,$00
                FCB $50,0,$78,$44,$44,$78,$40,$40,$40,$00
                FCB $52,0,$78,$44,$44,$78,$50,$48,$44,$00
                FCB $53,0,$3C,$40,$40,$38,$04,$04,$78,$00
                FCB $56,0,$44,$44,$44,$44,$44,$28,$10,$00
                FCB $59,0,$44,$44,$28,$10,$10,$10,$10,$00
                FCB $28,0,$08,$10,$20,$20,$20,$10,$08,$00
                FCB $29,0,$20,$10,$08,$08,$08,$10,$20,$00
                FCB $2F,0,$04,$04,$08,$10,$20,$40,$40,$00
                FCB $3F,0,$38,$44,$04,$08,$10,$00,$10,$00

		 ; UFO Frame 0 (Aligned)
                FCB $60,1,$00,$1F,$3F,$7F,$7F,$7F,$3F,$1F
                FCB $61,1,$00,$F8,$FC,$FE,$FE,$FE,$FC,$F8
                ; UFO Frame 0 (Half-shifted)
                FCB $62,1,$00,$01,$03,$07,$07,$07,$03,$01
                FCB $63,1,$00,$FF,$FF,$FF,$FF,$FF,$FF,$FF
                FCB $64,1,$00,$80,$C0,$E0,$E0,$E0,$C0,$80
                ; UFO Frame 1 (Aligned)
                FCB $65,1,$00,$1F,$3F,$7F,$7F,$7F,$3F,$1F
                FCB $66,1,$00,$F8,$FC,$FE,$FE,$FE,$FC,$F8
                ; UFO Frame 1 (Half-shifted)
                FCB $67,1,$00,$01,$03,$07,$07,$07,$03,$01
                FCB $68,1,$00,$FF,$FF,$FF,$FF,$FF,$FF,$FF
                FCB $69,1,$00,$80,$C0,$E0,$E0,$E0,$C0,$80
                FCB 0

                END START