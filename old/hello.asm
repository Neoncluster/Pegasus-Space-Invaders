        ORG $B000

START   LDX #$BE00
        LDA #$20

CLEAR   STA ,X+
        CMPX #$C000
        BNE CLEAR

        LDX #$BE00
        LEAY MESSAGE,PCR

PRINT   LDA ,Y+
        BEQ DONE
        STA ,X+
        BRA PRINT

DONE    BRA DONE

MESSAGE FCC "HELLO FROM 6809"
        FCB 0

        END START
