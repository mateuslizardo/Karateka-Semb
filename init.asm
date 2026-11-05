EXTERN ClockINT, keyINT
EXTERN clock_offset_dos, clock_cs_dos, key_offset_dos, key_cs_dos
EXTERN modo_anterior
GLOBAL init, restore_system

INT8    EQU 08h
INT9    EQU 09h
PIT_DIVISOR EQU 19886           ; 1193182 / 19886 = 60 Hz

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

        ; Reprograma o PIT (canal 0) para 60 Hz: o jogo avanca a cada tick
        MOV     AL,36h
        OUT     43h,AL
        MOV     AX,PIT_DIVISOR
        OUT     40h,AL
        MOV     AL,AH
        OUT     40h,AL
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

restore_system:
        CLI
        XOR     AX,AX
        MOV     ES,AX
        MOV     AX,[clock_offset_dos]
        MOV     [ES:INT8*4],AX
        MOV     AX,[clock_cs_dos]
        MOV     [ES:INT8*4+2],AX
        MOV     AX,[key_offset_dos]
        MOV     [ES:INT9*4],AX
        MOV     AX,[key_cs_dos]
        MOV     [ES:INT9*4+2],AX

        ; Restaura o PIT para a taxa original (divisor 0 = 65536 = 18,2 Hz)
        MOV     AL,36h
        OUT     43h,AL
        XOR     AL,AL
        OUT     40h,AL
        OUT     40h,AL

        XOR     AX,AX
        MOV     AL,[modo_anterior]
        MOV     AH,0
        INT     10h
        STI
        RET
