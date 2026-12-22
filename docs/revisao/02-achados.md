# Revisão independente do EpiPixel — Etapa 3: comparação e achados

Objeto: commit `36a457b`. Data: 2026-12-22. Base de comparação:
[01-derivacao.md](01-derivacao.md) e o oráculo [oraculo.py](oraculo.py).
Harnesses usados (rodam o núcleo do jogo headless, sem modificá-lo):
[harness_ode.gd](harness_ode.gd), [harness_equilibrio.gd](harness_equilibrio.gd),
[harness_abm.gd](harness_abm.gd), [harness_espacial.gd](harness_espacial.gd).

```
GODOT=~/.godot_projects/Godot_v4.8-stable_linux.x86_64
$GODOT --headless --path . -s res://docs/revisao/harness_ode.gd
$GODOT --headless --path . -s res://docs/revisao/harness_equilibrio.gd
REPS=400 $GODOT --headless --path . -s res://docs/revisao/harness_abm.gd        # ~5 min
REPS=100 $GODOT --headless --path . -s res://docs/revisao/harness_espacial.gd   # ~8 min
python3 -I docs/revisao/oraculo.py --multi; python3 -I docs/revisao/oraculo.py --super
```

Gravidade:

- **Alta**: a interface exibe um número falso, ou ensina uma relação falsa, em uso plausível.
- **Média**: escolha não declarada na interface que muda a interpretação, ou validação que não testa o que afirma.
- **Baixa**: texto impreciso, sem efeito numérico relevante.

---

## Resumo

| # | Achado | Gravidade | Evidência |
|---|---|---|---|
| A1 | A extinção precoce teórica ignora a cobertura vacinal inicial: usa R₀ em vez de R_v | **Alta** | [EXECUTADO] [INSPECIONADO] |
| A2 | O equilíbrio endêmico "numérico" pode exibir um ponto que não é equilíbrio, ou sumir | **Alta** | [EXECUTADO] [INSPECIONADO] |
| A3 | Vacina tudo-ou-nada: os vacinados não protegidos são revacinados sem limite; com o tempo, a proteção passa de ε. A interface diz o contrário | **Média** | [DERIVADO] [INSPECIONADO] |
| A4 | O teste 6 (ABM × EDO, ±10%) não discrimina viés de calibração, e o relatório do ABM não diz qual diferença é esperada | **Média** | [EXECUTADO] |
| A5 | Textos de ajuda da extinção desatualizados em relação ao cálculo | Baixa | [INSPECIONADO] |
| A6 | ν descrito como "fração por dia" | Baixa | [INSPECIONADO] |
| A7 | O R₀ emergente é comparado com o R₀ da EDO, e a diferença é atribuída ao espaço. Mas a própria EDO prevê ≈ 2,65, não 3, para a coorte de casos-índice | **Média** | [EXECUTADO] [DERIVADO] |
| A8 | "As que escapam crescem mais rápido que a EDO" (superespalhadores) vale com I₀ = 1, mas não com o I₀ = 5 padrão | Baixa | [EXECUTADO] |
| A9 | Dois números de EQUACOES §6.5 não se reproduzem com os padrões | Baixa | [EXECUTADO] |

Fora esses pontos, o núcleo determinístico **reproduz o oráculo independente em todos os cenários testados**. O ABM em mistura homogênea é **estatisticamente compatível com um Gillespie independente**. Detalhes na seção "Confirmações".

---

## A1 — Extinção precoce com imunidade inicial (SIRV, p₀ > 0)

**Onde:**

- `core/metrics/summary.gd:68` calcula `Offspring.extinction(r0, …)` com `r0 = R0Ngm.r0(m)`. Esse é o R₀ da população **totalmente suscetível**.
- `scenes/main.gd:516-526` repassa o mesmo valor (ou o mesmo R₀) como "extinção teórica" do ABM.
- O resultado aparece em `IND_EXTINCTION`, em `IND_ABM_EXTINCT_VALUE` e na frase `REPORT_EXTINCTION` [INSPECIONADO].

**O correto:** o processo de ramificação começa na população que existe em t = 0. Cada caso gera, em média, R_v = R₀·[S₀ + (1−ε)V₀]/N casos, e o jogo já calcula esse valor (`rv`). Com período exponencial, q = 1/R_v. Keeling & Rohani (2008, p. 206) dizem explicitamente que uma população parcialmente resistente aumenta a chance de extinção [INSPECIONADO].

