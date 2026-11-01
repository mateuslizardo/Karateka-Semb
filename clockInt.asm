EXTERN tique, segundo, minuto, hora, flag_update
GLOBAL ClockINT

eoi EQU 20h

segment data
segment code
ClockINT: ; Interruption handler fornecido no código do ClassRoom
        PUSH    AX
        PUSH    DS
        MOV     AX,data
        MOV     DS,AX

        INC     byte [tique]
        CMP     byte [tique],18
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