; players.asm - Modulo dos jogadores: animacoes, pulo e colisao dos golpes
; Separa a FISICA da partida do desenho (sprites.asm) e do laco de entrada
; (engine.asm). Tres responsabilidades:
;
;   atualizar_jogadores - chamada uma vez por tick (60 Hz). Decrementa os
;       temporizadores de golpe e de piscada, avanca a parabola do pulo e
;       devolve ao estado PARADO quem terminou de andar.
;   atacar_jogador1/2   - chamada no instante do soco ou do chute. Decide se
;       o golpe acertou (alcance em x, diferenca em y e defesa do oponente),
;       aplica 1 de dano e, se a energia zerar, fecha o round.
;   reset_partida       - recoloca lutadores, energia e cronometro no inicio
;       de um round novo.
;
; Convencao de coordenadas: y cresce PARA CIMA; o chao e y=100 e o apice do
; pulo e y=160 (ver pular_jogador1/2).

EXTERN cor                                      ; cor corrente da biblioteca grafica
EXTERN jog1_x, jog1_y, jog2_x, jog2_y
EXTERN jog1_estado, jog2_estado, jog1_direcao, jog2_direcao
EXTERN j1_pulo, j2_pulo
EXTERN jog1_vida, jog2_vida
EXTERN rounds_jog1, rounds_jog2, round_atual, estado_jogo, vencedor_partida
EXTERN tempo_minutos, tempo_segundos
EXTERN hud_sujo                                 ; avisa engine.asm para redesenhar o HUD
EXTERN line, circle                             ; primitivas graficas (nao usadas diretamente aqui)
GLOBAL atualizar_jogadores, atacar_jogador1, atacar_jogador2, reset_partida
GLOBAL j1_hit_mod, j2_hit_mod

; Espelho das constantes de main.asm (cada .asm e montado separadamente)
ESTADO_PARADO EQU 0
ESTADO_ANDANDO EQU 1
ESTADO_SOCO EQU 2
ESTADO_CHUTE EQU 3
ESTADO_PULANDO EQU 4
ESTADO_ABAIXADO EQU 5
ESTADO_ATINGIDO EQU 6
ESTADO_CAIDO EQU 7
TELA_LUTA EQU 1
TELA_GAMEOVER EQU 4
DIR_DIREITA EQU 0
DIR_ESQUERDA EQU 1


segment data
; Estado interno da fisica, nao visivel aos outros modulos:
;   *_agachado_mod - reservado para a defesa abaixada
;   *_timer_mod    - quadros restantes de travamento apos um golpe
;   *_no_chao      - 1 enquanto o lutador esta apoiado no chao
;   *_subindo      - 1 na fase de subida do pulo, 0 na descida
;   *_hit_mod      - quadros restantes de piscada por dano (lido por sprites.asm)
j1_agachado_mod DB 0
j2_agachado_mod DB 0
j1_pulando_mod DB 0
j2_pulando_mod DB 0
j1_timer_mod DB 0
j2_timer_mod DB 0
j1_no_chao DB 1
j2_no_chao DB 1
j1_subindo DB 0
j2_subindo DB 0
j1_hit_mod DB 0
j2_hit_mod DB 0
GLOBAL j1_hit_mod, j2_hit_mod

segment code
; -----------------------------------------------------------------------------
; atualizar_jogadores - um passo da simulacao. Chamada a cada tick do PIT.
atualizar_jogadores:
        CMP BYTE [j1_timer_mod],0               ; travamento do golpe de J1 ainda correndo?
        JE NEAR atualiza_j2
        DEC BYTE [j1_timer_mod]                 ; sim: consome um quadro
atualiza_j2:
        CMP BYTE [j2_timer_mod],0               ; mesmo para o jogador 2
        JE NEAR atualiza_pulos
        DEC BYTE [j2_timer_mod]
atualiza_pulos:
        CMP BYTE [j1_hit_mod],0                 ; piscada de dano de J1 ainda correndo?
        JE hit_j2_tick
        DEC BYTE [j1_hit_mod]                   ; consome um quadro da piscada
hit_j2_tick:
        CMP BYTE [j2_hit_mod],0
        JE hit_ticks_fim
        DEC BYTE [j2_hit_mod]
hit_ticks_fim:
        CALL pular_jogador1                     ; avanca a fase do pulo de cada lutador
        CALL pular_jogador2
        CMP BYTE [jog1_estado],ESTADO_ANDANDO   ; andar dura so um quadro: quem estava ANDANDO
        JNE NEAR termina_jog1
        MOV BYTE [jog1_estado],ESTADO_PARADO    ; volta a PARADO se a tecla nao for repressionada
termina_jog1:
        CMP BYTE [jog2_estado],ESTADO_ANDANDO
        JNE NEAR fim_anim
        MOV BYTE [jog2_estado],ESTADO_PARADO
fim_anim:
        RET

; pular_jogador1 - maquina de estados do pulo do jogador 1.
; Sobe 4 px por tick de y=96 ate y=160, depois desce 4 px por tick ate o
; chao (y=100), quando volta ao estado PARADO e libera um novo pulo.
pular_jogador1:
        CMP BYTE [jog1_estado],ESTADO_PULANDO   ; o jogador pediu um pulo neste quadro?
        JNE NEAR estado_j1_no_chao
        JMP inicia_fase_j1
estado_j1_no_chao:
        CMP BYTE [j1_no_chao],1                 ; nao, mas pode estar no ar terminando um pulo
        JE NEAR fim_pulo1                       ; esta no chao e nao pediu pulo: nada a fazer
inicia_fase_j1:
        CMP BYTE [j1_no_chao],1                 ; primeiro quadro do pulo?
        JNE NEAR fase_pulo1
        MOV BYTE [j1_no_chao],0                 ; sim: sai do chao...
        MOV BYTE [j1_subindo],1                 ; ...marca fase de subida...
        MOV WORD [jog1_y],96                    ; ...e inicia a subida logo acima do chao
fase_pulo1:
        CMP BYTE [j1_subindo],1                 ; esta subindo?
        JNE NEAR descer1
        ADD WORD [jog1_y],4                     ; sobe 4 px neste quadro
        CMP WORD [jog1_y],160                   ; passou do apice?
        JA NEAR fim_pulo1
        CMP WORD [jog1_y],160
        JB NEAR fim_pulo1
        MOV BYTE [j1_subindo],0                 ; chegou exatamente a 160: inverte para descida
        JMP fim_pulo1
descer1:
        SUB WORD [jog1_y],4                     ; descendo 4 px por quadro
        CMP WORD [jog1_y],100                   ; ainda acima do chao: continua caindo
        JA fim_pulo1
        MOV WORD [jog1_y],100                   ; grudou no chao: corrige o y...
        MOV BYTE [jog1_estado],ESTADO_PARADO    ; ...volta ao estado PARADO...
        MOV BYTE [j1_no_chao],1                 ; ...marca apoiado...
        MOV BYTE [j1_pulo],0                    ; ...e libera um novo pulo
fim_pulo1:
        RET

; -----------------------------------------------------------------------------
; pular_jogador2 - identica a do jogador 1, sobre as variaveis do jogador 2.
pular_jogador2:
        CMP BYTE [jog2_estado],ESTADO_PULANDO
        JNE NEAR estado_j2_no_chao
        JMP inicia_fase_j2
estado_j2_no_chao:
        CMP BYTE [j2_no_chao],1
        JE NEAR fim_pulo2
inicia_fase_j2:
        CMP BYTE [j2_no_chao],1
        JNE NEAR fase_pulo2
        MOV BYTE [j2_no_chao],0
        MOV BYTE [j2_subindo],1
        MOV WORD [jog2_y],96
fase_pulo2:
        CMP BYTE [j2_subindo],1
        JNE NEAR descer2
        ADD WORD [jog2_y],4
        CMP WORD [jog2_y],160
        JA NEAR fim_pulo2
        CMP WORD [jog2_y],160
        JB NEAR fim_pulo2
        MOV BYTE [j2_subindo],0
        JMP fim_pulo2
descer2:
        SUB WORD [jog2_y],4
        CMP WORD [jog2_y],100
        JA fim_pulo2
        MOV WORD [jog2_y],100
        MOV BYTE [jog2_estado],ESTADO_PARADO
        MOV BYTE [j2_no_chao],1
        MOV BYTE [j2_pulo],0
