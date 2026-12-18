; Space Invaders for the Aamber Pegasus - stage 5
; A / S = move left / right      SPACE or M = fire
;
; Screen is 32 x 16 characters at $BE00-$BFFF
;   row 0      score and lives
;   rows 2-6   alien formation (3 rows x 8 aliens)
;   row 14     player (row 15 is left unused)

                ORG $B000

SCREEN          EQU $BE00
BOTTOMROW       EQU $BFC0          ; start of row 14 (the player's line)
ENEMYCH         EQU $57            ; W
BULLETCH        EQU $7C            ; |
BOMBCH          EQU $21            ; !
PLAYERCH        EQU $41            ; A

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

                LDA #$00
                STA $E602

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

                LDA KEYS
                BITA #1
                BEQ M1
                JSR MOVELEFT
M1              LDA KEYS
                BITA #2
                BEQ M2
                JSR MOVERIGHT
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
                LDA #2
                STA ETOP
                LDA #1
                STA EDIR
                JSR SETTIMER

                CLR BULLET_ACTIVE
                CLR BOMB_ACTIVE
                LDA #30
                STA BOMBTIMER
                LDA #3
                STA BOMBDIV

                LDA #15
                STA PCOL
                JSR DRAWPLAYER

                JSR SHOWSCORE
                JSR SHOWLIVES

                LDA #ENEMYCH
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
; delay = ENEMYCOUNT/2 + 1 - ESPEEDV   (never less than 1)
;   24 aliens -> 13 frames ... 1 alien -> 1 frame (every frame)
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

;==========================================================
;----- Read keys: KEYS bit0 = left, bit1 = right, bit2 = fire -----
READKEYS
                CLRB

                LDA #$BF           ; A
                STA $E600
                LDA #$08
                STA $E602
                LDA $E602
                ANDA #$20
                BNE RK1
                ORB #1
RK1
                LDA #$7F           ; S
                STA $E600
                LDA #$08
                STA $E602
                LDA $E602
                ANDA #$20
                BNE RK2
                ORB #2
RK2
                LDA #$BF           ; SPACE
                STA $E600
                LDA #$00
                STA $E602
                LDA $E602
                ANDA #$10
                BNE RK3
                ORB #4
RK3
                LDA #$DF           ; M
                STA $E600
                LDA #$00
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
;----- Player -----
DRAWPLAYER
                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #PLAYERCH
                STA ,X
                RTS

MOVELEFT
                LDA PCOL
                BEQ MLDONE
                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #$20
                STA ,X
                DEC PCOL
                JSR DRAWPLAYER
MLDONE          RTS

MOVERIGHT
                LDA PCOL
                CMPA #31
                BEQ MRDONE
                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #$20
                STA ,X
                INC PCOL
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

                LDA BROW
                LDB BCOL
                JSR SCRADDR
                LDA ,X
                CMPA #ENEMYCH
                BEQ UBHIT          ; an alien moved onto the bullet
                CMPA #BULLETCH
                BNE UBMOVE
                LDA #$20
                STA ,X             ; erase old position

UBMOVE          LDA BROW
                DECA
                BEQ UBREMOVE       ; reached the score row
                STA BROW
                LDB BCOL
                JSR SCRADDR
                LDA ,X
                CMPA #ENEMYCH
                BEQ UBHIT          ; bullet moved into an alien
                LDA #BULLETCH
                STA ,X             ; draw new position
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
                BITA #1
                BNE KMISS
                LSRA
                CMPA #8
                BHS KMISS
                STA TMPC

                LDA TMPR
                ASLA
                ASLA
                ASLA
                ADDA TMPC          ; index = row * 8 + column
                LDX #ALIVE
                LEAX A,X
                TST ,X
                BEQ KMISS
                CLR ,X             ; alien dead

                DEC ENEMYCOUNT
                CLR BULLET_ACTIVE

                LDA BROW
                LDB BCOL
                JSR SCRADDR
                LDA #$20
                STA ,X             ; erase it from the screen

                JSR ADDSCORE
KMISS           RTS

;==========================================================
;----- Alien formation -----
; Move the whole block one step, dropping a line at the edges
ENEMYSTEP
                LDA #$20
                JSR DRAWE          ; erase formation

                JSR FINDCOLS       ; leftmost / rightmost living column

                LDA EDIR
                BMI ESLEFT

                LDA MAXC           ; moving right: has the rightmost alien
                ASLA               ; reached screen column 31?
                ADDA ELEFT
                CMPA #31
                BHS ESEDGE
                BRA ESMOVE

ESLEFT          LDA MINC           ; moving left: has the leftmost alien
                ASLA               ; reached screen column 0?
                ADDA ELEFT
                BEQ ESEDGE

ESMOVE          LDA ELEFT
                ADDA EDIR
                STA ELEFT          ; (ELEFT is signed - it can go negative
                BRA ESDRAW         ;  once the left-hand columns are dead)

ESEDGE          INC ETOP           ; drop one line
                LDA EDIR
                NEGA
                STA EDIR           ; reverse direction

ESDRAW          LDA #ENEMYCH
                JSR DRAWE
                JSR DRAWPLAYER     ; aliens may pass over the ship's line

                ; find the lowest row that still has a living alien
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
                BRA ESDONE         ; none left alive

LRFOUND         LDA TMPR
                ASLA
                ADDA ETOP          ; screen line of the lowest living alien
                CMPA #15           ; line 15 = the bottom line of the screen
                BLO ESDONE
                JMP GAMEOVER
ESDONE          RTS

;----- Find leftmost (MINC) and rightmost (MAXC) column with a living alien -----
FINDCOLS
                LDA #8
                STA MINC           ; 8 = none found yet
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
                CLR MINC           ; nothing alive: treat as column 0
FCEND           RTS

;----- Draw living aliens using character A ($20 erases them) -----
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
                BEQ DRNEXT         ; dead aliens are never drawn or erased
                LDA TMPR
                ASLA
                ADDA ETOP          ; screen row = ETOP + 2 * r
                LDB TMPC
                ASLB
                ADDB ELEFT         ; screen col = ELEFT + 2 * c
                JSR SCRADDR
                LDA TMPCH
                STA ,X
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
                LDA #25
                STA BOMBTIMER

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
                RTS                ; column empty - try again later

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

                LDA BOMBROW
                LDB BOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #BOMBCH
                BNE UBB1
                LDA #$20
                STA ,X             ; erase old position
UBB1            INC BOMBROW
                LDA BOMBROW
                CMPA #14
                BHS BOMBPLAYER     ; reached the player's row (14)
                LDB BOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #$20
                BNE UBBX           ; cell busy - do not draw this step
                LDA #BOMBCH
                STA ,X
UBBX            RTS

BOMBPLAYER
                CLR BOMB_ACTIVE
                LDA BOMBCOL
                CMPA PCOL
                BNE UBBX           ; missed
                ; fall through: player is hit

;----- Player hit by a bomb -----
PLAYERHIT
                DEC LIVES
                JSR SHOWLIVES
                LDA LIVES
                LBEQ GAMEOVER
                LDB #10            ; short pause
PH1             JSR DELAY
                DECB
                BNE PH1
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
                LSRA               ; use the better (upper) bits
                RTS

;==========================================================
;----- Score and lives -----
ADDSCORE
                LDX #SCORE+2       ; each alien is worth 10 points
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
;----- Game over: PLAY AGAIN? Y = new game, N = back to the monitor -----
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
                LDX $FFFE          ; N: jump through the reset vector
                JMP ,X
GOYES           JMP INITGAME

;----- Read Y and N: KEYS bit0 = Y, bit1 = N -----
READYN
                CLRB

                LDA #$F7           ; Y (row 3, ASC = 0)
                STA $E600
                LDA #$00
                STA $E602
                LDA $E602
                ANDA #$80
                BNE RY1
                ORB #1
RY1
                LDA #$DF           ; N (row 5, ASC = 0)
                STA $E600
                LDA #$00
                STA $E602
                LDA $E602
                ANDA #$80
                BNE RY2
                ORB #2
RY2
                STB KEYS
                RTS

;==========================================================
;----- Delay (one frame) -----
DELAY
                LDY #$2000
WAIT            LEAY -1,Y
                BNE WAIT
                RTS

;----- Print routine -----
PRINT           LDA ,Y+
                BEQ PRINTDONE
                STA ,X+
                BRA PRINT
PRINTDONE
                RTS

;==========================================================
;----- Variables -----
SAVEDS          FDB 0
PCOL            FCB 15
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

                END START
