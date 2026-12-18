; Space Invaders for the Aamber Pegasus - stage 32
; A / S = move left / right      SPACE or M = fire
;
; Changes vs stage 31:
;   - Four destructible barriers (24x16 pixels each) that erode pixel by pixel.
;   - PCGDATA (read once at start-up) may spill past $BDFF into video RAM;
;     LOADPCG uses the LAST screen cell ($BFFF) as its scratch cell.
; Changes vs stage 30:
;   - Fixed right-to-left UFO motion (underflow bug).
;   - Smoothed UFO animation.
;   - Snappier player ship movement (PMOVEDELAY = 0) and slightly slower invader bullet (FBOMBDIV_MAX = 3).
;   - Faster player bullet (BDIV_MAX = 2).
;   - Updated player ship ($01..$05) and UFO ($60..$69) PCG graphics.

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

; Barriers: each barrier cell has its own glyph (BARRBASE codes + cell); its 8 pixel
; rows live in a shadow copy in free RAM below the program so they can be eroded.
BARR_ROW        EQU 11             ; top screen row of the barriers (rows 11-12)
SHADOW          EQU $AF00          ; 24 glyphs x 8 rows (free RAM, not in the binary)
BH_CELL         EQU $AFC0          ; scratch variables (2 bytes)
BH_DIR          EQU $AFC2
BH_ROW          EQU $AFC3
BH_CNT          EQU $AFC4
BD_CODE         EQU $AFC5
BD_IDX          EQU $AFC6
BD_T            EQU $AFC7
BD_CELL         EQU $AFC8          ; (2 bytes)

PMOVEDELAY      EQU 0
BDIV_MAX        EQU 2
FBOMBDIV_MAX    EQU 3
BOMBSTEP        EQU 2
EXP_DUR         EQU 5
FRAMEDELAY      EQU $1500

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
                BNE CLEARALL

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
                BRA M2

MCHKKEYS        LDA KEYS
                BITA #1
                BEQ M1
                JSR MOVELEFT
                LDA #PMOVEDELAY
                STA PMOVETMR
                BRA M2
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
                BNE M4
                JSR SETTIMER
                JSR ENEMYSTEP

M4              JSR UPDATEBULLET
                JSR UPDATEBOMB
                JSR UPDATEFBOMB
                JSR UPDATEEXPLOSIONS
                JSR UPDATEUFO

                LDA ENEMYCOUNT
                BNE M5
                JSR NEXTWAVE

M5              JSR DELAY
                LBRA MAIN

;==========================================================
INITWAVE
                LDX #SCREEN+32
                LDA #$20
CLRLOOP         STA ,X+
                CMPX #$C000
                BNE CLRLOOP

                LDX #ALIVE
                LDA #1
                LDB #24
SETALIVE        STA ,X+
                DECB
                BNE SETALIVE

                LDA #24
                STA ENEMYCOUNT
                CLR ELEFT
                CLR EFRAME
                LDA #2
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
                JSR DRAWBARRIERS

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
                BRA ST2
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
CLEAREXPLOSIONS
                CLR EXP0_TMR
                CLR EXP1_TMR
                RTS

SPAWN_ALIEN_EXP
                PSHS A,B,X
                LDB EXP0_TMR
                BEQ SAE_SLOT0
                LDB EXP1_TMR
                BNE SAE_DONE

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
                BRA SAE_DONE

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
                BEQ UE_CHK1
                DECA
                STA EXP0_TMR
                BNE UE_CHK1
                LDA EXP0_ROW
                LDB EXP0_COL
                JSR SCRADDR
                LDA #$20
                STA ,X
                STA 1,X

UE_CHK1         LDA EXP1_TMR
                BEQ UE_DONE
                DECA
                STA EXP1_TMR
                BNE UE_DONE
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
                BNE ASE_LOOP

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
                BNE DP_HALF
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
                BEQ ML_FULLSTEP
                CLR PHALF
                JSR DRAWPLAYER
                RTS
ML_FULLSTEP
                LDA PCOL
                BEQ MLDONE
                DEC PCOL
                LDA #1
                STA PHALF
                JSR DRAWPLAYER
MLDONE          RTS

MOVERIGHT
                LDA PHALF
                BNE MR_FULLSTEP
                LDA PCOL
                CMPA #29
                BHI MRDONE
                LDA #1
                STA PHALF
                JSR DRAWPLAYER
                RTS
