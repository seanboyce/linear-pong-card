;BEGIN ATTINY10 init. Run at 1Mhz (e.g. CKDIV8 enabled)

;Set up our interrupt vectors
.CSEG
.ORG 0
RJMP RESET ; Reset Handler -- used for handling reset vector
RJMP RESET ; IRQ0 Handler -- not used
RJMP player_button ; PCINT0 Handler handle players pressing buttons.
RJMP RESET ; Timer0 Capture Handler -- not used
RJMP RESET ; Timer0 Overflow Handler -- not used
RJMP timer_tick ; Timer0 Compare A Handler
RJMP RESET ; Timer0 Compare B Handler -- not used
RJMP RESET ; Analog Comparator Handler -- not used
RJMP RESET ; Watchdog Interrupt Handler -- not used
RJMP RESET ; VCC level monitor -- not used
RJMP RESET ; ADC Conversion complete -- not used

RESET:

;Set up stack -- so our subroutine and interrupts will work. The MCU should set this up automatically, but the datasheet specifies that the correct practice is to do it explicitly
; We start the stack from the top of SRAM.
LDI	R16,LOW(RAMEND)		; load low byte of RAMEND into r16
OUT	SPL,R16			; store r16 in stack pointer low
LDI	R16,HIGH(RAMEND)	; load high byte of RAMEND into r16
OUT	SPH,R16			; store r16 in stack pointer high

LDI R16, (0<<SM2) | (1<<SM1) | (0<<SM0) | (1<<SE) 
OUT SMCR, R16 ; Set sleep mode to power down, and enable sleep. No need for WDT or idle, we'd wake on pin change interrupt.

LDI R16, (1<<PRADC)
OUT PRR, R16 ; Disable ADC to save power, we're not using it.

LDI R16, (1<<ACD)
OUT ACSR, R16 ; Disable analog comparator to save power, we're not using it.

LDI R16, 0b00000011
OUT DDRB, r16 ; PB0, PB1 are outputs. Rest are inputs (player controls).

LDI R16, (1<<PCIE0)
OUT PCICR, R16 ; enable pin change interrupts

LDI R16,(1<<PCINT2) | (1<<PCINT3)
OUT PCMSK, R16 ; enable pin change interrupts on pins PB2 and PB3.

CLR r17 ; r17 is a temp register always set to 0x00 after use
LDI r18, 0x00; Button state
LDI r19, 0x00; Player 1 timer
LDI r20, 0x00; Player 2 timer
LDI r21, 0x00; Game state. Bit 7 set: 2 players. Bit 7 cleared: 1 player. Bit 6 set: decrease direction. Bit 6 cleared: increase direction. Bit 5 set: P1 lose. Bit 4 set: P2 lose. B3 set: tick ready. B3 cleared: no tick ready.
LDI r24, 0x00 ; just some spare temp registers, we have plenty left so we use these for timer compare state and some TM1640 stuff
LDI r25, 0x00 ; just some spare temp registers, we have plenty left so we use these for timer compare state and some TM1640 stuff

;END ATTINY10 init.

SEI ;enable interrupts, all systems are good to go now.

SLEEP ; Sleep until pin change interrupt on player buttons to select number of players


SBRC r18, 2
SBR r21,0b10000000 ; if player 2 pressed the button to start the game, it's a 2-player game
CLR r19
CLR r20 ; Shouldn't matter, but button press timers should start at zero

;BEGIN TM1640 init
SBI PORTB,PINB0 ; TM1640 driver expects DATA HIGH at start 
SBI PORTB,PINB1 ; TM1640 driver expects CLK HIGH at start 
CLR r23 ; now, we make sure the playing field is clear, SRAM can have an unknown state at boot
LDI r22, 0b11000000
RCALL TM1640
INC r22
RCALL TM1640
INC r22
RCALL TM1640
INC r22
RCALL TM1640
;END TM1640 init

;Init game
LDI r22, 0b11000000 ; grid 1
LDI r23, 0x01 ; ball position 1
LDI r26, 0x09 ; This sets the timer when a player can hit the ball.


