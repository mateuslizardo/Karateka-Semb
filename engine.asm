; =============================================================================
; engine.asm - Laco principal do jogo, maquina de telas e interface grafica
; -----------------------------------------------------------------------------
; E o modulo mais alto do jogo: amarra entrada, tempo, fisica e desenho.
;
; ESTRUTURA DO LACO PRINCIPAL (loop_principal):
;   1) ler_teclas          - consome a fila de eventos da INT 9 (acoes de uma
;                            vez: golpes, pausa, saida, confirmacoes);
;   2) despacho por tela   - pausa, confirmacao de saida, fim de jogo ou
;                            anuncio de round desviam o fluxo antes da luta;
;   3) flag_update (1 Hz)  - desconta o cronometro e redesenha o HUD;
;   4) flag_tick (60 Hz)   - le as teclas SEGURADAS (andar/agachar), avanca
;                            animacoes e fisica e, a cada 2 ticks (30 Hz),
;                            redesenha os bonecos.
; O laco nunca espera por tecla: ele gira livre e so age quando a INT 8
; levanta um flag, o que mantem a velocidade constante do jogo.
;
; MAQUINA DE TELAS (variavel estado_jogo, em main.asm):
;   TELA_LUTA -> TELA_PAUSA (P) -> volta com P
;   TELA_LUTA -> TELA_CONFIRMA_SAIDA (Q) -> Y encerra, N volta
;   energia zerada ou tempo esgotado -> round novo ou TELA_GAMEOVER
; Cada tela de texto tem um flag *_desenhada para ser pintada uma
; unica vez, em vez de a cada volta do laco.
;
; OBSERVACAO: ha rotinas antigas mantidas no arquivo e nao mais chamadas
; (pular_j1, pular_j2, reset_round, desenhar_sprites, sprite_jogador1/2,
; desenha_boneco, dano_j1, dano_j2). A versao em uso esta em players.asm e
; sprites.asm; elas ficam aqui como referencia da primeira implementacao.
; =============================================================================

EXTERN cor, cor_jog1, cor_jog2
EXTERN plot_xy, line, circle, full_circle, cursor, caracter
; Contrato de estado com o modulo de fisica
EXTERN jog1_x, jog1_y, jog2_x, jog2_y
EXTERN jog1_estado, jog2_estado
EXTERN jog1_direcao, jog2_direcao
EXTERN jog1_vida, jog2_vida
EXTERN estado_jogo, round_atual, rounds_jog1, rounds_jog2, vencedor_partida
EXTERN tempo_minutos, tempo_segundos
EXTERN flag_update, flag_tick, hud_sujo, p_i, p_t, tecla, teclas_down ; flags do relogio e da fila de teclas
EXTERN atualizar_jogadores, atacar_jogador1, atacar_jogador2, reset_partida ; fisica dos lutadores (players.asm)
EXTERN j1_hit_mod, j2_hit_mod
EXTERN desenhar_sprites_mod, apagar_sprites_mod, restore_system ; desenho dos bonecos (sprites.asm)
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

; Scancodes do teclado (set 1). Comandos do jogo:
;   Jogador 1: A/D andar, W pular, S agachar, T soco, R chute
;   Jogador 2: setas esquerda/direita andar, seta cima pular,
;              seta baixo agachar, M soco, N chute
;   Gerais:    P pausa, Q sair (confirma com Y/N)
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

; --- Estado interno do laco principal ---
j1_timer DB 0                                   ; quadros de travamento apos golpe de J1
j2_timer DB 0                                   ; quadros de travamento apos golpe de J2
j1_hit DB 0                                     ; quadros restantes de piscada de dano de J1
j2_hit DB 0
j1_agachado DB 0                                ; 1 enquanto J1 esta agachado
j2_agachado DB 0
j1_pulo DB 0                                    ; 1 enquanto J1 esta no ar
j2_pulo DB 0
j1_fase_pulo DB 0                               ; 0 = subindo, 1 = descendo (versao antiga do pulo)
j2_fase_pulo DB 0
estado_antes_pausa DB TELA_LUTA                 ; tela a que voltar quando a pausa/saida e cancelada
digit_min DB '0'                                ; digitos do cronometro ja convertidos em ASCII
digit_seg1 DB '0'
digit_seg2 DB '0'
frames_30hz DB 0                                ; contador para desenhar os bonecos a 30 Hz
gameover_desenhado DB 0                         ; telas de texto: 1 = ja pintada, nao repintar
pausa_desenhada DB 0
confirmacao_desenhada DB 0
round_mostrando DB 0                            ; 1 enquanto o anuncio "ROUND n" esta na tela
round_exibido DB 0                              ; ultimo round cujo anuncio foi mostrado
round_tempo DW 0                                ; ticks restantes do anuncio de round
; Textos das telas de pausa, saida, anuncio de round e fim de jogo.
; Os comprimentos estao escritos a mao nos MOV CX antes de cada INT 10h/13h.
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

; -----------------------------------------------------------------------------
; engine - entrada do modulo. Chamada por main.asm depois do menu e so
; retorna se o jogador confirmar a saida (que de fato encerra pelo DOS).
engine:
engine_inicio:
        MOV     AX,0012h                        ; garante o modo grafico 12h (640x480, 16 cores)
        INT     10h
        CLI                                     ; descarta teclas pendentes do menu: sem o CLI a
        MOV     AX,[p_i]
        MOV     [p_t],AX                        ; INT 9 poderia inserir entre a leitura e a escrita
        STI
        MOV     BYTE [estado_jogo],TELA_LUTA    ; comeca direto na tela de luta
        MOV     BYTE [vencedor_partida],0
        CALL    reset_partida                   ; energia, cronometro e posicoes iniciais
        MOV     AX,0012h
        INT     10h
        CALL    desenhar_arena                  ; cenario de fundo (desenhado uma vez por round)
        CALL    desenhar_hud                    ; barras de energia, cronometro e placar
        CALL    desenhar_sprites_mod            ; primeira pose dos dois lutadores
; --- LACO PRINCIPAL ---
loop_principal:
        CALL    ler_teclas                      ; trata os eventos de tecla acumulados
        MOV     AL,[estado_jogo]
        CMP     AL,TELA_PAUSA                   ; tela de pausa tem prioridade sobre a luta
        JE NEAR desenha_pausa
        CMP     AL,TELA_CONFIRMA_SAIDA
        JE NEAR desenha_confirmacao
        CMP     AL,TELA_GAMEOVER
        JE NEAR desenha_gameover
        CMP     BYTE [round_mostrando],1        ; anuncio de round em andamento?
        JE NEAR atualiza_anuncio_round
        MOV     AL,[round_atual]                ; mudou de round? entao anuncia o novo
        CMP     AL,[round_exibido]
        JE NEAR verifica_update
        CALL    iniciar_anuncio_round
        JMP     loop_principal
verifica_update:

        CMP     BYTE [flag_update],0            ; passou 1 segundo (sinalizado pela INT 8)?
        JE NEAR verifica_tick
        MOV     BYTE [flag_update],0            ; consome o flag
        CALL    tick_tempo                      ; desconta 1 s do cronometro do round
        CALL    desenhar_hud                    ; e redesenha o HUD com o tempo novo
verifica_tick:
        CMP     BYTE [flag_tick],0              ; passou 1 tick (1/60 s)?
        JE NEAR loop_principal
        MOV     BYTE [flag_tick],0              ; consome o flag
        CALL    atualizar_teclas_pressionadas   ; andar/agachar: le as teclas SEGURADAS
        CALL    atualizar_animacoes             ; temporizadores de golpe e de piscada
        CALL    atualizar_jogadores             ; pulo, gravidade e fim de round (players.asm)
        INC     BYTE [frames_30hz]
        CMP     BYTE [hud_sujo],0               ; alguem pediu redesenho do HUD (dano/round)?
        JE NEAR verifica_frame
        MOV     BYTE [hud_sujo],0
        CALL    desenhar_hud
verifica_frame:
        CMP     BYTE [frames_30hz],2            ; os bonecos sao redesenhados a cada 2 ticks (30 Hz),
        JB NEAR loop_principal                  ; o que basta para a animacao e poupa tempo de CPU
        MOV     BYTE [frames_30hz],0
        CALL    desenhar_frame
        JMP     loop_principal

; -----------------------------------------------------------------------------
; iniciar_anuncio_round - mostra "ROUND n" em modo texto por 90 ticks
; (1,5 s a 60 Hz) antes de cada round comecar.
iniciar_anuncio_round:
        MOV     BYTE [round_mostrando],1        ; bloqueia a luta enquanto o anuncio estiver na tela
        MOV     AL,[round_atual]
        MOV     BYTE [round_exibido],AL
        MOV     WORD [round_tempo],90           ; 90 ticks = 1,5 s a 60 Hz
        MOV     AX,0003h                        ; modo 03h = texto 80x25, para escrever o anuncio
        INT     10h
        MOV     AH,02h                          ; posiciona o cursor no centro da tela
        MOV     BH,0
        MOV     DH,12
        MOV     DL,36
        INT     10h
        MOV     AX,data                         ; ES:BP tem de apontar para o texto (servico 13h)
        MOV     ES,AX
        MOV     BP,txt_round1
        MOV     CX,7
        CMP     BYTE [round_atual],1            ; escolhe o texto conforme o round corrente
        JE NEAR imprime_round
        MOV     BP,txt_round2
        CMP     BYTE [round_atual],2
        JE NEAR imprime_round
        MOV     BP,txt_round3
imprime_round:
        MOV     AX,1301h                        ; servico 13h: escreve a cadeia em branco intenso
        MOV     BX,15
        INT     10h
        RET

; atualiza_anuncio_round - conta os 90 ticks do anuncio e, no fim, volta
; ao modo grafico e redesenha arena, HUD e bonecos.
atualiza_anuncio_round:
        CMP     BYTE [flag_tick],0              ; espera o proximo tick do PIT
        JNE NEAR tick_anuncio_round
        JMP loop_principal
tick_anuncio_round:
        MOV     BYTE [flag_tick],0
        CMP     WORD [round_tempo],0            ; o anuncio ja expirou?
        JE NEAR fechar_anuncio_round
        DEC     WORD [round_tempo]              ; ainda nao: consome um tick
        JMP loop_principal
fechar_anuncio_round:
        MOV     BYTE [round_mostrando],0
        MOV     AX,0012h                        ; volta ao modo grafico e repinta tudo
        INT     10h
        CALL    desenhar_arena
        CALL    desenhar_hud
        CALL    desenhar_sprites_mod
        JMP     loop_principal

; -----------------------------------------------------------------------------
; Telas de texto. Cada uma e pintada uma unica vez, gracas ao flag
; *_desenhada; depois o laco apenas continua lendo o teclado.
desenha_pausa:
        CMP BYTE [pausa_desenhada],0            ; a tela de pausa ja esta desenhada?
        JNE NEAR loop_principal
        MOV BYTE [pausa_desenhada],1            ; marca como desenhada para nao repintar
        MOV AX,0003h                            ; modo texto para escrever a mensagem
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
        CMP BYTE [gameover_desenhado],0         ; a tela de fim de jogo ja esta desenhada?
        JNE NEAR loop_gameover
        MOV     AX,0003h
        INT     10h
        MOV BYTE [gameover_desenhado],1
        CALL desenhar_gameover
loop_gameover:
        CALL ler_teclas                         ; no fim de jogo o laco so espera Y (nova partida) ou N
        JMP loop_principal

; =============================================================================
; ENTRADA DE TECLADO
; Duas fontes complementares, ambas preenchidas pela INT 9 (keyInt.asm):
;   atualizar_teclas_pressionadas - le o vetor teclas_down (estado atual) a
;       cada tick. Serve para andar e agachar, que precisam repetir enquanto
;       a tecla estiver segurada.
;   ler_teclas / processa_tecla   - consome a fila circular de eventos. Serve
;       para acoes de uma vez: golpes, pausa, saida e confirmacoes.
; =============================================================================


atualizar_teclas_pressionadas:
        CMP BYTE [j1_timer],0                   ; J1 travado por um golpe: ignora movimento
        JNE NEAR movimento_jogador1
        CMP BYTE [teclas_down+1Fh],1            ; tecla S (scancode 1Fh) esta segurada?
        JNE NEAR tecla_s_jogador1_solta
        MOV BYTE [j1_agachado],1                ; sim: J1 fica agachado (defesa)
        MOV BYTE [jog1_estado],ESTADO_ABAIXADO
        JMP NEAR movimento_jogador1
tecla_s_jogador1_solta:
        CMP BYTE [j1_agachado],1                ; soltou S depois de estar agachado?
        JNE NEAR movimento_jogador1
        MOV BYTE [j1_agachado],0
        MOV BYTE [jog1_estado],ESTADO_PARADO    ; volta ao estado PARADO
movimento_jogador1:
        CMP BYTE [j1_timer],0
        JNE NEAR teclas_jogador2
        CMP BYTE [teclas_down+1Eh],1            ; tecla A (1Eh) segurada: anda para a esquerda
        JNE NEAR verifica_direita_jogador1
        SUB WORD [jog1_x],3                     ; 3 px por tick
        CMP WORD [jog1_x],25                    ; limite esquerdo da arena
        JAE NEAR move_j1_esquerda_ok
        MOV WORD [jog1_x],25
move_j1_esquerda_ok:
        MOV BYTE [jog1_direcao],DIR_ESQUERDA
        MOV BYTE [jog1_estado],ESTADO_ANDANDO
verifica_direita_jogador1:
        CMP BYTE [teclas_down+20h],1            ; tecla D (20h) segurada: anda para a direita
        JNE NEAR teclas_jogador2
        ADD WORD [jog1_x],3
        CMP WORD [jog1_x],615                   ; limite direito da arena
        JBE NEAR move_j1_direita_ok
        MOV WORD [jog1_x],615
move_j1_direita_ok:
        MOV BYTE [jog1_direcao],DIR_DIREITA
        MOV BYTE [jog1_estado],ESTADO_ANDANDO
teclas_jogador2:
        CMP BYTE [j2_timer],0
        JNE NEAR fim_teclas_pressionadas
        CMP BYTE [teclas_down+50h],1            ; seta para baixo (50h): J2 agacha
        JNE NEAR tecla_down_jogador2_solta
        CMP BYTE [j2_pulo],0                    ; nao pode agachar no meio do pulo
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
        CMP BYTE [teclas_down+4Bh],1            ; seta esquerda (4Bh): J2 anda para a esquerda
        JNE NEAR verifica_direita_jogador2
        SUB WORD [jog2_x],3
        CMP WORD [jog2_x],25
        JAE NEAR movimento_esquerda_ok
        MOV WORD [jog2_x],25
movimento_esquerda_ok:
        MOV BYTE [jog2_direcao],DIR_ESQUERDA
        MOV BYTE [jog2_estado],ESTADO_ANDANDO
