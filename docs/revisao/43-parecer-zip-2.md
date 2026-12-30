# Parecer do revisor: CRC dos ZIPs sem compressão (documento 42)

**Data:** 2026-12-29. **Versão avaliada:** `cc37257`, ramo `ajustes-parecer-41`. Rótulos: `[EXECUTADO]`, `[INSPECIONADO]`, `[NÃO VERIFICADO]`.

## 1. Resultado

O A41 está resolvido, e as duas observações do parecer 41 foram atendidas. **Não há achado novo nem achado em aberto.** Nada impede juntar o ramo à `main` e
publicar (opinião). A simulação não mudou desde a 1.1.0 `[INSPECIONADO]`.

## 2. Conferência

- **A41** `[EXECUTADO]`: o experimento sem compressão com um algarismo trocado, que abria com β = 0,9, é recusado. O original abre com β = 0,3.
- **Solução** `[INSPECIONADO]`: embrulhar os dados em blocos literais do deflate está de acordo com o formato (marca de último, tamanho e complemento) e deixa uma só conferência
  para os dois métodos.
- **Fronteiras dos blocos** `[EXECUTADO]`: textos de 1 a 4 000 000 bytes, incluindo 65 534 a 65 537 e 131 069 a 131 071, com e sem compressão, saem idênticos. Com
  4 000 001 bytes, são recusados pelo limite.
- **Bytes trocados ao acaso** `[EXECUTADO]`: 8000 ZIPs, 4000 deles os mesmos do parecer 41. Nenhum texto alterado foi aceito; antes, 278 em 4000. O jogo ainda abre alguns
  arquivos que o Python recusa (415), por defeitos fora dos dados; em todos o texto saiu intacto.
- **Limite dos dados comprimidos** `[EXECUTADO]`: os 98 MB que declaram 100 bytes gastam 65 MB, não mais 548.
- **Mensagem** `[EXECUTADO]` em português, `[INSPECIONADO]` em inglês: cobre arquivo ausente, danificado e formato não lido.
- **Outros programas** `[EXECUTADO]`: os ZIPs do `zip` (com, sem compressão e em fluxo) e do `jar` continuam abrindo.

## 3. Testes e limites

Suíte completa: **332 testes passaram, nenhum falhou**, em 45 arquivos, cada um no seu processo `[EXECUTADO]`.

**Não verifiquei:** a leitura do ZIP na versão web; os programas gerados; o tutorial e o × do mapa na tela, com mouse; o SIRD com viajantes, declarado como simplificação.
Antes de publicar, vale abrir um experimento exportado na versão web, porque a leitura do ZIP é código novo desde a 1.1.0.

Para repetir: `gera_zips.py` e `harness_zip.gd`, como no parecer 41.
