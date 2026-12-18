                ORG $B000

START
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

                ; Clear screen
                LDX #$BE00
                LDA #$20
CLEAR           STA ,X+
                CMPX #$C000
                BNE CLEAR

                ; Print title
                LDX #$BE03
                LDY #TITLE
                JSR PRINT

                ; Initialise player
                LDX #$BFCF
                STX PLAYERADR
                LDA #$41
                STA ,X

                ; Initialise bullet
                CLR BULLET_ACTIVE

                ; PROBE: two X characters on 3rd screen row (remove later)
                LDA #$58
                STA $BE40
                STA $BE41

;----- Main loop -----
MAIN
                JSR DEBUG          ; DEBUG: remove this line when finished

                ; Scan A - move left (Row 6, ASC = 1)
                LDA #$BF
                STA $E600
                LDA #$08
                STA $E602
                LDA $E602
                ANDA #$20
                BNE NOTLEFT
                JSR MOVELEFT
                BRA SCANFIRE       ; skip right check, but still check fire

NOTLEFT
                ; Scan S - move right (Row 7, ASC = 1)
                LDA #$7F
                STA $E600
                LDA #$08
                STA $E602
                LDA $E602
                ANDA #$20
                BNE SCANFIRE
                JSR MOVERIGHT

SCANFIRE
                ; Scan SPACE - fire (Row 6, ASC = 0)
                LDA #$BF
                STA $E600
                LDA #$00
                STA $E602
                LDA $E602
                ANDA #$10
                BEQ FIRE

                ; Scan M - fire (Row 5, ASC = 0)
                LDA #$DF
                STA $E600
                LDA #$00
                STA $E602
                LDA $E602
                ANDA #$20
                BEQ FIRE

                BRA UPDATEBULLET

;----- Move left (subroutine) -----
MOVELEFT
                LDX PLAYERADR
                CMPX #$BFC0
                BEQ MLDONE

                LDA #$20
                STA ,X
                LEAX -1,X
                STX PLAYERADR
                LDA #$41
                STA ,X
MLDONE          RTS

;----- Move right (subroutine) -----
MOVERIGHT
                LDX PLAYERADR
                CMPX #$BFDF
                BEQ MRDONE

                LDA #$20
                STA ,X
                LEAX 1,X
                STX PLAYERADR
                LDA #$41
                STA ,X
MRDONE          RTS

;----- Fire -----
FIRE
                LDA BULLET_ACTIVE
                BNE UPDATEBULLET

                LDX PLAYERADR
                LEAX -32,X         ; one line above player
                STX BULLETADR

                LDA #$01
                STA BULLET_ACTIVE

                LDA #$7C           ; bullet character
                STA ,X

                BRA DELAY          ; do not update bullet this frame

;----- Update bullet -----
UPDATEBULLET
                LDA BULLET_ACTIVE
                BEQ DELAY

                LDX BULLETADR
                LDA #$20
                STA ,X             ; erase old position

                LEAX -32,X         ; move up one line

                CMPX #$BE00
                BCS BULLETREMOVE   ; X < $BE00 -> off top of screen

                STX BULLETADR
                LDA #$7C
                STA ,X             ; draw new position

;----- Delay -----
DELAY
                LDY #$2000
WAIT            LEAY -1,Y
                BNE WAIT

                LBRA MAIN

;----- Remove bullet -----
BULLETREMOVE
                CLR BULLET_ACTIVE
                BRA DELAY

;----- Debug: show key states at $BE60 (4th screen row) -----
; Order shown: A  S  SPACE  M     (asterisk = pressed, dot = not pressed)
DEBUG
                LDX #$BE60

                LDA #$BF           ; A
                STA $E600
                LDA #$08
                STA $E602
                LDA $E602
                ANDA #$20
                JSR SHOW

                LDA #$7F           ; S
                STA $E600
                LDA #$08
                STA $E602
                LDA $E602
                ANDA #$20
                JSR SHOW

                LDA #$BF           ; SPACE
                STA $E600
                LDA #$00
                STA $E602
                LDA $E602
                ANDA #$10
                JSR SHOW

                LDA #$DF           ; M
                STA $E600
                LDA #$00
                STA $E602
                LDA $E602
                ANDA #$20
                JSR SHOW
                RTS

SHOW            BNE SHNOT          ; bit set = not pressed
                LDB #$2A           ; asterisk
                BRA SHEND
SHNOT           LDB #$2E           ; full stop
SHEND           STB ,X+
                RTS

;----- Print routine -----
PRINT           LDA ,Y+
                BEQ PRINTDONE
                STA ,X+
                BRA PRINT
PRINTDONE
                RTS

;----- Variables -----
PLAYERADR       FDB $BFCF
BULLETADR       FDB $0000
BULLET_ACTIVE   FCB 0

TITLE           FCC "SPACE INVADERS - PEGASUS"
                FCB 0

                END START