MR_FULLSTEP
                LDA PCOL
                CMPA #29
                BHS MRDONE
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
                BNE FBDONE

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
                BLO UB0
                CMPA #UFO_F1_R1+1
                BHS UB0
                JMP UFO_HIT

UB0             CMPA #ALIEN0
                BLO UB1
                CMPA #ALIENEND
                LBLO UBHIT
UB1             CMPA BGLYPH
                BNE UBMOVE
                LDA #$20
                STA ,X

UBMOVE          LDA BROW
                DECA
                BEQ UBREMOVE
                STA BROW
                LDB BCOL
                JSR SCRADDR
                LDA ,X

                ; Check for UFO hit on new position
                CMPA #UFO_L0
                BLO UB2
                CMPA #UFO_F1_R1+1
                BHS UB2
                JMP UFO_HIT

UB2             CMPA #ALIEN0
                BLO UB3
                CMPA #ALIENEND
                BLO UBHIT
UB3             LDB #0                 ; shot arrives from below
                JSR BARRHIT            ; B: 0 = not a barrier, 1 = eroded, 2 = lane open
                TSTB
                BEQ UB4               ; not a barrier: draw the bullet
                CMPB #1
                BNE UBDONE            ; lane already open: shot passes through
                CLR BULLET_ACTIVE      ; barrier eroded, shot used up
                RTS
UB4             LDA BGLYPH
                STA ,X
UBDONE          RTS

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
                BMI KMISS
                LSRA
                CMPA #8
                BHS KMISS
                STA TMPC

                LDA TMPR
                ASLA
                ASLA
                ASLA
                ADDA TMPC
                LDX #ALIVE
                LEAX A,X
                TST ,X
                BEQ KMISS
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
                BNE KS1
KMISS           RTS

;==========================================================
ENEMYSTEP
                CLRA
                JSR DRAWE
                JSR FINDCOLS

                LDA EDIR
                BMI ESLEFT

                LDA MAXC
                ASLA
                ADDA ELEFT
                CMPA #30
                BHS ESEDGE
                BRA ESMOVE

ESLEFT          LDA MINC
                ASLA
                ADDA ELEFT
                BEQ ESEDGE

ESMOVE          LDA ELEFT
                ADDA EDIR
                STA ELEFT
                BRA ESDRAW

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
                BNE LRFOUND
                DECB
                BNE LR2
                DEC TMPR
                BPL LR1
                BRA ESDONE

LRFOUND         LDA TMPR
                ASLA
                ADDA ETOP
                CMPA #14
                BLO ESDONE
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
                BNE FCALIVE
                TST 8,X
                BNE FCALIVE
                TST 16,X
                BEQ FCNEXT
FCALIVE         LDA TMPC
                STA MAXC
                LDB MINC
                CMPB #8
                BNE FCNEXT
                STA MINC
FCNEXT          INC TMPC
                LDA TMPC
                CMPA #8
                BNE FC1
                LDA MINC
                CMPA #8
                BNE FCEND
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
                BEQ DRNEXT
                LDA TMPR
                ASLA
                ADDA ETOP
                LDB TMPC
                ASLB
                ADDB ELEFT
                JSR SCRADDR
                LDA TMPCH
                BEQ DRERASE
                LDA TMPR
                ASLA
                ASLA
                ADDA #ALIEN0
                ADDA EFRAME
                STA ,X
                INCA
                STA 1,X
                BRA DRNEXT
DRERASE         LDA #$20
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
                BMI UFO_STEP_COL   ; moving left: column already moved on the 0->1 step
                BRA UFO_MOVECOL    ; moving right: column moves on the 1->0 step

UFO_NEWHALF1
                ; New half = 1 (shifted +4px)
                LDA UFO_DIR
                BPL UFO_STEP_COL   ; moving right: column does not move yet

UFO_MOVECOL
                ; Moving right: (c,0) -> (c,1) -> (c+1,0)
                ; Moving left:  (c,0) -> (c-1,1) -> (c-1,0)   (steady 4px steps both ways)
                LDA UFO_COL
                ADDA UFO_DIR
                STA UFO_COL

                ; Check bounds: 0 to 28 (a column of $FF = off the left edge)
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
                BNE UB_SLOWPATH
                LDA FBOMB_ACTIVE
                BNE UB_SLOWPATH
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
                BNE FOUNDB
                DEC TMPR
                BPL FINDB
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
                BNE UBB_ADV
                LDA #$20
                STA ,X

