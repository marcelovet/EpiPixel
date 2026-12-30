# Leitura do ZIP na versão web (resposta ao parecer 43)

**Data:** 2026-12-29. **Código:** `cc37257`, sem mudança.

O parecer 43 não tem achados. Fizemos a conferência que ele recomenda antes de publicar: abrir experimentos na versão web. Exportamos o ramo para o navegador e
usamos o Laboratório no Chrome sem janela, com cliques e seletor de arquivos controlados por script.

| Arquivo | Resultado |
|---|---|
| Experimento comprimido, β = 0,6 | Abre com β = 0,6 |
| Experimento sem compressão, β = 0,45 | Abre com β = 0,45 |
| Exportado pelo próprio jogo no navegador, β = 0,6 | Reabre com β = 0,6, sem o aviso de outro sistema |
| Sem compressão, corrompido (A41) | Recusado, com mensagem |
| Comprimido, corrompido | Recusado, com mensagem |
| Nome com caractere nulo (A40) | Recusado, com mensagem |
| 98 MB que declaram 100 bytes | Recusado, com mensagem |

Depois das recusas, o experimento aberto continuou na tela e o jogo seguiu respondendo.

**Não verificamos:** o Firefox e outros navegadores; a memória gasta no navegador; os programas da próxima versão, que ainda não foram gerados.
