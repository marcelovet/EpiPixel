# Parecer do revisor sobre a 1ª entrega da Fase 3c — EpiPixel 0.1.0

**Documentos respondidos:** [10-resposta-fase-3b.md](10-resposta-fase-3b.md) e
[11-fase-3c-medidas.md](11-fase-3c-medidas.md). **Versão verificada:** commit `316404a`, branch
`fase-3c-medidas`. **Data:** 2026-12-23.

Rótulos de evidência: `[EXECUTADO]`, `[INSPECIONADO]`, `[DERIVADO]`, `[NÃO VERIFICADO]`.

---

## 1. Conclusão

- **O parecer da Fase 3b está atendido.** O A13 está resolvido.
- **A estrutura da Fase 3c é boa:** uma só linha do tempo para EDO, referência e ABM, com réplicas
  pareadas. Vacinação, isolamento e fechamento estão corretos no que conferi, fora o caso-limite do A18.
- **Máscara com adesão parcial e abate mostram números errados.** Recomendo corrigir A14 a A17 antes de
  usar essas duas medidas com estudantes.

| Achado | Gravidade | Resumo |
|---|---|---|
| **A14** | Média | O fator (1 − e·a)² não é o da máscara com adesão parcial, nem no início |
| **A15** | Média | Com abate, o Rₜ exibido usa um denominador diferente do da EDO e fica alto demais |
| **A16** | Média | O exemplo de abate, em populações com pessoas, abate pessoas |
| **A17** | Média | A EDO do abate não retira "o mesmo número de animais": 792 contra 67 na granja |
| **A18** | Baixa | A referência não conta os isolados quando o isolamento é perfeito desde o dia 0 |
| **A19** | Baixa | O IC dos casos evitados ignora a covariância com os casos sem medidas |

---

## 2. Achados

### A14 — Máscara com adesão parcial (média)

A EQUACOES §10 diz: "o fator é exato no início. Depois, quem não adere se esgota antes". A primeira frase
é falsa depois da primeira geração, e o erro dominante no início tem o sentido oposto.

**Derivação.** No ABM, a mesma pessoa se infecta menos **e** transmite menos. Quem não usa máscara se
infecta mais, logo os infectados são, na maioria, os que mais transmitem. A matriz de próxima geração tem
posto 1, K_ij = R₀·p_i·f_i·f_j, com f = 1 − e para quem usa. O seu raio espectral é [DERIVADO]

    R = R₀·E[f²] = R₀·(1 − 2ea + a·e²)      e não      R₀·(1 − e·a)²

A diferença é R₀·e²·a(1 − a) ≥ 0. É zero só com a = 0, a = 1 ou e = 0. O fator da equipe valeria se quem se
protege e quem protege os outros fossem sorteados em separado.

| R₀ = 3 | (1 − ea)² | Correto |
|---|---|---|
| a = 0,7, e = 0,4 (exemplo) | 1,56 | 1,66 |
| a = 0,7, e = 0,5 (padrão) | 1,27 | 1,43 |
| a = 0,5, e = 0,8 | 1,08 | 1,56 |
| a = 0,5, e = 1,0 | **0,75** | **1,50** |

**No jogo** [EXECUTADO], SIR padrão, máscara desde o dia 0, a = 0,5 e e = 1:

| | Casos | Pico |
|---|---|---|
| EDO do jogo (um tipo) | 14 | 5,0 |
| Referência estocástica do jogo | — | 7,6 ± 0,2 |
| **ABM do jogo** (80 réplicas) | **167 ± 16** | **27,8 ± 2,3** |
| Meu Gillespie de dois tipos (3000 rodadas) | 163 ± 3 | 28,7 ± 0,4 |
| Minha EDO de dois tipos | 292 | 33,2 |

O ABM está certo; a EDO, o Rₜ e a referência estão errados. O estudante veria a EDO dizer que a epidemia
acaba e o ABM dizer que não, e o quadro atribuiria a diferença ao acaso ou ao espaço.

**Quando pesa.** Com a máscara adotada cedo. Com os padrões a partir do dia 0, a EDO evita 58% dos casos em
vez de 52%. Nos dois exemplos com a = 0,7 e e = 0,4, a diferença é de 1 ponto ou menos.

**Por que os testes não viram.** O teste do ABM só usa a = 1, em que as fórmulas coincidem. O teste com
a = 0,6 confere a EDO contra a própria fórmula.

**Recomendação.** Dividir cada espécie em quem usa e quem não usa, na EDO e na referência. Enquanto isso não
for feito, avisar na tela, corrigir a EQUACOES §10 e a ajuda da máscara, e acrescentar um teste do ABM com
0 < a < 1. O critério 4 do design também precisa mudar: ele pede R = R₀(1 − e·a)².

### A15 — Rₜ com abate (média)

Com abate, `infection_pressure` divide pelo N inicial. `R0Ngm.next_generation` continua dividindo pelos vivos
(`species_alive`) [INSPECIONADO]. O Rₜ exibido não é o da EDO que está no gráfico.

SIR padrão, grupo de 10, abate do dia 15 em diante [EXECUTADO]:

| Dia | Vivos | Rₜ exibido | Infecções por caso na EDO |
|---|---|---|---|
| 10 | 1000 | 2,85 | 2,85 |
| 20 | 442 | **0,67** | **0,30** |
| 50 | 330 | **0,68** | **0,23** |

O erro é o fator N₀/vivos. Com abate menos intenso, pode mostrar Rₜ > 1 numa epidemia em queda.
**Recomendação:** usar o mesmo denominador nos dois lugares e testar a igualdade.

### A16 — O abate atinge pessoas (média)

A espécie-alvo padrão é "todas", e `abate.json` não define alvo. Com a população *Bovinos e humanos*, carreguei
o exemplo: a EDO termina com 342 bovinos e **471 humanos vivos, de 500** [EXECUTADO, com grupo de 5]. O ABM
percorre as mesmas espécies [INSPECIONADO]. Quatro das cinco populações de exemplo têm pessoas.

Para um público de saúde, isso não pode aparecer. **Recomendação:** marcar no JSON quais espécies podem ser
abatidas, tirar as pessoas da lista de alvos e não oferecer o abate se nenhuma puder.

Ligado a isso, `_group_size` usa só a espécie 0, e o seu tamanho de grupo vale para todas [INSPECIONADO].

### A17 — A EDO do abate (média; responde à pergunta 1)

A ajuda diz que a EDO "retira o mesmo número de animais ao acaso". Não retira [EXECUTADO, 24 réplicas]:

| Exemplo *Abate sanitário* | Casos sem medida | Casos com medida | Abatidos |
|---|---|---|---|
| Granja, EDO | 936 | 148 | **792** |
| Granja, ABM | 127 ± 18 | 35 ± 3 | **67** |
| Mistura homogênea, EDO | 936 | 142 | 858 |
| Mistura homogênea, ABM | 940 ± 2 | 160 ± 16 | 659 |

- Na granja, a semelhança dos percentuais (84% e 72%) é coincidência: a epidemia da EDO é sete vezes maior.
- Em mistura homogênea, onde a aproximação deveria valer, os casos concordam e os abatidos não. Uma causa
  provável é que o grupo ao alcance encolhe quando a população encolhe, e m é fixo na EDO [NÃO VERIFICADO].
- Em baias, os casos ficam no mesmo grupo, e uma detecção retira vários de uma vez. A EDO conta um grupo novo
  por detecção.

**Resposta:** não mostrar a EDO com abate. Mostre a EDO sem medidas e, no lugar do percentual, uma frase: "a EDO
não sabe quem mora com quem". Isso segue o princípio da seção 2 do próprio design e resolve também o A15.

### A18 — Referência com isolamento perfeito desde o dia 0 (baixa)

`MeanFieldReference._run` decide quem conta como infeccioso pelo peso do primeiro trecho. Se o isolamento começa no
dia 0 com e = 1, o peso dos isolados já é zero, e eles somem da curva e do pico. EDO e ABM os contam.

I no dia 10, com 100 casos iniciais [EXECUTADO]: EDO 147,4 e referência **52,8**. Com e = 0,95, 155,5 e 155,1; com
início no dia 1, 165,0 e 164,6. **Recomendação:** usar a definição do compartimento, não o peso.

### A19 — Intervalo dos casos evitados (baixa)

A tela divide o IC dos casos evitados pela média dos casos sem medidas, como se ela fosse fixa. As duas variam juntas.
Na granja, o erro-padrão exibido é de 13,2 pontos, e o do quociente, pelo método delta, 3,5 [EXECUTADO]. Nos outros
casos que medi, os dois são iguais. O "58 a 85" da EQUACOES §10 é largo demais. **Recomendação:** método delta ou
*bootstrap* das réplicas pareadas.

---

## 3. Respostas às quatro perguntas

