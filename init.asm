EXTERN ClockINT, keyINT
EXTERN clock_offset_dos, clock_cs_dos, key_offset_dos, key_cs_dos
EXTERN modo_anterior
GLOBAL init

INT8    EQU 08h
INT9    EQU 09h

segment code
init:        
        ; Instala a INT 8 (clock)
        CLI
        XOR     AX,AX
        MOV     ES,AX
        MOV     AX,[ES:INT8*4]
        MOV     [clock_offset_dos],AX
        MOV     AX,[ES:INT8*4+2]
        MOV     [clock_cs_dos],AX
        MOV     [ES:INT8*4+2],CS
        MOV     WORD [ES:INT8*4],ClockINT

        ; Instala a INT 9 (teclado)
        MOV     AX,[ES:INT9*4]
        MOV     [key_offset_dos],AX
        MOV     AX,[ES:INT9*4+2]
        MOV     [key_cs_dos],AX
        MOV     [ES:INT9*4+2],CS
        MOV     WORD [ES:INT9*4],keyINT
        STI

        ;Salvar modo corrente de video(vendo como está o modo de video da maquina)
        MOV  	AH,0Fh
    	INT  	10h
    	MOV  	[modo_anterior],AL   

        ;Alterar modo de video para gráfico 640x480 16 cores
    	MOV     	AL,12h
   		MOV     	AH,0
    	INT     	10h

        RET
        