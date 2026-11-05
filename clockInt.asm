EXTERN tique, segundo, minuto, hora, flag_update, flag_tick
GLOBAL ClockINT

eoi EQU 20h
TICKS_POR_SEG EQU 60            ; PIT reprogramado para 60 Hz (ver init.asm)

segment data
segment code
ClockINT: ; Interruption handler fornecido no código do ClassRoom
        PUSH    AX
        PUSH    DS
        MOV     AX,data
        MOV     DS,AX

        MOV     byte [flag_tick],1      ; passo do jogo (60 Hz)
        INC     byte [tique]
        CMP     byte [tique],TICKS_POR_SEG
        JB      FimClock
        MOV     byte [tique],0
        INC     byte [segundo]
        MOV     byte [flag_update], 1
        CMP     byte [segundo],60
        JB      FimClock
        MOV     byte [segundo],0
        INC     byte [minuto]
        CMP     byte [minuto],60
        JB      FimClock
        MOV     byte [minuto],0
        INC     byte [hora]
        CMP     byte [hora],24
        JB      FimClock
        MOV     byte [hora],0

FimClock:
        MOV		AL,eoi						; Carrega o AL com a byte de End of Interruption, -> 20h por default						
	    OUT		20h,AL						; Livera o PIC que está na porta 20h
	    POP		DS							; Reestablece os registradores salvos na pilha na linha 46
	    POP		AX
	    IRET								; Retorna da interrupção