; main.asm - Modulo principal do jogo (Karateka 8086)
;
; Este arquivo acumula DOIS papeis:
;   1) Ponto de entrada (..start): prepara os registradores de segmento e
;      chama os modulos na ordem init -> menu -> engine -> restore_system,
;      encerrando o processo no DOS ao final.
;   2) Area de dados global: TODAS as variaveis compartilhadas entre os
;      modulos (estado dos lutadores, relogio, teclado, placar) ficam aqui,
;      no "segment data", e sao exportadas com GLOBAL para os outros .asm.
;      Os demais arquivos as acessam declarando EXTERN.
;
; Divisao dos modulos do projeto:
;   init.asm     - instala as interrupcoes (INT 8 / INT 9) e o modo de video
;   keyInt.asm   - tratador da INT 9 (teclado); alimenta a fila "tecla"
;   clockInt.asm - tratador da INT 8 (PIT a 60 Hz); gera flag_tick/flag_update
;   menu.asm     - tela inicial de escolha das cores dos dois jogadores
;   engine.asm   - laco principal: entrada, telas, HUD, cronometro e desenho
;   players.asm  - fisica dos lutadores (pulo, alcance dos golpes, dano)
;   sprites.asm  - desenho e apagamento dos bonecos quadro a quadro
;   grafico.asm  - biblioteca grafica fornecida (plot_xy, line, circle...)

EXTERN init, menu, engine                       ; rotinas de mais alto nivel chamadas por ..start
EXTERN restore_system                           ; desfaz o que init instalou (INTs, PIT e video)

GLOBAL ..start                                  ; ponto de entrada exigido pelo Freelink
GLOBAL cor                                      ; cor corrente lida pela biblioteca grafica
GLOBAL clock_offset_dos, clock_cs_dos, key_offset_dos, key_cs_dos ; vetores originais do DOS, salvos por init.asm
GLOBAL modo_anterior, tecla, p_i, p_t, cor_jog1, cor_jog2, deltAX, deltay ; teclado, cores escolhidas no menu e auxiliares de "line"
GLOBAL tique, segundo, minuto, hora, flag_update ; relogio de tempo real incrementado pela INT 8
GLOBAL flag_tick, hud_sujo, ultimo_golpe, teclas_down ; flags de sincronismo, HUD e desempate
GLOBAL jog1_x, jog1_y, jog2_x, jog2_y           ; posicao (x,y) de cada lutador na tela
GLOBAL jog1_estado, jog2_estado, jog1_direcao, jog2_direcao ; estado da animacao e lado para onde cada um olha
GLOBAL jog1_vida, jog2_vida                     ; energia (vida) restante de cada lutador no round
GLOBAL estado_jogo, round_atual, rounds_jog1, rounds_jog2, vencedor_partida ; controle de telas, numero do round e placar
GLOBAL tempo_minutos, tempo_segundos            ; cronometro do round (contagem regressiva)

segment code
..start:
    MOV     AX,data                             ; AX recebe o endereco do segmento de dados...
    MOV     DS,AX                               ; ...e DS passa a apontar para ele
    MOV     AX,stack                            ; carrega o segmento da pilha declarado no fim deste arquivo
    MOV     SS,AX
    MOV     SP,stacktop                         ; SP no topo da pilha (ela cresce para enderecos menores)

    CALL init                                   ; instala INT 8/INT 9, PIT a 60 Hz e modo grafico 12h
    CALL menu                                   ; bloqueia ate os dois jogadores confirmarem as cores
    CALL engine                                 ; laco principal da partida; so retorna ao fim do jogo
    CALL restore_system                         ; devolve interrupcoes, PIT e modo de video ao estado original

    MOV AH, 4Ch                                 ; servico 4Ch do DOS = terminar o processo
    INT 21h

