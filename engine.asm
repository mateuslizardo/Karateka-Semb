EXTERN cor, cor_jog1, cor_jog2
EXTERN plot_xy, line, circle, full_circle, cursor, caracter
; Contrato de estado com o modulo de fisica
EXTERN jog1_x, jog1_y, jog2_x, jog2_y
EXTERN jog1_estado, jog2_estado
EXTERN jog1_direcao, jog2_direcao
EXTERN jog1_vida, jog2_vida
EXTERN estado_jogo, round_atual, rounds_jog1, rounds_jog2, vencedor_partida
EXTERN tempo_minutos, tempo_segundos
EXTERN flag_update, flag_tick, hud_sujo, p_i, p_t, tecla, teclas_down
EXTERN atualizar_jogadores, atacar_jogador1, atacar_jogador2, reset_partida
EXTERN j1_hit_mod, j2_hit_mod
EXTERN desenhar_sprites_mod, apagar_sprites_mod, restore_system
GLOBAL engine
GLOBAL j1_pulo, j2_pulo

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

; scancodes set 1
SC_A EQU 1Eh
SC_D EQU 20h
SC_W EQU 11h
SC_S EQU 1Fh
SC_T EQU 14h
SC_R EQU 13h
SC_J EQU 24h
SC_L EQU 26h
SC_I EQU 17h
SC_K EQU 25h
SC_M EQU 32h
SC_N EQU 31h
SC_LEFT EQU 4Bh
SC_RIGHT EQU 4Dh
SC_UP EQU 48h
SC_DOWN EQU 50h
SC_P EQU 19h
SC_Q EQU 10h
SC_Y EQU 15h

segment data

j1_timer DB 0
j2_timer DB 0
j1_hit DB 0
j2_hit DB 0
j1_agachado DB 0
j2_agachado DB 0
j1_pulo DB 0
j2_pulo DB 0
j1_fase_pulo DB 0
j2_fase_pulo DB 0
estado_antes_pausa DB TELA_LUTA
digit_min DB '0'
digit_seg1 DB '0'
digit_seg2 DB '0'
frames_30hz DB 0
gameover_desenhado DB 0
pausa_desenhada DB 0
confirmacao_desenhada DB 0
round_mostrando DB 0
round_exibido DB 0
round_tempo DW 0
txt_sair    DB 'SAIR DO JOGO? (Y/N)'
txt_pausa   DB 'PAUSED - P CONTINUA'
txt_gameover DB 'GAME OVER'
txt_nova DB 'NOVA PARTIDA? (Y/N)'
txt_round1 DB 'ROUND 1'
txt_round2 DB 'ROUND 2'
txt_round3 DB 'ROUND 3'
txt_jogador1 DB 'JOGADOR 1 VENCEU'
txt_jogador2 DB 'JOGADOR 2 VENCEU'
txt_empate DB 'EMPATE'

segment code

engine:
engine_inicio:
        MOV     AX,0012h
        INT     10h
        CLI
        MOV     AX,[p_i]
        MOV     [p_t],AX
        STI
        MOV     BYTE [estado_jogo],TELA_LUTA
        MOV     BYTE [vencedor_partida],0
        CALL    reset_partida
        MOV     AX,0012h
        INT     10h
        CALL    desenhar_arena
        CALL    desenhar_hud
        CALL    desenhar_sprites_mod
loop_principal:
        CALL    ler_teclas
        MOV     AL,[estado_jogo]
        CMP     AL,TELA_PAUSA
        JE NEAR desenha_pausa
        CMP     AL,TELA_CONFIRMA_SAIDA
        JE NEAR desenha_confirmacao
        CMP     AL,TELA_GAMEOVER
        JE NEAR desenha_gameover
        CMP     BYTE [round_mostrando],1
        JE NEAR atualiza_anuncio_round
        MOV     AL,[round_atual]
        CMP     AL,[round_exibido]
        JE NEAR verifica_update
        CALL    iniciar_anuncio_round
        JMP     loop_principal
verifica_update:

        CMP     BYTE [flag_update],0
        JE NEAR verifica_tick
        MOV     BYTE [flag_update],0
        CALL    tick_tempo
        CALL    desenhar_hud
verifica_tick:
        CMP     BYTE [flag_tick],0
        JE NEAR loop_principal
        MOV     BYTE [flag_tick],0
        CALL    atualizar_teclas_pressionadas
        CALL    atualizar_animacoes
        CALL    atualizar_jogadores
        INC     BYTE [frames_30hz]
        CMP     BYTE [hud_sujo],0
        JE NEAR verifica_frame
        MOV     BYTE [hud_sujo],0
        CALL    desenhar_hud
verifica_frame:
        CMP     BYTE [frames_30hz],2
        JB NEAR loop_principal
        MOV     BYTE [frames_30hz],0
        CALL    desenhar_frame
        JMP     loop_principal