verifica_direita_jogador2:
        CMP BYTE [teclas_down+4Dh],1            ; seta direita (4Dh): J2 anda para a direita
        JNE NEAR verifica_cima_jogador2
        ADD WORD [jog2_x],3
        CMP WORD [jog2_x],615
        JBE NEAR movimento_direita_ok
        MOV WORD [jog2_x],615
movimento_direita_ok:
        MOV BYTE [jog2_direcao],DIR_DIREITA
        MOV BYTE [jog2_estado],ESTADO_ANDANDO
verifica_cima_jogador2:
        CMP BYTE [teclas_down+48h],1            ; seta para cima (48h): J2 pula
        JNE NEAR fim_teclas_pressionadas
        CMP BYTE [j2_agachado],1                ; nao pula se estiver agachado...
        JE NEAR fim_teclas_pressionadas
        CMP WORD [jog2_y],100                   ; ...nem se ja estiver no ar (y diferente do chao)
        JNE NEAR fim_teclas_pressionadas
        MOV BYTE [jog2_estado],ESTADO_PULANDO
        MOV BYTE [j2_pulo],1
fim_teclas_pressionadas:
        RET

; -----------------------------------------------------------------------------
; ler_teclas - esvazia a fila circular, tratando cada evento novo.
ler_teclas:
        PUSH    AX
        PUSH    BX
        PUSHF                                   ; a fila e compartilhada com a INT 9: le os indices
        CLI                                     ; com as interrupcoes desabilitadas
proc_tecla:
        MOV     AX,[p_i]                        ; fila vazia (insercao == retirada)?
        CMP     AX,[p_t]
        JE NEAR teclas_fim
        INC     WORD [p_t]                      ; consome um evento da fila circular
        AND     WORD [p_t],7
        MOV     BX,[p_t]
        MOV     AL,[BX+tecla]
        CMP     AL,80h                          ; descarta os codigos "break" (tecla solta)
        JAE NEAR proc_tecla
        CALL    processa_tecla                  ; trata o evento
        JMP     proc_tecla                      ; e volta para ver se sobrou mais algum
teclas_fim:
        POPF
        POP     BX
        POP     AX
        RET

; -----------------------------------------------------------------------------
; processa_tecla - trata UM evento de tecla. Entrada: AL = scancode.
; A cadeia de comparacoes abaixo funciona como um switch/case: primeiro as
; teclas globais (P, Q e as confirmacoes das telas), depois os comandos de
; luta, que so valem quando estado_jogo == TELA_LUTA.
processa_tecla:
        CMP     AL,SC_P                         ; --- P: liga/desliga a pausa ---
        JNE NEAR tecla_q
        CMP     BYTE [estado_jogo],TELA_PAUSA   ; se ja esta pausado, P despausa
        JE NEAR tirar_pausa
        CMP     BYTE [estado_jogo],TELA_LUTA    ; so pausa se estiver lutando
        JE NEAR colocar_pausa
        RET
colocar_pausa:
        MOV     BYTE [estado_antes_pausa],TELA_LUTA ; lembra de onde veio para poder voltar
        MOV     AX,0003h                        ; modo texto para a mensagem de pausa
        INT     10h
        MOV     BYTE [estado_jogo],TELA_PAUSA
        RET
tirar_pausa:
        MOV     BYTE [pausa_desenhada],0        ; permite repintar a pausa na proxima vez
        MOV     AX,0012h                        ; volta ao modo grafico e redesenha a cena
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
tecla_q:                                        ; --- Q: pede confirmacao de saida ---
        CMP     AL,SC_Q
        JNE NEAR tecla_confirmacao
        CMP     BYTE [estado_jogo],TELA_GAMEOVER ; no fim de jogo o Q nao faz nada
        JE NEAR tec_ret
        CMP     BYTE [estado_jogo],TELA_PAUSA   ; pode sair tambem de dentro da pausa
        JE NEAR confirmar_saida_pausa
        CMP     BYTE [estado_jogo],TELA_LUTA
        JNE NEAR tec_ret
        MOV     BYTE [estado_antes_pausa],TELA_LUTA
        MOV     BYTE [estado_jogo],TELA_CONFIRMA_SAIDA ; vai para a tela de confirmacao Y/N
        MOV     BYTE [confirmacao_desenhada],0
        RET
confirmar_saida_pausa:
        MOV     BYTE [estado_antes_pausa],TELA_PAUSA
        MOV     BYTE [estado_jogo],TELA_CONFIRMA_SAIDA
        MOV     BYTE [pausa_desenhada],0
        MOV     BYTE [confirmacao_desenhada],0
        RET
tecla_confirmacao:                              ; --- Tela de confirmacao de saida: Y sai, N volta ---
        CMP     BYTE [estado_jogo],TELA_CONFIRMA_SAIDA
        JNE NEAR tecla_gameover
        CMP     AL,SC_Y                         ; Y = confirma a saida
        JE NEAR fechar
        CMP     AL,0E5h                         ; scancodes aceitos para N
        JE NEAR voltar_luta
        CMP     AL,31h
        JE NEAR voltar_luta
        RET
fechar:
        CALL    restore_system                  ; restaura INTs, PIT e modo de video...
        MOV     AH,4Ch                          ; ...e encerra o processo pelo DOS
        INT     21h
voltar_luta:
        MOV     AL,[estado_antes_pausa]         ; volta a tela de onde a saida foi pedida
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
tecla_gameover:                                 ; --- Tela de fim de jogo: Y reinicia, N encerra ---
        CMP     BYTE [estado_jogo],TELA_GAMEOVER
        JNE NEAR tecla_luta
        CMP     AL,SC_Y
        JE NEAR nova_partida
        CMP     AL,31h
        JE NEAR fechar
        RET
nova_partida:                                   ; nova partida: zera placar, rounds e estado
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

tecla_luta:                                     ; --- Comandos de luta (so valem em TELA_LUTA) ---
        CMP     BYTE [estado_jogo],TELA_LUTA
        JNE NEAR tec_ret
        CMP     AL,SC_A                         ; A: J1 anda para a esquerda
        JNE NEAR tecla_d
        SUB     WORD [jog1_x],3
        CMP     WORD [jog1_x],25
        JAE NEAR j1_a_fim
        MOV     WORD [jog1_x],25
j1_a_fim:
        MOV     BYTE [jog1_direcao],DIR_ESQUERDA
        MOV     BYTE [jog1_estado],ESTADO_ANDANDO
        RET
tecla_d:                                        ; D: J1 anda para a direita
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
tecla_w:                                        ; W: J1 pula
        CMP     AL,SC_W
        JNE NEAR tecla_s
        CMP     BYTE [j1_agachado],1            ; nao pula agachado...
        JE NEAR tec_ret
        CMP     WORD [jog1_y],100               ; ...nem no meio de outro pulo
        JNE NEAR tec_ret
        MOV     BYTE [jog1_estado],ESTADO_PULANDO
        MOV     BYTE [j1_pulo],1
        RET
tecla_s:                                        ; S: J1 agacha
        CMP     AL,SC_S
        JNE NEAR tecla_t
        CMP     BYTE [j1_pulo],0                ; nao agacha no ar
        JNE NEAR tec_ret
        MOV     BYTE [j1_agachado],1
        MOV     BYTE [jog1_estado],ESTADO_ABAIXADO
        RET
tecla_t:                                        ; T: soco do J1
        CMP     AL,SC_T
        JNE NEAR tecla_r
        CMP     BYTE [j1_timer],0               ; so ataca se nao estiver travado por outro golpe
        JNE NEAR tec_ret
        MOV     BYTE [jog1_estado],ESTADO_SOCO
        MOV     BYTE [j1_timer],12              ; 12 quadros de travamento durante o soco
        CALL    atacar_jogador1                 ; resolve a colisao do golpe (players.asm)
        RET
tecla_r:                                        ; R: chute do J1
        CMP     AL,SC_R
        JNE NEAR tecla_j
        CMP     BYTE [j1_timer],0
        JNE NEAR tec_ret
        MOV     BYTE [jog1_estado],ESTADO_CHUTE
        MOV     BYTE [j1_timer],14              ; o chute trava por mais tempo que o soco
        CALL    atacar_jogador1
        RET
tecla_j:                                        ; Seta esquerda: J2 anda para a esquerda
        CMP     AL,SC_LEFT
        JNE NEAR tecla_l
        SUB     WORD [jog2_x],3
        MOV     BYTE [jog2_direcao],DIR_ESQUERDA
        MOV     BYTE [jog2_estado],ESTADO_ANDANDO
        RET
tecla_l:                                        ; Seta direita: J2 anda para a direita
        CMP     AL,SC_RIGHT
        JNE NEAR tecla_i
        ADD     WORD [jog2_x],3
        MOV     BYTE [jog2_direcao],DIR_DIREITA
        MOV     BYTE [jog2_estado],ESTADO_ANDANDO
        RET
tecla_i:                                        ; Seta cima: J2 pula
        CMP     AL,SC_UP
        JNE NEAR tecla_k
        CMP     BYTE [j2_agachado],1
        JE NEAR tec_ret
        CMP     WORD [jog2_y],100
        JNE NEAR tec_ret
        MOV     BYTE [jog2_estado],ESTADO_PULANDO
        MOV     BYTE [j2_pulo],1
        RET
tecla_k:                                        ; Seta baixo: J2 agacha
        CMP     AL,SC_DOWN
        JNE NEAR tecla_m
        CMP     BYTE [j2_pulo],0
        JNE NEAR tec_ret
        MOV     BYTE [j2_agachado],1
        MOV     BYTE [jog2_estado],ESTADO_ABAIXADO
        RET
tecla_m:                                        ; M: soco do J2
        CMP     AL,SC_M
        JNE NEAR tecla_n
        CMP     BYTE [j2_timer],0
        JNE NEAR tec_ret
        MOV     BYTE [jog2_estado],ESTADO_SOCO
        MOV     BYTE [j2_timer],12
        CALL    atacar_jogador2
        RET
tecla_n:                                        ; N: chute do J2
        CMP     AL,SC_N
        JNE NEAR tec_ret
        CMP     BYTE [j2_timer],0
        JNE NEAR tec_ret
        MOV     BYTE [jog2_estado],ESTADO_CHUTE
        MOV     BYTE [j2_timer],14
        CALL    atacar_jogador2