UBB_ADV         LDA BOMBROW
                CMPA #14
                BHS UBB_ON_ROW14
                INCA
                STA BOMBROW
                CMPA #14
                BEQ UBB_HIT_ROW14

                LDB BOMBCOL
                JSR SCRADDR
                LDA ,X
                LDB #1                 ; bomb arrives from above
                JSR BARRHIT            ; B: 0 = not a barrier (A, X unchanged), 1 = eroded, 2 = open
                TSTB
                BEQ UBB_NB
                CMPB #1
                LBEQ UB_BLOCKED        ; barrier eroded, bomb used up
                RTS                    ; lane open: bomb falls through unseen
UBB_NB          CMPA #$20
                LBNE UB_BLOCKED
                LDA #BOMBCH
                STA ,X
UBBX            RTS

UBB_ON_ROW14
                CLR BOMB_ACTIVE
                JSR SETBOMBTIMER
                RTS

UBB_HIT_ROW14
                LDA BOMBCOL
                CMPA PCOL
                BEQ UBB_SHIP_HIT
                LDB PCOL
                INCB
                CMPB BOMBCOL
                BEQ UBB_SHIP_HIT
                TST PHALF
                BEQ UBB_DRAW_MISS
                LDB PCOL
                ADDB #2
                CMPB BOMBCOL
                BEQ UBB_SHIP_HIT

UBB_DRAW_MISS   LDA BOMBROW
                LDB BOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #$20
                BNE UB_BLOCKED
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
                BNE FOUNDF
                DEC TMPR
                BPL FINDF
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
                BNE UFB_ADV
                LDA #$20
                STA ,X

UFB_ADV         LDA FBOMBROW
                CMPA #14
                BHS UFB_ON_ROW14
                INCA
                STA FBOMBROW
                CMPA #14
                BEQ UFB_HIT_ROW14

                LDB FBOMBCOL
                JSR SCRADDR
                LDA ,X
                LDB #1                 ; bomb arrives from above
                JSR BARRHIT
                TSTB
                BEQ UFB_NB
                CMPB #1
                LBEQ UFB_BLOCKED       ; barrier eroded, bomb used up
                RTS                    ; lane open: bomb falls through unseen
UFB_NB          CMPA #$20
                BNE UFB_BLOCKED
                LDA #BULLETCH
                STA ,X
UFB_DONE        RTS

UFB_ON_ROW14
                CLR FBOMB_ACTIVE
                RTS

UFB_HIT_ROW14
                LDA FBOMBCOL
                CMPA PCOL
                BEQ UFB_SHIP_HIT
                LDB PCOL
                INCB
                CMPB FBOMBCOL
                BEQ UFB_SHIP_HIT
                TST PHALF
                BEQ UFB_DRAW_MISS
                LDB PCOL
                ADDB #2
                CMPB FBOMBCOL
                BEQ UFB_SHIP_HIT

UFB_DRAW_MISS   LDA FBOMBROW
                LDB FBOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #$20
                BNE UFB_BLOCKED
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
                BNE ASDONE
                LDA #$30
                STA ,X
                LEAX -1,X
                CMPX #SCORE
                BHS ASLOOP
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
                BNE SS1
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
                BNE GOYES
                BITA #2
                BEQ GO2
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
;----- Barriers -----
; 4 barriers, each 3 x 2 characters (24 x 16 pixels, drawn from BARRTPL).
; Every cell has its own glyph whose 8 rows are kept in a shadow copy at
; SHADOW + n*8. A hit edits those rows and re-uploads the glyph to the PCG.
; Glyph codes: barriers 1-3 use $6A-$7B, barrier 4 uses $5A-$5F (codes must
; stay below $80, which is the inverse-video bit).

; A = screen character  ->  B = barrier glyph number 0-23, or $FF if it is not
; a barrier glyph. A and X are preserved.
BARRIDX
                CMPA #$5A
                BLO BI_NO
                CMPA #$60
                BLO BI_LOW
                CMPA #$6A
                BLO BI_NO              ; $60-$69 is the UFO
                CMPA #$7C
                BHS BI_NO
                TFR A,B
                SUBB #$6A              ; $6A-$7B -> glyphs 0-17
                RTS
BI_LOW          TFR A,B
                SUBB #$48              ; $5A-$5F -> glyphs 18-23
                RTS
BI_NO           LDB #$FF
                RTS

