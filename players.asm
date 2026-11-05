; Modulo dos jogadores, animacoes e colisoes (Painel 8086/DOS)
EXTERN cor
EXTERN jog1_x, jog1_y, jog2_x, jog2_y
EXTERN jog1_estado, jog2_estado, jog1_direcao, jog2_direcao
EXTERN j1_pulo, j2_pulo
EXTERN jog1_vida, jog2_vida
EXTERN rounds_jog1, rounds_jog2, round_atual, estado_jogo, vencedor_partida
EXTERN tempo_minutos, tempo_segundos
EXTERN hud_sujo
EXTERN line, circle
GLOBAL atualizar_jogadores, atacar_jogador1, atacar_jogador2, reset_partida
GLOBAL j1_hit_mod, j2_hit_mod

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
atualizar_jogadores:
        CMP BYTE [j1_timer_mod],0
        JE NEAR atualiza_j2
        DEC BYTE [j1_timer_mod]
atualiza_j2:
        CMP BYTE [j2_timer_mod],0
        JE NEAR atualiza_pulos
        DEC BYTE [j2_timer_mod]
atualiza_pulos:
        CMP BYTE [j1_hit_mod],0
        JE hit_j2_tick
        DEC BYTE [j1_hit_mod]
hit_j2_tick:
        CMP BYTE [j2_hit_mod],0
        JE hit_ticks_fim
        DEC BYTE [j2_hit_mod]
hit_ticks_fim:
        CALL pular_jogador1
        CALL pular_jogador2
        CMP BYTE [jog1_estado],ESTADO_ANDANDO
        JNE NEAR termina_jog1
        MOV BYTE [jog1_estado],ESTADO_PARADO
termina_jog1:
        CMP BYTE [jog2_estado],ESTADO_ANDANDO
        JNE NEAR fim_anim
        MOV BYTE [jog2_estado],ESTADO_PARADO
fim_anim:
        RET

pular_jogador1:
        CMP BYTE [jog1_estado],ESTADO_PULANDO
        JNE NEAR estado_j1_no_chao
        JMP inicia_fase_j1
estado_j1_no_chao:
        CMP BYTE [j1_no_chao],1
        JE NEAR fim_pulo1
inicia_fase_j1:
        CMP BYTE [j1_no_chao],1
        JNE NEAR fase_pulo1
        MOV BYTE [j1_no_chao],0
        MOV BYTE [j1_subindo],1
        MOV WORD [jog1_y],96
fase_pulo1:
        CMP BYTE [j1_subindo],1
        JNE NEAR descer1
        ADD WORD [jog1_y],4
        CMP WORD [jog1_y],160
        JA NEAR fim_pulo1
        CMP WORD [jog1_y],160
        JB NEAR fim_pulo1
        MOV BYTE [j1_subindo],0
        JMP fim_pulo1
descer1:
        SUB WORD [jog1_y],4
        CMP WORD [jog1_y],100
        JA fim_pulo1
        MOV WORD [jog1_y],100
        MOV BYTE [jog1_estado],ESTADO_PARADO
        MOV BYTE [j1_no_chao],1
        MOV BYTE [j1_pulo],0
fim_pulo1:
        RET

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

atacar_jogador1:
        MOV AX,[jog2_x]
        MOV BX,[jog1_x]
        CMP BYTE [jog1_direcao],DIR_DIREITA
        JE NEAR frente1_direita
        MOV CX,BX
        SUB CX,AX
        CMP CX,20
        JB NEAR fim_ataque1
        CMP CX,75
        JA NEAR fim_ataque1
        JMP verifica_y1
frente1_direita:
        MOV CX,AX
        SUB CX,BX
        CMP CX,20
        JB NEAR fim_ataque1
        CMP CX,75
        JA NEAR fim_ataque1
verifica_y1:
        MOV AX,[jog2_y]
        CMP AX,[jog1_y]
        JAE y1_maior
        MOV BX,[jog1_y]
        SUB BX,AX
        MOV AX,BX
        JMP y1_checado
y1_maior:
        SUB AX,[jog1_y]
y1_checado:
        CMP AX,55
        JA NEAR fim_ataque1
        CMP BYTE [jog2_estado],ESTADO_ABAIXADO
        JNE verifica_chute_aereo1
        CMP BYTE [jog1_estado],ESTADO_SOCO
        JE NEAR fim_ataque1
        JMP aplica_dano1
verifica_chute_aereo1:
        CMP BYTE [jog1_estado],ESTADO_CHUTE
        JNE aplica_dano1
        MOV AX,[jog2_y]
        CMP AX,[jog1_y]
        JAE alvo_acima_j1
        JMP aplica_dano1
alvo_acima_j1:
        SUB AX,[jog1_y]
        CMP AX,25
        JA NEAR fim_ataque1
aplica_dano1:
        CMP BYTE [jog2_vida],0
        JE NEAR fim_ataque1
        DEC BYTE [jog2_vida]
        MOV BYTE [hud_sujo],1
        MOV BYTE [jog2_estado],ESTADO_ATINGIDO
        MOV BYTE [j2_hit_mod],8
        CMP BYTE [jog2_vida],0
        JNE NEAR fim_ataque1
        INC BYTE [rounds_jog1]
        CMP BYTE [rounds_jog1],2
        JAE NEAR partida1
        INC BYTE [round_atual]
        CALL reset_partida
        JMP fim_ataque1
partida1:
        MOV BYTE [vencedor_partida],1
        MOV BYTE [estado_jogo],TELA_GAMEOVER
fim_ataque1:
        RET

atacar_jogador2:
        MOV AX,[jog1_x]
        MOV BX,[jog2_x]
        CMP BYTE [jog2_direcao],DIR_DIREITA
        JE NEAR frente2_direita
        MOV CX,BX
        SUB CX,AX
        CMP CX,20
        JB NEAR fim_ataque2
        CMP CX,75
        JA NEAR fim_ataque2
        JMP verifica_y2
frente2_direita:
        MOV CX,AX
        SUB CX,BX
        CMP CX,20
        JB NEAR fim_ataque2
        CMP CX,75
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

reset_partida:
        MOV BYTE [jog1_vida],10
        MOV BYTE [jog2_vida],10
        MOV BYTE [hud_sujo],1
        MOV BYTE [tempo_minutos],3
        MOV BYTE [tempo_segundos],0
        MOV WORD [jog1_x],150
        MOV WORD [jog1_y],100
        MOV WORD [jog2_x],490
        MOV WORD [jog2_y],100
        MOV BYTE [jog1_estado],ESTADO_PARADO
        MOV BYTE [jog2_estado],ESTADO_PARADO
        MOV BYTE [jog1_direcao],DIR_DIREITA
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