tec_ret:
        RET

; -----------------------------------------------------------------------------
; atualizar_animacoes - chamada a cada tick. Desconta os temporizadores de
; golpe (*_timer) e de dano (*_hit) e, quando um deles chega a zero, devolve
; o lutador ao estado PARADO (ou ABAIXADO, se continuar agachado).
atualizar_animacoes:
        CMP     BYTE [j1_timer],0               ; temporizador do golpe de J1 em andamento?
        JE NEAR anim_j1_timer
        DEC     BYTE [j1_timer]                 ; consome um quadro
        CMP     BYTE [j1_timer],0               ; chegou a zero agora?
        JNE NEAR anim_j1_timer
        CMP     BYTE [jog1_estado],ESTADO_SOCO  ; o golpe que acabou era um soco...
        JE NEAR libera_j1_ataque
        CMP     BYTE [jog1_estado],ESTADO_CHUTE ; ...ou um chute?
        JNE NEAR anim_j1_timer
libera_j1_ataque:
        CMP BYTE [j1_agachado],1                ; se continua com S segurado, volta a ABAIXADO...
        JNE estado_livre_j1
        MOV BYTE [jog1_estado],ESTADO_ABAIXADO
        JMP NEAR anim_j1_timer
estado_livre_j1:
        MOV BYTE [jog1_estado],ESTADO_PARADO    ; ...senao volta a PARADO
anim_j1_timer:
        CMP     BYTE [j1_hit],0                 ; piscada de dano de J1 em andamento?
        JE NEAR anim_j2_timer
        DEC     BYTE [j1_hit]                   ; consome um quadro
        CMP     BYTE [j1_hit],0
        JNE NEAR anim_j2_timer
        MOV     BYTE [jog1_estado],ESTADO_PARADO ; terminou: sai do estado ATINGIDO
anim_j2_timer:
        CMP     BYTE [j2_timer],0               ; mesma sequencia para o jogador 2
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
        CMP     BYTE [jog1_estado],ESTADO_ANDANDO ; ANDANDO dura um quadro: sem tecla, volta a PARADO
        JNE NEAR anim_j2_estado
        MOV     BYTE [jog1_estado],ESTADO_PARADO
anim_j2_estado:
        CMP     BYTE [jog2_estado],ESTADO_ANDANDO
        JNE NEAR anim_pulo
        MOV     BYTE [jog2_estado],ESTADO_PARADO
anim_pulo:
        RET

; -----------------------------------------------------------------------------
; pular_j1 / pular_j2 - VERSAO ANTIGA do pulo (6 px por tick), substituida
; pelas rotinas pular_jogador1/2 de players.asm. Mantidas como referencia;
; nao sao mais chamadas pelo laco principal.
pular_j1:
        CMP     BYTE [j1_pulo],0
        JE NEAR p1_ret
        CMP     BYTE [j1_fase_pulo],0
        JE NEAR p1_sobe
        SUB     WORD [jog1_y],6                 ; fase de descida: 6 px por tick
        CMP     WORD [jog1_y],100               ; chegou ao chao?
        JA NEAR p1_ret
        MOV     WORD [jog1_y],100
        MOV     BYTE [j1_pulo],0
        MOV     BYTE [j1_fase_pulo],0
        JMP NEAR p1_ret
p1_sobe:
        ADD     WORD [jog1_y],6                 ; fase de subida: 6 px por tick
        CMP     WORD [jog1_y],160               ; chegou ao apice (y=160)?
        JB NEAR p1_ret
        MOV     WORD [jog1_y],160
        MOV     BYTE [j1_fase_pulo],1           ; inverte para a descida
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

; -----------------------------------------------------------------------------
; tick_tempo - desconta 1 segundo do cronometro do round (chamada 1x/s).
; Ao chegar a 0:00 decide o round pela energia restante: quem tiver mais
; vence; empate credita um round para cada um.
tick_tempo:
        CMP     BYTE [tempo_segundos],0         ; ja zerou os segundos?
        JNE NEAR ti_seg
        CMP     BYTE [tempo_minutos],0          ; zerou tambem os minutos: tempo esgotado
        JE NEAR tempo_esgotado
        DEC     BYTE [tempo_minutos]            ; toma 1 minuto emprestado...
        MOV     BYTE [tempo_segundos],59        ; ...e recomeca em 59 segundos
        RET
ti_seg:
        DEC     BYTE [tempo_segundos]           ; caso comum: so desconta 1 segundo
        RET
tempo_esgotado:
        MOV     AL,[jog1_vida]                  ; tempo esgotado: decide pela energia restante
        CMP     AL,[jog2_vida]
        JA NEAR vence_round1                    ; J1 com mais energia: vence o round
        JB NEAR vence_round2                    ; J2 com mais energia: vence o round
        INC     BYTE [rounds_jog1]              ; energias iguais: empate credita um round
        INC     BYTE [rounds_jog2]
        JMP     checa_fim

