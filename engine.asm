EXTERN cor, cor_jog1, cor_jog2
EXTERN plot_xy, line, circle, full_circle, cursor, caracter
; Contrato de estado com o modulo de fisica
EXTERN jog1_x, jog1_y, jog2_x, jog2_y
EXTERN jog1_estado, jog2_estado
EXTERN jog1_direcao, jog2_direcao
EXTERN jog1_vida, jog2_vida
GLOBAL engine

; Constantes de estado dos lutadores
ESTADO_PARADO   EQU 0   ; Parado / repouso
ESTADO_ANDANDO  EQU 1   ; Em movimento / andando
ESTADO_SOCO     EQU 2   ; Desferindo soco
ESTADO_CHUTE    EQU 3   ; Desferindo chute
ESTADO_DEFESA   EQU 4   ; Em posicao de guarda / defesa
ESTADO_ATINGIDO EQU 5   ; Atingido / sofrendo dano
ESTADO_CAIDO    EQU 6   ; Caido no chao / nocauteado

; Constantes de direcao (para onde o lutador esta olhando)
DIR_DIREITA     EQU 0   ; Olhando para a direita
DIR_ESQUERDA    EQU 1   ; Olhando para a esquerda

segment data

segment code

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