**Medido** (p₀ = 0,5, ε = 0,9, ν = 0, I₀ = 5, mistura homogênea, 400 réplicas) [EXECUTADO]:

| Modelo | R_v | Extinção exibida pelo jogo | Observada no ABM do próprio jogo | (1/R_v)^I₀ |
|---|---|---|---|---|
| SIRV *leaky* | 1,642 | **0,41%** | 11,3% (EP 1,6) | 8,4% |
| SIRV tudo-ou-nada | 1,642 | **0,41%** | 7,3% (EP 1,3) | 8,4% |

**Por que importa:** o jogo subestima a extinção cerca de 20 vezes justamente no cenário de vacinação. No painel do ABM, o estudante vê "~10% observada; 0,4% teórica". A leitura natural é que o ABM erra, ou que a estocasticidade "produz" extinções que a teoria não prevê. As duas leituras são falsas.

**Recomendação:**

- Usar R_v (ou ρ(K(x₀))) em `Summary` e em `_extinction_theory`. É uma linha em cada lugar.
- Com ν > 0, R_t cai durante a fase inicial. Declarar que q^I₀ é então um limite inferior.
- Acrescentar um teste: ABM do SIRV com p₀ = 0,5 comparado com (1/R_v)^I₀.

## A2 — Equilíbrio endêmico numérico sem verificação de convergência

**Onde:** `core/metrics/equilibrium.gd:52-59`. Se o Newton não converge em 50 iterações, ou se o jacobiano é singular, a função devolve `relaxed`: o estado depois de 3000 dias de integração, **que não é um equilíbrio**. Não há aviso. `summary.gd:84-89` exibe esse ponto como "Equilíbrio endêmico (numérico)" sempre que I > 1e-6·N [INSPECIONADO].

**Quando ocorre:** caminho numérico, ou seja, k_E ou k_I > 1 com μ > 0, e **todas** as populações com várias espécies e μ > 0. Expectativas de vida longas deixam o amortecimento lento, e o resultado passa a depender de t_max [EXECUTADO, SEIR k_E = k_I = 3, padrões]:

| μ | t_max | Exibido | Correto (S* = N/R₀) | Resíduo máx \|dx/dt\| no ponto |
|---|---|---|---|---|
| 1/730 (2 anos) | 200, 1000, 3000 | S* = 338,69 | 338,69 | ≤ 2e-8 (ok) |
| 1/1825 (5 anos) | todos | S* = 335,47 | 335,47 | ok |
| 1/3650 (10 anos) | 200 | S* = 334,40, I* = 1,82 | 334,40 | ok |
| 1/3650 | 1000 | *nada exibido* | 334,40 | 0,18 |
| 1/3650 | 3000 | **S* = 380,4, I* = 0,0025** | 334,40 (I* ≈ 1,8) | **0,17** |
| 1/7300 (20 anos) | 200 | *nada exibido* | 333,87 | (convergiu para o equilíbrio sem doença) |
| 1/7300 | 3000 | **S* = 582,6, I* = 0,0037** | 333,87 | **0,057** |

**Por que importa:** expectativas de vida de 10 a 20 anos são exatamente as de cães e bovinos, os exemplos de populações do próprio jogo. O número falso vem rotulado como equilíbrio e muda com t_max, que não deveria ter efeito algum sobre um equilíbrio.

**Recomendação:**

1. Verificar o resíduo antes de exibir. Sem convergência, mostrar "não convergiu", não o estado relaxado.
2. Partir de um palpite analítico. Nos modelos de uma espécie com cadeia linear, S* = N/R₀ continua exato com Erlang. O fluxo de infecção é μ(N − S*), e os estágios saem em forma fechada (soma geométrica, como em EQUACOES §1.1), então nem precisa de Newton.
3. Para várias espécies, iniciar o Newton de uma perturbação do equilíbrio sem doença na direção do autovetor dominante de K, não do estado final da trajetória.
4. Acrescentar um teste com μ = 1/3650 e t_max = 3000.

## A3 — Tudo-ou-nada com revacinação ilimitada

**Onde:** `models/sirv_aon.json` (S → V a ε·ν). `docs/EQUACOES.md` §2 declara que "os demais permanecem em S (e podem ser revacinados)". A interface diz outra coisa: `PARAM_EPSILON_AON_DESC` fala em "proporção dos vacinados que fica totalmente protegida; os demais não têm proteção alguma" [INSPECIONADO].

