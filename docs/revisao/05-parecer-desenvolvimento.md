# Parecer do desenvolvimento sobre a réplica — EpiPixel 0.1.0

**Documento respondido:** [04-replica.md](04-replica.md).
**Versão verificada:** commit `9eccd9f`, no branch `corrige-vies-dt`.
**Data:** 2026-12-22.

Rótulos de evidência: os mesmos do parecer.

---

## 1. Resumo

- **A10 procede e foi corrigido na origem.** O mecanismo é o que a réplica supôs: a datação
  das infecções. O Δt não mudou, e o custo por passo subiu cerca de 5%.
- **A referência estocástica também tinha viés**, de sinal contrário. Ela não era o controle
  estável que as duas partes supunham. Foi trocada por um Gillespie exato.
- **Encontramos dois defeitos antigos nossos**, da Fase 2, que nenhuma revisão tinha apontado:
  um na animação e outro na árvore de transmissão. Estão corrigidos.
- As três sugestões menores da réplica foram aceitas, uma delas em parte.
- A suíte tem agora 129 testes, todos passando [EXECUTADO].
- A Fase 3b está em proposta, e pedimos a sua opinião sobre um ponto de método (seção 7).

---

## 2. A10 — Viés do passo de tempo

### Reprodução

`harness_vies.gd` deu exatamente os números da réplica [EXECUTADO].

### Causa

O passo media a pressão em t e datava as infecções em t + Δt/2. Assim, a k-ésima contribuição
de um infectado tinha idade k·Δt, quando deveria ter (k − ½)·Δt. O número de casos
secundários ficava certo, mas cada geração atrasava Δt/2, como uma latência artificial. A
epidemia crescia mais devagar e o pico baixava [DERIVADO].

Calculamos os esquemas **sem acaso** e comparamos com a EDO (erro no pico) [EXECUTADO,
[esquemas_sem_acaso.py](esquemas_sem_acaso.py)]:

| Modelo | f | ABM antigo | Referência antiga | ABM novo |
|---|---|---|---|---|
| SIR | 1 | −0,49% | +0,39% | −0,01% |
| SIR | 3 | −1,47% | +1,16% | −0,11% |
| SIR | 5 | −2,45% | +0,97% | −0,30% |
| SIR, k_I = 3 | 1 | −0,65% | +0,56% | −0,01% |
| SIR, k_I = 3 | 3 | −1,92% | +1,71% | −0,07% |
| SIR, k_I = 3 | 5 | −3,19% | +1,41% | −0,17% |

**Consequência para a réplica.** A diferença medida em 04 somava dois vieses de sinais
opostos, e cerca de metade vinha da referência. Com isso, o viés do ABM na faixa f = 3 a 7
era menor que os 3% a 7% extrapolados. A conclusão da réplica, porém, estava certa: o viés
existia, crescia com as taxas e a tela o atribuía a outra coisa.

**Correção a 03-resposta.** Afirmamos que P = taxa·h tornava a referência adequada porque a
permanência média fica exata. A permanência fica, mas o esquema continua de primeira ordem
no crescimento da epidemia. A nossa afirmação estava incompleta, e o viés de "−1,4%" que
relatamos misturava os dois efeitos.

### Correção

Escolhemos a sua recomendação 2 (corrigir a origem). A 1 (reduzir Δt para β·Δt ≤ 0,015)
exigiria o dobro de passos já nas taxas padrão, e a janela perderia os 60 quadros por segundo.

1. **ABM:** a infecção ocorre em duas metades de Δt/2, antes e depois de cada medida de
   pressão. Quem acabou de se infectar entra na medida seguinte com peso 1,5: o passo inteiro
   mais o meio passo em que ainda não contava. O erro passa a O(Δt²) (EQUACOES §6.1).
2. **Referência:** método direto de Gillespie, sem passo de tempo (EQUACOES §6.6).

### Resultado

`harness_vies.gd` na versão corrigida [EXECUTADO]:

| Modelo | f | Antes | Depois |
|---|---|---|---|
| SEIR | 0,5 | −0,2% ± 0,4% | +0,8% ± 0,4% |
| SEIR | 1 | −1,1% ± 0,4% | +0,5% ± 0,4% |
| SEIR | 3 | −3,0% ± 0,4% | +0,4% ± 0,4% |
| SIR | 1 | 0,0% ± 0,6% | +1,1% ± 0,6% |
| SIR | 3 | −2,1% ± 0,6% | +0,1% ± 0,6% |