iniciar_anuncio_round:
        MOV     BYTE [round_mostrando],1
        MOV     AL,[round_atual]
        MOV     BYTE [round_exibido],AL
        MOV     WORD [round_tempo],90
        MOV     AX,0003h
        INT     10h
        MOV     AH,02h
        MOV     BH,0
        MOV     DH,12
        MOV     DL,36
        INT     10h
        MOV     AX,data
        MOV     ES,AX
        MOV     BP,txt_round1
        MOV     CX,7
        CMP     BYTE [round_atual],1
        JE NEAR imprime_round
        MOV     BP,txt_round2
        CMP     BYTE [round_atual],2
        JE NEAR imprime_round
        MOV     BP,txt_round3
imprime_round:
        MOV     AX,1301h
        MOV     BX,15
        INT     10h
        RET

atualiza_anuncio_round:
        CMP     BYTE [flag_tick],0
        JNE NEAR tick_anuncio_round
        JMP loop_principal
tick_anuncio_round:
        MOV     BYTE [flag_tick],0
        CMP     WORD [round_tempo],0
        JE NEAR fechar_anuncio_round
        DEC     WORD [round_tempo]
        JMP loop_principal
fechar_anuncio_round:
        MOV     BYTE [round_mostrando],0
        MOV     AX,0012h
        INT     10h
        CALL    desenhar_arena
        CALL    desenhar_hud
        CALL    desenhar_sprites_mod
        JMP     loop_principal

desenha_pausa:
        CMP BYTE [pausa_desenhada],0
        JNE NEAR loop_principal
        MOV BYTE [pausa_desenhada],1
        MOV AX,0003h
        INT 10h
        MOV DL,33
        MOV DH,12
        CALL texto_pausa
        JMP loop_principal

desenha_confirmacao:
        CMP BYTE [confirmacao_desenhada],0
        JNE NEAR loop_principal
        MOV BYTE [confirmacao_desenhada],1
        MOV AX,0003h
        INT 10h
        MOV     DL,28
        MOV     DH,12
        MOV     AH,02h
        MOV     BH,0
        MOV     AX,data
        MOV     ES,AX
        INT     10h
        MOV     BP,txt_sair
        MOV     CX,19
        MOV     AX,1301h
        MOV     BX,15
        INT     10h
        JMP     loop_principal

desenha_gameover:
        CMP BYTE [gameover_desenhado],0
        JNE NEAR loop_gameover
        MOV     AX,0003h
        INT     10h
        MOV BYTE [gameover_desenhado],1
        CALL desenhar_gameover
loop_gameover:
        CALL ler_teclas
        JMP loop_principal

;---------------------------------------------------------------
; Teclado da INT 9 (buffer circular compartilhado)
;---------------------------------------------------------------
atualizar_teclas_pressionadas:
        CMP BYTE [j1_timer],0
        JNE NEAR movimento_jogador1
        CMP BYTE [teclas_down+1Fh],1
        JNE NEAR tecla_s_jogador1_solta
        MOV BYTE [j1_agachado],1
        MOV BYTE [jog1_estado],ESTADO_ABAIXADO
        JMP NEAR movimento_jogador1
tecla_s_jogador1_solta:
        CMP BYTE [j1_agachado],1
        JNE NEAR movimento_jogador1
        MOV BYTE [j1_agachado],0
        MOV BYTE [jog1_estado],ESTADO_PARADO
movimento_jogador1:
        CMP BYTE [j1_timer],0
        JNE NEAR fim_teclas_pressionadas
        CMP BYTE [teclas_down+1Eh],1
        JNE NEAR verifica_direita_jogador1
        SUB WORD [jog1_x],3
        CMP WORD [jog1_x],25
        JAE NEAR move_j1_esquerda_ok
        MOV WORD [jog1_x],25
move_j1_esquerda_ok:
        MOV BYTE [jog1_direcao],DIR_ESQUERDA
        MOV BYTE [jog1_estado],ESTADO_ANDANDO
verifica_direita_jogador1:
        CMP BYTE [teclas_down+20h],1
        JNE NEAR teclas_jogador2
        ADD WORD [jog1_x],3
        CMP WORD [jog1_x],615
        JBE NEAR move_j1_direita_ok
        MOV WORD [jog1_x],615
move_j1_direita_ok:
        MOV BYTE [jog1_direcao],DIR_DIREITA
        MOV BYTE [jog1_estado],ESTADO_ANDANDO
teclas_jogador2:
        CMP BYTE [j2_timer],0
        JNE NEAR fim_teclas_pressionadas
        CMP BYTE [teclas_down+50h],1
        JNE NEAR tecla_down_jogador2_solta
        CMP BYTE [j2_pulo],0
        JNE NEAR tecla_down_jogador2_solta
        MOV BYTE [j2_agachado],1
        MOV BYTE [jog2_estado],ESTADO_ABAIXADO
        JMP NEAR movimento_jogador2
tecla_down_jogador2_solta:
        CMP BYTE [j2_agachado],1
        JNE NEAR movimento_jogador2
        MOV BYTE [j2_agachado],0
        MOV BYTE [jog2_estado],ESTADO_PARADO
movimento_jogador2:
        CMP BYTE [j2_timer],0
        JNE NEAR fim_teclas_pressionadas
        CMP BYTE [teclas_down+4Bh],1
        JNE NEAR verifica_direita_jogador2
        SUB WORD [jog2_x],3
        CMP WORD [jog2_x],25
        JAE NEAR movimento_esquerda_ok
        MOV WORD [jog2_x],25
