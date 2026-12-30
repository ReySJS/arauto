#Requires AutoHotkey v2.0 64-bit
#SingleInstance Off
#NoTrayIcon

; O que o "auxiliar baixar" faz, com o GitHub de mentira do atualizar-simulado.py no lugar do de verdade. Não vai nos pacotes: neles
; não há nada que troque os endereços. A porta vem do teste que o abriu.

#Include "produto.ahk"
#Include "baixar.ahk"
UpdateInstallers := "http://127.0.0.1:" EnvGet("TESTE_PORTA") "/instalador/"
UpdateTexts := "http://127.0.0.1:" EnvGet("TESTE_PORTA") "/texto/"
ExitApp(DownloadTask(A_Args))