; -----------------------------------------------------------------------------
; dano_j1 / dano_j2 - VERSAO ANTIGA da aplicacao de dano, hoje feita por
; atacar_jogador1/2 em players.asm. Mantidas como referencia.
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

; -----------------------------------------------------------------------------
; Fechamento de round e de partida. ROUNDS_PARA_VENCER = 2 (melhor de 3).
vence_round1:
        INC     BYTE [rounds_jog1]
        JMP     checa_fim
vence_round2:
        INC     BYTE [rounds_jog2]
        JMP     checa_fim
checa_fim:
        MOV     AL,[rounds_jog1]                ; os dois tem o mesmo numero de rounds?
        CMP     AL,[rounds_jog2]
        JNE    checa_fim_individual
        CMP     AL,2                            ; ambos com 2 rounds: a partida termina empatada
        JAE NEAR fim_empate
checa_fim_individual:
        CMP     BYTE [rounds_jog1],2            ; J1 chegou a 2 rounds?
        JAE NEAR fim_j1
        CMP     BYTE [rounds_jog2],2            ; J2 chegou a 2 rounds?
        JAE NEAR fim_j2
        INC     BYTE [round_atual]              ; ninguem fechou ainda: proximo round
        CALL    reset_partida                   ; reinicia posicoes, energia e cronometro
        RET
fim_j1:
        MOV     BYTE [vencedor_partida],1       ; J1 campeao...
        MOV     BYTE [estado_jogo],TELA_GAMEOVER ; ...e vai para a tela de fim de jogo
        RET
fim_j2:
        MOV     BYTE [vencedor_partida],2
        MOV     BYTE [estado_jogo],TELA_GAMEOVER
        RET
fim_empate:
        MOV     BYTE [vencedor_partida],3
        MOV     BYTE [estado_jogo],TELA_GAMEOVER
        RET

; -----------------------------------------------------------------------------
; reset_round - VERSAO ANTIGA de reset_partida (players.asm). Nao e chamada.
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

; =============================================================================
; INTERFACE GRAFICA (modo 12h, 640x480 com 16 cores)
; Divisao do custo de desenho:
;   desenhar_arena  - cenario de fundo, uma vez por round;
;   desenhar_hud    - barras de energia, cronometro e placar, so quando muda;
;   desenhar_frame  - apenas os bonecos, a 30 Hz.
; Desenhar o cenario a cada quadro seria lento demais nesta resolucao.
; =============================================================================

; desenhar_frame - um quadro de animacao: apaga a pose antiga e desenha a
; nova (ver a tecnica de apaga-e-redesenha em sprites.asm).
desenhar_frame:
        CALL    apagar_sprites_mod              ; apaga a pose do quadro anterior...
        CALL    desenhar_sprites_mod            ; ...e desenha a pose nova, memorizando-a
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
        MOV     BYTE [cor],8                    ; cinza: linhas de perspectiva no piso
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
        MOV     BYTE [cor],15                   ; branco intenso: moldura da area de luta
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

; desenhar_montanha - fundo distante da arena (horizonte em y=239)
; Chamada apenas por desenhar_arena (1x por round), nunca por
; desenhar_frame: nada aqui e redesenhado a cada quadro.
; O horizonte em y=230 fica acima do topo do boneco no apice do
; pulo (jog_y=160 + 40 corpo + 8 + r=7 da cabeca = 215), por isso
; apagar_sprites_mod nunca apaga parte da montanha.
; Altera [cor]; quem chama restaura a cor da borda.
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

; desenhar_hud - barras de energia dos dois jogadores, cronometro e placar.
; As barras sao 10 tracos verticais (um por unidade de energia): as de J1
; crescem da esquerda para a direita a partir de x=30, as de J2 da direita
; para a esquerda a partir de x=610. Primeiro apaga a area toda em preto,
; depois pinta so os tracos correspondentes a energia restante.
desenhar_hud:
        MOV BYTE [cor],0                        ; preto: cor usada para apagar as barras
        MOV BX,30                               ; inicio da faixa de energia do J1 (x=30)
apaga_hud1:
        PUSH BX                                 ; traco vertical de y=420 a y=435
        PUSH WORD 420
        PUSH BX
        PUSH WORD 435
        CALL line
        ADD BX,7                                ; passo de 7 px entre os tracos
        CMP BX,100                              ; apaga 10 posicoes de energia
        JB apaga_hud1
        MOV BX,610                              ; faixa do J2 comeca na direita (x=610)...
apaga_hud2:
        PUSH BX
        PUSH WORD 420
        PUSH BX
        PUSH WORD 435
        CALL line
        SUB BX,7                                ; ...e caminha para a esquerda
        CMP BX,540
        JA apaga_hud2
        XOR CX,CX
        MOV     CL,[jog1_vida]                  ; CL = energia de J1 = numero de tracos a pintar
        MOV     BX,30
