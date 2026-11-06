; sprites.asm - Desenho e apagamento dos bonecos dos lutadores
; Modulo de sprites dos lutadores, isolado da logica da partida.
;
; TECNICA DE ANIMACAO (apaga-e-redesenha): o modo 12h nao tem pagina dupla
; barata aqui, entao cada quadro faz duas passadas:
;   1) apagar_sprites_mod  - redesenha a pose do quadro ANTERIOR usando a cor
;      do fundo, o que a faz desaparecer;
;   2) desenhar_sprites_mod - desenha a pose NOVA na cor do jogador e guarda
;      essa pose nas variaveis old*, para o proximo quadro poder apaga-la.
; Por isso o modulo guarda x, y, estado e direcao anteriores de cada lutador:
; apagar exige desenhar exatamente a mesma figura que foi desenhada antes.
;
; Coordenadas: o grafico usa y crescendo PARA CIMA (plot_xy faz 479-y).
; O chao da arena e y=100; o boneco e desenhado de y+1 para cima.

EXTERN cor, cor_jog1, cor_jog2, line, circle    ; cores e primitivas graficas (grafico.asm)
EXTERN jog1_x, jog1_y, jog2_x, jog2_y           ; posicao dos lutadores (main.asm)
EXTERN jog1_estado, jog2_estado, jog1_direcao, jog2_direcao
EXTERN j1_hit_mod, j2_hit_mod                   ; contadores de "piscada" ao levar dano (players.asm)
GLOBAL desenhar_sprites_mod, apagar_sprites_mod

; Espelho das constantes de estado definidas em main.asm. Precisam ser
; repetidas porque cada arquivo .asm e montado separadamente pelo NASM.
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
tem_anterior    DB 0                            ; 0 enquanto nao houver pose anterior (1o quadro)
old1_x          DW 0
old1_y          DW 0
old1_est        DB 0
old1_dir        DB 0
old2_x          DW 0
old2_y          DW 0
old2_est        DB 0
old2_dir        DB 0

segment code

; Apaga (desenha em preto) a pose anterior dos dois lutadores.
; Deve ser chamada ANTES de desenhar arena/HUD/sprites do frame.
apagar_sprites_mod:
        CMP     BYTE [tem_anterior],0           ; nada desenhado ainda: nada a apagar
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

; Desenha os dois lutadores na cor escolhida no menu
; e memoriza a pose para ser apagada no proximo frame.
desenhar_sprites_mod:
        MOV     AL,[cor_jog1]                   ; cor base do jogador 1...
        CMP     BYTE [j1_hit_mod],0             ; ...mas se ele acabou de ser atingido...
        JE      sprite_j1_cor
        MOV     AL,15                           ; ...pisca em branco intenso durante alguns quadros
sprite_j1_cor:
        MOV     [cor],AL
        MOV     AX,[jog1_x]
        MOV     BX,[jog1_y]
        MOV     DL,[jog1_estado]
        MOV     DH,[jog1_direcao]
        CALL    desenhar_boneco

        MOV     AL,[cor_jog2]                   ; mesma logica para o jogador 2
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

        MOV     AX,[jog1_x]                     ; A partir daqui: memoriza a pose deste quadro,
        MOV     [old1_x],AX
        MOV     AX,[jog1_y]
        MOV     [old1_y],AX
        MOV     AL,[jog1_estado]
        MOV     [old1_est],AL
        MOV     AL,[jog1_direcao]
        MOV     [old1_dir],AL

        MOV     AX,[jog2_x]                     ; para apagar_sprites_mod poder apaga-la depois.
        MOV     [old2_x],AX
        MOV     AX,[jog2_y]
        MOV     [old2_y],AX
        MOV     AL,[jog2_estado]
        MOV     [old2_est],AL
        MOV     AL,[jog2_direcao]
        MOV     [old2_dir],AL

        MOV     BYTE [tem_anterior],1           ; ja existe pose anterior valida
        RET

