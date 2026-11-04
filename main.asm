EXTERN init, menu, engine
GLOBAL ..start
GLOBAL cor
GLOBAL clock_offset_dos, clock_cs_dos, key_offset_dos, key_cs_dos
GLOBAL modo_anterior, tecla, p_i, p_t, cor_jog1, cor_jog2, deltAX, deltay
GLOBAL tique, segundo, minuto, hora, flag_update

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
        flag_update     DB 0
        horario         DB 0,0,':',0,0,':',0,0,' ',' ',' ',13,'$',' '

        cor_jog1        DB 0
        cor_jog2        DB 0

segment stack stack
        RESB 256
stacktop:
