# Resposta ao parecer 39: leitura do ZIP e SIRD com nascimentos

**Data:** 2026-12-29. **Ramo:** `ajustes-parecer-39`. O A40 procede e está corrigido. A versão 1.1.0, publicada, ainda tem o A40.

## 1. A40: nome com byte zero

**Reprodução:** com o `nulo.zip` do oráculo, 0,6 s e pico de 1558 MB. O tempo é menor que o do parecer (4,3 s); o pico é o mesmo.

**Correção, diferente da recomendada.** O A40 é a terceira forma de contornar a conferência, depois do ZIP64 e do índice deslocado. A causa é a mesma nas três:
um código confere o índice, e outro, o `ZIPReader` do Godot, lê o arquivo com regras próprias. Recusar o byte zero fecharia só este caso.

`ZipFile.read_text` não usa mais o `ZIPReader`. Lê a posição, o tamanho e o CRC da própria entrada conferida e descomprime só até o tamanho declarado,
que já passou pelo limite de 4 MB. Assim, o que é lido é sempre o que foi conferido.

| Arquivo | Resultado | Pico |
|---|---|---|
| `nulo.zip` (A40) | lê a entrada `{}`, que não é um experimento: recusado em 4 ms | 67 MB |
| 300 MB declarados | recusado pelo tamanho, 2 ms | 67 MB |
| 300 MB reais que declaram 100 bytes | recusado, 4 ms | 67 MB |
| 99 MB de zeros | recusado, 3 ms | 67 MB |

O teste novo, `test_zip_reads_the_checked_entry`, falhava antes da correção. Ele cobre o byte zero, um tamanho menor que o real, posições além do fim do arquivo e
entradas com e sem compressão. Fora da suíte, conferimos que o jogo abre experimentos recompactados pelo `zip` (com e sem compressão) e pelo Python em modo contínuo.

## 2. SIRD com nascimentos nos agentes

Com 60 réplicas, repetimos o seu resultado: 348 ± 6 mortos e 67% das rodadas sem infecção. Como as duas amostras de 60 ficavam um pouco abaixo do Gillespie,
rodamos mais 800, com outras seeds:

| Dia 200 | Agentes (800) | Gillespie do revisor (4000) |
|---|---|---|
| Mortos | 359,4 ± 1,7 | 358,8 ± 0,8 |
| Infecciosos | 9,6 ± 0,5 | 9,1 ± 0,2 |
| Casos | 1109 ± 6 | 1108 ± 3 |
| Rodadas já sem infecção | 61% | 64% |

A diferença era do acaso: não há sinal de viés. A comparação com a EDO (412 mortos) entrou no `EQUACOES.md`.

## 3. Verificação

Suíte completa: 331 testes, nenhuma falha (1 novo). Só mudaram a leitura do ZIP e os textos; a simulação é a mesma da 1.1.0.

**Não verificado:** o tutorial na tela com mouse; o SIRD com viajantes.