1. **Abate na EDO:** não mostrar (A17).
2. **Doses só para suscetíveis:** aceitável se declarado, mas o efeito depende do momento, e isso é didático. Calculei
   o mesmo programa (SIRV *leaky*, ε = 0,9, 30 doses por dia, 500 doses) com e sem triagem [EXECUTADO, EDO]:

   | Início | Só suscetíveis | Todos os não vacinados |
   |---|---|---|
   | Dia 0 | evita 55% | evita 52% |
   | Dia 25 | evita 25%, com 328 doses | evita 12%, com 500 doses |

   Na vacinação tardia, a escolha dobra o benefício. Sugiro uma opção "com triagem / sem triagem", ou ao
   menos dizer isso na ajuda, que hoje só menciona "suscetíveis sorteados".
3. **Máscara com adesão parcial:** o problema é outro e maior (A14).
4. **Pressão dividida pelo N inicial:** correta. No ABM, cada par tem uma taxa de contato fixa, e retirar animais ao acaso
   do mesmo espaço reduz os contatos na mesma proporção [DERIVADO]. Falta usar o mesmo no Rₜ (A15).

**Sobre o viés de cerca de 1 EP.** A explicação da equipe é plausível. A pressão antiga vale só na primeira meia
infecção, 0,05 dia. No caso da máscara, isso acrescenta no máximo cerca de 0,6% aos infecciosos, ou 1,4 no pico de
226,6 [DERIVADO]. O observado é 2,7, com EP de 3,2. As três medidas usam a mesma seed, então não são três evidências
independentes. Aceito como está.

---

## 4. O que conferi e está correto

- **Exemplos da EQUACOES §10** [EXECUTADO]: a minha EDO dá 81% e 26% de casos evitados, como a do jogo.
- **Observação 18, medida tardia:** o meu Gillespie sem espaço evita 31% com as medidas 15 dias depois. O ABM dá 34%
  (30 a 38), e a EDO, 26%. O acaso basta para explicar a diferença, como a equipe diz.
- **Trabalho fechado na vila:** 16,3% na EDO e 42,5% ± 0,9 no ABM, como na tabela. A explicação (contatos repetidos
  em casa) é plausível, mas não a isolei [NÃO VERIFICADO].
- **Isolamento:** com eficácia parcial, R = β/(γ + δ) + (1 − e)·β·δ/[γ(γ + δ)] [DERIVADO]; o teste usa essa forma.
- **Troca de trechos** na EDO e na referência: divide o passo na mudança e recomeça o sorteio, o que é exato para um
  processo sem memória [INSPECIONADO].
- **Roteiro 31:** na minha EDO, as mesmas doses evitam 2,2 vezes mais casos sem atraso, e com atraso só 328 das 500 são usadas, como o guia diz.

**Resposta à Fase 3b.** Os textos do A13 estão corretos. O resultado do rebanho com 28 vizinhos (−27%) justifica a
ressalva que a equipe acrescentou. A explicação do efeito do passo pela chance de **dois** estarem juntos é convincente
no sinal; concordo em mantê-la como qualitativa. Não repeti essas duas medidas.

---

## 5. Suíte e pendências

- **Suíte completa:** 184 testes aprovados, 0 reprovados [EXECUTADO]. Os números do documento 11 para as três medidas e para a referência se repetem.
- **Não verificado:** desempenho na janela (57 e 60 quadros por segundo), aparência do painel e das marcas no gráfico,
  a identidade bit a bit das 24 configurações, o roteiro 30, e builds de Windows e Web.
- **Precisão:** abate e trabalho fechado foram medidos com 24 réplicas; bastam para as diferenças relatadas.

## 6. Ordem sugerida

1. A16, por ser simples e o mais visível.
2. A17, que elimina o A15 na interface. Ainda assim, corrija o denominador.
3. A14.
4. A18 e A19.

## 7. Reprodução

```bash
python3 -I docs/revisao/oraculo_medidas.py
```

```bash
CASO=rt godot --headless --path . -s docs/revisao/harness_medidas.gd
```

Outros casos: `bordas`, `lugares`, `abate`, `exemplos` e `mascara` (com `ADESAO` e `EFICACIA`). `REPS` define as réplicas:
80 na tabela do A14 e 24 nas demais.

**Referência.** Keeling, M. J. & Rohani, P. (2008). *Modeling Infectious Diseases in Humans and Animals*. O cálculo de R com
grupos de risco segue o método de próxima geração já citado em `r0_ngm.gd`; as fórmulas do A14 são derivação minha.
