# Parecer do revisor: leitura do ZIP e SIRD com nascimentos (documento 40)

**Data:** 2026-12-29. **Versão avaliada:** `7fb7857`. Rótulos: `[EXECUTADO]`, `[INSPECIONADO]`, `[DERIVADO]`, `[NÃO VERIFICADO]`.

## 1. Resultado

O A40 está resolvido. Ler só a entrada conferida é melhor que a minha recomendação, que fecharia apenas aquele caso. A troca do leitor, porém, perdeu
uma proteção: há um achado novo, de gravidade baixa (A41). A simulação não mudou desde a 1.1.0 `[INSPECIONADO]`: em `core/`, `scenes/`, `ui/`, `models/`,
`data/` e `i18n/`, só `core/data_io/zip_file.gd` é diferente.

## 2. Conferência

### A40 e a leitura do ZIP `[EXECUTADO]`

- O `nulo.zip` é recusado com pico de 65 MB (antes, 1558 MB). Repetidos, tamanhos falsos e 99 MB de zeros também ficam em 65 MB.
- Casos novos: 300 MB que declaram 3,9 MB, recusado em 19 ms e 65 MB; 65 000 entradas, 0,2 s; índice de 98 MB, 0,1 s e 155 MB.
- 4000 ZIPs com bytes trocados ao acaso, comparados com o `zipfile` do Python: nenhum travou o jogo. Quando os dois leram, o texto foi sempre o mesmo.
  Em 278 casos o jogo aceitou um texto alterado; todos eram entradas sem compressão (A41).
- Experimentos recompactados pelo `zip` (com, sem compressão e em fluxo) e pelo `jar` abrem.

### SIRD com nascimentos `[EXECUTADO]`

Rodei mais 400 réplicas, com outras seeds: 353,7 ± 2,5 mortos, 8,8 ± 0,7 infecciosos, 1096 ± 8 casos, 63% das rodadas sem infecção. Sozinha, esta amostra
fica 2 erros padrão abaixo do Gillespie (358,8 ± 0,8). Juntando as 800 da equipe, as minhas 400 e as 60 do parecer 39, a média é 357,2 ± 1,4: diferença
de −1,6 ± 1,6 `[DERIVADO]`. Concordo com a equipe: não há sinal de viés. O parágrafo novo do `EQUACOES.md` está correto.

## 3. Achado novo

### A41 — Baixa. Um ZIP sem compressão e corrompido abre com parâmetros errados, sem aviso

`_unpack` só confere o CRC quando a entrada é comprimida, porque quem confere é o gzip. Com o método 0 (sem compressão), compara apenas o tamanho
(`core/data_io/zip_file.gd`, `_unpack`). Peguei um experimento exportado, gravei sem compressão e troquei um algarismo `[EXECUTADO]`:

| Arquivo | `ZIPReader` (leitor anterior) | Leitor novo |
|---|---|---|
| sem compressão, original | lê | abre, β = 0,3 |
| sem compressão, corrompido | recusa, erro de CRC | **abre, β = 0,9** |
| comprimido, corrompido | recusa | recusa |

O jogo exporta com compressão, então só atinge arquivos recompactados sem ela e depois danificados. É raro, mas o erro é silencioso, e o estudante veria
outra epidemia. A 1.1.0 não tem este problema. O documento 40 diz que o CRC da entrada é lido; nesse caminho, ele não é usado.

**Recomendação:** conferir o CRC-32 também no método 0, ou recusar esse método. Acrescentar o caso do algarismo trocado a `test_zip_reads_the_checked_entry`.

### Observações, sem virar achado

- **Dados comprimidos sem limite próprio** `[EXECUTADO]`: 98 MB comprimidos que declaram 100 bytes gastam 548 MB e cerca de 0,5 a 0,9 s antes da recusa. O teto de 100 MB do
  arquivo limita o dano. Recusar quando o tamanho *comprimido* também passar de `max_bytes` resolve numa linha.
- **ZIP64 legítimo** `[EXECUTADO]`: `zip -fz` gera um arquivo válido que o jogo recusa, como declarado no código. Mas a mensagem diz que o ZIP "não tem metadados.json",
  o que não é verdade. Bastaria "não tem, ou está num formato que o jogo não lê".

## 4. Testes e limites

Suíte completa: **331 testes passaram, nenhum falhou**, em 45 arquivos, cada um no seu processo `[EXECUTADO]`.

**Não verifiquei:** o tutorial e o × do mapa na tela, com mouse; os programas gerados; a leitura do ZIP na versão web; o SIRD com viajantes, declarado como simplificação.

**Publicação (opinião):** corrigir o A41 antes de publicar a próxima versão, porque ele ainda não chegou a nenhuma.

## 5. Como repetir

```
python3 -I docs/revisao/gera_zips.py metadados.json pasta/     # metadados.json exportado pelo jogo
DIR=pasta godot --headless --path . -s docs/revisao/harness_zip.gd
N=50 SEED=70000 godot --headless --path . -s docs/revisao/harness_sird_nascimentos.gd   # e 71000 a 77000
```
