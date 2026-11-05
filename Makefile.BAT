@ECHO OFF
nasm16 -f obj -o init.obj init.asm
IF ERRORLEVEL 1 GOTO erro
nasm16 -f obj -o keyInt.obj keyInt.asm
IF ERRORLEVEL 1 GOTO erro
nasm16 -f obj -o clockInt.obj clockInt.asm
IF ERRORLEVEL 1 GOTO erro
nasm16 -f obj -o menu.obj menu.asm
IF ERRORLEVEL 1 GOTO erro
nasm16 -f obj -o grafico.obj grafico.asm
IF ERRORLEVEL 1 GOTO erro
nasm16 -f obj -o sprites.obj sprites.asm
IF ERRORLEVEL 1 GOTO erro
nasm16 -f obj -o players.obj players.asm
IF ERRORLEVEL 1 GOTO erro
nasm16 -f obj -o engine.obj engine.asm
IF ERRORLEVEL 1 GOTO erro
nasm16 -f obj -o main.obj main.asm
IF ERRORLEVEL 1 GOTO erro
freelink main init keyInt clockInt menu grafico sprites players engine
IF ERRORLEVEL 1 GOTO erro
ECHO Compilacao concluida: MAIN.EXE
GOTO fim

:erro
ECHO Erro na montagem ou na linkagem.

:fim