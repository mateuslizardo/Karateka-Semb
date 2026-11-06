; keyInt.asm - Tratador da INT 9 (interrupcao de hardware do teclado)
; Dispara a cada tecla PRESSIONADA e a cada tecla SOLTA. O teclado usa o
; scancode set 1: pressionar gera o codigo "make" (bit 7 = 0) e soltar gera
; o "break", que e o mesmo codigo com o bit 7 em 1 (make + 80h).
;
; O tratador alimenta DUAS estruturas, com propositos diferentes:
;   1) tecla / p_i  - fila circular de 8 eventos, consumida por menu.asm e
;      por engine.asm (ler_teclas). Serve para acoes de UMA vez, como golpes,
;      pausa ou confirmacoes, em que cada pressionada vale um evento.
;   2) teclas_down  - vetor de 128 bytes indexado pelo scancode, com 1 para
;      tecla segurada e 0 para solta. Serve para acoes CONTINUAS, como andar
;      e agachar, em que interessa o estado atual e nao o evento.
;
; Regra de ouro de um tratador: salvar na pilha todo registrador que usar,
; nao chamar o DOS, ser curto e terminar enviando EOI ao PIC.

EXTERN p_i, tecla, teclas_down                  ; fila e vetor de estado declarados em main.asm
GLOBAL keyINT

kb_data EQU 60h                                 ; porta de dados: scancode da tecla
kb_ctl  EQU 61h                                 ; porta de controle do teclado
pictrl  EQU 20h                                 ; porta de comando do PIC 8259
eoi     EQU 20h                                 ; byte End Of Interrupt

segment data
segment code
keyINT:
        PUSH    AX					; Salva contexto na pilha
        PUSH    BX
        PUSH    DS

        MOV     AX,data                         ; o tratador precisa do NOSSO DS: o DS do programa
        MOV     DS,AX                           ; interrompido pode ser qualquer um

        ; Le o scancode da porta 60h. A leitura e obrigatoria: enquanto o byte
        ; nao for lido, o controlador do teclado nao aceita a proxima tecla.
        IN      AL, kb_data
        CMP     AL,0E0h                         ; E0h e apenas um prefixo de tecla estendida...
        JE      teclado_ack                     ; ...nao e evento: so confirma e sai
        ; --- 1) Enfileira o evento na fila circular (produtor) ---
        PUSH    AX
        INC     WORD [p_i]                      ; avanca o indice de insercao...
        AND     WORD [p_i],7                    ; ...circularmente dentro das 8 posicoes
        MOV     BX,[p_i]
        MOV     [BX+tecla],AL                   ; grava o scancode na posicao nova da fila
        POP     AX
        ; --- 2) Atualiza o vetor de teclas seguradas ---
        ; Bit 7 do scancode: 0 = tecla pressionada (make), 1 = solta (break).
        TEST    AL,80h
        JNZ     tecla_solta                     ; bit 7 ligado => foi uma tecla SOLTA
        MOV     AH,0                            ; zera AH para usar AX como indice de 16 bits
        MOV     BX,AX                           ; BX = scancode
        MOV     BYTE [BX+teclas_down],1         ; marca a tecla como pressionada
        JMP     teclado_ack
tecla_solta:                                    ; limpa o bit 7 para obter o codigo da tecla
        AND     AL,7Fh
        MOV     AH,0                            ; BX = scancode da tecla que foi solta
        MOV     BX,AX
        MOV     BYTE [BX+teclas_down],0         ; marca a tecla como liberada
        ; --- 3) Libera o controlador do teclado (PPI 8255) e o PIC ---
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