movimento_esquerda_ok:
        MOV BYTE [jog2_direcao],DIR_ESQUERDA
        MOV BYTE [jog2_estado],ESTADO_ANDANDO
verifica_direita_jogador2:
        CMP BYTE [teclas_down+4Dh],1
        JNE NEAR verifica_cima_jogador2
        ADD WORD [jog2_x],3
        CMP WORD [jog2_x],615
        JBE NEAR movimento_direita_ok
        MOV WORD [jog2_x],615
movimento_direita_ok:
        MOV BYTE [jog2_direcao],DIR_DIREITA
        MOV BYTE [jog2_estado],ESTADO_ANDANDO
verifica_cima_jogador2:
        CMP BYTE [teclas_down+48h],1
        JNE NEAR fim_teclas_pressionadas
        CMP BYTE [j2_agachado],1
        JE NEAR fim_teclas_pressionadas
        CMP WORD [jog2_y],100
        JNE NEAR fim_teclas_pressionadas
        MOV BYTE [jog2_estado],ESTADO_PULANDO
        MOV BYTE [j2_pulo],1
fim_teclas_pressionadas:
        RET

ler_teclas:
        PUSH    AX
        PUSH    BX
        PUSHF
        CLI
proc_tecla:
        MOV     AX,[p_i]
        CMP     AX,[p_t]
        JE NEAR teclas_fim
        INC     WORD [p_t]
        AND     WORD [p_t],7
        MOV     BX,[p_t]
        MOV     AL,[BX+tecla]
        CMP     AL,80h
        JAE NEAR proc_tecla
        CALL    processa_tecla
        JMP     proc_tecla
teclas_fim:
        POPF
        POP     BX
        POP     AX
        RET

processa_tecla:
        CMP     AL,SC_P
        JNE NEAR tecla_q
        CMP     BYTE [estado_jogo],TELA_PAUSA
        JE NEAR tirar_pausa
        CMP     BYTE [estado_jogo],TELA_LUTA
        JE NEAR colocar_pausa
        RET
colocar_pausa:
        MOV     BYTE [estado_antes_pausa],TELA_LUTA
        MOV     AX,0003h
        INT     10h
        MOV     BYTE [estado_jogo],TELA_PAUSA
        RET
tirar_pausa:
        MOV     BYTE [pausa_desenhada],0
        MOV     AX,0012h
        INT     10h
        CALL    desenhar_arena
        CALL    desenhar_hud
        CALL    desenhar_sprites_mod
        MOV     AL,[estado_antes_pausa]
        CMP     AL,TELA_PAUSA
        JNE     tirar_pausa_estado
        MOV     AL,TELA_LUTA
tirar_pausa_estado:
        MOV     [estado_jogo],AL
        RET
tecla_q:
        CMP     AL,SC_Q
        JNE NEAR tecla_confirmacao
        CMP     BYTE [estado_jogo],TELA_GAMEOVER
        JE NEAR tec_ret
        CMP     BYTE [estado_jogo],TELA_PAUSA
        JE NEAR confirmar_saida_pausa
        CMP     BYTE [estado_jogo],TELA_LUTA
        JNE NEAR tec_ret
        MOV     BYTE [estado_antes_pausa],TELA_LUTA
        MOV     BYTE [estado_jogo],TELA_CONFIRMA_SAIDA
        MOV     BYTE [confirmacao_desenhada],0
        RET
confirmar_saida_pausa:
        MOV     BYTE [estado_antes_pausa],TELA_PAUSA
        MOV     BYTE [estado_jogo],TELA_CONFIRMA_SAIDA
        MOV     BYTE [pausa_desenhada],0
        MOV     BYTE [confirmacao_desenhada],0
        RET
tecla_confirmacao:
        CMP     BYTE [estado_jogo],TELA_CONFIRMA_SAIDA
        JNE NEAR tecla_gameover
        CMP     AL,SC_Y
        JE NEAR fechar
        CMP     AL,0E5h
        JE NEAR voltar_luta
        CMP     AL,31h
        JE NEAR voltar_luta
        RET
fechar:
        CALL    restore_system
        MOV     AH,4Ch
        INT     21h
voltar_luta:
        MOV     AL,[estado_antes_pausa]
        MOV     BYTE [estado_jogo],AL
        MOV     BYTE [pausa_desenhada],0
        MOV     BYTE [confirmacao_desenhada],0
        CMP     AL,TELA_PAUSA
        JNE     restaurar_luta_grafico
        MOV     AX,0003h
        INT     10h
        JMP     voltar_confirmacao_fim
restaurar_luta_grafico:
        MOV     AX,0012h
        INT     10h
        CALL    desenhar_arena
        CALL    desenhar_hud
        CALL    desenhar_sprites_mod
voltar_confirmacao_fim:
        RET
tecla_gameover:
        CMP     BYTE [estado_jogo],TELA_GAMEOVER
        JNE NEAR tecla_luta
        CMP     AL,SC_Y
        JE NEAR nova_partida
        CMP     AL,31h
        JE NEAR fechar
        RET
