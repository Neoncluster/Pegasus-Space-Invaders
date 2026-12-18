; Space Invaders for the Aamber Pegasus - stage 6.2
; A / S = move left / right      SPACE or M = fire
;
; Screen is 32 x 16 characters at $BE00-$BFFF
;   row 0      score and lives
;   rows 2-6   alien formation (3 rows x 8 aliens)
;   rows 9-12  four destructible bunkers (shields)  ;--- STAGE6.2 ---
;   row 14     player (row 15 is left unused)
;
; STAGE 6 changes:
;   - player ship is now TWO character cells wide ($1E left, $1F right),
;     redrawn as a 16-pixel arcade-style cannon
;   - draw/erase/clamp/collision routines updated for the wider ship
;
; STAGE 6.2 changes:
;   - four destructible bunkers added on rows 9-12
;   - bullets and bombs erase whole shield cells on contact
;   - shields are restored at the start of every wave

                ORG $B000

SCREEN          EQU $BE00
BOTTOMROW       EQU $BFC0          ; start of row 14 (the player's line)
BULLETCH        EQU $1C            ; user-defined graphics (see PCGDATA)
BOMBCH          EQU $1D
PLAYERCH        EQU $1E            ; left half of ship; right half = PLAYERCH+1
PLAYERW         EQU 2              ; ship width in character cells  ;--- STAGE6 ---
PLAYERRIGHT     EQU 30             ; max PCOL (PCOL+1 = 31)         ;--- STAGE6 ---
ALIEN0          EQU $10            ; first alien character
ALIENEND        EQU $1C            ; one past the last alien character
SHIELDCH0       EQU $60            ; first shield glyph (8 codes: $60-$67) ;--- STAGE6.2 ---
SHIELDCHEND     EQU $68            ; one past the last shield glyph       ;--- STAGE6.2 ---
SHIELD_TOP      EQU 9              ; screen row of shield top              ;--- STAGE6.2 ---
SHIELD_COLS     EQU 4              ; number of bunkers                     ;--- STAGE6.2 ---
SHIELD_LEFT0    EQU 3              ; screen col of bunker 0                ;--- STAGE6.2 ---
SHIELD_SPACING  EQU 8              ; cells between bunker left edges       ;--- STAGE6.2 ---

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
                CLR EFRAME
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

                LDA #15            ; centre a 2-cell ship on a 32-cell screen
                STA PCOL
                JSR DRAWPLAYER

                JSR SHOWSCORE
                JSR SHOWLIVES

                LDA #1
                JSR DRAWE
                JSR DRAWSHIELDS    ; <-- STAGE6.2: place all four bunkers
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
;----- Player -----
;--- STAGE6: ship is two cells wide ---
DRAWPLAYER
                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #PLAYERCH
                STA ,X             ; left half
                INCA
                STA 1,X            ; right half
                RTS

MOVELEFT
                LDA PCOL
                BEQ MLDONE
                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #$20
                STA ,X             ; erase both halves
                STA 1,X
                DEC PCOL
                JSR DRAWPLAYER
MLDONE          RTS

MOVERIGHT
                LDA PCOL
                CMPA #PLAYERRIGHT  ; clamp so PCOL+1 never exceeds 31
                BEQ MRDONE
                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #$20
                STA ,X             ; erase both halves
                STA 1,X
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
                LDA PCOL           ; barrel sits at the cell join, so PCOL is centre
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

                ;--- STAGE6.2: shield hit at the bullet's current cell? ---
                LDA BROW
                LDB BCOL
                JSR SCRADDR
                LDA ,X
                CMPA #SHIELDCH0
                BLO UBALIEN
                CMPA #SHIELDCHEND
                BLO UBSHIELD
UBALIEN
                CMPA #ALIEN0
                BLO UB0
                CMPA #ALIENEND
                BLO UBHIT          ; an alien moved onto the bullet
UB0             CMPA #BULLETCH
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
                ;--- STAGE6.2: shield hit at the new cell? ---
                CMPA #SHIELDCH0
                BLO UB1A
                CMPA #SHIELDCHEND
                BLO UBSHIELD
UB1A
                CMPA #ALIEN0
                BLO UB1
                CMPA #ALIENEND
                BLO UBHIT          ; bullet moved into an alien
UB1             LDA #BULLETCH
                STA ,X             ; draw new position
UBDONE          RTS

UBREMOVE        CLR BULLET_ACTIVE
                RTS

;--- STAGE6.2: bullet hit a shield cell — blank cell, kill bullet ---
UBSHIELD
                LDA #$20
                STA ,X             ; blank the shield cell
                CLR BULLET_ACTIVE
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
                LSRA               ; each alien is 2 characters wide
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
                LDB TMPC
                ASLB
                ADDB ELEFT         ; left half of the alien
                JSR SCRADDR
                LDA #$20
                STA ,X
                STA 1,X            ; erase both halves

                LDB #3
                SUBB TMPR          ; top row 30 points, middle 20, bottom 10
KS1             PSHS B
                JSR ADDSCORE
                PULS B
                DECB
                BNE KS1
KMISS           RTS

;==========================================================
;----- Alien formation -----
; Move the whole block one step, dropping a line at the edges
ENEMYSTEP
                CLRA
                JSR DRAWE          ; erase formation

                JSR FINDCOLS       ; leftmost / rightmost living column

                LDA EDIR
                BMI ESLEFT

                LDA MAXC           ; moving right: has the rightmost alien
                ASLA               ; reached column 30 (its right half is on 31)?
                ADDA ELEFT
                CMPA #30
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

ESDRAW          LDA EFRAME
                EORA #2
                STA EFRAME         ; animate: swap to the other frame
                LDA #1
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
                CMPA #14           ; line 14 = the ship's line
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

;----- Draw the living aliens: A = 0 erases them, anything else draws them -----
; Each alien is two characters wide:  code = ALIEN0 + 4*type + 2*frame + half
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
                BEQ DRERASE
                LDA TMPR           ; type = row: 0 squid, 1 crab, 2 octopus
                ASLA
                ASLA
                ADDA #ALIEN0
                ADDA EFRAME        ; frame 0 or 2
                STA ,X             ; left half
                INCA
                STA 1,X            ; right half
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
;--- STAGE6.2: draw all four bunkers ---
; Each bunker is a 2x4 block of glyphs, top-left of the block at
; (SHIELD_TOP, SHIELD_LEFT0 + bunker*SHIELD_SPACING).
; Glyphs SHIELDCH0..SHIELDCH0+7 map to the block:
;   +0 +1   (row 0)
;   +2 +3   (row 1)
;   +4 +5   (row 2)
;   +6 +7   (row 3)
DRAWSHIELDS
                CLR TMPB           ; bunker index 0..3
SSBUNK          LDA #SHIELD_TOP
                STA TMPR
                CLR TMPC           ; cell row within bunker 0..3
SSROW           LDA #SHIELD_TOP
                ADDA TMPC
                LDB TMPB
                ASLB
                ASLB
                ASLB               ; bunker*8
                ADDB #SHIELD_LEFT0
                JSR SCRADDR
                LDA TMPC
                ASLA               ; 2 codes per cell row
                ADDA #SHIELDCH0
                STA ,X             ; left half of cell row
                INCA
                STA 1,X            ; right half
                INC TMPC
                LDA TMPC
                CMPA #4
                BNE SSROW
                INC TMPB
                LDA TMPB
                CMPA #SHIELD_COLS
                BNE SSBUNK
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
                ;--- STAGE6.2: shield hit on the way down? ---
                CMPA #SHIELDCH0
                BLO UBB1A
                CMPA #SHIELDCHEND
                BLO UBBHIT
UBB1A
                CMPA #$20
                BNE UBBX           ; cell busy - do not draw this step
                LDA #BOMBCH
                STA ,X
UBBX            RTS

;--- STAGE6.2: bomb hits a shield cell — blank cell, kill bomb ---
UBBHIT
                LDA #$20
                STA ,X
                CLR BOMB_ACTIVE
                RTS

;--- STAGE6: bomb hits either half of the two-cell ship ---
BOMBPLAYER
                CLR BOMB_ACTIVE
                LDA BOMBCOL
                SUBA PCOL
                CMPA #0
                BEQ PHITHIT        ; left half
                CMPA #1
                BEQ PHITHIT        ; right half
                RTS                ; missed
PHITHIT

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
                LDA #$00
                STA $E602          ; N: back to the ROM character set
                LDX $FFFE          ; then jump through the reset vector
                JMP ,X
GOYES           JMP INITGAME

;----- Read Y and N: KEYS bit0 = Y, bit1 = N -----
READYN
                CLRB

                LDA #$F7           ; Y (row 3, ASC = 0)
                STA $E600
                LDA #$02
                STA $E602
                LDA $E602
                ANDA #$80
                BNE RY1
                ORB #1
RY1
                LDA #$DF           ; N (row 5, ASC = 0)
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

;----- Load the character generator RAM (PCG) from PCGDATA -----
; Writing to $E200+n stores into the glyph of the character held in video RAM
; cell n, on the scanline given by NOT port A (low 4 bits).
LOADPCG
                LDY #PCGDATA
LP1             LDA ,Y+
                LBEQ LPEND
                STA SCREEN         ; video RAM cell 0 holds the character code
                LDA ,Y+
                STA TMPCH          ; mode
                STY GLYPHPTR       ; Y now points at the 8 row bytes
                CLR TMPR           ; scanline 0-15
LP2             LDA TMPR
                COMA
                STA $E600          ; port A low nibble = NOT scanline
                LDA TMPCH
                BNE LPDBL
                LDA TMPR
                SUBA #4            ; centred: scanlines 4-11 hold the 8 rows
                CMPA #8
                BHS LPZERO
                BRA LPGET
LPDBL           LDA TMPR
                LSRA               ; doubled: 2 scanlines per row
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
TMPB            FCB 0             ; STAGE6.2 scratch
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

;----- Character data for the PCG -----
; Each entry: character code, mode (0 = 8 rows centred, 1 = each row doubled to 16),
; then 8 row bytes. A code of 0 ends the table.
PCGDATA
                FCB $10,1,$01,$03,$07,$0D,$0F,$02,$05,$0A   ; squid frame 0 left
                FCB $11,1,$80,$C0,$E0,$B0,$F0,$40,$A0,$50   ; squid frame 0 right
                FCB $12,1,$01,$03,$07,$0D,$0F,$05,$08,$04   ; squid frame 1 left
                FCB $13,1,$80,$C0,$E0,$B0,$F0,$A0,$10,$20   ; squid frame 1 right
                FCB $14,1,$08,$04,$0F,$1B,$3F,$2F,$28,$06   ; crab frame 0 left
                FCB $15,1,$20,$40,$E0,$B0,$F8,$E8,$28,$C0   ; crab frame 0 right
                FCB $16,1,$08,$24,$2F,$3B,$3F,$1F,$08,$10   ; crab frame 1 left
                FCB $17,1,$20,$48,$E8,$B8,$F8,$F0,$20,$10   ; crab frame 1 right
                FCB $18,1,$03,$1F,$3F,$39,$3F,$06,$0D,$30   ; octopus frame 0 left
                FCB $19,1,$C0,$F8,$FC,$9C,$FC,$60,$B0,$0C   ; octopus frame 0 right
                FCB $1A,1,$03,$1F,$3F,$39,$3F,$0E,$19,$0C   ; octopus frame 1 left
                FCB $1B,1,$C0,$F8,$FC,$9C,$FC,$70,$98,$30   ; octopus frame 1 right
                FCB $1C,1,$00,$00,$18,$18,$18,$18,$00,$00   ; bullet
                FCB $1D,1,$10,$08,$10,$08,$10,$08,$10,$08   ; alien bomb
                FCB $1E,1,$06,$06,$1C,$3C,$7C,$FC,$FF,$FF   ; ship left half  (stage 6)
                FCB $1F,1,$60,$60,$38,$3C,$3E,$3F,$FF,$FF   ; ship right half (stage 6)
                ;--- STAGE6.2: bunker block (2 wide x 4 tall) ---
                ; bit order: MSB = leftmost pixel of each glyph.
                ; 10-px content, centred in each 8-px glyph pair.
                FCB $60,1,$3C,$7E,$FF,$FF,$FF,$FF,$FF,$FF   ; bunker TL (row 0, col 0)
                FCB $61,1,$3C,$7E,$FF,$FF,$FF,$FF,$FF,$FF   ; bunker TR (row 0, col 1)
                FCB $62,1,$7E,$FF,$FF,$FF,$FF,$FF,$FF,$FF   ; bunker ML (row 1, col 0)
                FCB $63,1,$7E,$FF,$FF,$FF,$FF,$FF,$FF,$FF   ; bunker MR (row 1, col 1)
                FCB $64,1,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF   ; bunker BL (row 2, col 0)
                FCB $65,1,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF   ; bunker BR (row 2, col 1)
                FCB $66,1,$FF,$FF,$FF,$00,$00,$FF,$FF,$FF   ; bunker AL (row 3, col 0, arch)
                FCB $67,1,$FF,$FF,$FF,$00,$00,$FF,$FF,$FF   ; bunker AR (row 3, col 1, arch)
                ;--- text glyphs ---
                FCB $30,0,$38,$44,$4C,$54,$64,$44,$38,$00   ; '0'
                FCB $31,0,$10,$30,$10,$10,$10,$10,$38,$00   ; '1'
                FCB $32,0,$38,$44,$04,$08,$10,$20,$7C,$00   ; '2'
                FCB $33,0,$38,$44,$04,$18,$04,$44,$38,$00   ; '3'
                FCB $34,0,$08,$18,$28,$48,$7C,$08,$08,$00   ; '4'
                FCB $35,0,$7C,$40,$78,$04,$04,$44,$38,$00   ; '5'
                FCB $36,0,$18,$20,$40,$78,$44,$44,$38,$00   ; '6'
                FCB $37,0,$7C,$04,$08,$10,$20,$20,$20,$00   ; '7'
                FCB $38,0,$38,$44,$44,$38,$44,$44,$38,$00   ; '8'
                FCB $39,0,$38,$44,$44,$3C,$04,$08,$30,$00   ; '9'
                FCB $41,0,$38,$44,$44,$7C,$44,$44,$44,$00   ; 'A'
                FCB $43,0,$38,$44,$40,$40,$40,$44,$38,$00   ; 'C'
                FCB $45,0,$7C,$40,$40,$78,$40,$40,$7C,$00   ; 'E'
                FCB $47,0,$38,$44,$40,$5C,$44,$44,$38,$00   ; 'G'
                FCB $49,0,$38,$10,$10,$10,$10,$10,$38,$00   ; 'I'
                FCB $4C,0,$40,$40,$40,$40,$40,$40,$7C,$00   ; 'L'
                FCB $4D,0,$44,$6C,$54,$54,$44,$44,$44,$00   ; 'M'
                FCB $4E,0,$44,$64,$54,$4C,$44,$44,$44,$00   ; 'N'
                FCB $4F,0,$38,$44,$44,$44,$44,$44,$38,$00   ; 'O'
                FCB $50,0,$78,$44,$44,$78,$40,$40,$40,$00   ; 'P'
                FCB $52,0,$78,$44,$44,$78,$50,$48,$44,$00   ; 'R'
                FCB $53,0,$3C,$40,$40,$38,$04,$04,$78,$00   ; 'S'
                FCB $56,0,$44,$44,$44,$44,$44,$28,$10,$00   ; 'V'
                FCB $59,0,$44,$44,$28,$10,$10,$10,$10,$00   ; 'Y'
                FCB $28,0,$08,$10,$20,$20,$20,$10,$08,$00   ; '('
                FCB $29,0,$20,$10,$08,$08,$08,$10,$20,$00   ; ')'
                FCB $2F,0,$04,$04,$08,$10,$20,$40,$40,$00   ; '/'
                FCB $3F,0,$38,$44,$04,$08,$10,$00,$10,$00   ; '?'
                FCB 0

                END START