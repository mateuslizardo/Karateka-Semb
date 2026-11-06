; menu.asm - Tela inicial de escolha das cores dos dois lutadores
; Roda em modo TEXTO, antes de engine.asm entrar no modo grafico. Mostra as
; 16 cores do modo 12h em duas listas (uma por jogador), com um marcador ">"
; na cor selecionada, e fica em laco lendo a fila de teclas da INT 9:
;
;   W / S          - jogador 1 sobe ou desce na lista de cores
;   Setas cima/baixo - jogador 2 sobe ou desce na lista
;   ENTER          - confirma e comeca a partida
;
; A escolha e gravada em cor_jog1 / cor_jog2 (declaradas em main.asm), que
; sao usadas depois para os bonecos e para as barras de energia do HUD.
;
; Regra de validacao: ENTER so e aceito se as duas cores forem DIFERENTES e
; nenhuma delas for preto (cor 0), senao o lutador ficaria invisivel contra
; o fundo ou os dois ficariam indistinguiveis. Caso contrario mostra o aviso.

EXTERN cor_jog1, cor_jog2, p_i, p_t, tecla      ; cores escolhidas e fila de teclas (main.asm)
GLOBAL menu

letra_w EQU 11h                                 ; scancodes (set 1) das teclas usadas no menu
letra_s EQU 1Fh
seta_cima EQU 48h
seta_baixo EQU 50h
tecla_enter EQU 1Ch

segment data
; Tabela de ponteiros para o nome de cada cor, na ordem dos codigos 0..15.
; Como os nomes tem tamanhos diferentes e o servico 13h da BIOS precisa do
; comprimento em CX, guardamos os tamanhos em uma segunda tabela paralela.
nomes_cores:
        DW nome_preto, nome_azul, nome_verde, nome_cyan
        DW nome_vermelho, nome_magenta, nome_marrom, nome_branco
        DW nome_cinza, nome_azul_claro, nome_verde_claro, nome_cyan_claro
        DW nome_rosa, nome_magenta_claro, nome_amarelo, nome_branco_intenso
comprimentos_cores:
        DB 5, 4, 5, 4, 8, 7, 6, 6, 5, 10, 11, 10, 4, 13, 7, 14 ; numero de letras de cada nome acima
nome_preto         DB 'preto'
nome_azul          DB 'azul'
nome_verde         DB 'verde'
nome_cyan          DB 'cyan'
nome_vermelho      DB 'vermelho'
nome_magenta       DB 'magenta'
nome_marrom        DB 'marrom'
nome_branco        DB 'branco'
nome_cinza         DB 'cinza'
nome_azul_claro    DB 'azul_claro'
nome_verde_claro   DB 'verde_claro'
nome_cyan_claro    DB 'cyan_claro'
nome_rosa          DB 'rosa'
nome_magenta_claro DB 'magenta_claro'
nome_amarelo       DB 'amarelo'
nome_branco_intenso DB 'branco_intenso'
; Textos fixos da tela
titulo_jogador1    DB 'JOGADOR 1 - W/S'
titulo_jogador2    DB 'JOGADOR 2 - SETAS'
instrucoes         DB 'W/S: jogador 1   SETAS: jogador 2   ENTER: confirmar'
aviso              DB 'CORES IGUAIS OU PRETO: ESCOLHA CORES DIFERENTES E VISIVEIS'
aviso_len          EQU $-aviso                  ; calculado pelo montador: tamanho do aviso
aviso_limpo        TIMES aviso_len DB ' '       ; mesma largura em espacos, para apagar o aviso

segment code
; menu - ponto de entrada do modulo. So retorna quando ENTER e aceito.
menu:
        CALL    desenha_menu                    ; pinta a tela do menu pela primeira vez

; --- Laco de leitura da fila circular preenchida pela INT 9 ---
verifica_tecla:
        PUSHF                                   ; guarda os flags e desabilita interrupcoes: p_i
        CLI                                     ; e alterado pela INT 9 e nao pode mudar no meio
        MOV     AX,[p_i]                        ; compara indice de insercao com o de retirada
        CMP     AX,[p_t]
        JE NEAR nenhuma_tecla                   ; iguais => fila vazia, nada a processar
        INC     WORD [p_t]                      ; consome um evento: avanca o indice de retirada...
        AND     WORD [p_t],7                    ; ...circularmente nas 8 posicoes
        MOV     BX,[p_t]
        XOR     AX,AX
        MOV     AL,[BX+tecla]                   ; AL = scancode retirado da fila
        POPF                                    ; reabilita interrupcoes (restaura os flags)

        ; Ignora os codigos "break" (tecla solta, bit 7 ligado): no menu
        ; interessa apenas o instante em que a tecla e pressionada.
        CMP     AL,80h
        JAE NEAR verifica_tecla
        ; --- W: jogador 1 sobe uma cor na lista ---
        CMP     AL,letra_w
        JNE NEAR verifica_s
        CMP     BYTE [cor_jog1],0               ; ja esta na primeira cor da lista?
        JE NEAR verifica_tecla                  ; sim: ignora para nao passar de 0
        DEC     BYTE [cor_jog1]                 ; nao: sobe uma posicao
        JMP     atualiza_menu