nova_partida:
        MOV     AX,0012h
        INT     10h
        MOV     BYTE [gameover_desenhado],0
        MOV     BYTE [pausa_desenhada],0
        MOV     BYTE [rounds_jog1],0
        MOV     BYTE [rounds_jog2],0
        MOV     BYTE [round_atual],1
        MOV     BYTE [vencedor_partida],0
        MOV     BYTE [round_exibido],0
        MOV     BYTE [round_mostrando],0
        MOV     BYTE [estado_jogo],TELA_LUTA
        CALL    reset_partida
        CALL    desenhar_arena
        CALL    desenhar_hud
        CALL    desenhar_sprites_mod
        RET

tecla_luta:
        CMP     BYTE [estado_jogo],TELA_LUTA
        JNE NEAR tec_ret
        CMP     AL,SC_A
        JNE NEAR tecla_d
        SUB     WORD [jog1_x],3
        CMP     WORD [jog1_x],25
        JAE NEAR j1_a_fim
        MOV     WORD [jog1_x],25
j1_a_fim:
        MOV     BYTE [jog1_direcao],DIR_ESQUERDA
        MOV     BYTE [jog1_estado],ESTADO_ANDANDO
        RET
tecla_d:
        CMP     AL,SC_D
        JNE NEAR tecla_w
        ADD     WORD [jog1_x],3
        CMP     WORD [jog1_x],615
        JBE NEAR j1_d_fim
        MOV     WORD [jog1_x],615
j1_d_fim:
        MOV     BYTE [jog1_direcao],DIR_DIREITA
        MOV     BYTE [jog1_estado],ESTADO_ANDANDO
        RET
tecla_w:
        CMP     AL,SC_W
        JNE NEAR tecla_s
        CMP     BYTE [j1_agachado],1
        JE NEAR tec_ret
        CMP     WORD [jog1_y],100
        JNE NEAR tec_ret
        MOV     BYTE [jog1_estado],ESTADO_PULANDO
        MOV     BYTE [j1_pulo],1
        RET
tecla_s:
        CMP     AL,SC_S
        JNE NEAR tecla_t
        CMP     BYTE [j1_pulo],0
        JNE NEAR tec_ret
        MOV     BYTE [j1_agachado],1
        MOV     BYTE [jog1_estado],ESTADO_ABAIXADO
        RET
tecla_t:
        CMP     AL,SC_T
        JNE NEAR tecla_r
        CMP     BYTE [j1_timer],0
        JNE NEAR tec_ret
        MOV     BYTE [jog1_estado],ESTADO_SOCO
        MOV     BYTE [j1_timer],12
        CALL    atacar_jogador1
        RET
tecla_r:
        CMP     AL,SC_R
        JNE NEAR tecla_j
        CMP     BYTE [j1_timer],0
        JNE NEAR tec_ret
        MOV     BYTE [jog1_estado],ESTADO_CHUTE
        MOV     BYTE [j1_timer],14
        CALL    atacar_jogador1
        RET
tecla_j:
        CMP     AL,SC_LEFT
        JNE NEAR tecla_l
        SUB     WORD [jog2_x],3
        MOV     BYTE [jog2_direcao],DIR_ESQUERDA
        MOV     BYTE [jog2_estado],ESTADO_ANDANDO
        RET
tecla_l:
        CMP     AL,SC_RIGHT
        JNE NEAR tecla_i
        ADD     WORD [jog2_x],3
        MOV     BYTE [jog2_direcao],DIR_DIREITA
        MOV     BYTE [jog2_estado],ESTADO_ANDANDO
        RET
tecla_i:
        CMP     AL,SC_UP
        JNE NEAR tecla_k
        CMP     BYTE [j2_agachado],1
        JE NEAR tec_ret
        CMP     WORD [jog2_y],100
        JNE NEAR tec_ret
        MOV     BYTE [jog2_estado],ESTADO_PULANDO
        MOV     BYTE [j2_pulo],1
        RET
tecla_k:
        CMP     AL,SC_DOWN
        JNE NEAR tecla_m
        CMP     BYTE [j2_pulo],0
        JNE NEAR tec_ret
        MOV     BYTE [j2_agachado],1
        MOV     BYTE [jog2_estado],ESTADO_ABAIXADO
        RET
tecla_m:
        CMP     AL,SC_M
        JNE NEAR tecla_n
        CMP     BYTE [j2_timer],0
        JNE NEAR tec_ret
        MOV     BYTE [jog2_estado],ESTADO_SOCO
        MOV     BYTE [j2_timer],12
        CALL    atacar_jogador2
        RET
tecla_n:
        CMP     AL,SC_N
        JNE NEAR tec_ret
        CMP     BYTE [j2_timer],0
        JNE NEAR tec_ret
        MOV     BYTE [jog2_estado],ESTADO_CHUTE
        MOV     BYTE [j2_timer],14
        CALL    atacar_jogador2
tec_ret:
        RET

