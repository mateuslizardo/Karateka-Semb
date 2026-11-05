EXTERN p_i, tecla, teclas_down
GLOBAL keyINT

kb_data EQU 60h
kb_ctl  EQU 61h
pictrl  EQU 20h
eoi     EQU 20h

segment data
segment code
keyINT:
        PUSH    AX					; Salva contexto na pilha
        PUSH    BX
        PUSH    DS

        MOV     AX,data
        MOV     DS,AX

        IN      AL, kb_data
        CMP     AL,0E0h
        JE      teclado_ack
        PUSH    AX
        INC     WORD [p_i]
        AND     WORD [p_i],7
        MOV     BX,[p_i]
        MOV     [BX+tecla],AL
        POP     AX
        TEST    AL,80h
        JNZ     tecla_solta
        MOV     AH,0
        MOV     BX,AX
        MOV     BYTE [BX+teclas_down],1
        JMP     teclado_ack
tecla_solta:
        AND     AL,7Fh
        MOV     AH,0
        MOV     BX,AX
        MOV     BYTE [BX+teclas_down],0
teclado_ack:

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