**Consequência** [DERIVADO]. Sem epidemia, S(t) = S₀e^(−ενt). Logo, a fração protegida tende a **100%** para qualquer ε > 0. Num tudo-ou-nada por indivíduo, ela tende a ε: as falhas primárias não respondem.

| ε | νt | Protegidos neste modelo | Tudo-ou-nada por indivíduo |
|---|---|---|---|
| 0,9 | 2 (padrão: ν = 0,01 por 200 d) | 83,5% | 77,8% |
| 0,5 | 2 | 63,2% | 43,2% |
| 0,5 | ∞ | 100% | 50% |

O modelo equivale a "cada **dose** protege com probabilidade ε, e quem falha volta a ser elegível". Essa leitura é defensável, mas não é a que a interface ensina. Ela também confunde a comparação *leaky* × tudo-ou-nada quando ν > 0, porque no *leaky* ninguém é revacinado. Com ν = 0 (só p₀), o modelo está correto: V(0) = ε·p₀·(N − I₀) [EXECUTADO, confere com o oráculo].

**Recomendação:** escolher uma das duas opções.

- (a) Criar o compartimento "vacinado não protegido" (S_v): mesma suscetibilidade de S, sem revacinação, com S → V a εν e S → S_v a (1−ε)ν.
- (b) Manter o modelo e reescrever o texto como "eficácia por dose; quem não responde pode ser revacinado", com a consequência de longo prazo explícita.

## A4 — Validação do ABM contra a referência errada

**Onde:** `tests/test_abm_validation.gd:42-44` exige que o pico da curva média de 100 réplicas fique a ±10% do pico da EDO. `REPORT_PEAK` mostra o desvio em relação à EDO sem dizer qual desvio é esperado [INSPECIONADO].

**O problema** [EXECUTADO, Gillespie do oráculo, 4000 réplicas, N = 1000, I₀ = 5]: um modelo estocástico **correto** de mistura homogênea dá pico da curva média ≈ **280,9**, ou seja, −7,0% em relação à EDO (302,1). A janela de ±10% em torno da EDO aceita, portanto, de −3% a +17% de viés em relação ao valor esperado. É assimétrica e larga demais para detectar um erro de calibração de 5 a 10%.

**A boa notícia** [EXECUTADO, harness_abm.gd, 400 réplicas]: comparado com a referência estocástica adequada, o ABM do jogo concorda bem.

| I₀ = 5 | ABM do jogo | Gillespie (oráculo) |
|---|---|---|
| Extinção (< 50 casos) | 0,0050 | 0,0043 (teoria 0,0041) |
| Pico da curva média | 279,5 | 280,9 |
| Média dos picos, surtos grandes | 311,4 (EP 1,1) | 312,6 (EP 0,4) |
| Novas infecções, surtos grandes | 936,6 | EDO 935,8 |

Com I₀ = 1:

- extinção 0,348 contra 0,338 (teoria 0,333), compatível;
- média dos picos dos surtos grandes 306,6 ± 1,4 contra 311,2, cerca de 1,5% abaixo (≈ 3 EP). É um efeito pequeno, compatível com a discretização em Δt = 0,1 e com a pressão síncrona, irrelevante para o uso didático. Fica como observação, não como achado.

**Recomendação:**

- Trocar a referência do teste 6 pelos valores esperados do modelo estocástico, com tolerância derivada do erro padrão, por exemplo a média dos picos dos surtos grandes.
- Em `REPORT_PEAK`, informar quanto um ABM homogêneo correto já difere da EDO com esse N e I₀, para que o estudante não leia os −5% como erro do ABM.

## A5 — Textos de ajuda da extinção (Baixa)

- `IND_ABM_EXTINCT_TIP` diz "comparadas com (1/R₀)^I₀". O cálculo (`main.gd:516-526`) usa q de Erlang k_I e a dispersão k dos superespalhadores.
- `IND_EXTINCTION_TIP` não menciona que a fórmula vale para a população inicial (ver A1).

## A6 — ν descrito como "fração por dia" (Baixa)

`PARAM_NU_DESC` diz "fração dos suscetíveis vacinada por dia", mas ν é uma taxa. A fração diária é 1 − e^(−ν): no máximo permitido (ν = 0,2), dá 18,1%, não 20%. Sugestão de texto: "taxa de vacinação; para ν pequeno, ≈ fração vacinada por dia".

---

## A7 — Referência errada para o R₀ emergente