; desenhar_boneco
;   AX = x, BX = y (base, no chao), DL = estado, DH = direcao
; Usa a cor atual em [cor]. Preserva todos os registradores.
; ATENCAO: cada PUSH tem um POP correspondente; "line" (RET 8)
; e "circle" (RET 6) removem sozinhos os seus argumentos.
desenhar_boneco:
        PUSH    AX
        PUSH    BX
        PUSH    CX
        PUSH    DX
        PUSH    SI
        PUSH    DI

        MOV     SI,AX                   ; SI = x ; SI = x do lutador (eixo horizontal)
        MOV     DI,BX
        INC     DI                      ; DI = y da base do corpo ; DI = y da base do corpo, 1 px acima do chao
        MOV     CX,40                   ; altura do corpo ; altura padrao do tronco em pixels
        CMP     DL,ESTADO_ABAIXADO              ; esta agachado?
        JNE     altura_ok
        MOV     CX,22                   ; abaixado: corpo menor ; sim: tronco encurtado (mecanismo de defesa)
altura_ok:
        MOV     BX,DI
        ADD     BX,CX                   ; BX = y do topo do corpo ; BX = y do topo do tronco (base + altura)

        ; sombra: linha curta no chao, fixa em y=99, acompanha so o x.
        ; Fica aqui de proposito: apagar_sprites_mod chama esta mesma
        ; rotina com a cor do chao, entao a sombra e apagada junto com
        ; o resto da pose, sem estado extra. Como o y e fixo e jog_y
        ; sobe ate 160, a sombra permanece plantada durante o pulo.
        ; x do lutador e limitado a 25..615, logo x+-8 nunca estoura.
        MOV     AL,[cor]                        ; AL = cor corrente (cor do jogador ou do chao)
        PUSH    AX                      ; guarda a cor do corpo ; guarda para restaurar depois da sombra
        CMP     AL,6                    ; 6 = cor do chao: passe de apagar
        JE      sombra_cor_ok           ; (nao escurecer, senao nao apaga)
        MOV     BYTE [cor],0            ; preto: cinza 8 sobre o marrom 6,
                                        ; com 1 px, fica invisivel
sombra_cor_ok:
        MOV     AX,SI
        SUB     AX,10                           ; sombra: tres linhas horizontais de x-10 a x+10,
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
        PUSH    SI                              ; tronco: segmento vertical da base ate o topo
        PUSH    DI
        PUSH    SI
        PUSH    BX
        CALL    line

        ; cabeca: circulo r=7 acima do corpo
        MOV     AX,BX                           ; centro da cabeca: 8 px acima do topo do tronco
        ADD     AX,8
        PUSH    SI
        PUSH    AX
        PUSH    WORD 7                          ; raio 7 px
        CALL    circle

        ; braco (soco) ou perna (chute) estendido na direcao do lutador
        CMP     DL,ESTADO_SOCO                  ; o estado decide se ha membro estendido
        JE      ataque_soco
        CMP     DL,ESTADO_CHUTE
        JE      ataque_chute
        JMP     fim_boneco

ataque_soco:
        MOV     DI,BX
        SUB     DI,8                    ; altura do ombro ; soco: braco sai na altura do ombro
        JMP     desenha_ataque
ataque_chute:
        ADD     DI,14                   ; altura do quadril ; chute: perna sai na altura do quadril
desenha_ataque:
        MOV     AX,SI
        CMP     DH,DIR_DIREITA                  ; olhando para a direita?
        JNE     ataque_esq
        ADD     AX,30                           ; membro de 30 px para a direita...
        CMP     AX,639                          ; ...com limite na borda direita da tela
        JBE     ataque_x_ok
        MOV     AX,639
        JMP     ataque_x_ok
ataque_esq:
        SUB     AX,30                           ; ...ou para a esquerda, limitado em x=0
        JNS     ataque_x_ok
        XOR     AX,AX
ataque_x_ok:
        PUSH    SI                              ; linha do corpo (SI) ate a ponta do membro (AX)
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