hud1:
        MOV     AL,[cor_jog1]                   ; tracos na cor escolhida no menu
        MOV     [cor],AL
        PUSH    BX
        PUSH    WORD 420
        PUSH    BX
        PUSH    WORD 435
        CALL    line
        ADD     BX,7
        LOOP    hud1                            ; LOOP decrementa CX automaticamente
        XOR     CX,CX
        MOV     CL,[jog2_vida]                  ; CL = energia de J2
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
        MOV     AH,02h                          ; posiciona o cursor no alto, centro da tela
        MOV     BH,0
        MOV     DH,2
        MOV     DL,38
        INT     10h
        MOV     AL,[tempo_minutos]              ; converte os minutos em digito ASCII
        ADD     AL,'0'
        MOV     [digit_min],AL
        MOV     AL,[tempo_segundos]             ; separa os segundos em dezena e unidade...
        MOV     AH,0
        MOV     BL,10
        DIV     BL                              ; ...dividindo por 10 (AL = quociente, AH = resto)
        ADD     AL,'0'                          ; converte os dois para ASCII
        ADD     AH,'0'
        MOV     [digit_seg1],AL
        MOV     [digit_seg2],AH
        MOV     AH,09h                          ; escreve o digito dos minutos
        MOV     AL,[digit_min]
        MOV     BH,0
        MOV     BL,15
        MOV     CX,1
        INT     10h
        INC     DL
        MOV     AH,02h
        INT     10h
        MOV     AH,09h
        MOV     AL,':'                          ; escreve os dois pontos do cronometro
        MOV     CX,1
        INT     10h
        INC     DL
        MOV     AH,02h
        INT     10h
        MOV     AH,09h
        MOV     AL,[digit_seg1]                 ; escreve a dezena dos segundos
        MOV     CX,1
        INT     10h
        INC     DL
        MOV     AH,02h
        INT     10h
        MOV     AH,09h
        MOV     AL,[digit_seg2]                 ; escreve a unidade dos segundos
        MOV     CX,1
        INT     10h
        CALL    desenhar_rounds                 ; e por fim o placar de rounds
        RET

; -----------------------------------------------------------------------------
; desenhar_rounds - placar da partida: dois circulos por jogador, vazios
; quando o round nao foi ganho e preenchidos na cor do jogador quando foi.
desenhar_rounds:
        MOV     BYTE [cor],0                    ; preto: apaga os quatro marcadores antes de repintar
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

        CMP BYTE [rounds_jog1],0                ; J1 ganhou pelo menos 1 round?
        JE rd1_segundo
        MOV AL,[cor_jog1]
        MOV [cor],AL
        PUSH WORD 30
        PUSH WORD 390
        PUSH WORD 4
        CALL full_circle
rd1_segundo:
        CMP BYTE [rounds_jog1],1                ; ganhou os 2 rounds?
        JBE rd1_fim
        MOV AL,[cor_jog1]
        MOV [cor],AL
        PUSH WORD 42
        PUSH WORD 390
        PUSH WORD 4
        CALL full_circle
rd1_fim:
        CMP BYTE [rounds_jog2],0                ; mesma verificacao para o J2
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

; -----------------------------------------------------------------------------
; desenhar_sprites / sprite_jogador1/2 / desenha_boneco - VERSAO ANTIGA do
; desenho dos bonecos, substituida por sprites.asm (que tambem sabe apagar
; a pose anterior). Mantidas como referencia; nao sao mais chamadas.
desenhar_sprites:
        MOV     AL,[cor_jog1]
        CMP     BYTE [j1_hit],0                 ; cor base do J1, trocada por branco se levou dano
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
        CMP     BYTE [j1_agachado],1            ; agachado: desenha o boneco mais baixo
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

        MOV     CX,BX                           ; tronco: 35 px acima da base
        SUB     CX,35
        PUSH    AX
        PUSH    CX
        PUSH    AX
        PUSH    BX
        CALL    line

        MOV     CX,BX                           ; cabeca: circulo de raio 7, 52 px acima da base
        SUB     CX,52
        PUSH    AX
        PUSH    CX
        PUSH    WORD 7
        CALL    circle

        POP     BX
        POP     AX
        POP     BP
        RET

; texto_pausa - escreve a mensagem de pausa na posicao (DH,DL).
texto_pausa:
        PUSH    ES
        PUSH    DS
        MOV     AX,data                         ; o servico 13h exige ES:BP apontando para o texto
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

; desenhar_gameover - tela final: "GAME OVER", quem venceu (ou empate) e a
; pergunta de nova partida. Escrita em modo texto.
desenhar_gameover:
        PUSH    ES
        PUSH    DS
        MOV     AX,data
        MOV     DS,AX
        MOV     ES,AX
        MOV     AH,02h
        MOV     BH,0
        MOV     DH,12                           ; centraliza o "GAME OVER" na tela de texto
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
        CMP     BYTE [vencedor_partida],3       ; por padrao, texto de vitoria do J1
        JE NEAR imprime_empate                  ; vencedor 3 = empate
        CMP     BYTE [vencedor_partida],1       ; vencedor 1 = jogador 1
        JE NEAR imprime_vencedor
        MOV     BP,txt_jogador2                 ; senao, foi o jogador 2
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
        MOV     BP,txt_nova                     ; pergunta se o jogador quer outra partida
        MOV     CX,19
        MOV     AX,1301h
        MOV     BX,15
        INT     10h
        POP     DS
        POP     ES
        RET