**Onde:** `IND_ABM_R0_TIP` diz "Compare com o R₀ da EDO: agrupamento espacial e esgotamento local o reduzem". `docs/EQUACOES.md` §6.5 diz "o R₀ emergente cai" com o agrupamento [INSPECIONADO].

**O problema** [DERIVADO]. O R₀ emergente conta os casos secundários dos casos-índice ao longo de **todo** o período infeccioso deles, que é exponencial, com cauda longa. Enquanto isso, a epidemia esgota os suscetíveis no nível global, sem nenhum efeito espacial. Na própria EDO, um caso-índice gera em média ∫ β·s(t)·e^(−γt) dt:

- **2,65** no SIR padrão;
- **2,88** no SEIR padrão (a latência atrasa a epidemia em relação ao período infeccioso dos índices).

**Medido** (100 réplicas por linha) [EXECUTADO]:

| Configuração | R₀ emergente |
|---|---|
| SIR, mistura homogênea (sem espaço) | 2,51 |
| SIR, passeio aleatório v = 1 | 2,44 |
| SIR, passeio aleatório v = 5 e v = 20 | 2,63 |
| SEIR, mistura homogênea | 2,88 (igual à previsão) |

**Por que importa:** quase toda a diferença entre 2,5 e 3 aparece **sem espaço algum**. Com v = 1, o agrupamento derruba o pico em 38–47%, mas mexe muito pouco no R₀ da 1ª geração (2,44 contra 2,51). O efeito espacial atua nas gerações seguintes. O texto atual leva o estudante a atribuir ao espaço uma redução que vem do esgotamento global.

**Recomendação:**

- Exibir ao lado o valor esperado sem espaço, calculado pela EDO com a integral acima.
- Ou medir o R₀ emergente só sobre transmissões ocorridas enquanto S/N > 0,95.
- Corrigir o texto de ajuda e EQUACOES §6.5.

## A8 — Superespalhadores: texto que depende de I₀ (Baixa)

`REPORT_SUPERSPREADERS` (alterado no commit `36a457b`) e EQUACOES §8.3 item 8 dizem que as epidemias que escapam "tendem a crescer mais rápido no começo que na EDO". Testei com um Gillespie com infecciosidade Gama(k = 0,5), 4000 réplicas, condicionando a surto ≥ 50 casos [EXECUTADO]:

| R₀ | I₀ | Média / EDO no dia 10 | Mediana / EDO | Fração à frente da EDO |
|---|---|---|---|---|
| 2 | 1 (experimento 19 do guia) | 12,2 / 3,4 | 8,0 / 3,4 | **72–77%**: a afirmação vale |
| 3 | 1 | 24,5 / 9,5 | 14,0 / 9,5 | 54–64%: vale |
| 2 | 5 | 21,1 / 16,8 | 16,0 / 16,8 | 46–49%: não vale |
| 3 | 5 (**padrão**) | 49,5 / 45,2 | 36,0 / 45,2 | **40%**: não vale |

Com I₀ = 5, a epidemia típica que escapa vai **mais devagar**: sobrevivem menos linhagens iniciais. O pico médio dos surtos grandes fica em **35,0 d no ABM do jogo** (34,5 d no Gillespie), contra 31,8 d sem heterogeneidade e 30,2 d na EDO. A altura do pico não muda (308,4 contra 310,4). A média do início fica um pouco acima da EDO só por causa de poucas epidemias explosivas.

**Recomendação:** condicionar o texto a I₀. Por exemplo: "com poucos casos iniciais, as que escapam começam mais rápido que a EDO; com vários, menos linhagens sobrevivem e o pico tende a atrasar".

## A9 — Números de EQUACOES §6.5 não reproduzidos (Baixa)

Medidos com os padrões, em mistura homogênea quando aplicável [EXECUTADO]:

- "Com v = 1 tile/dia o pico médio cai cerca de 40%": **confirmado**. Média dos picos −38%, pico da curva média −47%.
- "O R₀ emergente fica perto de 1,9": **não reproduzido**. Medi 2,44 (ver A7).
- "No SEIR, a média dos picos fica a +4% da EDO, mas o pico da curva média fica 13% abaixo": medi **+5,3% e −8,6%** (200 réplicas). O desvio-padrão do tempo do pico, 8,6 d, está dentro da faixa declarada de 8 a 16 d.

Sugestão: registrar a configuração (seed, réplicas, raio, turn_sd) que gerou cada número, ou substituí-los pelos valores acima.

