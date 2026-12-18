        ORG $B000

START   LDX #$BE00

; Clear screen
        LDA #$20
CLEAR   STA ,X+
        CMPX #$C000
        BNE CLEAR

; Print title
        LDX #$BE03
        LDY #TITLE
        JSR PRINT

; Draw player placeholder
        LDX #$BFCF
        LDA #$41
        STA ,X

DONE    BRA DONE

; Print routine
PRINT   LDA ,Y+
        BEQ PRINTDONE
        STA ,X+
        BRA PRINT

PRINTDONE
        RTS

TITLE   FCC "SPACE INVADERS - PEGASUS"
        FCB 0

        END START