fim_pulo2:
        RET

; -----------------------------------------------------------------------------
; atacar_jogador1 - resolve um golpe do jogador 1 contra o jogador 2.
; Testes aplicados em ordem:
;   1) distancia horizontal entre 1 e 35 px, do lado para onde J1 olha;
;   2) distancia vertical de no maximo 55 px;
;   3) defesa: agachar anula soco, mas nao chute;
;   4) chute so alcanca alvo acima se a diferenca em y for <= 25 px.
; Passando por todos, tira 1 de energia e checa fim de round/partida.
atacar_jogador1:
        MOV AX,[jog2_x]                         ; AX = x do alvo (J2)
        MOV BX,[jog1_x]                         ; BX = x de quem ataca (J1)
        CMP BYTE [jog1_direcao],DIR_DIREITA     ; J1 esta olhando para a direita?
        JE NEAR frente1_direita
        MOV CX,BX                               ; olhando para a esquerda: o alvo tem de estar ATRAS
        SUB CX,AX
        CMP CX,1                                ; encostado demais (0 px) nao conta
        JB NEAR fim_ataque1
        CMP CX,35                               ; alcance maximo do golpe: 35 px
        JA NEAR fim_ataque1
        JMP verifica_y1
frente1_direita:                                ; olhando para a direita: alvo tem de estar a frente
        MOV CX,AX
        SUB CX,BX
        CMP CX,1
        JB NEAR fim_ataque1
        CMP CX, 35
        JA NEAR fim_ataque1
verifica_y1:
        MOV AX,[jog2_y]                         ; agora compara as alturas dos dois
        CMP AX,[jog1_y]                         ; calcula o modulo da diferenca de y...
        JAE y1_maior
        MOV BX,[jog1_y]
        SUB BX,AX
        MOV AX,BX
        JMP y1_checado
y1_maior:
        SUB AX,[jog1_y]
y1_checado:
        CMP AX,55                               ; ...e exige no maximo 55 px de desnivel
        JA NEAR fim_ataque1
        CMP BYTE [jog2_estado],ESTADO_ABAIXADO  ; o alvo esta agachado (defendendo)?
        JNE verifica_chute_aereo1
        CMP BYTE [jog1_estado],ESTADO_SOCO      ; agachado anula o SOCO (passa por cima)...
        JE NEAR fim_ataque1
        JMP aplica_dano1                        ; ...mas o chute ainda acerta
verifica_chute_aereo1:
        CMP BYTE [jog1_estado],ESTADO_CHUTE     ; quem ataca esta chutando?
        JNE aplica_dano1
        MOV AX,[jog2_y]                         ; chute nao alcanca alvo muito acima:
        CMP AX,[jog1_y]
        JAE alvo_acima_j1
        JMP aplica_dano1
alvo_acima_j1:
        SUB AX,[jog1_y]
        CMP AX,25                               ; limite de 25 px de desnivel para o chute
        JA NEAR fim_ataque1
        ; --- Acertou: aplica o dano e verifica o fim do round ---
aplica_dano1:
        CMP BYTE [jog2_vida],0                  ; alvo ja esta sem energia: nada a fazer
        JE NEAR fim_ataque1
        DEC BYTE [jog2_vida]                    ; 1 unidade de dano por golpe
        MOV BYTE [hud_sujo],1                   ; pede redesenho da barra de energia
        MOV BYTE [jog2_estado],ESTADO_ATINGIDO  ; alvo entra em estado ATINGIDO...
        MOV BYTE [j2_hit_mod],8                 ; ...e pisca em branco por 8 quadros
        CMP BYTE [jog2_vida],0                  ; o golpe zerou a energia do alvo?
        JNE NEAR fim_ataque1
        INC BYTE [rounds_jog1]                  ; sim: J1 ganhou o round
        CMP BYTE [rounds_jog1],2                ; ja venceu 2 rounds (melhor de 3)?
        JAE NEAR partida1
        INC BYTE [round_atual]                  ; nao: avanca para o round seguinte...
        CALL reset_partida                      ; ...e reinicia as posicoes e a energia
        JMP fim_ataque1
partida1:
        MOV BYTE [vencedor_partida],1           ; venceu a partida: J1 e o vencedor...
        MOV BYTE [estado_jogo],TELA_GAMEOVER    ; ...e o jogo vai para a tela de fim
