        ORG $B000

START   LDX #$BE00

; Clear screen
CLS     LDA #$20
CLEAR   STA ,X+
        CMPX #$C000
        BNE CLEAR

; Print message
        LDX #$BE00
        LDY #MESSAGE

NEXT    LDA ,Y+
        BEQ DONE
        STA ,X+
        BRA NEXT

DONE    BRA DONE

MESSAGE FCC "SPACE INVADERS - PEGASUS"
        FCB 0

        END START