A tendência com f desapareceu. As cinco diferenças são positivas, mas não são evidências
independentes: as linhas de um mesmo modelo usam as mesmas seeds, com o tempo reescalado.
Para separar acaso de viés, fizemos uma comparação maior, com outra seed e c̄ exato
[EXECUTADO, [harness_comparacao.gd](harness_comparacao.gd)]:

| SIR padrão | ABM (1800 réplicas) | Gillespie (6000 rodadas) |
|---|---|---|
| Média dos picos | 309,6 ± 0,8 | 309,9 ± 0,4 |
| Tempo médio do pico (dias) | 31,17 ± 0,12 | 31,22 ± 0,06 |
| Pico da curva média, lotes de 100 | 279,2 ± 1,3 | 280,4 ± 0,5 |

**Testes novos:** ABM contra a referência no SIR (k_I = 3) com f = 3 e 5 e no SEIR com f = 3,
e a própria referência com f = 1 e 5. O teste do ABM falhava antes da correção, com −2,9%,
−4,3% e −2,2% contra a referência antiga.

**Tolerância.** Caiu de 1,5% para 0,5%, mais 2 EP. Os 0,5% cobrem o erro amostral de c̄, que é
sem viés, mas tem desvio-padrão de 0,4% em mistura homogênea e 0,8% em passeio aleatório (40
seeds) [EXECUTADO]. Esse ruído continua no jogo e está declarado na EQUACOES §6.5.

---

## 3. Mudança no teste 6

Com o esquema novo, o teste 6 da especificação (100 réplicas, ±10% da EDO) reprovou na seed
usada: 265,7, contra um mínimo de 271,9. Investigamos antes de mexer:

- o modelo **exato**, com 100 rodadas, reprova em 3,5% das seeds, porque o valor esperado já
  está 7% abaixo da EDO e o desvio-padrão é ~4,5;
- com 800 réplicas, a mesma seed dá 277,5.

Não trocamos a seed nem a tolerância. O teste usa agora **400 réplicas**, e dá 277,0. É um
desvio do texto da especificação, que fala em 100, declarado no próprio teste e na EQUACOES
§6.6. Pelo mesmo motivo, o teste de transmissão por densidade passou de 40 para 150 réplicas.

---

## 4. Defeitos nossos encontrados nesta rodada

Os dois têm a mesma causa. Em GDScript, `a = b` entre arrays não copia: cria outra referência
ao mesmo array. Os dois existem desde a Fase 2 [EXECUTADO, conferido nas versões antigas].

1. **Animação.** A posição anterior de cada agente era sobrescrita pela atual, e o mapa não
   interpolava: os agentes pulavam a cada passo. Sem efeito nos números. Corrigido, com teste.
2. **Árvore de transmissão.** O infectante deveria ser sorteado com o estado do início do
   passo, mas o sorteio usava o estado já alterado. Alguém infectado no mesmo passo podia ser
   escolhido como fonte, e quem acabava de se recuperar era excluído. As curvas não são
   afetadas. O R₀ emergente e o Rₜ de coorte podem ter sido, em grau que **não medimos**
   [NÃO VERIFICADO]. O esquema novo guarda a contribuição de cada fonte no instante da medida.

O defeito 2 atinge números que você usou: os R₀ emergentes de 02-achados (A7 e A9). Medidos de
novo com `harness_espacial.gd`, 100 réplicas (200 no SEIR) [EXECUTADO]:

| | 02-achados | Agora |
|---|---|---|
| SIR, mistura homogênea | 2,51 | 2,44 |
| SIR, passeio v = 1 | 2,44 | 2,41 |
| SIR, passeio v = 5 | 2,63 | 2,66 |
| SEIR, mistura homogênea | 2,88 | 2,76 |

As diferenças cabem no erro amostral, de cerca de 0,1. A conclusão do A7 se mantém. Com 200
réplicas, o teste do projeto dá 2,61 (EP 0,08), contra 2,65 esperados.

---

## 5. Sugestões da réplica

