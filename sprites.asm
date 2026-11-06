; Modulo de sprites dos lutadores, isolado da logica da partida
; Coordenadas: o grafico usa y crescendo PARA CIMA (plot_xy faz 479-y).
; O chao da arena e y=100; o boneco e desenhado de y+1 para cima.
EXTERN cor, cor_jog1, cor_jog2, line, circle
EXTERN jog1_x, jog1_y, jog2_x, jog2_y
EXTERN jog1_estado, jog2_estado, jog1_direcao, jog2_direcao
EXTERN j1_hit_mod, j2_hit_mod
GLOBAL desenhar_sprites_mod, apagar_sprites_mod

ESTADO_PARADO   EQU 0
ESTADO_ANDANDO  EQU 1
ESTADO_SOCO     EQU 2
ESTADO_CHUTE    EQU 3
ESTADO_PULANDO  EQU 4
ESTADO_ABAIXADO EQU 5
ESTADO_ATINGIDO EQU 6
DIR_DIREITA     EQU 0

segment data
; Ultima pose desenhada de cada lutador (para apagar no frame seguinte)
tem_anterior    DB 0
old1_x          DW 0
old1_y          DW 0
old1_est        DB 0
old1_dir        DB 0
old2_x          DW 0
old2_y          DW 0
old2_est        DB 0
old2_dir        DB 0

segment code

;---------------------------------------------------------------
; Apaga (desenha em preto) a pose anterior dos dois lutadores.
; Deve ser chamada ANTES de desenhar arena/HUD/sprites do frame.
;---------------------------------------------------------------
apagar_sprites_mod:
        CMP     BYTE [tem_anterior],0
        JE      fim_apagar
        MOV     BYTE [cor],6            ; cor do chao: apagar em preto deixaria
                                        ; rastros pretos sobre o fundo marrom
        MOV     AX,[old1_x]
        MOV     BX,[old1_y]
        MOV     DL,[old1_est]
        MOV     DH,[old1_dir]
        CALL    desenhar_boneco
        MOV     AX,[old2_x]
        MOV     BX,[old2_y]
        MOV     DL,[old2_est]
        MOV     DH,[old2_dir]
        CALL    desenhar_boneco
fim_apagar:
        RET

;---------------------------------------------------------------
; Desenha os dois lutadores na cor escolhida no menu
; e memoriza a pose para ser apagada no proximo frame.
;---------------------------------------------------------------
desenhar_sprites_mod:
        MOV     AL,[cor_jog1]
        CMP     BYTE [j1_hit_mod],0
        JE      sprite_j1_cor
        MOV     AL,15
sprite_j1_cor:
        MOV     [cor],AL
        MOV     AX,[jog1_x]
        MOV     BX,[jog1_y]
        MOV     DL,[jog1_estado]
        MOV     DH,[jog1_direcao]
        CALL    desenhar_boneco

        MOV     AL,[cor_jog2]
        CMP     BYTE [j2_hit_mod],0
        JE      sprite_j2_cor
        MOV     AL,15
sprite_j2_cor:
        MOV     [cor],AL
        MOV     AX,[jog2_x]
        MOV     BX,[jog2_y]
        MOV     DL,[jog2_estado]
        MOV     DH,[jog2_direcao]
        CALL    desenhar_boneco

        MOV     AX,[jog1_x]
        MOV     [old1_x],AX
        MOV     AX,[jog1_y]
        MOV     [old1_y],AX
        MOV     AL,[jog1_estado]
        MOV     [old1_est],AL
        MOV     AL,[jog1_direcao]
        MOV     [old1_dir],AL

        MOV     AX,[jog2_x]
        MOV     [old2_x],AX
        MOV     AX,[jog2_y]
        MOV     [old2_y],AX
        MOV     AL,[jog2_estado]
        MOV     [old2_est],AL
        MOV     AL,[jog2_direcao]
        MOV     [old2_dir],AL

        MOV     BYTE [tem_anterior],1
        RET

