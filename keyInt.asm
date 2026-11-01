keyINT:
        PUSH    AX					; Salva contexto na pilha
        PUSH    BX
        PUSH    DS

        IN      AL, kb_data				; Le a porta 60h, que é onde está o byte do Make/Break da tecla. Esse valor é fornecido pelo chip "8255 PPI"
        INC     WORD [p_i]				; Incrementa p_i para indicar no loop principal que uma tecla foi acionada!
        AND     WORD [p_i],7			
        MOV     BX,[p_i]				; Carrega p_i em BX
        MOV     [BX+tecla],al			        ; Transfere o valor Make/Break da tecla armacenado em AL "linha 84" para o segmento de dados com offset DX, na variável "tecla"

        IN      AL, kb_ctl				; Le porta 61h, pois o bit mais significativo "bit 7" 
        OR      AL, 80h					; Faz operação lógica OR com o bit mais significativo do registrador AL (1XXXXXXX) -> Valor lido da porta 61h 
        OUT     kb_ctl, AL				; Seta o bit mais significativo da porta 61h
        AND     AL, 7Fh					; Restablece o valor do bit mais significativo do registrador AL (0XXXXXXX), alterado na linha 90 	
        OUT     kb_ctl, AL				; Reinicia o registrador de dislocamento 74LS322 e Livera a interrupção "CLR do flip-flop 7474". O 8255 - Programmable Peripheral Interface (PPI) fica pronto para recever um outro código da tecla https://es.wikipedia.org/wiki/INTel_8255

        MOV     AL, eoi					; Carrega o AL com a byte de End of Interruption, -> 20h por default
        OUT     pictrl, AL				; Livera o PIC

        POP     DS					; Reestablece os registradores salvos na linha 79 
        POP     BX
        POP     AX
        IRET

segment data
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