; --- S: jogador 1 desce uma cor na lista ---
verifica_s:
        CMP     AL,letra_s
        JNE NEAR verifica_cima
        CMP     BYTE [cor_jog1],15              ; ja esta na ultima cor (15)?
        JE NEAR verifica_tecla
        INC     BYTE [cor_jog1]                 ; nao: desce uma posicao
        JMP     atualiza_menu

; --- Seta para cima: jogador 2 sobe uma cor ---
verifica_cima:
        CMP     AL,seta_cima
        JNE NEAR verifica_baixo
        CMP     BYTE [cor_jog2],0               ; mesma logica do jogador 1, no limite inferior
        JE NEAR verifica_tecla
        DEC     BYTE [cor_jog2]
        JMP     atualiza_menu

; --- Seta para baixo: jogador 2 desce uma cor ---
verifica_baixo:
        CMP     AL,seta_baixo
        JNE NEAR verifica_enter
        CMP     BYTE [cor_jog2],15              ; mesma logica do jogador 1, no limite superior
        JE NEAR verifica_tecla
        INC     BYTE [cor_jog2]
        JMP     atualiza_menu

; --- ENTER: valida a escolha e sai do menu ---
verifica_enter:
        CMP     AL,tecla_enter
        JNE NEAR verifica_tecla
        ; ENTER so e aceito com cores diferentes e nenhuma preta
        MOV     AL,[cor_jog1]                   ; AL = cor do jogador 1, AH = cor do jogador 2
        MOV     AH,[cor_jog2]
        CMP     AL,0                            ; cor 0 (preto) nao e permitida...
        JE NEAR cores_invalidas
        CMP     AH,0                            ; ...para nenhum dos dois
        JE NEAR cores_invalidas
        CMP     AL,AH                           ; e as duas cores nao podem ser iguais
        JE NEAR cores_invalidas
        CLI                                     ; descarta as teclas pendentes antes de ir para a luta,
        MOV     AX,[p_i]                        ; para o ENTER nao vazar para dentro da partida
        MOV     [p_t],AX
        STI
        RET

; Escolha invalida: escreve o aviso em vermelho claro e volta ao laco
cores_invalidas:
        MOV     SI,aviso                        ; endereco do texto do aviso
        MOV     CX,aviso_len                    ; comprimento calculado pelo montador
        MOV     DH,27                           ; linha 27 da tela de texto
        MOV     DL,1
        MOV     BL,12                           ; cor 12 = rosa/vermelho claro (chama atencao)
        CALL    escreve_texto
        JMP     verifica_tecla

; Houve mudanca de cor: redesenha as duas listas
atualiza_menu:
        CALL    desenha_menu
        JMP     verifica_tecla

; Fila vazia: restaura os flags (o POPF reabilita as interrupcoes) e tenta de novo
nenhuma_tecla:
        POPF
        JMP     verifica_tecla

; -----------------------------------------------------------------------------
; desenha_menu - redesenha a tela inteira do menu.
; Preserva todos os registradores para poder ser chamada de qualquer ponto.
desenha_menu:
        PUSH    AX
        PUSH    BX
        PUSH    CX
        PUSH    DX
        PUSH    SI
        PUSH    DI
        PUSH    BP

        MOV     SI,titulo_jogador1              ; titulo e teclas do jogador 1 na linha 0
        MOV     CX,15
        MOV     DH,0
        MOV     DL,1
        MOV     BL,15
        CALL    escreve_texto

        MOV     SI,titulo_jogador2              ; titulo e teclas do jogador 2 na linha 13
        MOV     CX,17
        MOV     DH,13
        MOV     DL,1
        MOV     BL,15
        CALL    escreve_texto

        MOV     AL,[cor_jog1]                   ; lista do jogador 1 a partir da linha 2
        MOV     DH,2
        CALL    desenha_opcoes

        MOV     AL,[cor_jog2]                   ; lista do jogador 2 a partir da linha 15
        MOV     DH,15
        CALL    desenha_opcoes

        MOV     SI,instrucoes                   ; rodape com o resumo dos comandos
        MOV     CX,52
        MOV     DH,25
        MOV     DL,1
        MOV     BL,15
        CALL    escreve_texto

        ; apaga o aviso de cores invalidas (se estiver na tela)
        MOV     SI,aviso_limpo
        MOV     CX,aviso_len
        MOV     DH,27
        MOV     DL,1
        MOV     BL,15
        CALL    escreve_texto

        POP     BP
        POP     DI
        POP     SI
        POP     DX
        POP     CX
        POP     BX
        POP     AX
        RET