;---------------------------------------------------------------
; Animacao, pulo e temporizador
;---------------------------------------------------------------
atualizar_animacoes:
        CMP     BYTE [j1_timer],0
        JE NEAR anim_j1_timer
        DEC     BYTE [j1_timer]
        CMP     BYTE [j1_timer],0
        JNE NEAR anim_j1_timer
        CMP     BYTE [jog1_estado],ESTADO_SOCO
        JE NEAR libera_j1_ataque
        CMP     BYTE [jog1_estado],ESTADO_CHUTE
        JNE NEAR anim_j1_timer
libera_j1_ataque:
        CMP BYTE [j1_agachado],1
        JNE estado_livre_j1
        MOV BYTE [jog1_estado],ESTADO_ABAIXADO
        JMP NEAR anim_j1_timer
estado_livre_j1:
        MOV BYTE [jog1_estado],ESTADO_PARADO
anim_j1_timer:
        CMP     BYTE [j1_hit],0
        JE NEAR anim_j2_timer
        DEC     BYTE [j1_hit]
        CMP     BYTE [j1_hit],0
        JNE NEAR anim_j2_timer
        MOV     BYTE [jog1_estado],ESTADO_PARADO
anim_j2_timer:
        CMP     BYTE [j2_timer],0
        JE NEAR anim_j2_hit
        DEC     BYTE [j2_timer]
        CMP     BYTE [j2_timer],0
        JNE NEAR anim_j2_hit
        CMP     BYTE [jog2_estado],ESTADO_SOCO
        JE NEAR libera_j2_ataque
        CMP     BYTE [jog2_estado],ESTADO_CHUTE
        JNE NEAR anim_j2_hit
libera_j2_ataque:
        CMP BYTE [j2_agachado],1
        JNE estado_livre_j2
        MOV BYTE [jog2_estado],ESTADO_ABAIXADO
        JMP NEAR anim_j2_hit
estado_livre_j2:
        MOV BYTE [jog2_estado],ESTADO_PARADO
anim_j2_hit:
        CMP     BYTE [j2_hit],0
        JE NEAR anim_sprites
        DEC     BYTE [j2_hit]
        CMP     BYTE [j2_hit],0
        JNE NEAR anim_sprites
        MOV     BYTE [jog2_estado],ESTADO_PARADO
anim_sprites:
        CMP     BYTE [jog1_estado],ESTADO_ANDANDO
        JNE NEAR anim_j2_estado
        MOV     BYTE [jog1_estado],ESTADO_PARADO
anim_j2_estado:
        CMP     BYTE [jog2_estado],ESTADO_ANDANDO
        JNE NEAR anim_pulo
        MOV     BYTE [jog2_estado],ESTADO_PARADO
anim_pulo:
        RET

pular_j1:
        CMP     BYTE [j1_pulo],0
        JE NEAR p1_ret
        CMP     BYTE [j1_fase_pulo],0
        JE NEAR p1_sobe
        SUB     WORD [jog1_y],6
        CMP     WORD [jog1_y],100
        JA NEAR p1_ret
        MOV     WORD [jog1_y],100
        MOV     BYTE [j1_pulo],0
        MOV     BYTE [j1_fase_pulo],0
        JMP NEAR p1_ret
p1_sobe:
        ADD     WORD [jog1_y],6
        CMP     WORD [jog1_y],160
        JB NEAR p1_ret
        MOV     WORD [jog1_y],160
        MOV     BYTE [j1_fase_pulo],1
p1_ret:
        RET

pular_j2:
        CMP     BYTE [j2_pulo],0
        JE NEAR p2_ret
        CMP     BYTE [j2_fase_pulo],0
        JE NEAR p2_sobe
        SUB     WORD [jog2_y],6
        CMP     WORD [jog2_y],100
        JA NEAR p2_ret
        MOV     WORD [jog2_y],100
        MOV     BYTE [j2_pulo],0
        MOV     BYTE [j2_fase_pulo],0
        JMP NEAR p2_ret
p2_sobe:
        ADD     WORD [jog2_y],6
        CMP     WORD [jog2_y],160
        JB NEAR p2_ret
        MOV     WORD [jog2_y],160
        MOV     BYTE [j2_fase_pulo],1
p2_ret:
        RET

tick_tempo:
        CMP     BYTE [tempo_segundos],0
        JNE NEAR ti_seg
        CMP     BYTE [tempo_minutos],0
        JE NEAR tempo_esgotado
        DEC     BYTE [tempo_minutos]
        MOV     BYTE [tempo_segundos],59
        RET
ti_seg:
        DEC     BYTE [tempo_segundos]
        RET
tempo_esgotado:
        MOV     AL,[jog1_vida]
        CMP     AL,[jog2_vida]
        JA NEAR vence_round1
        JB NEAR vence_round2
        INC     BYTE [rounds_jog1]
        INC     BYTE [rounds_jog2]
        JMP     checa_fim

dano_j1:
        CMP     BYTE [jog1_vida],0
        JE NEAR dano_j1_fim
        DEC     BYTE [jog1_vida]
        MOV     BYTE [hud_sujo],1
        MOV     BYTE [jog1_estado],ESTADO_ATINGIDO
        MOV     BYTE [j1_hit],10
        CMP     BYTE [jog1_vida],0
        JNE NEAR dano_j1_fim
        CALL    vence_round2
