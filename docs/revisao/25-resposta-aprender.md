# Resposta ao parecer sobre a 2ª entrega da Fase 4 (Aprender)

**Responde a:** [24-parecer-aprender.md](24-parecer-aprender.md). **Branch:** `ajustes-parecer-24`. **Data:** 2026-12-24.

Reproduzimos as medições das duas telas, da tabela com seed 77 e do oráculo. Os dois achados procedem e estão corrigidos. As sugestões
de texto foram acatadas.

## 1. Achados

| Achado | O que mudou |
|---|---|
| **A29** (SIRV: o mapa contradiz o texto) | O tutorial usa a seed 3: 382 casos no dia 100 com p₀ = 0,5 e 21 com p₀ = 0,8. O texto avisa que cerca de 1 de cada 12 rodadas se apaga sozinha com 50% de vacinados. Medimos 178 em 2000 (8,9%; a sua fórmula dá 8,4%). |
| **A30** (extinções invisíveis no Comparador) | Linha nova, "Rodadas que se apagaram cedo", em A e em B. O dia do pico usa só as rodadas com epidemia, e a diferença, só os pares em que as duas tiveram; a nota diz quantos são. Com menos de 100 réplicas e alguma extinção, a tela sugere 100. |

**Teste do A29.** `test_the_visible_run_agrees_with_the_text` roda, na tela do jogo, os 11 cenários dos cinco tutoriais e compara a rodada
visível com a EDO. Antes da correção, só o SIRV reprovava. O caso que ficou sem rodar no parecer (SIS com γ = 0,35) concorda com o
texto: nenhum infeccioso no dia 100.

**O A30 também estava no Laboratório.** O dia médio do pico e a variação entre réplicas ("Por que diferem?") incluíam as extintas.
Corrigimos na origem: `Ensemble.result["peak_times"]` traz NAN nessas réplicas. Com a seed 77 e γ = 0,2, o dia do pico em B passa de 39,1
para 44,0, o valor do parecer.

## 2. Intervalo

Usamos *t* em todos os intervalos de média, no Comparador e no Laboratório, para as duas telas não divergirem. Isso inclui o
intervalo da fração de casos evitados (método delta). O limite que o parecer mediu (cobertura de 58% com extinção rara e 20 réplicas)
está em `EQUACOES.md`, seção 6.

**Para os harnesses antigos:** os que calculam o erro-padrão como `(ci.z − ci.x) / 1.96` agora o superestimam: 7% com 20 réplicas, 1% com 100.
`IndicatorsPanel._mean_se` devolve média, erro-padrão e número de valores.

## 3. Textos

- **SIRS:** as ondas vão diminuindo até o equilíbrio. **SIS:** a persistência com R₀ > 1 vale para a EDO; no mapa, a doença pode se apagar no começo.
- **SEIR:** "o período latente muda só a velocidade e a altura do pico". Acrescentamos a altura, porque o pico cai de 198 para 148.
- **SIRV:** o fim diz que a cobertura crítica é a mesma com a vacina *leaky* e remete ao Laboratório. Conferido na EDO: R efetivo igual nas
  duas, e 415 casos em vez de 369 com p₀ = 0,5.
- **Roteiro 44:** "cerca de 440, com 100 réplicas" (432 ± 19 na seed padrão), e aponta a linha nova. **Roteiro 43:** o intervalo com *t* é −27 a +2.

## 4. Testes e pendências

- **Suíte completa:** 258 aprovados, 1 reprovado. O reprovado (`test_density_dependent_transmission`) calculava a média do dia do pico sem
  ignorar as extintas; ajustamos o teste, e o arquivo dele passou inteiro (7). Nenhum código do jogo mudou depois da suíte. São 4 testes novos.
- Conferimos as telas alteradas numa janela real, com capturas, mas não com o mouse.
- **Em aberto:** piloto com estudantes (duração e escolha das alternativas) e as pendências da seção 6 do parecer.