; -----------------------------------------------------------------------------
; desenha_opcoes - lista as 16 cores em 4 colunas x 4 linhas.
; Entrada: AL = cor atualmente selecionada (recebe o marcador ">")
;          DH = linha de texto em que o bloco comeca
; Cada item ocupa 19 colunas e e formado por: marcador, quadrado na propria
; cor (caractere 0DBh) e o nome da cor.
desenha_opcoes:
        PUSH    AX
        PUSH    BX
        PUSH    CX
        PUSH    DX
        PUSH    SI
        PUSH    DI
        PUSH    BP

        XOR     BP,BP                           ; BP = cor selecionada (apenas o byte baixo)
        MOV     BP,AX
        AND     BP,00FFh
        MOV     DI,DX                           ; DI = linha inicial do bloco (parte alta de DX)
        MOV     CL,8
        SHR     DI,CL
        XOR     SI,SI                           ; SI = indice da cor sendo desenhada (0..15)

proxima_opcao:
        MOV     AX,SI                           ; coluna = (indice mod 4) * 19 + 1
        AND     AX,3
        MOV     BX,19
        MUL     BX
        INC     AX
        MOV     DL,AL

        MOV     AX,SI                           ; linha = (indice div 4) * 2 + linha inicial
        SHR     AX,1
        SHR     AX,1
        SHL     AX,1
        ADD     AX,DI
        MOV     DH,AL

        MOV     AL,' '                          ; por padrao escreve um espaco...
        CMP     SI,BP                           ; ...mas se este item e o selecionado...
        JNE NEAR desenha_marcador
        MOV     AL,'>'                          ; ...troca pelo marcador ">"
desenha_marcador:
        MOV     BL,15
        CALL    escreve_caractere

        INC     DL
        MOV     AL,0DBh                         ; 0DBh = bloco cheio, pintado na propria cor do item
        MOV     BX,SI
        AND     BL,0Fh
        CALL    escreve_caractere

        INC     DL
        INC     DL
        PUSH    SI
        MOV     AX,SI
        MOV     BX,AX
        SHL     BX,1
        MOV     SI,[nomes_cores+BX]             ; SI = endereco do nome desta cor
        XOR     CX,CX
        MOV     BX,AX
        MOV     CL,[comprimentos_cores+BX]      ; CL = comprimento do nome
        MOV     BL,15
        CALL    escreve_texto
        POP     SI

        INC     SI                              ; proximo item
        CMP     SI,16                           ; repete para as 16 cores
        JB NEAR proxima_opcao

        POP     BP
        POP     DI
		POP		SI
        POP     DX
        POP     CX
        POP     BX
        POP     AX
        RET

; -----------------------------------------------------------------------------
; escreve_caractere - escreve UM caractere com cor na posicao (DH,DL).
; Entrada: AL = caractere, BL = cor, DH = linha, DL = coluna
escreve_caractere:
        PUSH    AX
        PUSH    BX
        PUSH    CX
        PUSH    DX
        PUSH    SI
        PUSH    DI
        PUSH    BP

        PUSH    AX
        MOV     AH,02h                          ; servico 02h: posiciona o cursor em (DH,DL)
        MOV     BH,0
        INT     10h
        POP     AX
        MOV     CX,1
        MOV     AH,09h                          ; servico 09h: escreve caractere com atributo de cor
        MOV     BH,0
        INT     10h

        POP     BP
        POP     DI
        POP     SI
        POP     DX
        POP     CX
        POP     BX
        POP     AX
        RET

; -----------------------------------------------------------------------------
; escreve_texto - escreve uma cadeia de caracteres com cor (servico 13h).
; Entrada: SI = endereco do texto, CX = quantidade de caracteres,
;          BL = cor, DH = linha, DL = coluna
escreve_texto:
        PUSH    AX
        PUSH    BX
        PUSH    CX
        PUSH    DX
        PUSH    SI
        PUSH    DI
        PUSH    BP
        PUSH    ES

        MOV     AX,DS                           ; ES:BP tem de apontar para o texto (exigencia do 13h)
        MOV     ES,AX
        MOV     BP,SI
        MOV     AX,1301h                        ; servico 13h, subfuncao 01: escreve cadeia com cor
        MOV     BH,0
        INT     10h

        POP     ES
        POP     BP
        POP     DI
        POP     SI
        POP     DX
        POP     CX
        POP     BX
        POP     AX
        RET