LDI R16, (0<<SM2) | (0<<SM1) | (0<<SM0) | (1<<SE) 
OUT SMCR, R16 ; Set sleep mode to idle, now that the game has started. The timer needs to run!
LDI R16, 0x01
OUT OCR0AH, R16
LDI r16, 0xFF
OUT OCR0AL, R16 ; Set initial game timer to start at 212 milliseconds per tick (easy)

LDI R16, (1<<OCIE0A); enable interrupt on timer compare
OUT TIMSK0, R16

LDI R16, (0<<WGM00) | (0<<WGM01) ; Explicitly set waveform generation mode registers in TCCR0A
OUT TCCR0A, R16

LDI R16, (0<<CS00) | (0<<CS01) | (1<<CS02) | (1<<WGM02) | (0<<WGM03); CKDIV 256, each tick a bit under a millisecond. CTC mode enabled so timer will clear on compare match.
OUT TCCR0B, R16 ; Start timer
CLR r18
LDI R16,(1<<PCINT2) | (1<<PCINT3)
OUT PCMSK, R16 ; enable pin change interrupts on pins PB2 and PB3.

MAIN: ; main loop begins

SLEEP
SBRS r21, 3 ;if no tick ready, we only wake to process player button press. Back to sleep!
RJMP MAIN

GAME_TICK: ; this loop moves the game state forward 1 tick.
CBR r21, 0b00001000 ; clear timer tick ready bit
; First, check if someone has lost the game or hit the ball
CPI r22, 0b11000000 ; are we in the player 1 home grid?
BRNE not_p1
RCALL p1_lose_check
SBRC r21, 5
RJMP player_1_loss
RCALL p1_hit_check ; If player 1 has not lost and the ball is in their grid, they can possibly hit it.


not_p1:
CPI r22, 0b11000011 ; are we in the player 2 home grid?
BRNE not_p2
RCALL p2_lose_check
SBRC r21, 4
RJMP player_2_loss
RCALL p2_hit_check ; if player 2 has not lost, and the ball is in their grid, they can possibly hit it.

not_p2:
;Move the game forward one tick
SBRS r21, 6 ; are we actually decreasing the state?
RJMP increase_state ; Nope, jump to increase

CPI r23, 0b00000001 ; decrease state
BRNE notmin
CLR r23  ; OK, if we are at the min LED on this grid, we need to clear the LEDs on the grid before moving to the next grid.
RCALL TM1640
LDI r23, 0b10000000
DEC r22
RJMP tick_increase_done
notmin:
ROR r23
RJMP tick_increase_done

increase_state:
CPI r23, 0b10000000
BRNE notmax
CLR r23 ; OK, if we are at the max LED on this grid, we need to clear the LEDs on the grid before moving to the next grid.
RCALL TM1640
INC r23 ; Ok now set it to 0x01
INC r22 ; next grid
RJMP tick_increase_done
notmax:
ROL r23
CBR r23,0b00000001 ; Carry bit could be rotated in, was annoying.

tick_increase_done: ;done processing tick graphics
RCALL TM1640 ; Actually display the graphics. Then, handle button states and process counters.

CPSE r19, r17 ;compare and skip decrement if zero, decrementing button timers for both players.
DEC r19
CPSE r20, r17
DEC r20

IN r16, PCMSK  ; clear interrupt enable on player 2 button
; If a player's timer is clear, set the pin change interrupt to trigger if they press a button 
CPSE r19, r17 ;compare and skip decrement if zero, decrementing button timers for both players.
SBR r16, 0b0001000 ; set interrupt enable on player 1 button
CPSE r20, r17 ;compare and skip decrement if zero, decrementing button timers for both players.
SBR r16, 0b0000100 ; set interrupt enable on player 2 button
OUT PCMSK, r16

p1_press_state:
CPSE r19, r17 ;compare and skip if p1 button press timer is zero
RJMP p2_press_state ; if not, p1 can't press a button yet, so we move on
SBRC r18, 1; if so, check if they pressed a button
LDI r19, 0x09 ; if so, set their button press timer to 9 ticks

p2_press_state:
CPSE r20, r17 ;compare and skip if p2 button press timer is zero
RJMP end_tick ; if not, p2 can't press a button yet, so we move on
SBRC r18, 2; if so, check if they pressed a button
LDI r20, 0x09 ; if so, set their button press timer to 9 ticks

end_tick:
CLR R18
RJMP MAIN ; restart main loop

player_1_loss:
SLEEP
RJMP RESET ; Could play a p2 win animation instead

player_2_loss:
SLEEP
RJMP RESET ; Could play a p1 win animation instead

p1_hit_check:
CPI r23, 0b00010000 ; must be in last 4 positions to hit
BRSH p1_not_hit
CPSE r19, r26; their hit timer must be equal to 5 for a hit to be processed.
RET ; r19 != r26 so return!
CBR r21, 0b01000000 ; set ball movement away from player 1
; Speedup the game
IN r24, OCR0AL ; game gets faster every time a player presses a button. I think we can just read the lower OCR0A here.
IN r25, OCR0AH ; This speedup function could maybe be moved to the main loop if it's causing too much slowdown here, but seems fine in testing.
CPI r25, 0x01
BREQ p1_bigtimer_speedup
CPI r24, 0x30
BRSH p1_smalltimer_subtract
RET ; return if timerH is 0x00 and timerL is less than or equal to 0x30 (game is going fast enough)

p1_bigtimer_speedup:
CPI r24, 0x0F
BRSH p1_smalltimer_subtract
LDI r16, 0xFF
OUT OCR0AH, R17
OUT OCR0AL, R16
RET

p1_smalltimer_subtract:
CPI r24, 0x0E
BRLO p1_not_hit ; this just returns
SUBI R24, 0x0E
OUT OCR0AH, r25
OUT OCR0AL, r24
RET
p1_not_hit:
RET

p2_hit_check:
CPI r23, 0b00010000 ; must be in last 4 positions to hit
BRLO p2_not_hit
SBRS r21,7 ; check if player 2 exists
SBR r21, 0b01000000 ; if not, set ball movement toward player 1
CPSE r20, r26 ; otherwise, their hit timer must be equal to 5 for a hit to be processed.
RET ; r19 != r26 so return!
SBR r21, 0b01000000 ; set ball movement toward player 1
;Speedup the game
IN r24, OCR0AL ; game gets faster every time a player presses a button. I think we can just read the lower OCR0A here.
IN r25, OCR0AH ; This speedup function could maybe be moved to the main loop if it's causing too much slowdown here.
CPI r25, 0x01
BREQ p2_bigtimer_speedup
CPI r24, 0x30
BRSH p2_smalltimer_subtract
RET ; return if timerH is 0x00 and timerL is less than or equal to 0x30 (game is going fast enough)

p2_bigtimer_speedup:
CPI r24, 0x0F
BRSH p2_smalltimer_subtract
LDI r16, 0xFF
OUT OCR0AH, R17
OUT OCR0AL, R16
RET

p2_smalltimer_subtract:
CPI r24, 0x0E
BRLO p2_not_hit ; just return
SUBI R24, 0x0E
OUT OCR0AH, r25
OUT OCR0AL, r24
RET
p2_not_hit:
RET

timer_tick:
SBR r21, 0b00001000; set ready to process tick
RETI ; do processing in the main loop to keep time spent in interrupts down, e.g. because player buttons won't work while interrupts are disabled.

player_button:
SBIC PINB, 3
RJMP not_pressed_p1
IN r16, PCMSK
CBR r16, 0b0001000 ; clear interrupt enable on player 1 button
OUT PCMSK, R16
SBR r18, 0b00000010 ; player 1 pressed button 
not_pressed_p1:
SBIC PINB, 2
RJMP done_button
IN r16, PCMSK  ; clear interrupt enable on player 2 button
CBR r16, 0b0000100 ; clear interrupt enable on player 2 button
OUT PCMSK, r16
SBR r18, 0b00000100 ; player 2 pressed button 
done_button:
RETI

p1_lose_check:
SBRS r21, 6
RET ; ball is moving away from player 1 (increasing), return
SBRC r23,0 ; if bit 0 is set, and the ball is moving towards player 1, they lose
SBR r21, 0b00100000 ; player 1 loses
RET

p2_lose_check:
SBRS r21, 7; skip check if there is no player 2
RET
SBRC r21, 6
RET ; ball is moving away from player 2 (decreasing), return
SBRC r23,7 ; if bit 7 is set, and the ball is moving towards player 2, they lose
SBR r21, 0b00010000 ; player 2 loses
RET

;TM1640 driver. PB1 CLK, PB0 DATA. Format is Command 1, Command 2 + Data, Command 3.
TM1640:
;send Command1
CBI PORTB,PINB0 ; set data LOW, indicating a new command is about to start (CLK should already be HIGH).
LDI R25, 0x01
LDI R24, 0b01000100

bitbang1:
CBI PORTB,PINB1 ; set CLK LOW. Data must be loaded in while CLK is LOW
SBRC r24, 0 ; check if top (leftmost) bit of data is low
SBI PORTB,PINB0 ; if not, set DATA HIGH
SBRS r24, 0 ; check if first bit of data is high
CBI PORTB,PINB0 ; if not, set DATA LOW
NOP
SBI PORTB,PINB1 ; set CLK HIGH to latch in data bit
SBRC R25, 7
RJMP TM1640_2
ROR R24
ROL R25
RJMP bitbang1

TM1640_2:
;send Command2
CBI PORTB,PINB1 ; set CLK LOW
NOP
CBI PORTB,PINB0 ; set DATA LOW
NOP
SBI PORTB,PINB1 ; set CLK HIGH
NOP
SBI PORTB,PINB0 ; set DATA HIGH while CLK is HIGH to indicate command finished.
MOV R24, R22
LDI R25, 0x01
CBI PORTB,PINB0 ; set data LOW, indicating a new command is about to start (CLK should already be HIGH).
NOP

bitbang2:
CBI PORTB,PINB1 ; set CLK LOW. Data must be loaded in while CLK is LOW
SBRC r24, 0 ; check if top (leftmost) bit of data is low
SBI PORTB,PINB0 ; if not, set DATA HIGH
SBRS r24, 0 ; check if first bit of data is high
CBI PORTB,PINB0 ; if not, set DATA LOW
NOP
SBI PORTB,PINB1 ; set CLK HIGH to latch in data bit
SBRC R25, 7
RJMP TM1640_3
ROR R24
ROL R25
RJMP bitbang2

TM1640_3: ;do not set command as finished here, there's no command stop + command start sequence between command 2 and data.
;Send Data
MOV R24, R23
LDI R25, 0x01

bitbang3:
CBI PORTB,PINB1 ; set CLK LOW. Data must be loaded in while CLK is LOW
SBRC r24, 0 ; check if top (leftmost) bit of data is low
SBI PORTB,PINB0 ; if not, set DATA HIGH
SBRS r24, 0 ; check if first bit of data is high
CBI PORTB,PINB0 ; if not, set DATA LOW
NOP
SBI PORTB,PINB1 ; set CLK HIGH to latch in data bit
SBRC R25, 7
RJMP TM1640_4
ROR R24
ROL R25
RJMP bitbang3

TM1640_4:
;Send Command 3
CBI PORTB,PINB1 ; set CLK LOW
NOP
CBI PORTB,PINB0 ; set DATA LOW
NOP
SBI PORTB,PINB1 ; set CLK HIGH
NOP
SBI PORTB,PINB0 ; set DATA HIGH while CLK is HIGH to indicate command finished.
LDI R24, 0b10001000
LDI R25, 0x01
CBI PORTB,PINB0 ; set data LOW, indicating a new command is about to start (CLK should already be HIGH).
NOP

bitbang4:
CBI PORTB,PINB1 ; set CLK LOW. Data must be loaded in while CLK is LOW
SBRC r24, 0 ; check if top (leftmost) bit of data is low
SBI PORTB,PINB0 ; if not, set DATA HIGH;BEGIN ATTINY10 init. Run at 1Mhz (e.g. CKDIV8 enabled)
SBRS r24, 0 ; check if first bit of data is high
CBI PORTB,PINB0 ; if not, set DATA LOW
NOP
SBI PORTB,PINB1 ; set CLK HIGH to latch in data bit
SBRC R25, 7
RJMP done_bitbanging
ROR R24
ROL R25
RJMP bitbang4

done_bitbanging:
CBI PORTB,PINB1 ; set CLK LOW
NOP
CBI PORTB,PINB0 ; set DATA LOW
NOP
SBI PORTB,PINB1 ; set CLK HIGH
NOP
SBI PORTB,PINB0 ; set DATA HIGH while CLK is HIGH to indicate command finished.
RET