; Upload the 8 shadow rows at Y to the glyph of the screen cell at X
PCGUPLOAD
                CLRB                   ; scanline 0-15
PU1             TFR B,A
                COMA
                STA $E600              ; port A low nibble = NOT scanline
                TFR B,A
                LSRA                   ; row = scanline / 2
                LDA A,Y
                STA $2400,X            ; $E200 + (cell - $BE00)
                INCB
                CMPB #16
                BNE PU1
                LDA #$FF
                STA $E600
                RTS

; A = screen character, X = its screen cell, B = 0 shot from below / 1 from above
; Returns B = 0 if the character is not a barrier (A and X untouched),
;         B = 1 if it hit pixels (and eroded them),
;         B = 2 if the cell's centre lane (pixel columns 3-4, where every shot
;               travels) is already open, so the shot passes through.
BARRHIT
                STB BH_DIR
                JSR BARRIDX            ; B = glyph number or $FF
                CMPB #$FF
                BNE BH_YES
                CLRB
                RTS

BH_YES          STX BH_CELL
                LDA #8
                MUL                    ; D = glyph number * 8
                ADDD #SHADOW
                TFR D,Y                ; Y = this glyph's shadow rows
                LDB BH_DIR
                BNE BH_DOWN
                LDB #7                 ; from below: lowest pixel in the lane first
BH_UP           LDA B,Y
                BITA #$18
                BNE BH_FOUND
                DECB
                BPL BH_UP
                BRA BH_MISS
BH_DOWN         CLRB                   ; from above: highest pixel first
BH_DN1          LDA B,Y
                BITA #$18
                BNE BH_FOUND
                INCB
                CMPB #8
                BLO BH_DN1
BH_MISS         LDB #2
                RTS

BH_FOUND        STB BH_ROW             ; impact row
                JSR RANDOM             ; A = 0-31
                ANDA #3
                LDB #3
                MUL                    ; B = crater shape * 3
                LDX #BITES
                ABX
                LDA #3
                STA BH_CNT             ; a crater is 3 rows deep
BH_LP           LDB BH_ROW
                LDA ,X+
                COMA                   ; ~crater mask
                ANDA B,Y
                STA B,Y                ; knock those pixels out
                LDA BH_DIR
                BNE BH_INC
                DEC BH_ROW             ; bullets bite upward ...
                BRA BH_CHK
BH_INC          INC BH_ROW             ; ... bombs bite downward
BH_CHK          LDA BH_ROW
                CMPA #8
                BHS BH_END             ; off the cell (also catches -1)
                DEC BH_CNT
                BNE BH_LP
BH_END          LDX BH_CELL
                JSR PCGUPLOAD
                LDB #1
                RTS

; Draw all barriers (fresh glyphs) - called at the start of every wave
DRAWBARRIERS
                CLR BD_IDX
DBLOOP          LDX #BARRCOLS
                LDB BD_IDX
                LDB B,X                ; left column of this barrier, 0 = end
                LBEQ DBDONE
                LDA #BARR_ROW
                JSR SCRADDR            ; X = top-left cell of this barrier
                STX BD_CELL
                LDX #BARRBASE
                LDB BD_IDX
                LDA B,X                ; first glyph code of this barrier
                STA BD_CODE
                CLR BD_T
DBCELL          LDX #BARROFS
                LDB BD_T
                LDB B,X                ; cell offset: 0,1,2,32,33,34
                LDX BD_CELL
                ABX                    ; X = this cell's screen address
                LDA BD_CODE
                STA ,X                 ; glyph code on the screen
                JSR BARRIDX            ; B = glyph number
                LDA #8
                MUL
                ADDD #SHADOW
                TFR D,Y                ; Y = shadow rows for this glyph
                LDA #8
                LDB BD_T
                MUL                    ; B = template offset
                LDU #BARRTPL
                LEAU B,U
                LDB #8
DBCOPY          LDA ,U+
                STA ,Y+
                DECB
                BNE DBCOPY
                LEAY -8,Y
                JSR PCGUPLOAD          ; X = cell, Y = shadow rows
                INC BD_CODE
                INC BD_T
                LDA BD_T
                CMPA #6
                BNE DBCELL
                INC BD_IDX
                LBRA DBLOOP
DBDONE          RTS

BARRCOLS        FCB 4,11,18,25,0       ; left screen column of each barrier
BARRBASE        FCB $6A,$70,$76,$5A    ; first glyph code of each barrier
BARROFS         FCB 0,1,2,32,33,34     ; cell offsets: top L/M/R, bottom L/M/R
BITES           FCB $3C,$7E,$3C        ; four crater shapes, 3 rows each
                FCB $18,$3C,$7E
                FCB $7E,$3C,$18
                FCB $3C,$18,$7E
; Barrier artwork (24 x 16 pixels), 8 rows per cell
BARRTPL         FCB $0F,$1F,$3F,$7F,$FF,$FF,$FF,$FF   ; top-left
                FCB $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF   ; top-middle
                FCB $F0,$F8,$FC,$FE,$FF,$FF,$FF,$FF   ; top-right
                FCB $FF,$FF,$FF,$FF,$FF,$FE,$FC,$FC   ; bottom-left
                FCB $FF,$FF,$FF,$FF,$00,$00,$00,$00   ; bottom-middle (arch)
                FCB $FF,$FF,$FF,$FF,$FF,$7F,$3F,$3F   ; bottom-right

;==========================================================
LOADPCG
                LDY #PCGDATA
LP1             LDA ,Y+
                LBEQ LPEND
                STA $BFFF          ; scratch cell = last screen cell
                LDA ,Y+
                STA TMPCH
                STY GLYPHPTR
                CLR TMPR
LP2             LDA TMPR
                COMA
                STA $E600
                LDA TMPCH
                BNE LPDBL
                LDA TMPR
                SUBA #4
                CMPA #8
                BHS LPZERO
                BRA LPGET
LPDBL           LDA TMPR
                LSRA
LPGET           LDX GLYPHPTR
                LDA A,X
                BRA LPPUT
LPZERO          CLRA
LPPUT           STA $E3FF          ; $E200 + ($BFFF - $BE00)
                INC TMPR
                LDA TMPR
                CMPA #16
                BNE LP2
                LDY GLYPHPTR
                LEAY 8,Y
                LBRA LP1
LPEND           LDA #$FF
                STA $E600
                RTS

DELAY
                LDY #FRAMEDELAY
WAIT            LEAY -1,Y
                BNE WAIT
                RTS

PRINT           LDA ,Y+
                BEQ PRINTDONE
                STA ,X+
                BRA PRINT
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
                FCB $01,1,$00,$01,$03,$03,$7F,$FF,$FF,$FF
                FCB $02,1,$00,$00,$80,$80,$FC,$FE,$FE,$FE
                FCB $03,1,$00,$00,$00,$00,$07,$0F,$0F,$0F
                FCB $04,1,$00,$10,$38,$38,$FF,$FF,$FF,$FF
                FCB $05,1,$00,$00,$00,$00,$C0,$E0,$E0,$E0
                ; Explosions
                FCB $06,1,$00,$44,$22,$10,$80,$10,$22,$44
                FCB $07,1,$00,$22,$44,$08,$01,$08,$44,$22
                ; Player explosion - Frame 1 (first screenshot)
                FCB $08,1,$02,$00,$02,$12,$01,$45,$1F,$3F
                FCB $09,1,$00,$10,$A0,$00,$B0,$A8,$E4,$F5

                ; Player explosion - Frame 2 (second screenshot)
                FCB $0A,1,$10,$82,$10,$02,$4B,$21,$1F,$37
                FCB $0B,1,$04,$19,$C0,$02,$31,$C4,$F0,$F2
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
                FCB $60,1,$00,$07,$1F,$3F,$6D,$FF,$39,$10
                FCB $61,1,$00,$E0,$F8,$FC,$AE,$FF,$9C,$08
                ; UFO Frame 0 (Half-shifted)
                FCB $62,1,$00,$00,$01,$03,$06,$0F,$03,$01
                FCB $63,1,$00,$7E,$FF,$FF,$DB,$FF,$99,$00
                FCB $64,1,$00,$00,$80,$C0,$60,$F0,$C0,$80
                ; UFO Frame 1 (Aligned)
                FCB $65,1,$00,$07,$1F,$3F,$6D,$FF,$39,$10
                FCB $66,1,$00,$E0,$F8,$FC,$AE,$FF,$9C,$08
                ; UFO Frame 1 (Half-shifted)
                FCB $67,1,$00,$00,$01,$03,$06,$0F,$03,$01
                FCB $68,1,$00,$7E,$FF,$FF,$DB,$FF,$99,$00
                FCB $69,1,$00,$00,$80,$C0,$60,$F0,$C0,$80
                FCB 0

                END START