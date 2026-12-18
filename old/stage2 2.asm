
        ORG $B000

START
; Initialise system PIA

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

        LDA #$00
        STA $E602

; Clear screen

        LDX #$BE00
        LDA #$20

CLEAR   STA ,X+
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
	BRA UPDATEBULLET

; Initialise bullet

        CLR BULLET_ACTIVE

; Main loop

MAIN

; Scan A - move left
; Row 6, ASC = 1

        LDA #$BF
        STA $E600
        LDA #$08
        STA $E602
        LDA $E602
        ANDA #$20
        BEQ MOVELEFT

; Scan S - move right
; Row 7, ASC = 1

        LDA #$7F
        STA $E600
        LDA #$08
        STA $E602
        LDA $E602
        ANDA #$20
        BEQ MOVERIGHT

; Scan SPACE - fire
; Row 6, ASC = 0

        LDA #$BF
        STA $E600
        LDA #$00
        STA $E602
        LDA $E602
        ANDA #$10
        BEQ FIRE

; Scan M - fire
; Row 5, ASC = 0

        LDA #$DF
        STA $E600
        LDA #$00
        STA $E602
        LDA $E602
        ANDA #$20
        BEQ FIRE

        BRA UPDATEBULLET

; Move left

MOVELEFT
        LDX PLAYERADR
        CMPX #$BFC0
        BEQ UPDATEBULLET

        LDA #$20
        STA ,X
        LEAX -1,X
        STX PLAYERADR
        LDA #$41
        STA ,X
        BRA UPDATEBULLET

; Move right

MOVERIGHT
        LDX PLAYERADR
        CMPX #$BFDF
        BEQ UPDATEBULLET

        LDA #$20
        STA ,X
        LEAX 1,X
        STX PLAYERADR
  	LDA #$41
        STA ,X
        BRA UPDATEBULLET
; Fire projectile

FIRE
        LDA BULLET_ACTIVE
        BNE UPDATEBULLET

        LDX PLAYERADR
        LEAX -32,X
        STX BULLETADR

        LDA #$01
        STA BULLET_ACTIVE

        LDA #$7C
        STA ,X

; Update projectile

UPDATEBULLET
        LDA BULLET_ACTIVE
        BEQ DELAY

        LDX BULLETADR

        LDA #$20
        STA ,X

        LEAX -32,X

        CMPX #$BE20
        BCC BULLETREMOVE

        STX BULLETADR

        LDA #$7C
        STA ,X

; Movement delay

DELAY
        LDY #$2000

WAIT    LEAY -1,Y
        BNE WAIT

        LBRA MAIN

; Remove projectile

BULLETREMOVE
        CLR BULLET_ACTIVE
        BRA DELAY

; Print routine

PRINT   LDA ,Y+
        BEQ PRINTDONE
        STA ,X+
        BRA PRINT

PRINTDONE
        RTS

; Variables

PLAYERADR    FDB $BFCF
BULLETADR    FDB $0000
BULLET_ACTIVE FCB 0

TITLE   FCC "SPACE INVADERS - PEGASUS"
        FCB 0

        END START