dano_j1_fim:
        RET
dano_j2:
        CMP     BYTE [jog2_vida],0
        JE NEAR dano_j2_fim
        DEC     BYTE [jog2_vida]
        MOV     BYTE [hud_sujo],1
        MOV     BYTE [jog2_estado],ESTADO_ATINGIDO
        MOV     BYTE [j2_hit],10
        CMP     BYTE [jog2_vida],0
        JNE NEAR dano_j2_fim
        CALL    vence_round1
dano_j2_fim:
        RET

vence_round1:
        INC     BYTE [rounds_jog1]
        JMP     checa_fim
vence_round2:
        INC     BYTE [rounds_jog2]
        JMP     checa_fim
checa_fim:
        MOV     AL,[rounds_jog1]
        CMP     AL,[rounds_jog2]
        JNE    checa_fim_individual
        CMP     AL,2
        JAE NEAR fim_empate
checa_fim_individual:
        CMP     BYTE [rounds_jog1],2
        JAE NEAR fim_j1
        CMP     BYTE [rounds_jog2],2
        JAE NEAR fim_j2
        INC     BYTE [round_atual]
        CALL    reset_partida
        RET
fim_j1:
        MOV     BYTE [vencedor_partida],1
        MOV     BYTE [estado_jogo],TELA_GAMEOVER
        RET
fim_j2:
        MOV     BYTE [vencedor_partida],2
        MOV     BYTE [estado_jogo],TELA_GAMEOVER
        RET
fim_empate:
        MOV     BYTE [vencedor_partida],3
        MOV     BYTE [estado_jogo],TELA_GAMEOVER
        RET

reset_round:
        MOV     BYTE [jog1_vida],10
        MOV     BYTE [jog2_vida],10
        MOV     BYTE [hud_sujo],1
        MOV     BYTE [tempo_minutos],3
        MOV     BYTE [tempo_segundos],0
        MOV     WORD [jog1_x],150
        MOV     WORD [jog1_y],100
        MOV     WORD [jog2_x],490
        MOV     WORD [jog2_y],100
        MOV     BYTE [jog1_estado],ESTADO_PARADO
        MOV     BYTE [jog2_estado],ESTADO_PARADO
        MOV     BYTE [jog1_direcao],DIR_DIREITA
        MOV     BYTE [jog2_direcao],DIR_ESQUERDA
        MOV     BYTE [j1_agachado],0
        MOV     BYTE [j2_agachado],0
        MOV     BYTE [j1_pulo],0
        MOV     BYTE [j2_pulo],0
        RET

;---------------------------------------------------------------
; Interface grafica (640x480)
;---------------------------------------------------------------
desenhar_frame:
        CALL    apagar_sprites_mod
        CALL    desenhar_sprites_mod
        RET

desenhar_arena:
        ; ---- fundo: preenchimento por janela (INT 10h AH=06h) ----
        ; Uma chamada da BIOS por regiao, em vez de centenas de 'line'.
        ; Granularidade de celula: 8x16 px, linhas de texto 0..29.
        ; Ceu  = linhas 4..14  (y 240..415), azul escuro (1)
        MOV     AX,0600h
        MOV     BH,1
        MOV     CX,0400h                ; CH=linha 4,  CL=coluna 0
        MOV     DX,0E4Fh                ; DH=linha 14, DL=coluna 79
        INT     10h
        ; Chao = linhas 15..28 (y 16..239), marrom. A emenda das duas
        ; janelas (y=239) e o proprio horizonte: o plano do chao sobe
        ; ate la, e as montanhas ficam plantadas nele.
        MOV     AX,0600h
        MOV     BH,6
        MOV     CX,0F00h
        MOV     DX,1C4Fh
        INT     10h
        ; sulcos no chao: profundidade em perspectiva
        MOV     BYTE [cor],8
        PUSH    WORD 0
        PUSH    WORD 84
        PUSH    WORD 639
        PUSH    WORD 84
        CALL    line
        PUSH    WORD 0
        PUSH    WORD 60
        PUSH    WORD 639
        PUSH    WORD 60
        CALL    line
        PUSH    WORD 0
        PUSH    WORD 32
        PUSH    WORD 639
        PUSH    WORD 32
        CALL    line
        ; ---- borda da arena ----
        MOV     BYTE [cor],15
        PUSH    WORD 20
        PUSH    WORD 100
        PUSH    WORD 620
        PUSH    WORD 100
        CALL    line
        PUSH    WORD 20
        PUSH    WORD 440
        PUSH    WORD 620
        PUSH    WORD 440
        CALL    line
        PUSH    WORD 20
        PUSH    WORD 100
        PUSH    WORD 20
        PUSH    WORD 440
        CALL    line
        PUSH    WORD 620
        PUSH    WORD 100
        PUSH    WORD 620
        PUSH    WORD 440
        CALL    line
        CALL    desenhar_montanha
        MOV     BYTE [cor],15
        RET

