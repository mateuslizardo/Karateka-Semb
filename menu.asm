EXTERN cor_jog1, cor_jog2, p_i, p_t, tecla
GLOBAL menu

letra_w EQU 11h
letra_s EQU 1Fh
seta_cima EQU 48h
seta_baixo EQU 50h
tecla_enter EQU 1Ch

segment data
nomes_cores:
        DW nome_preto, nome_azul, nome_verde, nome_cyan
        DW nome_vermelho, nome_magenta, nome_marrom, nome_branco
        DW nome_cinza, nome_azul_claro, nome_verde_claro, nome_cyan_claro
        DW nome_rosa, nome_magenta_claro, nome_amarelo, nome_branco_intenso
comprimentos_cores:
        DB 5, 4, 5, 4, 8, 7, 6, 6, 5, 10, 11, 10, 4, 13, 7, 14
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
titulo_jogador1    DB 'JOGADOR 1 - W/S'
titulo_jogador2    DB 'JOGADOR 2 - SETAS'
instrucoes         DB 'W/S: jogador 1   SETAS: jogador 2   ENTER: confirmar'
aviso              DB 'CORES IGUAIS OU PRETO: ESCOLHA CORES DIFERENTES E VISIVEIS'
aviso_len          EQU $-aviso
aviso_limpo        TIMES aviso_len DB ' '

segment code
menu:
        CALL    desenha_menu

verifica_tecla:
        PUSHF
        CLI
        MOV     AX,[p_i]
        CMP     AX,[p_t]
        JE NEAR nenhuma_tecla
        INC     WORD [p_t]
        AND     WORD [p_t],7
        MOV     BX,[p_t]
        XOR     AX,AX
        MOV     AL,[BX+tecla]
        POPF

        CMP     AL,80h
        JAE NEAR verifica_tecla
        CMP     AL,letra_w
        JNE NEAR verifica_s
        CMP     BYTE [cor_jog1],0
        JE NEAR verifica_tecla
        DEC     BYTE [cor_jog1]
        JMP     atualiza_menu

verifica_s:
        CMP     AL,letra_s
        JNE NEAR verifica_cima
        CMP     BYTE [cor_jog1],15
        JE NEAR verifica_tecla
        INC     BYTE [cor_jog1]
        JMP     atualiza_menu

verifica_cima:
        CMP     AL,seta_cima
        JNE NEAR verifica_baixo
        CMP     BYTE [cor_jog2],0
        JE NEAR verifica_tecla
        DEC     BYTE [cor_jog2]
        JMP     atualiza_menu

verifica_baixo:
        CMP     AL,seta_baixo
        JNE NEAR verifica_enter
        CMP     BYTE [cor_jog2],15
        JE NEAR verifica_tecla
        INC     BYTE [cor_jog2]
        JMP     atualiza_menu

verifica_enter:
        CMP     AL,tecla_enter
        JNE NEAR verifica_tecla
        ; ENTER so e aceito com cores diferentes e nenhuma preta
        MOV     AL,[cor_jog1]
        MOV     AH,[cor_jog2]
        CMP     AL,0
        JE NEAR cores_invalidas
        CMP     AH,0
        JE NEAR cores_invalidas
        CMP     AL,AH
        JE NEAR cores_invalidas
        CLI
        MOV     AX,[p_i]
        MOV     [p_t],AX
        STI
        RET

cores_invalidas:
        MOV     SI,aviso
        MOV     CX,aviso_len
        MOV     DH,27
        MOV     DL,1
        MOV     BL,12
        CALL    escreve_texto
        JMP     verifica_tecla

atualiza_menu:
        CALL    desenha_menu
        JMP     verifica_tecla

nenhuma_tecla:
        POPF
        JMP     verifica_tecla

desenha_menu:
        PUSH    AX
        PUSH    BX
        PUSH    CX
        PUSH    DX
        PUSH    SI
        PUSH    DI
        PUSH    BP

        MOV     SI,titulo_jogador1
        MOV     CX,15
        MOV     DH,0
        MOV     DL,1
        MOV     BL,15
        CALL    escreve_texto

        MOV     SI,titulo_jogador2
        MOV     CX,17
        MOV     DH,13
        MOV     DL,1
        MOV     BL,15
        CALL    escreve_texto

        MOV     AL,[cor_jog1]
        MOV     DH,2
        CALL    desenha_opcoes

        MOV     AL,[cor_jog2]
        MOV     DH,15
        CALL    desenha_opcoes

        MOV     SI,instrucoes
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

desenha_opcoes:
        PUSH    AX
        PUSH    BX
        PUSH    CX
        PUSH    DX
        PUSH    SI
        PUSH    DI
        PUSH    BP

        XOR     BP,BP
        MOV     BP,AX
        AND     BP,00FFh
        MOV     DI,DX
        MOV     CL,8
        SHR     DI,CL
        XOR     SI,SI

proxima_opcao:
        MOV     AX,SI
        AND     AX,3
        MOV     BX,19
        MUL     BX
        INC     AX
        MOV     DL,AL

        MOV     AX,SI
        SHR     AX,1
        SHR     AX,1
        SHL     AX,1
        ADD     AX,DI
        MOV     DH,AL

        MOV     AL,' '
        CMP     SI,BP
        JNE NEAR desenha_marcador
        MOV     AL,'>'
desenha_marcador:
        MOV     BL,15
        CALL    escreve_caractere

        INC     DL
        MOV     AL,0DBh
        MOV     BX,SI
        AND     BL,0Fh
        CALL    escreve_caractere

        INC     DL
        INC     DL
        PUSH    SI
        MOV     AX,SI
        MOV     BX,AX
        SHL     BX,1
        MOV     SI,[nomes_cores+BX]
        XOR     CX,CX
        MOV     BX,AX
        MOV     CL,[comprimentos_cores+BX]
        MOV     BL,15
        CALL    escreve_texto
        POP     SI

        INC     SI
        CMP     SI,16
        JB NEAR proxima_opcao

        POP     BP
        POP     DI
		POP		SI
        POP     DX
        POP     CX
        POP     BX
        POP     AX
        RET

escreve_caractere:
        PUSH    AX
        PUSH    BX
        PUSH    CX
        PUSH    DX
        PUSH    SI
        PUSH    DI
        PUSH    BP

        PUSH    AX
        MOV     AH,02h
        MOV     BH,0
        INT     10h
        POP     AX
        MOV     CX,1
        MOV     AH,09h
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

escreve_texto:
        PUSH    AX
        PUSH    BX
        PUSH    CX
        PUSH    DX
        PUSH    SI
        PUSH    DI
        PUSH    BP
        PUSH    ES

        MOV     AX,DS
        MOV     ES,AX
        MOV     BP,SI
        MOV     AX,1301h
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