---

## Confirmações (implementação = derivação)

Todas [EXECUTADO] com `harness_ode.gd`, comparadas com o oráculo.

| Item | Jogo | Oráculo |
|---|---|---|
| SIR: pico, t do pico | 302,1334 em 30,20 | 302,1334 em 30,21 |
| SIR: R(200); tamanho final teórico | 940,8410; 0,940842 | 940,8410; 0,940842 (com I₀) |
| SIR densidade (β = 0,3/N) | R₀ = 3, mesma trajetória | idem |
| SIS: I(10), I(50) | 35,255891; 662,685304 | 35,255891; 662,685304 |
| SIRS: equilíbrio; 1º pico | 333,33/35,09/631,58; 307,41 | idem |
| SEIR (1,1), (3,1), (1,3), (3,3): pico | 197,5259; 200,1302; 252,9441; 256,3869 | 197,5259; 200,1302; 252,9443; 256,3871 |
| SEIR: tamanho final com qualquer k | 940,8416 | 940,8416 |
| NGM Erlang com μ = 1/730 (3,3) | 2,952541 | 2,952541 |
| SEIR μ > 0: equilíbrio analítico (sem o erro tipográfico de K&R p. 42) | correto | correto |
| SIRV: ε = 1 torna tudo-ou-nada ≡ *leaky*; ν = p₀ = 0 torna SIRV ≡ SIR | idênticos | idênticos |
| SIRV: tamanho final distinto entre os dois tipos (ν = 0, p₀ = 0,5) | 374,1 × 420,6 | 370,8 × 417,3 (diferença por p₀·(N−I₀), convenção declarada) |
| R_t no *leaky* inclui (1−ε)V | sim, via ρ(K(x(t))) | idem |
| Extinção com Erlang k_I = 2, 3, 10 (R₀ = 3) | 0,2092; 0,1607; 0,0893 | 0,2092; 0,1607; 0,0893 |
| Superespalhadores: Var(Z), q | fórmulas iguais às do oráculo | idem |
| Calibração c̄ | 20,1–20,4 | fórmula do retângulo 20,2 |
| Paralelo = sequencial (mesma seed) | teste `test_parallel_equals_sequential` passa | — |

**ABM com espaço, Lévy, várias espécies** [EXECUTADO, `harness_espacial.gd` e `oraculo.py --multi/--super`]:

| Item | Resultado |
|---|---|
| Passeio aleatório v = 5 (padrão) e v = 20 | indistinguível da mistura homogênea (picos 308,9 e 309,2 contra 310,4) |
| Limiar do quadro "Por que diferem?" (v·D comparado com a largura do mapa) | classifica corretamente v = 1 (baixa) e v = 5 (alta) |
| Lévy α = 2 com v = 1 | pico 254,7, entre o passeio v = 1 (188,6) e a mistura homogênea: "aproxima da EDO" confirmado |
| Duas espécies (aceite 5 do projeto) | pico da curva média do ABM 148,4 / 181,9; Gillespie multiespécie independente 150,0 / 182,4: compatíveis |
| Superespalhadores k = 0,5, R₀ = 3, I₀ = 5 | extinção no ABM 0,083 (EP 0,016), contra teoria 0,113 e Gillespie 0,113: 1,9 EP abaixo, observação. Altura do pico dos surtos grandes igual à do caso homogêneo |

O tamanho final exibido usa a relação exata com I₀ finito (C6 resolvida e declarada).
O SEIR semeia I₀ em I, convenção declarada (C3).
"Incidência acumulada / N" acima de 100% no SIS e no SIRS está explicada no texto de ajuda.

## Não verificado nesta etapa

- Lévy com α = 1,6 e v = 5 deu pico 302,9 ± 2,1, contra 309,4 ± 2,6 com α = 2, cerca de 2 EP *abaixo*, embora uma cauda mais pesada devesse misturar mais. Pode ser acaso. Não investiguei com mais réplicas [NÃO VERIFICADO].
- Populações de exemplo (*Cães e humanos*, *Bovinos e humanos*) com os perfis declarados nos JSON [NÃO VERIFICADO].
- Interface visual (sem captura de tela nesta sessão).
- Windows e Web (sem builds; registrado como risco na Etapa 1).
- Referências secundárias (Halloran et al. 2010, Lloyd-Smith et al. 2005, Ma & Earn 2006, van den Driessche & Watmough 2002): referência a confirmar.