;---------------------------------------------------------------
; desenhar_boneco
;   AX = x, BX = y (base, no chao), DL = estado, DH = direcao
; Usa a cor atual em [cor]. Preserva todos os registradores.
; ATENCAO: cada PUSH tem um POP correspondente; "line" (RET 8)
; e "circle" (RET 6) removem sozinhos os seus argumentos.
;---------------------------------------------------------------
desenhar_boneco:
        PUSH    AX
        PUSH    BX
        PUSH    CX
        PUSH    DX
        PUSH    SI
        PUSH    DI

        MOV     SI,AX                   ; SI = x
        MOV     DI,BX
        INC     DI                      ; DI = y da base do corpo
        MOV     CX,40                   ; altura do corpo
        CMP     DL,ESTADO_ABAIXADO
        JNE     altura_ok
        MOV     CX,22                   ; abaixado: corpo menor
altura_ok:
        MOV     BX,DI
        ADD     BX,CX                   ; BX = y do topo do corpo

        ; sombra: linha curta no chao, fixa em y=99, acompanha so o x.
        ; Fica aqui de proposito: apagar_sprites_mod chama esta mesma
        ; rotina com a cor do chao, entao a sombra e apagada junto com
        ; o resto da pose, sem estado extra. Como o y e fixo e jog_y
        ; sobe ate 160, a sombra permanece plantada durante o pulo.
        ; x do lutador e limitado a 25..615, logo x+-8 nunca estoura.
        MOV     AL,[cor]
        PUSH    AX                      ; guarda a cor do corpo
        CMP     AL,6                    ; 6 = cor do chao: passe de apagar
        JE      sombra_cor_ok           ; (nao escurecer, senao nao apaga)
        MOV     BYTE [cor],0            ; preto: cinza 8 sobre o marrom 6,
                                        ; com 1 px, fica invisivel
sombra_cor_ok:
        MOV     AX,SI
        SUB     AX,10
        PUSH    AX
        PUSH    WORD 97
        MOV     AX,SI
        ADD     AX,10
        PUSH    AX
        PUSH    WORD 97
        CALL    line
        MOV     AX,SI
        SUB     AX,10
        PUSH    AX
        PUSH    WORD 98
        MOV     AX,SI
        ADD     AX,10
        PUSH    AX
        PUSH    WORD 98
        CALL    line
        MOV     AX,SI
        SUB     AX,10
        PUSH    AX
        PUSH    WORD 99
        MOV     AX,SI
        ADD     AX,10
        PUSH    AX
        PUSH    WORD 99
        CALL    line
        POP     AX
        MOV     [cor],AL                ; restaura a cor do corpo

        ; corpo: (x,base) -> (x,topo)
        PUSH    SI
        PUSH    DI
        PUSH    SI
        PUSH    BX
        CALL    line

        ; cabeca: circulo r=7 acima do corpo
        MOV     AX,BX
        ADD     AX,8
        PUSH    SI
        PUSH    AX
        PUSH    WORD 7
        CALL    circle

        ; braco (soco) ou perna (chute) estendido na direcao do lutador
        CMP     DL,ESTADO_SOCO
        JE      ataque_soco
        CMP     DL,ESTADO_CHUTE
        JE      ataque_chute
        JMP     fim_boneco

ataque_soco:
        MOV     DI,BX
        SUB     DI,8                    ; altura do ombro
        JMP     desenha_ataque
ataque_chute:
        ADD     DI,14                   ; altura do quadril
desenha_ataque:
        MOV     AX,SI
        CMP     DH,DIR_DIREITA
        JNE     ataque_esq
        ADD     AX,30
        CMP     AX,639
        JBE     ataque_x_ok
        MOV     AX,639
        JMP     ataque_x_ok
ataque_esq:
        SUB     AX,30
        JNS     ataque_x_ok
        XOR     AX,AX
ataque_x_ok:
        PUSH    SI
        PUSH    DI
        PUSH    AX
        PUSH    DI
        CALL    line

fim_boneco:
        POP     DI
        POP     SI
        POP     DX
        POP     CX
        POP     BX
        POP     AX
        RET