;-----------------------------------------------------------------
; desenhar_montanha - fundo distante da arena (horizonte em y=239)
; Chamada apenas por desenhar_arena (1x por round), nunca por
; desenhar_frame: nada aqui e redesenhado a cada quadro.
; O horizonte em y=230 fica acima do topo do boneco no apice do
; pulo (jog_y=160 + 40 corpo + 8 + r=7 da cabeca = 215), por isso
; apagar_sprites_mod nunca apaga parte da montanha.
; Altera [cor]; quem chama restaura a cor da borda.
;-----------------------------------------------------------------
desenhar_montanha:
        ; o horizonte agora e a emenda ceu/chao em y=239
        ; montanha da esquerda: (60,230) -> pico (170,370) -> (280,230)
        MOV     BYTE [cor],7            ; cinza claro
        PUSH    WORD 60
        PUSH    WORD 230
        PUSH    WORD 170
        PUSH    WORD 370
        CALL    line
        PUSH    WORD 170
        PUSH    WORD 370
        PUSH    WORD 280
        PUSH    WORD 230
        CALL    line
        ; crista interna (sombreado barato)
        MOV     BYTE [cor],8
        PUSH    WORD 170
        PUSH    WORD 370
        PUSH    WORD 210
        PUSH    WORD 230
        CALL    line
        MOV     BYTE [cor],15           ; neve no cume
        PUSH    WORD 146
        PUSH    WORD 340
        PUSH    WORD 194
        PUSH    WORD 340
        CALL    line

        ; montanha menor ao centro: (240,230) -> (330,330) -> (420,230)
        MOV     BYTE [cor],8
        PUSH    WORD 240
        PUSH    WORD 230
        PUSH    WORD 330
        PUSH    WORD 330
        CALL    line
        PUSH    WORD 330
        PUSH    WORD 330
        PUSH    WORD 420
        PUSH    WORD 230
        CALL    line

        ; montanha da direita: (390,230) -> pico (500,375) -> (610,230)
        MOV     BYTE [cor],7
        PUSH    WORD 390
        PUSH    WORD 230
        PUSH    WORD 500
        PUSH    WORD 375
        CALL    line
        PUSH    WORD 500
        PUSH    WORD 375
        PUSH    WORD 610
        PUSH    WORD 230
        CALL    line
        MOV     BYTE [cor],8
        PUSH    WORD 500
        PUSH    WORD 375
        PUSH    WORD 455
        PUSH    WORD 230
        CALL    line
        MOV     BYTE [cor],15           ; neve no cume
        PUSH    WORD 477
        PUSH    WORD 345
        PUSH    WORD 523
        PUSH    WORD 345
        CALL    line

        ; sol
        MOV     BYTE [cor],14
        PUSH    WORD 320
        PUSH    WORD 390
        PUSH    WORD 16
        CALL    full_circle
        RET

desenhar_hud:
        MOV BYTE [cor],0
        MOV BX,30
apaga_hud1:
        PUSH BX
        PUSH WORD 420
        PUSH BX
        PUSH WORD 435
        CALL line
        ADD BX,7
        CMP BX,100
        JB apaga_hud1
        MOV BX,610
apaga_hud2:
        PUSH BX
        PUSH WORD 420
        PUSH BX
        PUSH WORD 435
        CALL line
        SUB BX,7
        CMP BX,540
        JA apaga_hud2
        XOR CX,CX
        MOV     CL,[jog1_vida]
        MOV     BX,30
hud1:
        MOV     AL,[cor_jog1]
        MOV     [cor],AL
        PUSH    BX
        PUSH    WORD 420
        PUSH    BX
        PUSH    WORD 435
        CALL    line
        ADD     BX,7
        LOOP    hud1
        XOR     CX,CX
        MOV     CL,[jog2_vida]
        MOV     BX,610
hud2:
        MOV     AL,[cor_jog2]
        MOV     [cor],AL
        PUSH    BX
        PUSH    WORD 420
        PUSH    BX
        PUSH    WORD 435
        CALL    line
        SUB     BX,7
        LOOP    hud2
        MOV     BYTE [cor],15
        MOV     AH,02h
        MOV     BH,0
        MOV     DH,2
        MOV     DL,38
        INT     10h
        MOV     AL,[tempo_minutos]
        ADD     AL,'0'
        MOV     [digit_min],AL
        MOV     AL,[tempo_segundos]
        MOV     AH,0
        MOV     BL,10
        DIV     BL
        ADD     AL,'0'
        ADD     AH,'0'
        MOV     [digit_seg1],AL
        MOV     [digit_seg2],AH
        MOV     AH,09h
        MOV     AL,[digit_min]
        MOV     BH,0
        MOV     BL,15
        MOV     CX,1
        INT     10h
        INC     DL
        MOV     AH,02h
        INT     10h
        MOV     AH,09h
        MOV     AL,':'
        MOV     CX,1
        INT     10h
        INC     DL
        MOV     AH,02h
        INT     10h
        MOV     AH,09h
        MOV     AL,[digit_seg1]
        MOV     CX,1
        INT     10h
        INC     DL
        MOV     AH,02h
        INT     10h
        MOV     AH,09h
        MOV     AL,[digit_seg2]
        MOV     CX,1
        INT     10h
        CALL    desenhar_rounds
        RET

desenhar_rounds:
        MOV     BYTE [cor],0
        PUSH    WORD 30
        PUSH    WORD 390
        PUSH    WORD 4
        CALL    circle
        PUSH    WORD 42
        PUSH    WORD 390
        PUSH    WORD 4
        CALL    circle
        PUSH    WORD 610
        PUSH    WORD 390
        PUSH    WORD 4
        CALL    circle
        PUSH    WORD 598
        PUSH    WORD 390
        PUSH    WORD 4
        CALL    circle

        CMP BYTE [rounds_jog1],0
        JE rd1_segundo
        MOV AL,[cor_jog1]
        MOV [cor],AL
        PUSH WORD 30
        PUSH WORD 390
        PUSH WORD 4
        CALL full_circle
rd1_segundo:
        CMP BYTE [rounds_jog1],1
        JBE rd1_fim
        MOV AL,[cor_jog1]
        MOV [cor],AL
        PUSH WORD 42
        PUSH WORD 390
        PUSH WORD 4
        CALL full_circle
rd1_fim:
        CMP BYTE [rounds_jog2],0
        JE rd2_segundo
        MOV AL,[cor_jog2]
        MOV [cor],AL
        PUSH WORD 610
        PUSH WORD 390
        PUSH WORD 4
        CALL full_circle
rd2_segundo:
        CMP BYTE [rounds_jog2],1
        JBE rd2_fim
        MOV AL,[cor_jog2]
        MOV [cor],AL
        PUSH WORD 598
        PUSH WORD 390
        PUSH WORD 4
        CALL full_circle
rd2_fim:
        RET

desenhar_sprites:
        MOV     AL,[cor_jog1]
        CMP     BYTE [j1_hit],0
        JE NEAR cor_spr1
        MOV     AL,15
cor_spr1:
        MOV     [cor],AL
        CALL    sprite_jogador1
        MOV     AL,[cor_jog2]
        CMP     BYTE [j2_hit],0
        JE NEAR cor_spr2
        MOV     AL,15
cor_spr2:
        MOV     [cor],AL
        CALL    sprite_jogador2
        RET

sprite_jogador1:
        MOV     AX,[jog1_x]
        MOV     BX,[jog1_y]
        CMP     BYTE [j1_agachado],1
        JE NEAR sprite_j1_agachado
        CALL    desenha_boneco
        RET
sprite_j1_agachado:
        SUB     BX,18
        CALL    desenha_boneco
        RET

sprite_jogador2:
        MOV     AX,[jog2_x]
        MOV     BX,[jog2_y]
        CMP     BYTE [j2_agachado],1
        JE NEAR sprite_j2_agachado
        CALL    desenha_boneco
        RET
sprite_j2_agachado:
        SUB     BX,18
        CALL    desenha_boneco
        RET

desenha_boneco:
        PUSH    BP
        MOV     BP,SP
        PUSH    AX
        PUSH    BX

        MOV     CX,BX
        SUB     CX,35
        PUSH    AX
        PUSH    CX
        PUSH    AX
        PUSH    BX
        CALL    line

        MOV     CX,BX
        SUB     CX,52
        PUSH    AX
        PUSH    CX
        PUSH    WORD 7
        CALL    circle

        POP     BX
        POP     AX
        POP     BP
        RET

texto_pausa:
        PUSH    ES
        PUSH    DS
        MOV     AX,data
        MOV     DS,AX
        MOV     ES,AX
        MOV     AH,02h
        MOV     BH,0
        INT     10h
        MOV     BP,txt_pausa
        MOV     CX,19
        MOV     AX,1301h
        MOV     BX,15
        INT     10h
        POP     DS
        POP     ES
        RET

desenhar_gameover:
        PUSH    ES
        PUSH    DS
        MOV     AX,data
        MOV     DS,AX
        MOV     ES,AX
        MOV     AH,02h
        MOV     BH,0
        MOV     DH,12
        MOV     DL,34
        INT     10h
        MOV     BP,txt_gameover
        MOV     CX,9
        MOV     AX,1301h
        MOV     BX,15
        INT     10h
        MOV     DL,31
        MOV     DH,13
        MOV     AH,02h
        MOV     BH,0
        INT     10h
        MOV     BP,txt_jogador1
        MOV     CX,16
        CMP     BYTE [vencedor_partida],3
        JE NEAR imprime_empate
        CMP     BYTE [vencedor_partida],1
        JE NEAR imprime_vencedor
        MOV     BP,txt_jogador2
        MOV     CX,16
        JMP NEAR imprime_vencedor
imprime_empate:
        MOV     BP,txt_empate
        MOV     CX,6
imprime_vencedor:
        MOV     AX,1301h
        MOV     BX,15
        INT     10h
        MOV     DL,30
        MOV     DH,14
        MOV     AH,02h
        MOV     BH,0
        INT     10h
        MOV     BP,txt_nova
        MOV     CX,19
        MOV     AX,1301h
        MOV     BX,15
        INT     10h
        POP     DS
        POP     ES
        RET