fim_ataque1:
        RET

; -----------------------------------------------------------------------------
; atacar_jogador2 - espelho exato de atacar_jogador1, com os papeis trocados.
atacar_jogador2:
        MOV AX,[jog1_x]
        MOV BX,[jog2_x]
        CMP BYTE [jog2_direcao],DIR_DIREITA
        JE NEAR frente2_direita
        MOV CX,BX
        SUB CX,AX
        CMP CX,1
        JB NEAR fim_ataque2
        CMP CX,35
        JA NEAR fim_ataque2
        JMP verifica_y2
frente2_direita:
        MOV CX,AX
        SUB CX,BX
        CMP CX,1
        JB NEAR fim_ataque2
        CMP CX,35
        JA NEAR fim_ataque2
verifica_y2:
        MOV AX,[jog1_y]
        CMP AX,[jog2_y]
        JAE y2_maior
        MOV BX,[jog2_y]
        SUB BX,AX
        MOV AX,BX
        JMP y2_checado
y2_maior:
        SUB AX,[jog2_y]
y2_checado:
        CMP AX,55
        JA NEAR fim_ataque2
        CMP BYTE [jog1_estado],ESTADO_ABAIXADO
        JNE verifica_chute_aereo2
        CMP BYTE [jog2_estado],ESTADO_SOCO
        JE NEAR fim_ataque2
        JMP aplica_dano2
verifica_chute_aereo2:
        CMP BYTE [jog2_estado],ESTADO_CHUTE
        JNE aplica_dano2
        MOV AX,[jog1_y]
        CMP AX,[jog2_y]
        JAE alvo_acima_j2
        JMP aplica_dano2
alvo_acima_j2:
        SUB AX,[jog2_y]
        CMP AX,25
        JA NEAR fim_ataque2
aplica_dano2:
        CMP BYTE [jog1_vida],0
        JE NEAR fim_ataque2
        DEC BYTE [jog1_vida]
        MOV BYTE [hud_sujo],1
        MOV BYTE [jog1_estado],ESTADO_ATINGIDO
        MOV BYTE [j1_hit_mod],8
        CMP BYTE [jog1_vida],0
        JNE NEAR fim_ataque2
        INC BYTE [rounds_jog2]
        CMP BYTE [rounds_jog2],2
        JAE NEAR partida2
        INC BYTE [round_atual]
        CALL reset_partida
        JMP fim_ataque2
partida2:
        MOV BYTE [vencedor_partida],2
        MOV BYTE [estado_jogo],TELA_GAMEOVER
fim_ataque2:
        RET

; -----------------------------------------------------------------------------
; reset_partida - prepara um round novo: energia cheia, cronometro em 3:00,
; lutadores nas posicoes iniciais, olhando um para o outro, e todo o estado
; interno (pulo, agachamento, piscada) zerado.
reset_partida:
        MOV BYTE [jog1_vida],10                 ; energia cheia (ENERGIA_INICIAL)
        MOV BYTE [jog2_vida],10
        MOV BYTE [hud_sujo],1                   ; forca o redesenho do HUD
        MOV BYTE [tempo_minutos],3              ; cronometro volta para 3:00
        MOV BYTE [tempo_segundos],0
        MOV WORD [jog1_x],150                   ; J1 no lado esquerdo da arena
        MOV WORD [jog1_y],100
        MOV WORD [jog2_x],490                   ; J2 no lado direito da arena
        MOV WORD [jog2_y],100
        MOV BYTE [jog1_estado],ESTADO_PARADO
        MOV BYTE [jog2_estado],ESTADO_PARADO
        MOV BYTE [jog1_direcao],DIR_DIREITA     ; cada um olhando para o oponente
        MOV BYTE [jog2_direcao],DIR_ESQUERDA
        MOV BYTE [j1_agachado_mod],0
        MOV BYTE [j2_agachado_mod],0
        MOV BYTE [j1_no_chao],1
        MOV BYTE [j2_no_chao],1
        MOV BYTE [j1_subindo],0
        MOV BYTE [j2_subindo],0
        MOV BYTE [j1_hit_mod],0
        MOV BYTE [j2_hit_mod],0
        RET
