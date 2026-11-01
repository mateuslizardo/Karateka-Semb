
EXTERN circle, cor
GLOBAL menu

cyan EQU 3

segment code
; Desenhar blocos de cores
menu:
        MOV     byte[cor], cyan
        MOV		AX,200
		PUSH	AX
		MOV		AX,200
		PUSH	AX
		MOV		AX,100
		PUSH	AX
		CALL	circle

        RET
        