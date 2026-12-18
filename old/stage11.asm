; Space Invaders for the Aamber Pegasus - stage 6 (Fixed Bomb Collision)
; A / S = move left / right      SPACE or M = fire
;
; Screen is 32 x 16 characters at $BE00-$BFFF
;   row 0      score and lives
;   rows 2-6   alien formation (3 rows x 8 aliens)
;   row 14     player (row 15 is left unused)

                ORG $B000

SCREEN          EQU $BE00
BOTTOMROW       EQU $BFC0          ; start of row 14 (the player's line)
SHIP_L0         EQU $01            ; aligned ship left half (0px shift)
SHIP_R0         EQU $02            ; aligned ship right half (0px shift)
SHIP_L1         EQU $03            ; half-step left cell (+4px shift)
SHIP_M1         EQU $04            ; half-step middle cell (+4px shift)
SHIP_R1         EQU $05            ; half-step right cell (+4px shift)

EXP_A_L         EQU $06            ; alien explosion left cell
EXP_A_R         EQU $07            ; alien explosion right cell
SHIP_EXP1_L     EQU $08            ; ship explosion frame 1 left
SHIP_EXP1_R     EQU $09            ; ship explosion frame 1 right
SHIP_EXP2_L     EQU $0A            ; ship explosion frame 2 left
SHIP_EXP2_R     EQU $0B            ; ship explosion frame 2 right

BULLETCH        EQU $1C            ; user-defined graphics (see PCGDATA)
BOMBCH          EQU $1D
ALIEN0          EQU $10            ; first alien character
ALIENEND        EQU $1C            ; one past the last alien character
PMOVEDELAY      EQU 2              ; frames between half-character steps
BDIV_MAX        EQU 4              ; frames per player bullet step (slower)
EXP_DUR         EQU 5              ; frames each alien explosion stays visible

;==========================================================
START
                STS SAVEDS         ; remember stack so restart is clean

                ; Initialise system PIA
                LDA #$00
                STA $E601
                STA $E603

                LDA #$FF
                STA $E600          ; Port A all outputs (keyboard rows)

                LDA #$0F
                STA $E602          ; Port B low 4 bits output, high 4 bits input

                LDA #$04
                STA $E601
                STA $E603

                LDA #$02
                STA $E602

                JSR LOADPCG        ; define the graphics and switch PCG mode on

                ; Clear whole screen once
                LDX #SCREEN
                LDA #$20
CLEARALL        STA ,X+
                CMPX #$C000
                BNE CLEARALL

;----- New game -----
INITGAME
                LDS SAVEDS

                LDA #$30
                STA SCORE
                STA SCORE+1
                STA SCORE+2
                STA SCORE+3

                LDA #3
                STA LIVES
                CLR ESPEEDV        ; wave speed-up (0 on the first wave)

                JSR INITWAVE

;==========================================================
;----- Main loop -----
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
                JSR SETTIMER       ; fewer aliens = shorter delay
                JSR ENEMYSTEP

M4              JSR UPDATEBULLET
                JSR UPDATEBOMB
                JSR UPDATEEXPLOSIONS

                LDA ENEMYCOUNT
                BNE M5
                JSR NEXTWAVE       ; all aliens dead

M5              JSR DELAY
                LBRA MAIN

;==========================================================
;----- Set up a wave (also used for the first one) -----
INITWAVE
                ; clear rows 1-15
                LDX #SCREEN+32
                LDA #$20
CLRLOOP         STA ,X+
                CMPX #$C000
                BNE CLRLOOP

                ; all 24 aliens alive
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
                JSR SETBOMBTIMER
                LDA #3
                STA BOMBDIV

                JSR CLEAREXPLOSIONS

                LDA #14            ; 2-wide ship starts around center
                STA PCOL
                CLR PHALF          ; 0 = aligned, 1 = +4px half-character offset
                CLR PMOVETMR
                JSR DRAWPLAYER

                JSR SHOWSCORE
                JSR SHOWLIVES

                LDA #1
                JSR DRAWE
                RTS

;----- Next wave: faster aliens -----
NEXTWAVE
                LDA ESPEEDV
                CMPA #4
                BHS NW1            ; speed-up is capped at 4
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

;----- Alien bomb firing interval (aggressive cadence) -----
; Base = 6, minus ENEMYCOUNT/8 (0..3) and ESPEEDV (0..4), min 2 frames
SETBOMBTIMER
                LDA #6
                LDB ENEMYCOUNT
                LSRB
                LSRB
                LSRB               ; ENEMYCOUNT / 8
                PSHS B
                SUBA ,S+
                SUBA ESPEEDV
                CMPA #2
                BHS SBT_OK
                LDA #2
SBT_OK          STA BOMBTIMER
                RTS

;==========================================================
;----- Alien & Ship Explosion Helpers -----
CLEAREXPLOSIONS
                CLR EXP0_TMR
                CLR EXP1_TMR
                RTS

; Spawn 2-wide alien explosion at A = row, B = left col
SPAWN_ALIEN_EXP
                PSHS A,B,X
                LDB EXP0_TMR
                BEQ SAE_SLOT0
                LDB EXP1_TMR
                BNE SAE_DONE

                ; Slot 1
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

; 2-frame player ship explosion animation on BOTTOMROW (row 14)
ANIMATE_SHIP_EXPLOSION
                PSHS A,B,X
                LDB #3             ; 3 alternating cycles
ASE_LOOP        PSHS B

                ; Frame 1
                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #SHIP_EXP1_L
                STA ,X
                LDA #SHIP_EXP1_R
                STA 1,X
                JSR DELAY
                JSR DELAY

                ; Frame 2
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

                ; Clear ship cells after blast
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
;----- Read keys: KEYS bit0 = left, bit1 = right, bit2 = fire -----
READKEYS
                CLRB

                LDA #$BF           ; A
                STA $E600
                LDA #$0A
                STA $E602
                LDA $E602
                ANDA #$20
                BNE RK1
                ORB #1
RK1
                LDA #$7F           ; S
                STA $E600
                LDA #$0A
                STA $E602
                LDA $E602
                ANDA #$20
                BNE RK2
                ORB #2
RK2
                LDA #$BF           ; SPACE
                STA $E600
                LDA #$02
                STA $E602
                LDA $E602
                ANDA #$10
                BNE RK3
                ORB #4
RK3
                LDA #$DF           ; M
                STA $E600
                LDA #$02
                STA $E602
                LDA $E602
                ANDA #$20
                BNE RK4
                ORB #4
RK4
                STB KEYS
                RTS

;==========================================================
;----- Screen address: A = row, B = column  ->  X = address -----
SCRADDR
                PSHS B
                LDB #32
                MUL                ; D = row * 32
                ADDD #SCREEN
                TFR D,X
                PULS B
                ABX                ; add column
                RTS

;==========================================================
;----- Player (2 characters wide + 0 or 4px half-step) -----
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
                STA 2,X            ; clear right spill cell when aligned
DP_DONE         RTS
DP_HALF
                LDA #SHIP_L1
                STA ,X
                LDA #SHIP_M1
                STA 1,X
                LDA #SHIP_R1
                STA 2,X
                RTS

; Stepping left:
;   If PHALF == 1 -> becomes PHALF == 0 at same PCOL
;   If PHALF == 0 -> if PCOL > 0, DEC PCOL, set PHALF = 1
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

; Stepping right:
;   If PHALF == 0 -> becomes PHALF == 1 at same PCOL (needs PCOL <= 29 so 2,X <= 31)
;   If PHALF == 1 -> if PCOL < 29, clear old ,X, INC PCOL, set PHALF = 0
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

                LDA #13            ; one line above the ship (ship is on row 14)
                STA BROW
                LDA PCOL
                INCA               ; fire from center cannon
                STA BCOL
                LDA #1
                STA BULLET_ACTIVE
                LDA #BDIV_MAX
                STA BDIV

                LDA BROW
                LDB BCOL
                JSR SCRADDR
                LDA #BULLETCH
                STA ,X
FBDONE          RTS

UPDATEBULLET
                LDA BULLET_ACTIVE
                BEQ UBDONE

                DEC BDIV
                BNE UBDONE
                LDA #BDIV_MAX
                STA BDIV

                LDA BROW
                LDB BCOL
                JSR SCRADDR
                LDA ,X
                CMPA #ALIEN0
                BLO UB0
                CMPA #ALIENEND
                BLO UBHIT
UB0             CMPA #BULLETCH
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
                CMPA #ALIEN0
                BLO UB1
                CMPA #ALIENEND
                BLO UBHIT
UB1             LDA #BULLETCH
                STA ,X
UBDONE          RTS

UBREMOVE        CLR BULLET_ACTIVE
                RTS

UBHIT           JSR KILLENEMY
                RTS

;----- Work out which alien is at (BROW,BCOL) and kill it -----
KILLENEMY
                LDA BROW
                SUBA ETOP
                BMI KMISS
                BITA #1
                BNE KMISS
                LSRA
                CMPA #3
                BHS KMISS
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
;----- Alien formation -----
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
                BNE DRCOL
                INC TMPR
                LDA TMPR
                CMPA #3
                BNE DRROW
                RTS

;==========================================================
;----- Alien bombs -----
UPDATEBOMB
                LDA BOMB_ACTIVE
                LBNE UBMOVEB

                ; no bomb in flight: count down to dropping one
                DEC BOMBTIMER
                LBNE UBBX
                JSR SETBOMBTIMER

                JSR RANDOM
                ANDA #7
                STA TMPC           ; random column 0-7

                LDA #2
                STA TMPR           ; look from the bottom row up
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
                STA BOMBTIMER      ; empty col: retry quickly
                RTS

FOUNDB          LDA TMPR
                ASLA
                ADDA ETOP
                INCA               ; one line below that alien
                STA BOMBROW
                LDA TMPC
                ASLA
                ADDA ELEFT
                STA BOMBCOL
                LDA #1
                STA BOMB_ACTIVE
                RTS

UBMOVEB
                DEC BOMBDIV        ; bombs fall slower than bullets
                BNE UBBX
                LDA #3
                STA BOMBDIV

                ; Erase previous bomb cell if it was a bomb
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
                BHS UBB_ON_ROW14   ; already on player row 14: clear it after one tick
                INCA
                STA BOMBROW
                CMPA #14
                BEQ UBB_HIT_ROW14  ; just stepped onto player row 14

                LDB BOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #$20
                BNE UB_BLOCKED
                LDA #BOMBCH
                STA ,X
UBBX            RTS

UBB_ON_ROW14    ; bomb sat on row 14 last step without hitting ship: clear it now
                CLR BOMB_ACTIVE
                JSR SETBOMBTIMER
                RTS

UBB_HIT_ROW14   ; bomb arrived on row 14: check ship hit; if missed, draw on row 14
                LDA BOMBCOL
                CMPA PCOL
                BEQ UBB_SHIP_HIT
                LDB PCOL
                INCB
                CMPA ,-S           ; compare with PCOL+1
                LEAS 1,S
                BEQ UBB_SHIP_HIT
                TST PHALF
                BEQ UBB_DRAW_MISS
                LDB PCOL
                ADDB #2
                CMPA ,-S           ; compare with PCOL+2 when half-stepped
                LEAS 1,S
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

;----- Player hit by a bomb -----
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

;----- Simple pseudo-random number: returns A -----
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
;----- Score and lives -----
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
;----- Game over -----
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
RY1
                LDA #$DF
                STA $E600
                LDA #$02
                STA $E602
                LDA $E602
                ANDA #$80
                BNE RY2
                ORB #2
RY2
                STB KEYS
                RTS

;==========================================================
;----- Load PCG -----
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
LPPUT           STA $E200
                INC TMPR
                LDA TMPR
                CMPA #16
                BNE LP2
                LDY GLYPHPTR
                LEAY 8,Y
                BRA LP1
LPEND           LDA #$FF
                STA $E600
                RTS

DELAY
                LDY #$2000
WAIT            LEAY -1,Y
                BNE WAIT
                RTS

PRINT           LDA ,Y+
                BEQ PRINTDONE
                STA ,X+
                BRA PRINT
PRINTDONE
                RTS

;==========================================================
;----- Variables -----
SAVEDS          FDB 0
PCOL            FCB 14
PHALF           FCB 0
PMOVETMR        FCB 0
KEYS            FCB 0
RND             FCB 77

BULLET_ACTIVE   FCB 0
BDIV            FCB 4
BROW            FCB 0
BCOL            FCB 0

BOMB_ACTIVE     FCB 0
BOMBROW         FCB 0
BOMBCOL         FCB 0
BOMBTIMER       FCB 6
BOMBDIV         FCB 3

EXP0_TMR        FCB 0
EXP0_ROW        FCB 0
EXP0_COL        FCB 0
EXP1_TMR        FCB 0
EXP1_ROW        FCB 0
EXP1_COL        FCB 0

ETOP            FCB 2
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
;----- PCGDATA -----
PCGDATA
                ; 0px shift (aligned)
                FCB $01,1,$00,$00,$01,$07,$1F,$3F,$7F,$7F   ; SHIP_L0
                FCB $02,1,$00,$00,$80,$E0,$F8,$FC,$FE,$FE   ; SHIP_R0
                ; +4px shift (exact 24-bit >> 4 across 3 cells)
                FCB $03,1,$00,$00,$00,$00,$01,$03,$07,$07   ; SHIP_L1
                FCB $04,1,$00,$00,$18,$7E,$FF,$FF,$FF,$FF   ; SHIP_M1
                FCB $05,1,$00,$00,$00,$00,$80,$C0,$E0,$E0   ; SHIP_R1
                ; Alien explosion burst (16x8 grid from graphic)
                FCB $06,1,$00,$44,$22,$10,$80,$10,$22,$44   ; EXP_A_L
                FCB $07,1,$00,$22,$44,$08,$01,$08,$44,$22   ; EXP_A_R
                ; Player ship explosion frames (placeholder - drop your 16x8 grids)
                FCB $08,1,$24,$08,$5A,$3C,$FF,$7E,$5A,$24   ; SHIP_EXP1_L
                FCB $09,1,$24,$10,$5A,$3C,$FF,$7E,$5A,$24   ; SHIP_EXP1_R
                FCB $0A,1,$81,$24,$00,$3C,$66,$42,$99,$24   ; SHIP_EXP2_L
                FCB $0B,1,$81,$24,$00,$3C,$66,$42,$99,$24   ; SHIP_EXP2_R
                ; Aliens & projectiles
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
                FCB $1C,1,$00,$00,$18,$18,$18,$18,$00,$00
                FCB $1D,1,$10,$08,$10,$08,$10,$08,$10,$08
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
                FCB 0

                END START