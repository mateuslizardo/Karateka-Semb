EXTERN init, menu, engine
EXTERN restore_system

GLOBAL ..start
GLOBAL cor
GLOBAL clock_offset_dos, clock_cs_dos, key_offset_dos, key_cs_dos
GLOBAL modo_anterior, tecla, p_i, p_t, cor_jog1, cor_jog2, deltAX, deltay
GLOBAL tique, segundo, minuto, hora, flag_update
GLOBAL flag_tick, hud_sujo, ultimo_golpe, teclas_down
GLOBAL jog1_x, jog1_y, jog2_x, jog2_y
GLOBAL jog1_estado, jog2_estado, jog1_direcao, jog2_direcao
GLOBAL jog1_vida, jog2_vida
GLOBAL estado_jogo, round_atual, rounds_jog1, rounds_jog2, vencedor_partida
GLOBAL tempo_minutos, tempo_segundos

segment code
..start:
    MOV     AX,data
    MOV     DS,AX
    MOV     AX,stack
    MOV     SS,AX
    MOV     SP,stacktop

    CALL init
    CALL menu
    CALL engine
    CALL restore_system

    MOV AH, 4Ch
    INT 21h

segment data
        cor		db		branco_intenso
                                    ; I R G B COR
        preto			equ		0	; 0 0 0 0 pRETo
        azul			equ		1	; 0 0 0 1 azul
        verde			equ		2	; 0 0 1 0 verde
        cyan			equ		3	; 0 0 1 1 cyan
        vermelho		equ		4	; 0 1 0 0 vermelho
        magenta			equ		5	; 0 1 0 1 magenta
        marrom			equ		6	; 0 1 1 0 marrom
        branco			equ		7	; 0 1 1 1 branco
        cinza			equ		8	; 1 0 0 0 cinza
        azul_claro		equ		9	; 1 0 0 1 azul claro
        verde_claro		equ		10	; 1 0 1 0 verde claro
        cyan_claro		equ		11	; 1 0 1 1 cyan claro
        rosa			equ		12	; 1 1 0 0 rosa
        magenta_claro	equ		13	; 1 1 0 1 magenta claro
        amarelo			equ		14	; 1 1 1 0 amarelo
        branco_intenso	equ		15	; 1 1 1 1 branco INTenso

        eoi             EQU 20h
        pictrl          EQU 20h
        kb_data         EQU 60h
        kb_ctl          EQU 61h 
        INT8            EQU 08h
        INT9            EQU 09h

        clock_offset_dos    DW 0
        clock_cs_dos        DW 0
        key_offset_dos      DW 0
        key_cs_dos          DW 0

        modo_anterior	db		0

        ; Todos os mapeamentos de letra abaixo são feitos para interrupção de hardware com a tabela scancode set 1 para make (a mesma da época que o 8086 foi projetado)
        letra_u         EQU 16h
        letra_j         EQU 24h
        letra_i         EQU 17h
        letra_k         EQU 25h
        letra_v         EQU 2Fh
        letra_d         EQU 20h

        tecla_u         DB 0
        tecla           RESB 8
        p_i             DW 0
        p_t             DW 0
        teclasc         DB 0,0,13,10,'$'
        lida            DB 0

        linha   		dw  	0
        coluna  		dw  	0
        deltAX			dw		0
        deltay			dw		0	
        mens    		db  	'Funcao Grafica'

        tique           DB 0
        segundo         DB 0
        minuto          DB 0
        hora            DB 0
        hora_modificada DB 0
        flag_update     DB 0            ; INT 8: 1 a cada segundo
        flag_tick       DB 0            ; INT 8: 1 a cada tick (60 Hz) = passo do jogo
        hud_sujo        DB 0            ; 1 = HUD precisa ser redesenhado
        ultimo_golpe    DB 0            ; 0=ninguem, 1/2 = quem acertou o ultimo golpe (desempate)
        teclas_down     TIMES 128 DB 0  ; estado das teclas (1 = pressionada), indexado pelo scancode
        horario         DB 0,0,':',0,0,':',0,0,' ',' ',' ',13,'$',' '

        ; Cores iniciais validas e diferentes (o menu so aceita ENTER com cores
        ; diferentes e nao pretas)
        cor_jog1        DB 4
        cor_jog2        DB 9

        ; --- Contrato de Estado (Fisica <-> Graficos) ---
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

        ; --- Variaveis do Fluxo da Partida ---
        estado_jogo         DB TELA_LUTA
        round_atual         DB 1
        rounds_jog1         DB 0
        rounds_jog2         DB 0
        vencedor_partida    DB 0    ; 0=nenhum, 1=jog1, 2=jog2, 3=empate
        tempo_minutos       DB TEMPO_ROUND_MIN_INI
        tempo_segundos      DB 0

        ; --- Variaveis do Jogador 1 (Karateka) ---
        ; ATENCAO: a ordem dos campos x,y,estado,direcao,vida e usada por players.asm
        jog1_x              DW 150
        jog1_y              DW 100
        jog1_estado         DB ESTADO_PARADO
        jog1_direcao        DB DIR_DIREITA
        jog1_vida           DB ENERGIA_INICIAL

        ; --- Variaveis do Jogador 2 (Inimigo) ---
        jog2_x              DW 490
        jog2_y              DW 100
        jog2_estado         DB ESTADO_PARADO
        jog2_direcao        DB DIR_ESQUERDA
        jog2_vida           DB ENERGIA_INICIAL

segment stack stack
        RESB 256
stacktop:
