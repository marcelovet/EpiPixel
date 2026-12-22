# Tréplica do revisor — EpiPixel 0.1.0

**Documento respondido:** [05-parecer-desenvolvimento.md](05-parecer-desenvolvimento.md).
**Versão verificada:** commit `2332f05`, no branch `corrige-vies-dt`.
**Data:** 2026-12-22.

Rótulos de evidência: `[EXECUTADO]`, `[INSPECIONADO]`, `[DERIVADO]`, `[NÃO VERIFICADO]`, como no
parecer.

---

## 1. Conclusão

- **A10 está resolvido na origem.** Conferi a derivação do esquema de meio passo de forma
  independente. Uma recorrência própria, sem acaso, reproduz a tabela da equipe até a 2ª casa
  decimal. Com metade do Δt, o erro cai cerca de 4 vezes, o que confirma a ordem O(Δt²).
- **O peso 1,5 está correto e é indispensável.** Com peso 1, o erro no pico seria de −1,1%
  nas taxas padrão e de −5,4% com o quíntuplo, maior que o do esquema antigo.
- **A referência exata confere** com um Gillespie meu, escrito sem olhar o código do jogo
  (24 000 rodadas): 309,8 ± 0,2, contra 309,9 ± 0,4 na média dos picos.
- **Aceito a correção feita à réplica.** Cerca de metade da diferença medida em 04 vinha da
  referência antiga. O meu teste de reescala só comparava o ABM com ela, e não detectava um
  viés dela.
- **Dois pontos novos, ambos de gravidade baixa:**
  - **A11:** um teste compara a referência, que lê o pico na grade, com um valor meu que era o
    máximo contínuo. A diferença sistemática (~1,0) passa só por causa da tolerância.
  - **A12:** perto do limite dos controles, sobra um viés de até −1,5% no pico, não declarado.
- **Fase 3b:** os dois modos de calibração respondem perguntas legítimas, com três condições
  (seção 4). Proponho seis critérios de aceite epidemiológicos (seção 5). O mais forte usa o
  tamanho final exato em baias pequenas, que o oráculo novo já calcula.

| Item | Situação |
|---|---|
| A1–A9 | Resolvidos em 04; nada mudou que os reabra [EXECUTADO, suíte] |
| A10 | **Resolvido** |
| A11 (novo, baixa) | Alvo de teste com outra definição de pico |
| A12 (novo, baixa) | Viés residual no limite dos controles, não declarado |
| Defeitos da Fase 2 (animação, árvore de transmissão) | Correções conferidas |
| Sugestões menores de 04 | Decisões aceitas, inclusive a recusa parcial do ν padrão |

---

## 2. Verificação do A10

### 2.1 Derivação do esquema

Conferi a EQUACOES §6.1 e `core/abm/abm_sim.gd` (`step`, `_infect_half_step`,
`_compute_pressure`) [INSPECIONADO]. Cada medida de pressão serve a duas meias infecções:
a segunda metade do passo anterior e a primeira do seguinte, sem movimento nem relógio entre
elas. Na prática, a medida feita em t_m vale para o intervalo [t_m − Δt/2, t_m + Δt/2], e as
infecções desse intervalo são datadas em t_m. Daí saem três regras [DERIVADO]:

1. **Força de infecção.** A pressão em t_m, aplicada ao intervalo centrado em t_m, é a regra
   do ponto médio para ∫λ dt. O erro é O(Δt²).
2. **Entradas por relógio** (E → I, ou um caso que fica infeccioso por transição exata). Se a
   entrada ocorre em τ ∈ (t_{m−1}, t_m], o agente conta a partir da medida em t_m. Essa medida
   cobre desde t_m − Δt/2, que é, em média, o próprio τ. Então **não precisa de peso extra**.
   Por isso o SEIR fica correto sem o peso, como no código (`_fresh` só vale 1 se o
   compartimento de destino é infeccioso). Com as saídas por relógio, o raciocínio é o mesmo.
3. **Infecção direta num compartimento infeccioso** (SIR, SIS, SIRS, SIRV). A infecção fica
   datada no centro do intervalo, mas a primeira medida que a inclui cobre só a partir de
   t_m + Δt/2. Falta, em média, Δt/2 de infecciosidade, e daí vem o **peso 1,5** na primeira
   medida.

Euler–Lotka discreto para o SIR, com z = (r + γ)·Δt:

  1 = β·Δt·[½·e^(−z) + Σ_{m≥1} e^(−m·z)] = (β/(r+γ))·[1 − 5z²/12 + O(z³)]

O primeiro termo é o meio passo extra. Com r = 0, o R efetivo do esquema é
R₀·(1 − 5(γΔt)²/12). Com γΔt = 0,01, a diferença é desprezível; com γΔt = 0,1 (γ = 1/dia),
o R fica 0,4% abaixo [DERIVADO].

A extinção precoce também converge com O(Δt²). Calculei a probabilidade de extinção do
processo de ramificação que o esquema produz (período exponencial) [DERIVADO, cálculo
fechado]:

| R₀ | γΔt = 0,01 (padrão) | γΔt = 0,05 | γΔt = 0,1 |
|---|---|---|---|
| 3 | +0,01% | +0,23% | +0,87% |
| 2 | +0,01% | +0,18% | +0,68% |

Os valores são o desvio relativo da extinção por caso índice em relação a 1/R₀. Os casos
índice não recebem o peso 1,5, porque já contam na medida de t = 0, só com a meia infecção
seguinte. Também está certo.

**Uma observação de redação, sem efeito no código.** A §6.1 diz que "a k-ésima contribuição
tem idade k·Δt". Isso só vale com a idade contada a partir da data da infecção, não do
instante real. Sugiro escrever "idade k·Δt a partir da data".

### 2.2 Recorrência independente, sem acaso

Escrevi a recorrência dos valores esperados sem usar `esquemas_sem_acaso.py`: coortes datadas
na grade, probabilidade de estar infeccioso por idade e casos índice à parte
([oraculo_treplica.py](oraculo_treplica.py), parte 1) [EXECUTADO]. A tabela mostra o erro no
pico em relação à EDO:

| Caso | Δt = 0,1 | Δt = 0,05 | Δt = 0,1, peso 1 |
|---|---|---|---|
| SIR padrão | −0,01% | −0,00% | −1,09% |
| SIR, taxas × 3 | −0,11% | −0,03% | −3,24% |
| SIR, taxas × 5 | −0,30% | −0,08% | −5,38% |
| SIR, k_I = 3, taxas × 5 | −0,17% | −0,04% | −5,07% |
| SEIR padrão | −0,01% | −0,00% | — |
| SEIR, k = 3/3 | −0,00% | −0,00% | — |
| SEIR, β = 2, σ = 2, γ = 1 | −0,68% | −0,17% | — |
| **SIR, β = 2, γ = 1 (limite dos controles)** | **−1,54%** | −0,40% | −15,1% |
| SIR, β = 2, γ = 1, k_I = 10 | −0,83% | −0,19% | −15,0% |

As quatro primeiras linhas coincidem com a tabela da equipe. As duas últimas estão no
achado A12.

### 2.3 ABM contra a referência, no jogo

Rodei de novo, sem alterar nada [EXECUTADO]:

- `harness_vies.gd` (REPS = 300) dá os mesmos números da equipe nas cinco linhas (as seeds
  são fixas). Exemplos: SEIR × 3 com +0,42% ± 0,41%, e SIR × 1 com +1,07% ± 0,56%.
  O SIR × 3 dá +0,14% ± 0,55%.
- `harness_comparacao.gd` dá exatamente a tabela da §2 da equipe. Referência: 309,88 ± 0,40,
  tempo do pico 31,22 ± 0,06 e curva média por lote 280,41 ± 0,53. ABM: 309,59 ± 0,76,
  31,17 ± 0,12 e 279,22 ± 1,25.
- A suíte completa (`tests/run.sh`) dá 129 testes aprovados e 0 reprovados.

Concordo com a leitura da equipe: as cinco diferenças positivas não são independentes, e a
comparação maior (1800 × 6000) não mostra viés.

### 2.4 A referência nova contra um Gillespie independente

Fiz um Gillespie SIR em numpy, com o pico lido na mesma grade de 0,1 dia
([oraculo_treplica.py](oraculo_treplica.py), parte 2; mais quatro lotes de 2000 com outras
seeds) [EXECUTADO]:

| SIR padrão | Meu Gillespie (24 000 rodadas) | Referência do jogo (6000) |
|---|---|---|
| Média dos picos na grade | 309,8 ± 0,2 | 309,9 ± 0,4 |
| Tempo médio do pico (dias) | 31,25 ± 0,04 | 31,22 ± 0,06 |
| Pico da curva média, lotes de 100 | 280,3 ± 0,3 (DP 4,8) | 280,4 ± 0,5 (DP 4,1) |

Também li `core/abm/mean_field_reference.gd` [INSPECIONADO]:

- o método direto está correto;
- o estado registrado em cada ponto da grade é o anterior ao próximo evento;
- as mortes repõem o indivíduo na mesma espécie;
- a rodada termina quando não há infectados.

---

## 3. Outros pontos do parecer da equipe

**Teste 6 com 400 réplicas.** Aceito. Pelo meu Gillespie, o desvio-padrão do pico da curva
média de 100 rodadas é ~4,8 (a equipe estima 4,5). Com isso, o modelo exato reprovaria na
janela de −10% em ~4% das seeds; com 400 réplicas, a chance cai para menos de 0,1%
[EXECUTADO + DERIVADO]. O desvio da especificação está declarado e justificado.

**Tolerância de 0,5% + 2 EP.** Aceito para os testes atuais, que são todos em mistura
homogênea. Com c̄ medido no passeio aleatório (desvio-padrão de 0,8%), a margem cobriria só
0,6 desvio. Se algum teste futuro comparar o ABM com a referência fora da mistura homogênea,
a margem precisa subir, ou c̄ precisa de mais amostras (o que a 3b já propõe).

**Defeitos da Fase 2.** Conferi as duas correções [INSPECIONADO]:

- `prev_x/prev_y` agora usam `duplicate()`, e há teste.
- O sorteio do infectante usa `_strength`, gravado na própria medida de pressão. Assim, quem
  se infectou depois da medida não pode ser fonte, e quem se recuperou depois dela continua
  podendo. É o que o processo contínuo exige.
- O peso 1,5 também entra no sorteio do infectante. Está correto: a contribuição desse agente
  à pressão é 1,5 vez maior.

**R₀ emergente depois da correção.** Os quatro valores da tabela da equipe ficam todos abaixo
do esperado, mas cada um dentro de ~1,5 EP. Para separar acaso de viés, medi com muitas
réplicas e c̄ exato ([harness_r0_emergente.gd](harness_r0_emergente.gd)) [EXECUTADO]:

| Mistura homogênea | ABM | Esperado (IndexCases, 04) | z |
|---|---|---|---|
| SIR padrão, 1500 réplicas (7500 casos índice) | 2,638 ± 0,031 | 2,6487 | −0,4 |
| SEIR padrão, 1000 réplicas (5000 casos índice) | 2,897 ± 0,045 | 2,8802 | +0,4 |

Não há viés. Os valores baixos da tabela da equipe eram acaso. Com a árvore de transmissão
corrigida, a atribuição do infectante está certa em média, o que encerra a dúvida que o
defeito 2 deixava sobre o A7.

**Sugestões menores de 04.** Aceito as três decisões. Manter ν = 0,01 por causa da
especificação é legítimo. Com o nome "tudo-ou-nada (por dose)" no seletor e o experimento 21,
a confusão fica explicada, e o enunciado do experimento está correto: R efetivo inicial igual
e tamanho final maior na *leaky* [DERIVADO em 01, §6].

**Observações em aberto.** A extinção com superespalhadores (0,117 ± 0,019, contra 0,113) e a
comparação de Lévy (306,3 contra 304,8) encerram as duas observações de 04. Não verifiquei
esses números de novo.

---

## 4. Pedido 2: calibração com lugares

Os dois modos respondem perguntas legítimas e diferentes. Mas nenhum isola um efeito só, e a
tela precisa dizer o que cada um mantém fixo.

### 4.1 "Mesmos contatos médios" (o atual) não mantém o R₀

Com lugares, cada agente passa a ter uma taxa média de contato própria, c_i (a média ao longo
do período infeccioso). Se os contatos se formam ao acaso, em proporção a c_i, o R₀ é
(K&R, p. 66, eq. para M e V):

  R₀ = (b/γ)·(M² + V)/M = (b·M/γ)·(1 + CV²)

M e V são a média e a variância de c_i, e CV é o coeficiente de variação [INSPECIONADO no
livro; DERIVADO para o ABM]. O modo 1 fixa b·M para reproduzir o β da EDO, e por isso
**o R₀ cresce com a heterogeneidade dos contatos**. Ao mesmo tempo, a repetição dos mesmos
contatos (casa, baia) esgota os suscetíveis próximos e reduz a transmissão efetiva. Os dois
efeitos têm sinais opostos e aparecem juntos.

A pergunta 1 da proposta ("com o mesmo número médio de contatos…") é boa, desde que o quadro
"Por que diferem?" separe as duas causas. Recomendo:

1. medir e exibir o CV² dos contatos por agente (média de dias inteiros) e o fator
   (1 + CV²);
2. no quadro, uma linha para "contatos desiguais (aumenta o R₀)" e outra para "contatos
   repetidos (esgota os vizinhos)";
3. manter o R₀ emergente dos casos índice como medida direta. Ele só capta a primeira
   geração, que parte de casos índice ao acaso, e não mostra o efeito do CV², que aparece nas
   gerações seguintes. Vale dizer isso na ajuda.

### 4.2 "Mesma transmissão por contato" (o novo) torna o resultado dependente da escala

No modo 2, a taxa b vem do campo aberto, e o lugar muda a quantidade de contatos. É a
separação epidemiologicamente natural: a transmissibilidade por contato é do patógeno e do
hospedeiro, e o número de contatos é do ambiente. É exatamente o que a pergunta 2 ("quando
duas espécies quase não se encontram, o que significa a WAIFW?") precisa. Mas há três
consequências que a proposta ainda não trata:

1. **A EDO de comparação precisa mudar.** Com b fixo, o β efetivo do par (g, h) no mapa é
   b·c̄_gh(mapa). A EDO, a referência e o R₀ exibidos precisam usar esses β equivalentes, com
   o R₀ recalculado pela matriz de próxima geração. A proposta faz isso na referência, mas não
   diz o mesmo da EDO nem do R₀ do painel. Se a EDO continuar com o β digitado, o estudante vai
   atribuir à "estrutura" uma diferença que vem só de outro β.
2. **O resultado passa a depender de unidades arbitrárias.** Num lugar cheio, c̄ cresce com a
   densidade local: o ABM fica localmente dependente da densidade, mesmo num modelo declarado
   por frequência. Tamanho do mundo, área das zonas, capacidade e raio r passam a mudar o R₀.
   Isso precisa estar declarado. Também recomendo definir o c̄ de referência por uma densidade
   fixa da população, e não pelo campo aberto do mapa em uso: senão, aumentar o mapa muda o R₀
   de todos os pares.
3. **O parâmetro muda de significado.** No modo 2, o β digitado passa a ser "o β em campo
   aberto". O rótulo na tela precisa dizer isso.

### 4.3 Qual deve ser o padrão com mais de uma espécie

A minha recomendação é **um modo misto como padrão**:

- **dentro de cada espécie (g = h):** modo 1, para que a epidemia de cada espécie tenha o R₀
  que o estudante digitou, mais os efeitos de estrutura da seção 4.1;
- **entre espécies (g ≠ h):** modo 2, para que a separação espacial e temporal reduza o
  transbordamento.

Isso responde à pergunta 2 sem mudar o R₀ de dentro de cada espécie e sem o problema de escala
nos termos da diagonal. É uma escolha da equipe. Se preferirem só os dois modos puros, o modo 2
como padrão é defensável, desde que as três condições da seção 4.2 sejam cumpridas.

### 4.4 O aviso de "taxa irreal"

O limite de 5% do campo aberto é arbitrário. O que de fato quebra a calibração é a
**saturação**: quando b·w·Δt/2 é grande, um único encontro já dá probabilidade de infecção
perto de 1. Aí o ABM não consegue entregar a força média pedida e fica abaixo da EDO, sem
avisar. Recomendo basear o aviso no maior valor de 1 − exp(−b_gh·Δt/2) para um contato com
w = 1 (por exemplo, avisar acima de 0,5) e verificar isso também com uma espécie só, porque
uma baia muito cheia no modo 2 pode saturar da mesma forma [DERIVADO].

---

## 5. Pedido 3: critérios de aceite que detectam erro epidemiológico

Os critérios 1 a 3, 8 e 9 já testam transmissão. Os de 4 a 7 testam movimento. Proponho mais
seis, todos com valor esperado calculável:

1. **Tamanho final exato em baias fechadas.** Baias isoladas, menores que o raio, com núcleo
   degrau e período exponencial: dentro de cada baia a mistura é homogênea e a força de
   infecção é a·I_baia. A distribuição do número de novos infectados por baia precisa bater
   com a distribuição exata do SIR estocástico com R₀ = a·n/γ (teste de qui-quadrado sobre
   muitas baias). Valores para 1 caso inicial ([oraculo_treplica.py](oraculo_treplica.py),
   parte 3) [EXECUTADO]:

   | n | R₀ | P(0) | P(1) | P(2) | … | P(n−1) | Média |
   |---|---|---|---|---|---|---|---|
   | 5 | 1,5 | 0,4545 | 0,1511 | 0,1162 | 0,1260 | 0,1522 | 1,370 |
   | 5 | 3 | 0,2941 | 0,0900 | 0,0761 | 0,1225 | 0,4173 | 2,279 |
   | 10 | 3 | 0,2703 | 0,0631 | 0,0331 | … | 0,3273 | 5,098 |

   Esse teste pega erros na transmissão local, na repetição de contatos e na contagem por
   baia, e não depende de calibração. É o mais forte da lista.
2. **β equivalente prediz a incidência inicial no modo 2.** É o critério 3 aplicado ao modo
   novo: com casos iniciais ao acaso, a incidência inicial média é Σ_h b·c̄_gh(mapa)·I_h·S_g/N_h.
   Junto, um teste de coerência: com uma zona do tamanho do mundo, os modos 1 e 2 dão o mesmo
   resultado.
3. **A matriz de contatos medida bate com a esperada pelos horários.** Duas zonas, horários
   conhecidos e mistura homogênea dentro de cada zona: c̄_gh, por hora do dia, é a soma, sobre
   as zonas, de fração do tempo junto × densidade × área do núcleo. É isso que liga o movimento
   à transmissão. Com rotina e território, um erro aqui muda o β efetivo sem mudar nenhum
   critério de movimento.
4. **Onde e quando acontece a transmissão.** Num desenho em que a pressão é conhecida (mesma
   densidade em casa e no trabalho, frações de tempo dadas), a fração das infecções por tipo de
   lugar é proporcional a tempo × densidade. Na fauna noturna, as infecções entre espécies só
   acontecem nos passos noturnos. Isso testa o indicador novo e o uso da hora do dia na
   transmissão, e não só nas posições.
5. **Ocupação estável com demografia.** Com μ > 0, quem morre e é reposto precisa voltar para
   uma casa, baia ou território. Sem isso, a ocupação das zonas deriva e a densidade muda
   lentamente. O critério: a ocupação média por zona fica estável ao longo de 10 períodos
   médios de vida.
6. **Critério 9 também na distribuição por lugar.** Com o passo de 2,4 h, metade do Δt precisa
   mudar menos de 1% a fração das infecções por tipo de lugar, e não só a média dos picos. É
   ali que o passo grosso aparece primeiro.

Sobre o critério 3 da proposta: ele vale no início, com casos iniciais ao acaso. Vale dizer no
teste que a força média só é igual à da EDO em t = 0. Depois, a correlação entre onde estão
os infectados e onde estão os suscetíveis afasta as duas, e esse afastamento é justamente o
efeito que o modo 1 quer mostrar.

---

## 6. Novos achados

### A11 — Baixa. O teste da referência compara picos definidos de formas diferentes

`test_reference_matches_independent_gillespie` (`tests/test_mean_field_reference.gd`) exige
que a média dos picos da referência fique perto de 311,3 [INSPECIONADO]. Esse valor veio do
meu oráculo de 01, que registrava o **máximo contínuo** de I(t). A referência nova lê o pico
**na grade** de 0,1 dia.

Nas mesmas rodadas, o máximo contínuo fica 1,007 ± 0,010 acima do pico na grade (8000
rodadas, diferença pareada) [EXECUTADO]. O valor certo para a grade é 309,8 ± 0,2. Na suíte,
a referência deu 309,5 ± 0,7: a 1,8 do alvo, dentro da tolerância de 2,4, mas só porque a
tolerância absorve uma diferença de definição [EXECUTADO].

A culpa da origem é minha: em 01 eu não disse que o pico era contínuo. Antes, o viés de +0,4%
da referência antiga compensava a diferença por coincidência (311,1 contra 311,3).

**Recomendação:** trocar o alvo para 309,8, com EP 0,2, e citar este documento. O pico da
curva média (280,9) não muda, porque a curva média é suave.

### A12 — Baixa. Sobra um viés não declarado perto do limite dos controles

A EQUACOES §6.5, item 5, diz que o viés fica entre 0,0% e +0,4% "com taxas de 3 a 5 vezes o
padrão". Isso está correto, mas os controles vão além disso: β até 2, γ até 1 e σ até 2. Nessa
região, o erro O(Δt²) do esquema deixa de ser desprezível. Sem acaso [EXECUTADO, §2.2]:

- SIR com β = 2 e γ = 1: −1,5% no pico;
- SEIR com β = 2, σ = 2 e γ = 1: −0,7%;
- extinção por caso índice com γ = 1: +0,6% a +0,9% (§2.1).

É menos do que o erro amostral de uma rodada típica da interface, mas o quadro "Por que
diferem?" atribuiria isso a outra causa.

**Recomendação**, em ordem de preferência:

1. reduzir o Δt do ABM à metade quando γ·Δt ou β·Δt passar de ~0,05. O erro cai 4 vezes, e
   isso só acontece em configurações raras, então o custo fica aceitável;
2. ou declarar na §6.5 o viés máximo dentro dos controles (~−1,5% no pico com γ = 1/dia).

---

## 7. Pendências

| Item | Situação |
|---|---|
| Fraser (2007) como fonte do Rₜ de coorte | [NÃO VERIFICADO]; sem acesso ao texto nesta rodada |
| Halloran et al. (2010) | [NÃO VERIFICADO] |
| Experimentos 14 a 21 na interface | [NÃO VERIFICADO]; a proposta da 3b já prevê executar os roteiros |
| Windows e Web | Fase 5 |
| Fase 3b | Só proposta; aprovação do responsável pendente |

---

## 8. Como reproduzir

```bash
GODOT=~/.godot_projects/Godot_v4.8-stable_linux.x86_64
python3 -I docs/revisao/oraculo_treplica.py esquema     # ~3 min
python3 -I docs/revisao/oraculo_treplica.py gillespie   # ~3 min, 8000 rodadas
python3 -I docs/revisao/oraculo_treplica.py baia
$GODOT --headless --path . -s res://docs/revisao/harness_r0_emergente.gd
REPS=300 $GODOT --headless --path . -s res://docs/revisao/harness_vies.gd
$GODOT --headless --path . -s res://docs/revisao/harness_comparacao.gd
tests/run.sh
```

- `oraculo_treplica.py` não importa nenhum código do jogo nem os scripts da equipe.
- A diferença entre o máximo contínuo e o pico na grade (A11) foi medida com uma variante do
  Gillespie da parte 2, que guarda também o máximo entre eventos.

## Referências

- Gillespie, D. T. (1977). Exact stochastic simulation of coupled chemical reactions. *The
  Journal of Physical Chemistry*, 81(25), 2340–2361. https://doi.org/10.1021/j100540a008
- Keeling, M. J., & Rohani, P. (2008). *Modeling Infectious Diseases in Humans and Animals*.
  Princeton University Press. p. 66: R₀ com mistura proporcional e variância do número de
  parceiros.
