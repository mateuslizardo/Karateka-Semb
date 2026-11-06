; init.asm - Preparacao e restauracao do hardware
; Duas rotinas simetricas:
;   init           - assume o controle da maquina: troca os vetores das
;                    INT 8 (temporizador) e INT 9 (teclado) pelos tratadores
;                    do jogo, acelera o PIT para 60 Hz e entra no modo
;                    grafico 640x480 com 16 cores.
;   restore_system - desfaz tudo na ordem inversa antes de voltar ao DOS.
;
; Por que salvar/restaurar: a tabela de vetores de interrupcao fica nos
; primeiros 1024 bytes da memoria (vetor N em 0000:N*4) e e compartilhada
; com o DOS. Se sairmos sem repor os vetores e a frequencia do PIT, o DOS
; continua chamando codigo que nao existe mais e a maquina travar.

EXTERN ClockINT, keyINT                         ; tratadores definidos em clockInt.asm e keyInt.asm
EXTERN clock_offset_dos, clock_cs_dos, key_offset_dos, key_cs_dos ; variaveis de main.asm onde os vetores antigos ficam
EXTERN modo_anterior                            ; modo de video anterior, salvo abaixo
GLOBAL init, restore_system

INT8    EQU 08h                                 ; numero do vetor da interrupcao do temporizador
INT9    EQU 09h                                 ; numero do vetor da interrupcao do teclado
PIT_DIVISOR EQU 19886           ; 1193182 / 19886 = 60 Hz

segment code
init:        
        ; --- 1) Troca do vetor da INT 8 (temporizador / PIT) ---
        ; CLI desabilita interrupcoes: trocar offset e segmento nao e atomico,
        ; e uma INT 8 disparada no meio usaria um endereco meio velho/meio novo.
        ; Instala a INT 8 (clock)
        CLI
        XOR     AX,AX                           ; ES = 0: a tabela de vetores comeca em 0000:0000
        MOV     ES,AX
        MOV     AX,[ES:INT8*4]                  ; le o offset do tratador atual da INT 8...
        MOV     [clock_offset_dos],AX           ; ...e guarda em main.asm para repor na saida
        MOV     AX,[ES:INT8*4+2]                ; le o segmento do tratador atual...
        MOV     [clock_cs_dos],AX               ; ...e guarda tambem
        MOV     [ES:INT8*4+2],CS                ; grava o NOSSO segmento (CS) no vetor da INT 8
        MOV     WORD [ES:INT8*4],ClockINT       ; grava o offset do nosso ClockINT

        ; --- 2) Troca do vetor da INT 9 (teclado) ---
        ; ES continua valendo 0, entao segue valendo o endereco 0000:INT9*4.
        ; Instala a INT 9 (teclado)
        MOV     AX,[ES:INT9*4]                  ; mesma sequencia para o teclado: salva offset...
        MOV     [key_offset_dos],AX
        MOV     AX,[ES:INT9*4+2]                ; ...salva segmento...
        MOV     [key_cs_dos],AX
        MOV     [ES:INT9*4+2],CS                ; ...e instala o nosso keyINT no lugar
        MOV     WORD [ES:INT9*4],keyINT

        ; --- 3) Reprograma o canal 0 do PIT (8253/8254) para 60 Hz ---
        ; O cristal entrega 1.193.182 Hz ao PIT. Dividindo por 19886 saem
        ; ~60 interrupcoes por segundo, que e o "passo" (tick) do jogo.
        ; O padrao do PC e 18,2 Hz, lento demais para animar a luta.
        ; Reprograma o PIT (canal 0) para 60 Hz: o jogo avanca a cada tick
        MOV     AL,36h                          ; palavra de controle 36h: canal 0, modo 3, contagem de 16 bits
        OUT     43h,AL                          ; 43h = porta de comando do PIT
        MOV     AX,PIT_DIVISOR                  ; carrega o divisor em AX
        OUT     40h,AL                          ; envia o byte MENOS significativo primeiro
        MOV     AL,AH                           ; passa o byte mais significativo para AL...
        OUT     40h,AL                          ; ...e envia em seguida (ordem exigida pelo PIT)
        STI                                     ; reabilita as interrupcoes: ja esta tudo consistente

        ; --- 4) Salva o modo de video corrente e entra no modo grafico ---
        ;Salvar modo corrente de video(vendo como está o modo de video da maquina)
        MOV  	AH,0Fh                          ; servico 0Fh da INT 10h = ler modo de video atual
    	INT  	10h
    	MOV  	[modo_anterior],AL              ; guarda o modo para restore_system devolver depois

        ;Alterar modo de video para gráfico 640x480 16 cores
    	MOV     	AL,12h                  ; modo 12h = 640x480, 16 cores (EGA/VGA)
   		MOV     	AH,0            ; servico 0 da INT 10h = definir modo de video
    	INT     	10h

        RET

; restore_system - devolve a maquina ao estado em que estava.
; Chamada no fim de main.asm e tambem quando o jogador confirma a saida
; com Q -> Y dentro de engine.asm.
restore_system:
        CLI                                     ; de novo sem interrupcoes durante a troca de vetores
        XOR     AX,AX
        MOV     ES,AX
        MOV     AX,[clock_offset_dos]           ; repoe o vetor original da INT 8 (offset)...
        MOV     [ES:INT8*4],AX
        MOV     AX,[clock_cs_dos]               ; ...e o segmento
        MOV     [ES:INT8*4+2],AX
        MOV     AX,[key_offset_dos]             ; repoe o vetor original da INT 9 (offset)...
        MOV     [ES:INT9*4],AX
        MOV     AX,[key_cs_dos]                 ; ...e o segmento
        MOV     [ES:INT9*4+2],AX

        ; Restaura o PIT para a taxa original (divisor 0 = 65536 = 18,2 Hz)
        MOV     AL,36h                          ; mesma palavra de controle usada na programacao
        OUT     43h,AL
        XOR     AL,AL                           ; divisor 0 significa 65536: volta aos 18,2 Hz do DOS
        OUT     40h,AL
        OUT     40h,AL

        XOR     AX,AX
        MOV     AL,[modo_anterior]              ; recupera o modo de video salvo por init...
        MOV     AH,0
        INT     10h                             ; ...e manda a BIOS voltar para ele
        STI
        RET
