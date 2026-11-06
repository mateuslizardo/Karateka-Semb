EXTERN tique, segundo, minuto, hora, flag_update, flag_tick ; variaveis de tempo e flags (main.asm)
GLOBAL ClockINT

eoi EQU 20h                                     ; byte End Of Interrupt
TICKS_POR_SEG EQU 60            ; PIT reprogramado para 60 Hz (ver init.asm)

segment data
segment code
ClockINT: ; Interruption handler fornecido no código do ClassRoom
        PUSH    AX                              ; tratador nao pode destruir registrador algum
        PUSH    DS
        MOV     AX,data                         ; garante o DS do jogo dentro da interrupcao
        MOV     DS,AX

        ; --- Passo do jogo: um tick a cada interrupcao ---
        MOV     byte [flag_tick],1      ; passo do jogo (60 Hz)
        ; --- Relogio de tempo real: 60 tiques = 1 s; 60 s = 1 min; etc. ---
        ; Cada faixa so avanca quando a de baixo estoura (cascata).
        INC     byte [tique]                    ; conta os tiques dentro do segundo corrente
        CMP     byte [tique],TICKS_POR_SEG      ; ja fechou 60 tiques?
        JB      FimClock                        ; ainda nao: encerra aqui
        MOV     byte [tique],0                  ; fechou: reinicia a contagem de tiques...
        INC     byte [segundo]                  ; ...e soma um segundo
        MOV     byte [flag_update], 1           ; avisa o laco principal que passou 1 segundo
        CMP     byte [segundo],60               ; 60 segundos fecham um minuto?
        JB      FimClock
        MOV     byte [segundo],0
        INC     byte [minuto]                   ; soma um minuto
        CMP     byte [minuto],60
        JB      FimClock
        MOV     byte [minuto],0
        INC     byte [hora]                     ; soma uma hora
        CMP     byte [hora],24
        JB      FimClock
        MOV     byte [hora],0                   ; 24 h: volta a zero (meia-noite)

        ; Fim obrigatorio de qualquer tratador de interrupcao de hardware:
        ; avisar o PIC que a rotina acabou, senao nenhuma INT nova e aceita.
FimClock:
        MOV		AL,eoi						; Carrega o AL com a byte de End of Interruption, -> 20h por default						
	    OUT		20h,AL						; Livera o PIC que está na porta 20h
	    POP		DS							; Reestablece os registradores salvos na pilha na linha 46
	    POP		AX
	    IRET								; Retorna da interrupção