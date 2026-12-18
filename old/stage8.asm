; Space Invaders for the Aamber Pegasus - stage 6
; A / S = move left / right      SPACE or M = fire
;
; Stage 6 changes:
;   - wider 2-cell ship with aligned / half-shifted UDG pairs
;   - slower, accumulator-throttled movement using 4-pixel half-steps
;   - progressive alien fire rate (wave + remaining aliens)
;   - three destructible barriers, 2x4 UDGs, 2-hit degradation,
;     damage map is authoritative for collision
;
; Screen is 32 x 16 characters at $BE00-$BFFF
;   row 0      score and lives
;   rows 2-6   alien formation (3 rows x 8 aliens, grows downward)
;   rows 10-13 destructible barriers (BARROW..BARROW+BARROWS-1)
;   row 14     player (row 15 unused)

                ORG $B000

SCREEN          EQU $BE00
BOTTOMROW       EQU $BFC0          ; start of row 14 (the player's line)
BULLETCH        EQU $1C
BOMBCH          EQU $1D
SHIP_A_L        EQU $1E            ; aligned   left half
SHIP_A_R        EQU $1F            ; aligned   right half
SHIP_B_L        EQU $21            ; shifted+4 left half
SHIP_B_R        EQU $22            ; shifted+4 right half
BAR_SOLID       EQU $23
BAR_DMG         EQU $24
ALIEN0          EQU $10
ALIENEND        EQU $1C

BARROW          EQU 10             ; first screen row of barriers
BARROWS         EQU 4              ; rows of cells per barrier (2x4 UDGs)
NUMBARRIERS     EQU 3
BARW            EQU 2              ; cells wide (2 chars)
BARCELLS        EQU BARW*BARROWS   ; 8 cells per barrier

MOVEDELAY       EQU 3              ; main-loop frames between ship steps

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
                CLR ESPEEDV
                LDA #1
                STA MOVETIMER

                JSR INITWAVE

;==========================================================
;----- Main loop -----
MAIN
                JSR READKEYS
                JSR PROCESSMOVEMENT

                LDA KEYS
                BITA #4
                BEQ M3
                JSR FIREBULLET

M3              DEC ETIMER
                BNE M4
                JSR SETTIMER
                JSR ENEMYSTEP

M4              JSR UPDATEBULLET
                JSR UPDATEBOMB

                LDA ENEMYCOUNT
                BNE M5
                JSR NEXTWAVE

M5              JSR DELAY
                LBRA MAIN

;==========================================================
;----- Set up a wave -----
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
                CLR BOMB_ACTIVE
                LDA #3
                STA BOMBDIV
                JSR GETFIREINT

                LDA #15
                STA PCOL
                CLR PPHASE
                JSR DRAWPLAYER

                JSR INITBARRIERS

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

;----- Alien step interval -----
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

;----- Progressive alien fire interval -----
GETFIREINT
                LDA ESPEEDV
                CMPA #3
                BLO GFI1
                LDA #3
GFI1            LDX #FIREINT
                LEAX A,X
                LDA ,X
                LDB ENEMYCOUNT
                CMPB #8
                BHS GFI2
                SUBA #10
GFI2            CMPA #10
                BHS GFI3
                LDA #10
GFI3            STA BOMBTIMER
                RTS

FIREINT         FCB 90,60,35,20

;==========================================================
;----- Input -----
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
;----- Screen address: A = row, B = column -> X -----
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
;----- Player movement accumulator -----
PROCESSMOVEMENT
                DEC MOVETIMER
                BNE PM_DONE
                LDA #MOVEDELAY
                STA MOVETIMER

                LDA KEYS
                BITA #1
                BEQ PM_R
                JMP MOVELEFT
PM_R            BITA #2
                BEQ PM_DONE
                JMP MOVERIGHT
PM_DONE         RTS

;----- Player drawing -----
DRAWPLAYER
                LDA #14
                LDB PCOL
                JSR SCRADDR
                LDA PPHASE
                BNE DP_SHIFT
                LDA #SHIP_A_L
                STA ,X
                LDA #SHIP_A_R
                STA 1,X
                RTS
DP_SHIFT        LDA #SHIP_B_L
                STA ,X
                LDA #SHIP_B_R
                STA 1,X
                RTS

ERASEPLAYER
                LDA #14
                LDB PCOL
                JSR SCRADDR
                LDA #$20
                STA ,X
                STA 1,X
                RTS

MOVELEFT
                ; phase 1 -> 0 (4 px left); phase 0 -> PCOL-1, phase 1 (4 px left)
                JSR ERASEPLAYER
                LDA PPHASE
                BNE ML_SHIFT
                LDA PCOL
                BEQ ML_REDRAW
                DEC PCOL
                LDA #1
                STA PPHASE
                BRA ML_REDRAW
ML_SHIFT        CLR PPHASE
ML_REDRAW       JSR DRAWPLAYER
                RTS

MOVERIGHT
                JSR ERASEPLAYER
                LDA PPHASE
                BNE MR_SHIFT
                LDA #1
                STA PPHASE
                BRA MR_REDRAW
MR_SHIFT        LDA PCOL
                CMPA #30
                BHS MR_REDRAW
                INC PCOL
                CLR PPHASE
MR_REDRAW       JSR DRAWPLAYER
                RTS

;==========================================================
;----- Player bullet -----
FIREBULLET
                LDA BULLET_ACTIVE
                BNE FBDONE
                LDA #13
                STA BROW
                LDA PCOL
                STA BCOL
                LDA #1
                STA BULLET_ACTIVE
                LDA BROW
                LDB BCOL
                JSR SCRADDR
                LDA #BULLETCH
                STA ,X
FBDONE          RTS

UPDATEBULLET
                LDA BULLET_ACTIVE
                BEQ UBDONE

                ; 1. check old position for an alien that moved onto the bullet
                LDA BROW
                LDB BCOL
                JSR SCRADDR
                LDA ,X
                CMPA #ALIEN0
                BLO UB0A
                CMPA #ALIENEND
                BLO UBHIT
UB0A            ; 2. erase old bullet if still there (restores barrier if needed)
                CMPA #BULLETCH
                BNE UBMOVE
                LDA BROW
                LDB BCOL
                JSR ERASECELL

UBMOVE          ; 3. move up
                LDA BROW
                DECA
                BEQ UBREMOVE
                STA BROW

                ; 4. barrier at new position?
                LDA BROW
                LDB BCOL
                JSR CHECKBARRIER
                BEQ UBCHKALIEN
                CLR BULLET_ACTIVE
                RTS

UBCHKALIEN      ; 5. alien at new position?
                LDA BROW
                LDB BCOL
                JSR SCRADDR
                LDA ,X
                CMPA #ALIEN0
                BLO UB1
                CMPA #ALIENEND
                BLO UBHIT

UB1             ; 6. draw bullet
                LDA BROW
                LDB BCOL
                JSR SCRADDR
                LDA #BULLETCH
                STA ,X
UBDONE          RTS

UBREMOVE        CLR BULLET_ACTIVE
                RTS
UBHIT           JSR KILLENEMY
                RTS

;----- Kill alien at (BROW,BCOL) -----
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

                LDA BROW
                LDB TMPC
                ASLB
                ADDB ELEFT
                JSR SCRADDR
                LDA #$20
                STA ,X
                STA 1,X

                LDB #3
                SUBB TMPR
KS1             PSHS B
                JSR ADDSCORE
                PULS B
                DECB
                BNE KS1
KMISS           RTS

;==========================================================
;----- Destructible barriers -----
INITBARRIERS
                ; clear damage map
                LDX #BARDMAP
                LDB #NUMBARRIERS*BARCELLS
                CLRA
IBI_CLR         STA ,X+
                DECB
                BNE IBI_CLR

                ; draw each barrier solid
                CLR BW_BAR
IBI_BAR         LDX #BARTABLE
                LDB BW_BAR
                ABX
                LDA ,X
                STA TMPCH          ; base column
                CLR BW_ROW
IBI_ROW         LDA #BARROW
                ADDA BW_ROW
                LDB TMPCH
                JSR SCRADDR
                LDA #BAR_SOLID
                STA ,X
                STA 1,X
                INC BW_ROW
                LDA BW_ROW
                CMPA #BARROWS
                BLO IBI_ROW
                INC BW_BAR
                LDA BW_BAR
                CMPA #NUMBARRIERS
                BLO IBI_BAR
                RTS

;----- Damage map address for current BW_* into X -----
BARDMAPADDR
                LDA BW_ROW
                LSLA
                ADDA BW_COL
                PSHS A              ; cell index 0..7
                LDA BW_BAR
                LSLA
                LSLA
                LSLA                ; *8
                ADDA ,S+
                LDX #BARDMAP
                LEAX A,X
                RTS

;----- Screen address of current BW_* cell into X -----
BARCELLADDR
                LDX #BARTABLE
                LDB BW_BAR
                ABX
                LDA ,X              ; barrier base column
                ADDA BW_COL
                TFR A,B
                LDA #BARROW
                ADDA BW_ROW
                JSR SCRADDR
                RTS

;----- Redraw current BW_* cell from damage map -----
DRAWBARCELL
                JSR BARDMAPADDR
                LDA ,X
                PSHS A
                JSR BARCELLADDR
                PULS A
                CMPA #0
                BEQ DBC_S
                CMPA #1
                BEQ DBC_D
                LDA #$20
                BRA DBC_W
DBC_S           LDA #BAR_SOLID
                BRA DBC_W
DBC_D           LDA #BAR_DMG
DBC_W           STA ,X
                RTS

;----- A=row, B=col. Z=1 if a barrier cell exists here. Sets BW_*. -----
ISBARRIERCELL
                SUBA #BARROW
                BMI IBC_NO
                CMPA #BARROWS
                BHS IBC_NO
                STA BW_ROW

                TFR B,A             ; A = column
                CMPA #3
                BLO IBC_T1
                CMPA #4
                BHI IBC_T1
                SUBA #3
                LDB #0
                BRA IBC_F
IBC_T1          CMPA #15
                BLO IBC_T2
                CMPA #16
                BHI IBC_T2
                SUBA #15
                LDB #1
                BRA IBC_F
IBC_T2          CMPA #27
                BLO IBC_NO
                CMPA #28
                BHI IBC_NO
                SUBA #27
                LDB #2
                BRA IBC_F
IBC_NO          ANDCC #$FB
                RTS
IBC_F           STA BW_COL
                STB BW_BAR
                ORCC #$04
                RTS

;----- A=row, B=col. Z=1 if nothing absorbed (pass through), Z=0 if absorbed. -----
CHECKBARRIER
                PSHS A,B
                JSR ISBARRIERCELL
                PULS A,B
                BEQ CB_NONE

                JSR BARDMAPADDR
                LDA ,X
                CMPA #2
                BEQ CB_NONE         ; already destroyed

                INCA
                STA ,X
                JSR DRAWBARCELL
                ANDCC #$FB          ; absorbed
                RTS
CB_NONE         ORCC #$04
                RTS

;----- A=row, B=col. Restore barrier cell if applicable, else write space. -----
ERASECELL
                PSHS A,B
                JSR ISBARRIERCELL
                PULS A,B
                BEQ EC_SPACE
                JMP DRAWBARCELL
EC_SPACE        JSR SCRADDR
                LDA #$20
                STA ,X
                RTS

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

;----- DRAWE: A=0 erase, A!=0 draw (unchanged draw path; erase now restores barriers) -----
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

DRERASE         ; erase both cells; restore barrier state where applicable
                LDA TMPR
                LSLA
                ADDA ETOP
                STA TMPCH
                LDB TMPC
                LSLB
                ADDB ELEFT
                LDA TMPCH
                JSR ERASECELL
                LDA TMPR
                LSLA
                ADDA ETOP
                STA TMPCH
                LDB TMPC
                LSLB
                ADDB ELEFT
                INCB
                LDA TMPCH
                JSR ERASECELL
                BRA DRNEXT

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

                DEC BOMBTIMER
                LBNE UBBX

                JSR GETFIREINT

                JSR RANDOM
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
                BNE UBBX
                LDA #3
                STA BOMBDIV

                ; erase old position
                LDA BOMBROW
                LDB BOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #BOMBCH
                BNE UBB1
                LDA BOMBROW
                LDB BOMBCOL
                JSR ERASECELL

UBB1            INC BOMBROW
                LDA BOMBROW
                CMPA #14
                BHS BOMBPLAYER

                LDA BOMBROW
                LDB BOMBCOL
                JSR CHECKBARRIER
                BEQ UBB_DRAW
                CLR BOMB_ACTIVE
                RTS

UBB_DRAW        LDB BOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #$20
                BNE UBBX
                LDA #BOMBCH
                STA ,X
UBBX            RTS

BOMBPLAYER
                CLR BOMB_ACTIVE
                LDA BOMBCOL
                CMPA PCOL
                BEQ PLAYERHIT
                LDA PCOL
                INCA
                CMPA BOMBCOL
                BEQ PLAYERHIT
                RTS

PLAYERHIT
                DEC LIVES
                JSR SHOWLIVES
                LDA LIVES
                LBEQ GAMEOVER
                LDB #10
PH1             JSR DELAY
                DECB
                BNE PH1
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

;==========================================================
DELAY
                LDY #$2000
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
PCOL            FCB 15
PPHASE          FCB 0
MOVETIMER       FCB 1
KEYS            FCB 0
RND             FCB 77

BULLET_ACTIVE   FCB 0
BROW            FCB 0
BCOL            FCB 0

BOMB_ACTIVE     FCB 0
BOMBROW         FCB 0
BOMBCOL         FCB 0
BOMBTIMER       FCB 30
BOMBDIV         FCB 3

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

BW_ROW          FCB 0
BW_COL          FCB 0
BW_BAR          FCB 0

BARTABLE        FCB 3,15,27
BARDMAP         RMB NUMBARRIERS*BARCELLS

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
;----- PCG character data -----
; Entry: charcode, mode (0=8 rows centred, 1=each row doubled), 8 row bytes.
; A charcode of 0 ends the table.

PCGDATA
                ; --- aliens (unchanged) ---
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
                ; --- bullet / bomb ---
                FCB $1C,1,$00,$00,$18,$18,$18,$18,$00,$00
                FCB $1D,1,$10,$08,$10,$08,$10,$08,$10,$08
                ; --- ship (12 px wide, 2 chars, two phases) ---
                ; Aligned left:  pixels 0-7
                FCB $1E,1,$06,$0F,$0F,$3F,$FF,$FF,$FF,$FF
                ; Aligned right: pixels 8-11 in high nibble
                FCB $1F,1,$00,$00,$00,$C0,$F0,$F0,$F0,$F0
                ; Shifted+4 left:  pixels 0-3 in low nibble
                FCB $21,1,$00,$00,$00,$03,$0F,$0F,$0F,$0F
                ; Shifted+4 right: pixels 4-11 full byte
                FCB $22,1,$60,$F0,$F0,$FC,$FF,$FF,$FF,$FF
                ; --- barrier UDGs ---
                ; Solid (inverted space)
                FCB $23,1,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
                ; Damaged / grey (50% dither)
                FCB $24,1,$AA,$55,$AA,$55,$AA,$55,$AA,$55
                ; --- digits (unchanged) ---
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
                ; --- letters (unchanged) ---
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
                ; --- punctuation (unchanged) ---
                FCB $28,0,$08,$10,$20,$20,$20,$10,$08,$00
                FCB $29,0,$20,$10,$08,$08,$08,$10,$20,$00
                FCB $2F,0,$04,$04,$08,$10,$20,$40,$40,$00
                FCB $3F,0,$38,$44,$04,$08,$10,$00,$10,$00
                FCB 0

                END START