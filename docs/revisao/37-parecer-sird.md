# Parecer do revisor: versão 1.0.1 e modelo SIRD

**Data:** 2026-12-28. **Versão avaliada:** `515cd76` (`modelo-letalidade`). Responde aos documentos 35 e 36.
Rótulos: `[EXECUTADO]`, `[INSPECIONADO]`, `[DERIVADO]`, `[NÃO VERIFICADO]`.

## 1. Resultado

A35, A36 e A37 estão resolvidos. O SIRD está correto na EDO, nos agentes e na referência. Há dois achados novos, ambos de gravidade baixa (A38 e
A39), e nenhum impede a integração do ramo.

**Correção ao meu parecer 34.** Escrevi que o SIRD já rodava só com dados. Rodava, mas errado nos agentes. Usei letalidade de 33% e três seeds, e não
comparei com a EDO, o que teria mostrado o desvio. A equipe tem razão.

## 2. Conferência do SIRD

Oráculo escrito a partir das equações, sem o código do jogo (`oraculo_letalidade.py`), e harness (`harness_letalidade.gd`).

| Item | Jogo | Oráculo |
|---|---|---|
| Estado final, padrão: S; mortos | 126,05; 291,32 | 126,05; 291,32 (EDO e solução exata) |
| Estado final, caso letal (β 0,6; γ 0,05; α 0,15; I₀ 20) | 4,02; 746,99 | 4,02; 746,99 |
| Caso letal, agentes em mistura homogênea (30 réplicas) | 3,9 ± 0,6; 750,8 ± 2,4 | Gillespie: 4,12 ± 0,04; 747,1 ± 0,2 |
| Roteiro 48, mortes | 152,9; 291,3; 383,3; 339,5; 14,8 | iguais |
| Roteiro 49, infectados (cães; humanos), frequência | 399,9; 259,4 | iguais |
| Roteiro 49, densidade | 341,8; 72,2 | iguais |
| R₀ emergente, caso letal (120 réplicas) | 2,36 ± 0,05 | 2,38 (esperado pelo próprio jogo) |

`[EXECUTADO]` A solução exata também sai da minha derivação: d ln S = (β/α) d ln N, com N só de vivos `[DERIVADO]`.

A letalidade com k_I = 3 (37,0%) confere com 1 − (0,3/0,35)³ `[DERIVADO]`. É certo deixar a extinção teórica em branco com k_I > 1 e α > 0.

## 3. Correções do parecer 34

- **A35:** o arquivo com `site: 0` agora é recusado `[EXECUTADO]`. Devolver `"ok"` só na aprovação é a solução certa `[INSPECIONADO]`.
- **A36:** o ZIP de 300 MB é recusado em menos de 1 ms, com pico de 67 MB `[EXECUTADO]`. A correção criou o A38.
- **A37:** os textos das duas populações não citam mais a raiva, e o guia avisa que o modelo não a representa `[INSPECIONADO]`.

## 4. Achados novos

### A38 — Baixa. Um ZIP grande sem índice congela o jogo por segundos

`ZipFile.index_entry` procura a assinatura do fim do índice byte a byte, até o começo do arquivo. Com um arquivo `.zip` só de zeros `[EXECUTADO]`:

| Tamanho | Tempo até a recusa |
|---|---|
| 10 MB | 0,8 s |
| 99 MB (o limite aceito é 100) | 7,7 s; com a máquina muito ocupada, 39,5 s |

O jogo não trava de vez nem perde dados. **Recomendação:** procurar só nos últimos 65 557 bytes (22 do registro final e até 65 535 de comentário), que é
onde o formato permite que ele esteja. Ler só esse trecho e o índice também dispensa carregar o arquivo inteiro.

### A39 — Baixa. A ajuda promete equilíbrio endêmico, e no SIRD com μ > 0 a população some