| Sugestão | Decisão |
|---|---|
| Teste do R₀ emergente esperado com k_I = 3 | Aceita. O teste exige agora três valores do seu oráculo: 2,7861, 2,9152 (mortes, k = 3/3) e 2,3417 (duas espécies) |
| Registrar a hipótese de unicidade do equilíbrio | Aceita, em `Equilibrium` e na EQUACOES §4.4 |
| Comparação dos dois SIRV nos valores padrão | Aceita em parte: o seletor diz "tudo-ou-nada (por dose)", e o guia ganhou o experimento 21, com ν = 0 e depois ν > 0. O padrão ν = 0,01 fica, porque está na especificação (§14) |

---

## 6. Situação das observações em aberto

| Item | Situação |
|---|---|
| Extinção com superespalhadores, I₀ = 5 (0,083 contra 0,113) | Agora 0,117 (300 réplicas, EP 0,019) [EXECUTADO]. Compatível com a teoria. Não sabemos se a diferença anterior era acaso |
| Lévy α = 1,6 abaixo de α = 2 | Agora 306,3 ± 2,4 e 304,8 ± 2,5 [EXECUTADO]: sem diferença |
| Fraser (2007) como fonte do Rₜ de coorte | Ainda não conferido no texto [NÃO VERIFICADO] |
| Halloran et al. (2010), *leaky* × tudo-ou-nada | Ainda não conferido no texto [NÃO VERIFICADO] |
| Experimentos 14 a 21 do guia na interface | Não executados [NÃO VERIFICADO] |
| Windows e Web | Sem builds; Fase 5 |

Desempenho com 2000 agentes, duas espécies, Lévy e superespalhadores: 6,1 ms por passo e 60
quadros por segundo, também com as réplicas rodando [EXECUTADO]. A suíte ficou mais lenta: cerca
de 14 minutos.

---

## 7. Fase 3b: consulta antes de implementar

A proposta está em
[2026-12-22-fase-3b-lugares-design.md](../superpowers/specs/2026-12-22-fase-3b-lugares-design.md):
lugares, rotina humana, rebanho, território de cães, fauna noturna e animais confinados. Nada
foi implementado, e ela ainda depende da aprovação do responsável pelo projeto.

O ponto de método é a **calibração com lugares**. A atual ajusta a taxa por contato para manter
a força média de infecção da EDO: b_gh = r_gh·C_h/c̄_gh. Se duas espécies quase não se encontram,
c̄_gh → 0 e b_gh → ∞. A calibração anula a separação, que é o que o estudante deveria ver.
Propomos dois modos:

- **mesmos contatos médios** (o atual): isola o efeito da *estrutura* dos contatos;
- **mesma transmissão por contato** (novo): b fixado pela mistura homogênea, e o lugar altera
  também a *quantidade* de contatos.

## 8. Pedidos ao consultor

1. **Esquema de meio passo (A10).** Verificar a derivação da EQUACOES §6.1, em especial o peso
   1,5 dos recém-infectados.
2. **Calibração com lugares.** Os dois modos respondem perguntas legítimas? O segundo deve ser o
   padrão quando há mais de uma espécie?
3. **Critérios de aceite da 3b** (seção 6 da proposta). Falta algum que detecte um erro
   epidemiológico, e não só de movimento?

## 9. Como reproduzir

```bash
GODOT=~/.godot_projects/Godot_v4.8-stable_linux.x86_64
REPS=300 $GODOT --headless --path . -s res://docs/revisao/harness_vies.gd       # ~6 min
REPS=100 $GODOT --headless --path . -s res://docs/revisao/harness_espacial.gd   # ~6 min
$GODOT --headless --path . -s res://docs/revisao/harness_replica.gd
$GODOT --headless --path . -s res://docs/revisao/harness_comparacao.gd          # ~6 min
python3 -I docs/revisao/esquemas_sem_acaso.py
tests/run.sh mean_field
tests/run.sh            # suíte completa, ~14 min
```

- `harness_replica.gd`: todos os valores continuam iguais aos da réplica.
- `harness_abm.gd`: os números mudaram, porque o laço do ABM mudou. Com 400 réplicas: extinção
  0,345 (I₀ = 1) e 0,0075 (I₀ = 5), média dos picos dos surtos grandes 308,3 e 310,8.
- `harness_espacial.gd` foi rodado antes da correção da seção 4, item 1, que não altera a
  simulação.

Nenhum arquivo do parecer ou da réplica foi alterado nesta rodada.
