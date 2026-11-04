EXTERN cor, cor_jog1, cor_jog2
EXTERN plot_xy, line, circle, full_circle, cursor, caracter
GLOBAL engine

segment data
; Constantes e variaveis do motor grafico

segment code
;-----------------------------------------------------------------------------
; Funcao principal / inicializacao do motor grafico
;-----------------------------------------------------------------------------
engine:
        PUSH    BP
        MOV     BP,SP
        PUSHF
        PUSH    AX
        PUSH    BX
        PUSH    CX
        PUSH    DX
        PUSH    SI
        PUSH    DI

        ; Inicializacao do motor grafico (cenario, sprites, etc.)

        POP     DI
        POP     SI
        POP     DX
        POP     CX
        POP     BX
        POP     AX
        POPF
        POP     BP
        RET