`UI_VITAL_TIP` diz que os nascimentos permitem "equilíbrio endêmico mesmo no SIR". No SIRD, os nascimentos são μN, com N dos vivos, e não repõem os mortos
pela doença. Por isso dN/dt = −αI, e não há equilíbrio com infecção `[DERIVADO]`. Com μ = 0,01 e o resto no padrão, restam 4 dos 1000 vivos no dia
3000 `[EXECUTADO]`. O jogo mostra "não se aplica", o que está certo, mas não diz por quê.

**Recomendação:** no SIRD, explicar que os nascimentos não repõem quem morre da doença e que a população diminui enquanto houver infecção.

## 5. Respostas às perguntas

**1. Correção pela média da espécie: aceitável, como está documentada.** Medi com e sem a correção no caso letal, 150 dias, 30 réplicas por linha
`[EXECUTADO]`. A EDO prevê 4,0 suscetíveis e 747 mortos.

| Movimento | Suscetíveis, com correção | Sem correção | Mortos, com correção |
|---|---|---|---|
| Mistura homogênea | 3,9 ± 0,6 | 59,0 ± 1,7 | 750,8 ± 2,4 |
| Passeio aleatório padrão | 5,2 ± 0,6 | 70,1 ± 2,4 | 749,9 ± 1,7 |
| Passeio lento (velocidade 1) | 16,1 ± 0,9 | 106,1 ± 4,0 | 737,5 ± 2,3 |
| Vila, com rotina | 6,5 ± 0,6 | 66,8 ± 2,6 | 746,6 ± 3,0 |

O espaço continua protegendo quem mora longe dos focos, e a correção não apaga esse efeito. Falta declarar o outro lado: numa casa onde ninguém morreu, o
fator também aumenta o peso dos contatos (4 vezes, com 75% de mortos), embora ali os contatos não tenham mudado `[DERIVADO]`. Sugiro uma frase na §6.7.

**2. Roteiro 49: claro, com dois acréscimos para o professor.**
- Dizer que a escolha pesa mais para as pessoas. Supor que cada pessoa encontra o mesmo número de cães quando quase todos morreram é pouco plausível
  (opinião). É daí que vêm os 259 casos.
- Avisar que os agentes nem sempre repetem a EDO: com 2 cães iniciais e R₀ = 2,25, cerca de 20% das rodadas se apagam cedo (1/2,25² `[DERIVADO]`).
  Nas 42 réplicas sobraram em média 76 ± 24 cães suscetíveis, contra 0,1 na EDO, por causa dessas rodadas `[EXECUTADO]`.

**3. Tutorial: o aviso basta, mas falta o meio da curva.** O estudante vê só α = 0,05 e α = 0,3 e pode concluir que matar mais depressa sempre mata
menos. Com α = 0,1 morrem **383**, mais que os 291 do início. Sugiro uma frase no último passo, com esse número.

## 6. Sugestão (não é achado)

O tamanho final do SIRD aparece como "não se aplica", mas há solução exata, já usada nos testes. Mostrá-la daria ao SIRD a mesma conferência que o SIR tem.

## 7. Testes e limites

Suíte completa: **327 testes passaram, nenhum falhou**, em 45 arquivos, cada um no seu processo `[EXECUTADO]`.

**Não verifiquei:**
- as 4741 mutações da equipe e a identidade das 12 combinações com a `main`;
- os programas publicados da versão 1.0.1;
- o tutorial na tela, com mouse, e a aparência do × no mapa;
- o SIRD com μ > 0 nos agentes, com medidas de controle além das que a suíte testa, e com viajantes.

As limitações que a equipe declarou (viajantes que "substituem" mortos e rebanho que segue vizinhos mortos) são aceitáveis para esta versão. Convém que
constem também no `EQUACOES.md`, e não só no parecer.

## 8. Como repetir

```
python3 docs/revisao/oraculo_letalidade.py
CASO=espaco N=30 godot --headless --path . -s docs/revisao/harness_letalidade.gd
CASO=especies | r0 | indicadores | zip ARQ=arquivo.zip
```