segment data
        ; --- Paleta fixa de 16 cores do modo 12h (EGA/VGA 640x480) ---
        ; A variavel "cor" guarda a cor corrente: a biblioteca grafico.asm a
        ; le em cada plot_xy/line/circle, em vez de receber a cor como
        ; parametro na pilha. Quem desenha escreve em [cor] antes de chamar.
        ; Os EQU abaixo dao nome aos 4 bits IRGB de cada cor do modo.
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

        ; --- Portas de E/S e vetores usados pelos tratadores de interrupcao ---
        eoi             EQU 20h                 ; byte End Of Interrupt, avisa o PIC que a INT acabou
        pictrl          EQU 20h                 ; porta de comando do PIC 8259
        kb_data         EQU 60h                 ; porta de dados do teclado (onde se le o scancode)
        kb_ctl          EQU 61h                 ; porta de controle do teclado (PPI 8255)
        INT8            EQU 08h                 ; vetor da interrupcao do temporizador (PIT)
        INT9            EQU 09h                 ; vetor da interrupcao do teclado

        ; Enderecos (offset:segmento) dos tratadores ORIGINAIS do DOS.
        ; init.asm os salva aqui antes de instalar os nossos; restore_system
        ; os devolve a tabela de vetores na saida, senao o DOS fica instavel.
        clock_offset_dos    DW 0
        clock_cs_dos        DW 0
        key_offset_dos      DW 0
        key_cs_dos          DW 0

        ; Modo de video em que a maquina estava antes do jogo, para restaurar
        modo_anterior	db		0

        ; Todos os mapeamentos de letra abaixo são feitos para interrupção de hardware com a tabela scancode set 1 para make (a mesma da época que o 8086 foi projetado)
        letra_u         EQU 16h
        letra_j         EQU 24h
        letra_i         EQU 17h
        letra_k         EQU 25h
        letra_v         EQU 2Fh
        letra_d         EQU 20h

        ; --- Fila circular de teclas preenchida pela INT 9 (keyInt.asm) ---
        ; p_i = indice de INSERCAO, avancado pela interrupcao (produtor).
        ; p_t = indice de RETIRADA, avancado pelo laco do jogo (consumidor).
        ; Sao 8 posicoes e os indices andam com AND 7 (aritmetica circular).
        ; Quando p_i == p_t a fila esta vazia. Ler os indices exige CLI, pois
        ; a interrupcao pode alterar p_i no meio de uma comparacao.
        tecla_u         DB 0
        tecla           RESB 8                  ; buffer circular com os ultimos 8 scancodes
        p_i             DW 0                    ; indice de insercao (escrito pela INT 9)
        p_t             DW 0                    ; indice de retirada (lido pelo jogo)
        teclasc         DB 0,0,13,10,'$'
        lida            DB 0

        ; Auxiliares internos do algoritmo de reta (Bresenham) do grafico.asm
        linha   		dw  	0
        coluna  		dw  	0
        deltAX			dw		0
        deltay			dw		0	
        mens    		db  	'Funcao Grafica'

        ; --- Relogio de tempo real mantido pela INT 8 (clockInt.asm) ---
        ; O PIT foi reprogramado para 60 Hz, logo 60 tiques = 1 segundo.
        tique           DB 0                    ; conta 0..59; a cada 60 tiques fecha 1 segundo
        segundo         DB 0                    ; segundos do relogio de tempo real
        minuto          DB 0                    ; minutos do relogio de tempo real
        hora            DB 0                    ; horas do relogio de tempo real
        hora_modificada DB 0
        flag_update     DB 0            ; INT 8: 1 a cada segundo
        flag_tick       DB 0            ; INT 8: 1 a cada tick (60 Hz) = passo do jogo
        hud_sujo        DB 0            ; 1 = HUD precisa ser redesenhado
        ultimo_golpe    DB 0            ; 0=ninguem, 1/2 = quem acertou o ultimo golpe (desempate)
        teclas_down     TIMES 128 DB 0  ; estado das teclas (1 = pressionada), indexado pelo scancode
        horario         DB 0,0,':',0,0,':',0,0,' ',' ',' ',13,'$',' '

        ; Cores iniciais validas e diferentes (o menu so aceita ENTER com cores
        ; diferentes e nao pretas)
        cor_jog1        DB 4                    ; vermelho: cor inicial do jogador 1
        cor_jog2        DB 9                    ; azul claro: cor inicial do jogador 2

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
        estado_jogo         DB TELA_LUTA        ; tela corrente (menu, luta, pausa, saida, fim)
        round_atual         DB 1                ; numero do round em andamento (1 a 3)
        rounds_jog1         DB 0                ; rounds que o jogador 1 ja venceu
        rounds_jog2         DB 0                ; rounds que o jogador 2 ja venceu
        vencedor_partida    DB 0    ; 0=nenhum, 1=jog1, 2=jog2, 3=empate
        tempo_minutos       DB TEMPO_ROUND_MIN_INI ; minutos restantes no round corrente
        tempo_segundos      DB 0                ; segundos restantes no round corrente

        ; --- Variaveis do Jogador 1 (Karateka) ---
        jog1_x              DW 150              ; x inicial: lado esquerdo da arena
        jog1_y              DW 100              ; y da base do boneco; 100 = altura do chao
        jog1_estado         DB ESTADO_PARADO    ; animacao corrente (ver ESTADO_*)
        jog1_direcao        DB DIR_DIREITA      ; comeca de frente para o oponente (a direita)
        jog1_vida           DB ENERGIA_INICIAL  ; 10 unidades de energia no inicio do round

        ; --- Variaveis do Jogador 2 (Inimigo) ---
        jog2_x              DW 490              ; x inicial: lado direito da arena
        jog2_y              DW 100              ; y da base do boneco; 100 = altura do chao
        jog2_estado         DB ESTADO_PARADO    ; animacao corrente (ver ESTADO_*)
        jog2_direcao        DB DIR_ESQUERDA     ; comeca de frente para o oponente (a esquerda)
        jog2_vida           DB ENERGIA_INICIAL  ; 10 unidades de energia no inicio do round

segment stack stack
        RESB 256                                ; 256 bytes reservados para a pilha do programa
stacktop:
