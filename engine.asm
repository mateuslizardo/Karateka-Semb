EXTERN cor, cor_jog1, cor_jog2
EXTERN plot_xy, line, circle, full_circle, cursor, caracter
; Contrato de estado com o modulo de fisica
EXTERN jog1_x, jog1_y, jog2_x, jog2_y
EXTERN jog1_estado, jog2_estado
EXTERN jog1_direcao, jog2_direcao
EXTERN jog1_vida, jog2_vida
EXTERN estado_jogo, round_atual, rounds_jog1, rounds_jog2, vencedor_partida
EXTERN tempo_minutos, tempo_segundos
GLOBAL engine

; Constantes Gerais do Jogo (ProjetoASM_2026_2.pdf)
ENERGIA_INICIAL     EQU 10  ; 10 unidades de energia por round (PDF pag. 1)
TEMPO_ROUND_MIN_INI EQU 3   ; Duracao maxima de 3 minutos por round (PDF pag. 1)
ROUNDS_PARA_VENCER  EQU 2   ; Melhor de 3 rounds (PDF pag. 1)

; Telas / Estados gerais do jogo
TELA_MENU           EQU 0
TELA_LUTA           EQU 1
TELA_PAUSA          EQU 2   ; Tecla P (PDF pag. 3, Req. 7)
TELA_CONFIRMA_SAIDA EQU 3   ; Tecla Q -> Y/N (PDF pag. 2, Req. 6)
TELA_GAMEOVER       EQU 4   ; Fim de partida (PDF pag. 2, Req. 5)

; Constantes de estado dos lutadores
ESTADO_PARADO       EQU 0   ; Parado / repouso
ESTADO_ANDANDO      EQU 1   ; Em movimento / andando
ESTADO_SOCO         EQU 2   ; Desferindo soco (T / M)
ESTADO_CHUTE        EQU 3   ; Desferindo chute (R / N)
ESTADO_PULANDO      EQU 4   ; Pulo / mecanismo de defesa (W / Seta cima)
ESTADO_ABAIXADO     EQU 5   ; Abaixado / mecanismo de defesa (S / Seta baixo)
ESTADO_ATINGIDO     EQU 6   ; Atingido / sofrendo dano
ESTADO_CAIDO        EQU 7   ; Caido no chao / nocauteado

; Constantes de direcao (para onde o lutador esta olhando)
DIR_DIREITA         EQU 0   ; Olhando para a direita
DIR_ESQUERDA        EQU 1   ; Olhando para a esquerda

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

; beyond intelligence
print_player_1:
