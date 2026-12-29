# Equações implementadas

Toda equação usada no código está documentada aqui, com a referência de onde vem e
o arquivo que a implementa. Onde a fórmula é uma derivação própria (a partir das
equações citadas), isso é dito explicitamente.

Convenções: tempo em **dias**; X denota o número de indivíduos no compartimento X;
N é a população **viva** (soma dos compartimentos com `"alive": true`).

---

## 1. Motor genérico

Implementação: `core/model/compiled_model.gd`, `core/model/equation_text.gd`.

O sistema de EDOs é montado a partir das transições do modelo. Para cada
compartimento X:

  dX/dt = Σ (fluxos que entram em X) − Σ (fluxos que saem de X)

Fluxo de cada tipo de transição, com taxa r e compartimento de origem X:

| Tipo (`type`) | Fluxo | Uso |
|---|---|---|
| `contact` | r · X · Σⱼ κⱼ Yⱼ / N (frequência) ou r · X · Σⱼ κⱼ Yⱼ (densidade) | infecção |
| `spontaneous` | r · X | progressão, recuperação, perda de imunidade |
| `intervention` | r · X | vacinação (matematicamente igual a `spontaneous`) |
| `birth` | r · N | nascimentos (sem origem) |
| `death` | r · X | mortes (sem destino) |

**Força de infecção** sobre um suscetível: λ = β · Σⱼ κⱼ Yⱼ / N (transmissão
dependente de frequência) ou λ = β · Σⱼ κⱼ Yⱼ (dependente de densidade), em que κⱼ
é a infectividade relativa do compartimento Yⱼ (κ = 1 para I nos modelos
clássicos; κ = 0 para E). Keeling & Rohani (2008), cap. 2, discutem as duas formas
de transmissão; na de densidade β tem unidade (indivíduo·dia)⁻¹ e R₀ cresce com N.

A **incidência** (novas infecções por dia) é a soma dos fluxos de contato; a
**incidência acumulada** é sua integral, carregada como um estado auxiliar.

**Dinâmica vital** (opcional, μ = 0 por padrão): nascimentos μ·N entram em S e
mortes naturais μ·X saem de cada compartimento, mantendo N constante
(Anderson & May, 1991; Keeling & Rohani, 2008, cap. 2).

### 1.1 Tempo de permanência Erlang (truque da cadeia linear)

Por padrão, o tempo de permanência num compartimento é exponencial com taxa r
(média 1/r, variância 1/r²). Com forma k > 1, o compartimento é dividido em k
subestágios em série, cada um com saída a taxa k·r. O tempo total é Erlang(k, k·r):
mesma média 1/r e variância 1/(k·r²) (Wearing, Rohani & Keeling, 2005; Keeling &
Rohani, 2008, cap. 3). Outras saídas do compartimento (ex.: morte natural μ)
aplicam-se a cada subestágio.

Fração que permanece no compartimento após t (sem outras saídas), usada no teste
`test_erlang_conserves_and_mean`:

  P(T > t) = Σ_{n=0}^{k−1} e^(−k r t) (k r t)ⁿ / n!

Com mortalidade μ em cada subestágio, o tempo esperado no compartimento é
(derivação própria, soma geométrica sobre os subestágios):

  E[T] = Σ_{i=0}^{k−1} qⁱ / (k r + μ) = (1 − qᵏ)/μ,   q = k r/(k r + μ)

que tende a 1/r quando μ → 0.

### 1.2 Condições iniciais

I₀ (limitado a [0, N]) vai para o compartimento-semente; valores declarados no
JSON (ex.: vacinados iniciais) são limitados ao que resta de N; o restante vai
para o compartimento suscetível de referência. Tudo entra no 1º subestágio.

---

## 2. Modelos

Equações exibidas com dinâmica vital; com μ = 0 os termos em μ desaparecem.
R₀ por frequência; em densidade, substitua β por β·N.

### SIR (`models/sir.json`)

  dS/dt = μN − βSI/N − μS
  dI/dt = βSI/N − (γ + μ)I
  dR/dt = γI − μR

R₀ = β/(γ + μ). Com μ > 0 e R₀ > 1, equilíbrio endêmico
S* = N/R₀, I* = μ(N − S*)/(γ + μ), R* = γ(N − S*)/(γ + μ)
(Keeling & Rohani, 2008, cap. 2; Anderson & May, 1991).

### SIS (`models/sis.json`)

  dS/dt = μN − βSI/N + γI − μS
  dI/dt = βSI/N − (γ + μ)I

R₀ = β/(γ + μ); equilíbrio endêmico I* = N(1 − 1/R₀) para R₀ > 1.
Com μ = 0, solução exata (logística), usada no teste 2:

  I(t) = I* / [1 + (I*/I₀ − 1)·e^(−(β − γ)t)],   I* = N(1 − γ/β)

(Keeling & Rohani, 2008, cap. 2; Hethcote, 2000).

### SIRS (`models/sirs.json`)

  dS/dt = μN − βSI/N + ωR − μS
  dI/dt = βSI/N − (γ + μ)I
  dR/dt = γI − (ω + μ)R

R₀ = β/(γ + μ). Equilíbrio endêmico (derivação: dI/dt = 0 dá S* = N/R₀;
dR/dt = 0 dá R* = γI*/(ω + μ); S* + I* + R* = N):

  S* = N/R₀,   I* = (ω + μ)(N − S*)/(ω + μ + γ),   R* = γ(N − S*)/(ω + μ + γ)

(Keeling & Rohani, 2008, cap. 2). Com ω = 0 recupera o SIR com demografia.

### SEIR (`models/seir.json`)

  dS/dt = μN − βSI/N − μS
  dE/dt = βSI/N − (σ + μ)E
  dI/dt = σE − (γ + μ)I
  dR/dt = γI − μR

R₀ = β·σ / [(σ + μ)(γ + μ)] (Keeling & Rohani, 2008, cap. 2). Equilíbrio
endêmico (derivação: com S* = N/R₀, o fluxo de infecção é μ(N − S*)):

  E* = μ(N − S*)/(σ + μ),   I* = σμ(N − S*)/[(σ + μ)(γ + μ)],   R* = γI*/μ

### SIRD, com morte pela doença (`models/sird.json`)

  dS/dt = μN − βSI/N − μS
  dI/dt = βSI/N − (γ + α + μ)I
  dR/dt = γI − μR
  dD/dt = αI,        N = S + I + R (só os vivos)

R₀ = β/(γ + α + μ). α é uma **taxa**. A letalidade é a probabilidade de sair de I por morte pela doença; com μ = 0:

  letalidade = α/(γ + α)   (k_I = 1),      1 − [k γ/(k γ + α)]ᵏ   (Erlang k_I = k),

porque sobrevive quem passa pelos k subestágios antes de morrer. O código calcula Σᵢ α·(V⁻¹)ᵢ₁, com a V da §3.1, que inclui μ.

**Estado final exato** (derivação própria, μ = 0, por frequência). De dN/dt = −αI e d(ln S)/dt = −βI/N segue d ln S = (β/α) d ln N, logo

  S∞/S₀ = (N∞/N₀)^(β/α),    D∞ = letalidade·(N₀ − S∞).

Por densidade, vale a equação do tamanho final da §4.1 com R₀ = βN₀/(γ + α). Os testes de `test_sird.gd` conferem as duas (erro < 10⁻⁵).

Com f = letalidade e R₀ = β·E[duração], β/α = R₀/f, e a primeira equação vira a do tamanho final mostrado na tela, z = (N₀ − S∞)/N₀:

  z = 1 − (S₀/N₀)·(1 − f z)^(R₀/f),    que tende a 1 − (S₀/N₀)·e^(−R₀ z) quando f → 0.

Vale para qualquer k_I, porque dN/dt = −αI não depende da distribuição do período infeccioso.

**Não há equilíbrio endêmico, mesmo com μ > 0.** Os nascimentos são μN, com N dos vivos, e equilibram só as mortes naturais: dN/dt = −αI. A
população diminui enquanto houver infecção; com μ = 0,01 e o resto no padrão, restam 4 dos 1000 no dia 3000.

Nesse regime o acaso pesa muito. Com μ = 0,01 e I₀ = 50, a EDO chega ao dia 200 com 412 mortos; os indivíduos em mistura homogênea, com 359 em média
(800 rodadas), porque em cerca de 60% delas a infecção se apaga depois da primeira onda. Um Gillespie independente, do revisor, dá o mesmo valor.

A extinção teórica só aparece com k_I = 1: com k_I > 1, a duração
da infecção é o menor entre um tempo Erlang e um exponencial, e a fórmula da §4.5 não vale.

### SIRV — vacina tudo-ou-nada (`models/sirv_aon.json`)

  dS/dt = μN − βSI/N − εν S + ω_v V − μS
  dI/dt = βSI/N − (γ + μ)I
  dR/dt = γI − μR
  dV/dt = εν S − (ω_v + μ)V

ε é a eficácia **por dose**: cada dose protege totalmente com probabilidade ε, e quem
não responde permanece em S e pode ser revacinado. Cobertura inicial p₀:
V(0) = ε·p₀·(N − I₀).

**Consequência da revacinação** (ν > 0): sem epidemia nem perda de imunidade,
S(t) = S₀·e^(−ενt), e a fração protegida tende a 100% para qualquer ε > 0. Se cada
indivíduo tivesse uma só chance de responder, ela tenderia a ε. Com ε = 0,5 e
νt = 2: 63% aqui, contra 43%. No modelo *leaky* ninguém é revacinado, então a
comparação limpa entre os dois tipos de vacina é com ν = 0 e cobertura inicial p₀.

### SIRV — vacina *leaky* (`models/sirv_leaky.json`)

  dS/dt = μN − βSI/N − νS + ω_v V − μS
  dI/dt = βSI/N + (1 − ε)βVI/N − (γ + μ)I
  dR/dt = γI − μR
  dV/dt = νS − (1 − ε)βVI/N − (ω_v + μ)V

Todo vacinado tem o risco de infecção por contato multiplicado por (1 − ε).
V(0) = p₀·(N − I₀).

As duas formas de ação vacinal e sua terminologia seguem Halloran, Longini &
Struchiner (2010). Nos dois modelos, R₀ = β/(γ + μ) (população sem vacina).

---

## 3. Número reprodutivo

### 3.1 Matriz de próxima geração (NGM)

Implementação: `core/metrics/r0_ngm.gd`, `core/metrics/linalg.gd`.

Seguindo van den Driessche & Watmough (2002) e Diekmann, Heesterbeek & Britton
(2013): para os estados infectados x (compartimentos com `"infected": true`,
incluindo subestágios Erlang),

- Fᵢⱼ = ∂(taxa de novas infecções que entram em i)/∂xⱼ = Σ_c r_c · X_c/N · κⱼ
  (soma sobre as transições de contato c que entram em i; sem /N em densidade);
- Vᵢⱼ = ∂(fluxo líquido de saída de i)/∂xⱼ: na diagonal, a soma das taxas de
  saída de i; fora dela, −r para cada transição de j para i;
- K = F·V⁻¹ e **R₀ = ρ(K)** (raio espectral) avaliado no equilíbrio livre de
  doença com toda a população suscetível (S = N).

Cálculo de ρ(K): só as linhas de K correspondentes a estados que recebem novas
infecções são não nulas; com essas linhas primeiro, K = [[A, B], [0, 0]] e os
autovalores não nulos de K são os de A (é a NGM "de domínio reduzido",
Diekmann, Heesterbeek & Roberts, 2010). Para A 1×1 e 2×2 usa-se a fórmula
fechada; para maiores, iteração de potência sobre A + δI (δ = soma média das
linhas), que evita a não convergência em matrizes periódicas;
ρ(A) = ρ(A + δI) − δ pelo teorema de Perron-Frobenius (A ≥ 0).

Se V é singular (ex.: γ = 0, infecção sem fim), R₀ = ∞.

### 3.2 Rₜ e R efetivo inicial

**Rₜ** é o mesmo raio espectral avaliado nos suscetíveis do estado x(t) (com N(t)
na transmissão por frequência). No SIR: Rₜ = R₀·S(t)/N (Keeling & Rohani, 2008,
cap. 2; verificado em `test_rt_sir_equals_r0_s_over_n`). O **R efetivo inicial**
(R_v) é Rₜ em t = 0; com vacina *leaky*, R_v = R₀·[S₀ + (1 − ε)V₀]/N.

### 3.3 Reparametrização por R₀

Implementação: `core/model/reparam.gd`. Toda taxa de contato é proporcional a β,
logo R₀ é linear em β e β = R₀_alvo / R₀(β = 1). Período infeccioso D = 1/γ e
período latente 1/σ.

---

## 4. Grandezas derivadas

Implementação: `core/metrics/summary.gd`, `core/metrics/final_size.gd`,
`core/metrics/equilibrium.gd`.

### 4.1 Tamanho final

Para SIR e SEIR sem dinâmica vital (Kermack & McKendrick, 1927; Keeling & Rohani,
2008, cap. 2), z = R(∞)/N satisfaz

  z = 1 − (S₀/N)·e^(−R₀ z)

(com S₀ = N, a forma clássica z = 1 − e^(−R₀ z)). A relação depende só de R₀,
não da distribuição do período infeccioso nem do período latente (Ma & Earn,
2006). Resolvida por bisseção em (0, 1] até precisão de máquina; com S₀ = N e
R₀ ≤ 1, z = 0. Valores de referência: R₀ = 2 → 0,7968; R₀ = 3 → 0,9405.

O indicador observado é (I₀ + incidência acumulada)/N no fim da simulação.

### 4.2 Pico do SIR

Sem demografia: I_max = S₀ + I₀ − (N/R₀)·[1 + ln(R₀·S₀/N)] (Hethcote, 2000).
O indicador mostra o máximo da prevalência de infecciosos na trajetória
numérica; a fórmula fechada é usada no teste `test_peak`.

### 4.3 Imunidade de rebanho e cobertura vacinal crítica

Limiar de imunidade de rebanho: 1 − 1/R₀. Cobertura crítica com vacina de
eficácia ε: p_c = (1 − 1/R₀)/ε (Anderson & May, 1991; Vynnycky & White, 2010;
Keeling & Rohani, 2008, cap. 8). O mesmo p_c vale para as duas formas de vacina:
em ambas R_v = R₀(1 − ε p) quando a cobertura é p (derivação a partir das
equações da seção 2). Se p_c > 1, a vacinação sozinha não interrompe a
transmissão.

### 4.4 Equilíbrio endêmico

Fórmulas analíticas da seção 2, declaradas no JSON (`analytic.endemic`) e
exibidas quando todos os períodos são exponenciais (k = 1). Com k > 1 ou várias
espécies, o equilíbrio é calculado numericamente (derivação própria):

1. com a pressão de infecção p_h de cada espécie fixa, as EDOs são lineares em x, e o
   regime estacionário x(p) sai de um sistema linear (uma equação por espécie é
   trocada pela restrição Σ X_g = N_g, pois o sistema completo é singular);
2. o equilíbrio endêmico é o maior ponto fixo de p = pressão(x(p)). Parte-se de cima
   (todos infecciosos), com 10 iterações diretas e depois Newton em p (uma variável
   por espécie). Partir de perto do equilíbrio sem doença não serve: o Newton volta
   para ele;
3. o ponto só é exibido se max |dx/dt| ≤ 10⁻¹⁰·N; senão a interface diz que o cálculo
   não convergiu.

O resultado não depende da trajetória nem de t_max. **Hipótese sobre o modelo:** a
prevalência estacionária cresce com a pressão, e a razão prevalência/pressão decresce
(menos suscetíveis). Então o ponto fixo com infecção é único. Isso vale para todos os
modelos atuais, segundo a revisão independente (`docs/revisao/04-replica.md`, pedido 1).
Um modelo com bifurcação para trás teria vários equilíbrios positivos, e o exibido seria
só o maior. Verificação: nos modelos em que a
infecção é proporcional a S, S* = N/R₀ vale também com Erlang
(`test_review_findings.gd`).

### 4.5 Probabilidade de extinção precoce

  P(extinção) ≈ q^I₀,   q = menor raiz de q = (1 + R_v(1 − q)/m)^(−m)   (R_v > 1; 1 se R_v ≤ 1)

Implementação: `core/metrics/offspring.gd` (`Offspring.extinction`), usado em
`Summary`. A média de casos secundários é R_v (§3.2: R nos suscetíveis de t = 0, com
os vacinados), não R₀: uma população parcialmente imune extingue mais cadeias
(Keeling & Rohani, 2008, p. 206). Sem imunes, R_v = R₀·S₀/N ≈ R₀. Com vacinação
contínua (ν > 0), R cai já durante a fase inicial e q^I₀ é um limite inferior.

No início da epidemia, a transmissão é aproximada por um
processo de ramificação (Whittle, 1955; Keeling & Rohani, 2008, cap. 6; Diekmann,
Heesterbeek & Britton, 2013). Com período infeccioso Erlang com m estágios (m = k_I),
os casos secundários de um infeccioso são binomiais negativos com média R_v e
dispersão m (Poisson misturada sobre uma duração Gama), e a função geradora dá a
equação acima. Com m = 1 (exponencial), q = 1/R_v; sem imunes, a fórmula clássica (1/R₀)^I₀.
Com m maior, os casos secundários são menos dispersos e a extinção é menor.
Derivação própria a partir da função geradora (ver §8.2); vale sem mortes
durante a infecção (μ = 0) e com um único compartimento infeccioso. Com μ > 0 ou
vários compartimentos infecciosos (não há nenhum nos modelos atuais), usa-se a
mesma expressão como aproximação.

### 4.6 Casos secundários esperados dos casos iniciais

Implementação: `core/metrics/index_cases.gd`. É a referência para o R₀ emergente do
ABM (§6.4). Um caso inicial transmite durante todo o seu período infeccioso, e nesse
tempo a epidemia esgota suscetíveis na população inteira. Pela própria EDO, no SIR:

  E = ∫₀^T β·(S(t)/N)·e^(−γt) dt  <  R₀

Em geral, y(t) é a distribuição de um caso inicial pelos estados infectados
(y' = −V·y, com a V da §3) e E = ∫ Σ_j c_h(j)(t)·κ_j·y_j(t) dt, em que c_h(t) é a taxa
de infecção por unidade de infectividade da espécie h (derivação própria). Com os
padrões: 2,65 no SIR e 2,88 no SEIR, contra R₀ = 3. No SEIR a latência atrasa a
epidemia em relação aos casos iniciais, e a diferença é menor.

---

## 5. Integração numérica

Implementação: `core/solvers/ode_rk4.gd`. Runge-Kutta clássico de 4ª ordem,
passo fixo Δt (padrão 0,1 dia) (Butcher, 2016):

  k₁ = f(x),  k₂ = f(x + Δt/2·k₁),  k₃ = f(x + Δt/2·k₂),  k₄ = f(x + Δt·k₃)
  x ← x + Δt/6·(k₁ + 2k₂ + 2k₃ + k₄)

Erro global O(Δt⁴). Se Δt é grande demais para as taxas (fora da região de
estabilidade, ex.: γ·Δt > ~2,8), aparecem valores negativos: eles são recortados
para zero e a interface avisa. Para manter o recálculo interativo, a interface
limita t_max/Δt a 50 000 passos (aumentando Δt, com aviso). A trajetória guarda no
máximo 4000 pontos; a integração continua no Δt pedido.

---

## 6. Simulação baseada em agentes (ABM)

Implementação: `core/abm/`. Cada agente é um indivíduo com posição (em tiles),
compartimento e um relógio de saída. O mapa é um retângulo W×H = 32×18 tiles com
bordas refletoras. Passo fixo Δt (o mesmo da EDO), desacoplado do quadro.

### 6.1 Transmissão local

Implementação: `core/abm/abm_sim.gd` (`_compute_pressure`, `_infect_half_step`,
`step`). Para cada agente i num compartimento com saídas por contato (taxas b_t):

  pᵢ = Σⱼ κⱼ · w(dᵢⱼ)   (soma sobre os vizinhos j a distância dᵢⱼ ≤ r)
  λᵢ = (Σ_t b_t) · pᵢ
  P(infecção em meio passo) = 1 − exp(−λᵢ·Δt/2)

κⱼ é a infectividade do compartimento de j (a mesma da EDO). A conversão risco →
probabilidade supõe risco constante durante o meio passo (processo de Poisson). O
destino entre várias saídas por contato é sorteado com probabilidade b_t/Σb.

**Ordem do passo** (de t a t + Δt): meia infecção com a pressão medida em t; movimento;
relógios vencidos; nova medida de pressão em t + Δt; meia infecção com ela. Assim, cada
medida vale para o intervalo de duração Δt centrado nela, e as infecções são datadas no
instante da medida. Quem se infectou nesse intervalo e já é infeccioso entra na medida
seguinte com peso 1,5: o passo inteiro mais o meio passo em que ainda não contava. No
SIR, um infectado de duração T soma em média T de infecciosidade, e a k-ésima
contribuição tem idade k·Δt, contada a partir da data da infecção. Isso reproduz a
integral ∫β·e^(−(r+γ)a) da equação de Euler–Lotka com erro relativo 5z²/12, em que
z = (r + γ)·Δt (derivação própria, conferida pela revisão independente:
`docs/revisao/06-treplica.md`, §2.1). Quem se torna infeccioso por relógio (E → I) não
recebe o peso: a primeira medida que o inclui já cobre, em média, desde a sua entrada.

Com uma só infecção por passo, a pressão do início valia para infecções datadas no meio:
cada geração atrasava Δt/2, como uma latência artificial, e o erro era O(Δt). Sem acaso,
o pico do SIR ficava a −0,5% da EDO com as taxas padrão, −1,5% com o triplo e −2,5% com
o quíntuplo; agora fica a −0,01%, −0,1% e −0,3%.

**Subpassos.** O erro cresce com o quadrado de taxa·Δt. No limite dos controles (β = 2 e
γ = 1 por dia) chegaria a −1,5% com Δt = 0,1, a −26% com Δt = 0,5 e a −64% com Δt = 1 dia.
Por isso o ABM divide cada passo em n subpassos iguais, com n = ⌈(taxa mais rápida)·Δt/0,05⌉.
A taxa mais rápida é a maior entre as saídas por relógio (média do período, não a de cada
estágio Erlang) e a força de infecção com todos infecciosos (Σ_h β_gh, ou Σ_h β_gh·N_h na
densidade). Movimento, relógios e infecção ocorrem em cada subpasso; os gráficos continuam na
grade Δt. Numa varredura da faixa dos controles (SIR e SEIR com R₀ ≥ 1,3), o pior erro é de
−0,26%. Com as taxas padrão, n = 1.

**Núcleo de distância** (`AbmConfig.weight`): degrau, w(d) = 1 se d ≤ r; ou
triangular, w(d) = 1 − d/r para d ≤ r. É uma escolha de modelagem, não uma
fórmula da literatura.

**Atribuição do infectante.** Riscos de fontes independentes se somam
(superposição de processos de Poisson), então o infectante é sorteado entre os
vizinhos com probabilidade κⱼ·w(dᵢⱼ)/pᵢ. Isso alimenta a árvore de transmissão
(eventos: tempo, infectado, infectante, posição).

**Hash espacial** (`spatial_hash.gd`): grade com célula de lado r, reconstruída a
cada passo por ordenação por contagem; os vizinhos a distância ≤ r estão nas
3×3 células ao redor.

### 6.2 Calibração ABM ↔ EDO

Implementação: `core/abm/abm_calibration.gd`. Derivação própria a partir da força
de infecção da EDO (seção 1).

Uma rodada de aquecimento sem transmissão (30 passos, 250 agentes focais por passo)
mede c̄ = E[Σⱼ w(dᵢⱼ)], o número médio de contatos ponderados por agente. Sob
mistura homogênea, os vizinhos de i são uma amostra ao acaso da população, então

  E[pᵢ] = c̄ · Σ κY / (N − 1) ≈ c̄ · Σ κY / N.

Escolhendo, no **modo calibrado**, b = r·C/c̄ (r = taxa da transição na EDO;
C = 1 por frequência, C = N por densidade):

  E[λᵢ] = r · C · Σ κY / N,

que é a força de infecção da EDO nos dois modos (r·ΣκY/N por frequência, r·ΣκY por
densidade). Como c̄ cresce com N num mapa de área fixa, por densidade b = r·N/c̄
fica aproximadamente independente de N, como deve ser.

**Verificação independente de c̄.** Para dois pontos uniformes num retângulo W×H e
r ≤ min(W, H), a probabilidade de estarem a distância ≤ r é

  P(d ≤ r) = [π r² W H − (4/3) r³ (W + H) + r⁴/2] / (W H)².

Lembrei esta fórmula e a conferi por Monte Carlo (2 milhões de pares, W = 32,
H = 18, r = 2: 0,02023 pela fórmula, 0,02030 simulado); não localizei a referência
original. Com núcleo degrau e mistura homogênea, c̄ = (N − 1)·P(d ≤ r) ≈ 20,2 para
N = 1000. O teste `test_abm_metrics.gd::test_calibration_matches_rectangle_formula`
usa essa fórmula.

**Modo livre.** O usuário dá p, a probabilidade de transmissão em um dia de
contato com um infeccioso; a taxa por contato é β_c = −ln(1 − p) (risco constante),
e as demais transições por contato são escaladas pela mesma taxa avaliada com
β = 1 (ex.: vacina *leaky*, (1 − ε)·β_c). O β equivalente da EDO é β_c·c̄/C.

### 6.3 Relógios (saídas espontâneas, intervenções e morte)

Implementação: `AbmSim._sample_clock`; `Rng.exponential`, `Rng.erlang`. Ao entrar
num compartimento, o agente sorteia um tempo para cada saída não-contato e fica
com o menor (riscos competitivos):

  τ ~ Exponencial(r)            (k = 1)
  τ ~ Erlang(k, k·r) = Σᵢ₌₁ᵏ Exponencial(k·r)   (k > 1; média 1/r, variância 1/(k r²))

Com uma saída Erlang e outra exponencial (ex.: E → I com k_E e morte μ), o mínimo
dos dois relógios tem a mesma distribuição que a cadeia linear de k subestágios da
EDO com a morte agindo em cada subestágio, porque o risco de morte é constante
(Wearing, Rohani & Keeling, 2005; Keeling & Rohani, 2008).

**Dinâmica vital.** Um agente que morre renasce imediatamente como um novo
indivíduo (novo id) no compartimento de nascimento, em posição aleatória: N fica
exato, como na EDO em que nascimentos μN = mortes μN. Isso vale para todos os
modelos atuais; um modelo com mortes naturais e sem nascimentos é recusado pelo ABM. A morte pela doença é outra coisa (§6.7): não é reposta.

**Condições iniciais.** As contagens inteiras vêm do estado inicial da EDO pelo
método dos maiores restos (soma exatamente N); as posições são uniformes.

### 6.4 Grandezas do ABM

Implementação: `core/abm/abm_metrics.gd`, `core/abm/ensemble.gd`.

- **Incidência registrada**: novas infecções no último dia (janela móvel de 1 dia).
- **R₀ emergente**: média de casos secundários causados pelos casos iniciais
  (primeira geração). Compara-se com o valor esperado da §4.6, não com R₀. Conta-se por
  infecção: se um caso inicial se reinfecta, as transmissões da segunda vez não entram.
- **Rₜ de coorte** (*case reproduction number*): média de casos secundários das
  infecções de cada dia (Fraser, 2007), contados por infecção e não por indivíduo. Difere do Rₜ instantâneo da EDO
  (ρ(K(x(t))), seção 3.2): olha para a frente a partir da data de infecção e é
  censurado à direita, porque os infectados perto do fim ainda não transmitiram tudo.
- **Extinção precoce**: a infecção sumiu antes de o total de casos (iniciais +
  novos) atingir 5% de N. O limiar separa surtos menores de epidemias (que, para
  R₀ ≳ 1,3, atingem uma fração bem maior; ver o tamanho final na seção 4.1) e é
  comparado com q^I₀ (seção 4.5).
- **Réplicas**: n rodadas com seeds derivadas da seed base; média pontual e faixa
  de 95% pelos percentis 2,5 e 97,5 com interpolação linear (tipo 7 de Hyndman &
  Fan, 1996). Os indicadores mostram a média e o IC 95% da média (±t·dp/√n,
  com t de Student e n − 1 graus de liberdade). O dia do pico só conta as réplicas com epidemia, isto é, sem
  extinção precoce. **Limite do intervalo:** quando a extinção é rara (3% das rodadas), metade dos conjuntos de 20
  réplicas não tem nenhuma, e o intervalo de 95% da diferença de casos cobre o valor certo só em 58% das vezes; com
  100 réplicas, em 92% (revisão independente, documento 24).

### 6.5 ABM × EDO: comportamentos sem correspondência direta na EDO

Exigência da especificação (§15.4). Efeito esperado de cada um:

1. **Agrupamento espacial** (passeio aleatório com velocidade baixa): um infeccioso
   encontra sempre os mesmos vizinhos e esgota os suscetíveis próximos. O ABM fica
   **mais lento e menor** que a EDO. Com v = 1 tile/dia, a média dos picos cai 35% e o
   pico da curva média, 46%. O R₀ emergente quase não muda (2,41, contra 2,44 em
   mistura homogênea e 2,65 esperados pela EDO, §4.6; EP ≈ 0,12): o espaço atua
   sobretudo nas gerações seguintes.
2. **Estocasticidade e N finito**: cada rodada difere. O momento da epidemia varia
   entre réplicas (desvio-padrão de 7,9 dias no SEIR padrão), e a **curva média
   é mais baixa e larga** que cada epidemia: no SEIR, a média dos picos fica a +5%
   da EDO, mas o pico da curva média fica 8% abaixo. Por isso a interface mostra
   os dois, ao lado do que um modelo estocástico sem espaço daria (§6.6).
3. **Extinção precoce**: rodadas que terminam no início puxam a média para baixo;
   a EDO nunca se extingue.
4. **Bordas do mapa**: agentes perto das bordas têm menos vizinhos (heterogeneidade
   de contatos); a calibração usa a média c̄, então o efeito médio é corrigido, mas
   não a heterogeneidade.
5. **Discretização no tempo**: a infecção ocorre em meios passos centrados nas medidas de
   pressão (§6.1), com erro O(Δt²); os relógios são contínuos. Contra a referência exata
   da §6.6, com c̄ exato, 2000 réplicas e taxas de 3 e 5 vezes o padrão (SIR, k_I = 3), a
   média dos picos do ABM fica a −0,05% e −0,10% (EP 0,14%); no limite dos controles (β = 2, γ = 1), a +0,3% (EP 0,5%), com Δt de 0,1
   e de 0,5 dia. O custo cresce com o número de subpassos: β = 2 exige 4 por passo.
6. **Contagens inteiras**: proporções como V(0) = ε·p₀·(N − I₀) são arredondadas.
7. **Núcleo triangular**: muda quem transmite para quem, mas a calibração
   compensa a média.

Configuração dos números dos itens 1 e 2: parâmetros padrão, r = 2, núcleo degrau,
turn_sd = 2, calibrado, 100 réplicas no SIR e 200 no SEIR (mistura homogênea), medidos
com `docs/revisao/harness_espacial.gd`.

**Ruído da calibração.** c̄ é medido por amostragem (30 passos × 250 agentes): sem viés,
mas com desvio-padrão de 0,4% em mistura homogênea e 0,8% em passeio aleatório, que passa
para β e, em proporção parecida, para o pico.

Validação (testes 6 e 7, `tests/test_abm_validation.gd`): com mistura homogênea e modo
calibrado, o pico da curva média de 400 réplicas do SIR padrão fica a menos de 10% da
EDO; a extinção precoce observada com R₀ = 2 é 0,507 (I₀ = 1) e 0,257 (I₀ = 2), contra
0,5 e 0,25 teóricos.

### 6.6 Referência estocástica sem espaço

Implementação: `core/abm/mean_field_reference.gd`. Um ABM correto em mistura homogênea
não reproduz a EDO, e sim a versão estocástica dela: com os padrões (I₀ = 5), o pico da
curva média fica ~7% abaixo da EDO e a média dos picos, ~3% acima. Para separar essa
parte do efeito do espaço, 200 rodadas desse modelo acompanham as réplicas, simuladas
evento a evento pelo método direto (Gillespie, 1977), com os mesmos fluxos da EDO:

- cada fluxo é um evento com taxa a_e = r·X_origem (ou r·X_origem·Σκ·X_h/N_h, nos
  contatos), e cada subestágio Erlang é um estado;
- o próximo evento ocorre após um tempo exponencial de taxa Σa_e, e é o evento e com
  probabilidade a_e/Σa_e;
- o pico é lido na mesma grade Δt do ABM. A rodada termina quando não há infectados.

É exato, sem passo de tempo. A versão anterior, uma cadeia binomial com P = taxa·h,
superestimava o pico em 0,4 a 0,6% nas taxas padrão e em até 1,7% com taxas altas.

Não vale no modo livre (β diferente) nem com superespalhadores (indivíduos desiguais), e
nesses casos não é exibida. Lê as mesmas taxas da EDO e do ABM: não detecta um erro nas
próprias taxas.

**ABM contra a referência** (SIR padrão, c̄ exato, 1800 réplicas × 6000 rodadas):

| | ABM | Referência |
|---|---|---|
| Média dos picos | 309,6 ± 0,8 | 309,9 ± 0,4 |
| Tempo médio do pico (dias) | 31,17 ± 0,12 | 31,22 ± 0,06 |
| Pico da curva média, lotes de 100 | 279,2 ± 1,3 | 280,4 ± 0,5 |

O pico da curva média de 100 rodadas tem desvio-padrão de ~4,5. Como o valor esperado já
está 7% abaixo da EDO, até o modelo exato sai da janela de ±10% em 3,5% das seeds; por isso
o teste 6 usa 400 réplicas. `test_mean_field_reference.gd` compara o ABM com a referência
no SIR, no SEIR com Erlang, com duas espécies e com taxas de 3 a 5 vezes o padrão, com
tolerância de 0,5% (ruído de c̄) + 2 erros-padrão, e acusa um erro de calibração de 5%.

**Tamanho final exato num grupo fechado** (`test_abm_substeps.gd`). Com todos ao alcance de
todos, o número de infectados tem distribuição exata: na cadeia de eventos, o próximo é uma
infecção com probabilidade R₀·s/(R₀·s + n). Em 4000 rodadas por caso, o ABM é compatível com
ela (χ² = 4,0 e 2,5 com n = 5 e R₀ = 1,5 e 3, crítico 18,5; χ² = 6,5 com n = 10 e R₀ = 3,
crítico 27,9; p = 0,001). O teste não depende da calibração e acusa um erro de 25% nos
contatos. Proposto pela revisão independente (`docs/revisao/06-treplica.md`, §5).

### 6.7 Morte pela doença nos agentes

Implementação: `AbmRules.thinning`, `AbmSim._keep_dead_still`. Quem morre da doença fica parado onde morreu, não transmite, não usa máscara e não é
abatido.

A calibração da §6.2 fixa b = r/c̄ com a população inicial. Quando há mortes, os contatos de cada agente caem com os vivos, mas a EDO por
frequência divide por N(t) e os mantém. Por isso, no modo calibrado, a infectividade de cada fonte da espécie h é multiplicada por

  (vivos + mortos pela doença)_h / vivos_h.

Por densidade e no modo livre não há correção: ali, menos vivos são mesmo menos contatos. Os abatidos ficam fora da conta, porque o abate já reduz os
contatos dos agentes por escolha de projeto. A referência da §6.6 recebe a mesma correção. Sem mortes o fator é 1.

Tamanho do erro sem a correção (β = 0,6, γ = 0,05, α = 0,15, I₀ = 20, mistura homogênea): sobravam 57 suscetíveis, e a EDO prevê 4. Com ela, 4,0 nos
dois, com 748 e 747 mortos (100 réplicas).

**Com um mapa ou pouco movimento**, o fator corrige o número médio de contatos da espécie, e não o de cada vizinhança: onde morre mais gente, sobram
menos contatos do que a média. Também vale o inverso: numa casa onde ninguém morreu, os contatos não mudaram, mas o fator aumenta o peso deles (4 vezes,
com 75% de mortos). O efeito do espaço continua: com β = 0,6, γ = 0,05, α = 0,15 e I₀ = 20, em que a EDO prevê 4 suscetíveis no fim, sobraram 5,2 no
passeio aleatório padrão, 16,1 no passeio lento (velocidade 1) e 6,5 na Vila com rotina (30 réplicas, medidas pelo revisor).

**Simplificações.** Um viajante que "substituiria" um morto não vira caso, na EDO e nos agentes. E os animais de rebanho ainda seguem também os vizinhos
mortos.

---

## 7. Várias espécies (multi-hospedeiro, WAIFW)

Implementação: `core/model/population.gd`, `core/model/compiled_model.gd`,
`core/metrics/r0_ngm.gd`. Dados: `data/populacoes/*.json`.

### 7.1 Equações

A mesma doença (o mesmo modelo) circula em G espécies. Cada espécie g tem o seu
bloco de compartimentos e os seus parâmetros (N_g, I₀_g, γ_g, μ_g...); só a
transmissão as acopla, pela matriz WAIFW ("who acquires infection from whom";
Anderson & May, 1991; Keeling & Rohani, 2008, cap. 3):

  λ_g = Σ_h β_gh · Σ_c κ_c·X_{h,c} / N_h     (frequência)
  λ_g = Σ_h β_gh · Σ_c κ_c·X_{h,c}           (densidade)

β_gh é a taxa de transmissão da espécie h (fonte, coluna) para a espécie g (quem se
infecta, linha). Cada transição por contato do modelo é avaliada com o parâmetro de
transmissão igual a β_gh: S_g → I_g ocorre a β_gh·S_g·ΣκX_h/N_h para cada h; na
vacina *leaky*, V_g → I_g a (1 − ε)·β_gh·V_g·ΣκX_h/N_h (as expressões são lineares
em β). Nascimentos μ_g·N_g entram na própria espécie. Com uma espécie (G = 1,
β_11 = β), as equações são exatamente as das seções 1–2.

Na conversão frequência ↔ densidade, cada coluna é dividida (ou multiplicada) por
N_h, o que preserva as forças de infecção no início.

### 7.2 R₀ e R₀ dentro de cada espécie

A matriz de próxima geração (seção 3) se generaliza sem mudanças de método:
F[i][j] = Σ r·x_origem·κ_j/N_h para j da espécie-fonte h. Como V não acopla
espécies, K = F·V⁻¹ tem blocos K_gh, e

- R₀ = ρ(K);
- R₀ dentro da espécie g = ρ(K_gg): o R₀ que a espécie teria sozinha.

Para o SIR com duas espécies (frequência), K_gh = β_gh·N_g/(N_h·γ_h) e
R₀ = (K₁₁ + K₂₂)/2 + √[((K₁₁ − K₂₂)/2)² + K₁₂K₂₁] (teste
`test_multispecies_ode.gd`). Leitura didática (Haydon et al., 2002):

- ρ(K_gg) > 1: a espécie mantém a doença sozinha (reservatório);
- ρ(K_gg) = 0: hospedeiro terminal (ex.: humanos na raiva; coluna da WAIFW nula);
- R₀ > maior ρ(K_gg) quando as espécies se reinfectam mutuamente (K₁₂K₂₁ > 0):
  juntas, podem sustentar uma doença que nenhuma sustenta sozinha.

Fórmulas válidas só com uma espécie (R₀ analítico, tamanho final, limiar de
imunidade de rebanho 1 − 1/R₀, cobertura crítica, extinção precoce) aparecem como
"só com uma espécie". O equilíbrio numérico (§4.4) troca uma equação por espécie pela
restrição Σ X_g = N_g.

### 7.3 ABM com várias espécies

Implementação: `core/abm/abm_rules.gd`, `abm_sim.gd`, `abm_calibration.gd`.

- Pressão por espécie-fonte: p_{i,h} = Σ_{j∈h} κ_j·ν_j·w(d_ij); risco do agente i
  da espécie g: λ_i = Σ_h Σ_t b_{t,gh}·p_{i,h}. A saída, a espécie-fonte e o
  infectante são sorteados em proporção às contribuições.
- Calibração: c̄_gh = E[Σ_{j∈h} w(d_ij)] para agentes focais i da espécie g. Pela
  mesma derivação da §6.2, b_{gh} = r_gh·C_h/c̄_gh (C_h = 1 por frequência, N_h por
  densidade) dá E[λ_i] = λ_g da EDO. Em mistura homogênea,
  c̄_gh = (N_h − δ_gh)·P(d ≤ r), com P da fórmula do retângulo (§6.2).
- Modo livre: b_{gh} = β_c·(β_gh/β_max): p vale para o par mais transmissível e o
  formato da WAIFW é mantido. β equivalente: β_c·(β_gh/β_max)·c̄_gh/C_h.
- Mortes reciclam o agente na mesma espécie: N_g fica exato.

Validação (`test_abm_validation_species.gd`): duas espécies em mistura homogênea,
100 réplicas — pico da curva média de I a −2,7% (espécie 1) e −3,2% (espécie 2) da
EDO, tempo do pico a +2% e +3%.

---

## 8. Comportamentos individuais (perfis)

Implementação: `core/abm/abm_profile.gd`, `core/abm/behaviors/`. Cada espécie tem
um perfil: movimento (`MovementBehavior`) e infecciosidade (`ContactModifier`).

### 8.1 Voos de Lévy

`LevyFlight`: o agente segue em linha reta, à velocidade v, por um comprimento
L ~ Pareto(ℓ_min, α), com densidade ∝ L^(−α) para L ≥ ℓ_min = 0,5 tile:

  L = ℓ_min · U^(−1/(α − 1)),   U ~ Uniforme(0, 1]

(amostragem pela inversa da distribuição acumulada), limitado a 2·max(W, H).
Terminado o voo, sorteia direção uniforme e novo L; reflete nas bordas. Para
1 < α ≤ 2 a média de L diverge sem o limite: há voos muito longos, e o deslocamento
quadrático médio cresce mais rápido que linearmente (superdifusão). Voos com cauda
em lei de potência foram propostos para animais em busca de alimento, com α ≈ 2
ótimo para alvos esparsos (Viswanathan et al., 1999). Efeito esperado no ABM: os voos levam a infecção a regiões distantes,
desfazem o agrupamento espacial e aproximam o ABM da mistura homogênea (e da EDO).
Sem equivalente na EDO, que já supõe mistura perfeita.

### 8.2 Superespalhadores (heterogeneidade individual)

`GammaInfectiousness`: cada indivíduo sorteia ao nascer ν ~ Gama(k, 1/k) (média 1,
variância 1/k; amostragem de Marsaglia & Tsang, 2000), que multiplica a sua
infecciosidade como fonte. A média dos casos secundários continua R₀ e a EDO
(campo médio) não muda; mudam a variância e a extinção precoce.

O número reprodutivo individual é ν_i·R₀·X_i, com X_i = duração infecciosa relativa
~ Gama(m, 1/m) (período Erlang com m estágios; m = 1 exponencial). Dado ν e X, os
casos secundários Z são Poisson (S ≈ N). Então (derivação própria):

  E[Z] = R₀
  Var(Z) = R₀ + R₀²·[(1 + 1/m)(1 + 1/k) − 1]
  q = E_Y[(1 + R₀·Y·(1 − q)/m)^(−m)],   Y ~ Gama(k, 1/k)

A esperança em Y é calculada por quadratura de Simpson sobre a densidade da Gama
(em u = y^k quando k < 1, onde a densidade é limitada), e a menor raiz por Newton a
partir de q = 0 (G(q) − q é convexa). Casos-limite:

- m → ∞ (duração fixa): Var = R₀ + R₀²/k e q = (1 + R₀(1 − q)/k)^(−k): a binomial
  negativa de Lloyd-Smith et al. (2005);
- k → ∞ (sem heterogeneidade): q = (1 + R₀(1 − q)/m)^(−m) (§4.5); m = 1 dá 1/R₀.

Validação (`test_abm_validation_species.gd`, `test_offspring.gd`): com k = 0,5,
R₀ = 2 e m = 1, a variância observada dos casos secundários de 2000 casos-índice foi
25,2 (teoria 22,0) e a extinção precoce em 300 réplicas foi 0,770 (teoria 0,768;
sem heterogeneidade, 0,5).

### 8.3 ABM × EDO: comportamentos novos sem correspondência na EDO

Continuação da lista da §6.5:

8. **Superespalhadores**: mais extinções precoces. O ritmo das epidemias que escapam
   depende de I₀. Com I₀ = 1 elas tendem a começar mais rápido que a EDO ("mais raras,
   porém mais explosivas"; Lloyd-Smith et al., 2005), porque a média R₀ inclui as
   cadeias extintas. Com I₀ = 5 e k = 0,5, sobrevivem menos cadeias e o pico típico
   atrasa (34 dias, contra 30 na EDO), com a mesma altura. A média de todas as
   réplicas, extintas incluídas, fica abaixo da EDO.
9. **Voos de Lévy**: reduzem o efeito 1 (agrupamento espacial); o ABM fica mais
   perto da EDO que com passeio aleatório de mesma velocidade.
10. **Espécies com mobilidade diferente**: o agrupamento espacial pode afetar uma
    espécie mais que a outra (ex.: rebanho lento e humanos móveis); a calibração
    corrige a média de cada par, não o agrupamento.

---

## 9. Lugares e rotinas

Implementação: `core/abm/world_map.gd`, `core/abm/contact_basis.gd`,
`core/abm/behaviors/place_behavior.gd`, `confined_walk.gd` e `daily_routine.gd`. Dados:
`data/mapas/*.json`. São escolhas de modelagem, sem equivalente na EDO.

### 9.1 Movimento

- **Dentro de um lugar:** passeio aleatório com reflexão exata nas paredes. A distribuição
  estacionária é uniforme. Entre lugares, a pessoa aparece num ponto ao acaso do destino.
  Paredes não bloqueiam contatos: só a distância conta.
- **Confinado:** cada animal fica na sua baia.
- **Rotina diária:** a cada dia, a pessoa sorteia a hora de sair, H₁ ~ Normal(h₁, s), e de voltar,
  H₂ ~ Normal(h₂, s). Entre elas, está no trabalho ou na escola; com probabilidade d, num lugar
  qualquer do mapa. Depois, com probabilidade m, passa 2 h no mercado. Em t, está onde o plano diz.
- **Passo de 2,4 h:** sem ruído, a fração de tempo no trabalho é a da grade (0,4, e não 9/24). Com
  s ≥ 1 h, o ruído corrige a média: o teste exige erro < 2%. O passo do ABM não passa de 0,1 dia.
- Quem morre é reposto na mesma casa e no mesmo trabalho (ou baia, território ou refúgio).
- **Rebanho** (`herd.gd`, *boids*; Reynolds, 1987): a direção de cada animal é a da soma da sua
  direção atual, da coesão (rumo ao centro dos vizinhos), do alinhamento e da separação, mais o
  ruído do passeio aleatório. A velocidade é constante. A coesão diminui com o número n de vizinhos,
  por 1 − n/14, e cessa em 14: sem esse limite (escolha nossa), os grupos se fundem sem parar e os
  contatos não chegam a um regime (`company` no perfil). Cada animal olha os vizinhos a cada dois passos. O rebanho se
  forma por 15 dias antes de t = 0.
- **Território** (`territory.gd`): processo de Ornstein–Uhlenbeck em torno de um centro próprio, com a
  solução exata a cada passo, x' = c + (x − c)e^(−θΔt) + σ√(1 − e^(−2θΔt))·ξ, e θ = v/σ. Em regime, cada
  coordenada é Normal(c, σ) (Uhlenbeck & Ornstein, 1930). As saídas começam com taxa u, têm duração
  exponencial de média τ e levam a um ponto qualquer do mundo.
- **Fauna noturna** (`nocturnal.gd`): das 5 h às 19 h, no refúgio; à noite, o mesmo processo em torno
  do centro do refúgio, com desvio-padrão igual ao alcance noturno. t = 0 é meia-noite.

### 9.2 Calibração

c̄_gh(mapa) é a média de 8 rodadas independentes, de 8 dias inteiros cada, com todos os agentes. Cada par (g, h) segue uma regra:

| Regra | Pares "contatos do mapa" | Pares "campo aberto" |
|---|---|---|
| Mesmos contatos médios | todos | nenhum |
| Misto (padrão com várias espécies) | g = h | g ≠ h |
| Mesma transmissão por contato | nenhum | todos |

- Contatos do mapa: b = β·C/c̄(mapa). O β digitado vale no mapa.
- Campo aberto: b = β·C/c̄(ref), com c̄(ref) = (N_h − δ_gh)·P(d ≤ r) da fórmula do retângulo
  (§6.2), sempre no mundo e no raio padrão (32 × 18, r = 2). No mapa, isso equivale a
  **β_eq = β·c̄(mapa)/c̄(ref)**.

β_eq substitui β na EDO, no R₀, no equilíbrio e na referência estocástica, e o ABM é calibrado como
antes, pois β_eq·C/c̄(mapa) = β·C/c̄(ref). Em campo aberto, o tamanho dos lugares e o raio mudam o R₀,
mesmo com transmissão por frequência. No núcleo triangular,
E[(1 − d/r)⁺] = (1/r)∫₀ʳ P(d ≤ s) ds (derivação própria).

**Saturação.** Se um contato infecta com probabilidade P em meio subpasso, a força entregue é
P/(−ln(1 − P)) da pedida: 90% com P = 0,2. A interface avisa acima disso.

### 9.3 Desigualdade e repetição de contatos

CV² é a variância dos contatos médios por indivíduo (com a própria espécie) sobre a média ao
quadrado. É medido pela covariância entre dois blocos de 4 dias, que exclui o ruído de amostragem.
Com contatos formados ao acaso, R₀ cresce por 1 + CV² (Anderson & May, 1991; Keeling & Rohani,
2008, p. 66). Esse fator **não é um limite**. Dois desvios têm sentidos opostos: a repetição dos
mesmos contatos esgota os vizinhos e reduz a transmissão; a assortatividade (quem tem muitos contatos
encontra quem também tem muitos, como num lugar cheio) aumenta o R₀ (idem, p. 67). Para a matriz W
de contatos médios entre indivíduos, simétrica e com somas d_i, vale sempre

  c̄·√(1 + CV²) ≤ λ_max(W) ≤ máx_i d_i

(quociente de Rayleigh de W² no vetor uniforme e teorema de Perron–Frobenius). Páginas e cotas:
revisão independente, `docs/revisao/09-parecer-fase-3b.md`, §5. Nos mapas atuais, CV² < 0,1.

### 9.4 ABM × EDO: comportamentos novos sem correspondência na EDO

11. **Contatos repetidos.** Efeito pequeno se os grupos se ligam: na vila, a média dos picos fica 5%
    abaixo da EDO (no campo aberto, 2% acima), porque o trabalho mistura as casas.
12. **Compartimentação.** Na granja, a infecção só passa entre baias vizinhas: o pico cai 90% com o
    mesmo β e os mesmos contatos médios. Com r = 1,5, que alcança mais longe, cai 61%.
13. **Separação entre espécies.** Na fazenda, a transmissão entre bovinos e pessoas fica em 3% da
    digitada.
14. **Hora do dia.** O contato varia ao longo do dia; a calibração usa a média diária.

Valores com os parâmetros padrão e 100 réplicas. Verificação: 819 baias isoladas de 5 animais
seguem a distribuição exata do tamanho final (χ² = 0,9, crítico 18,5); a incidência no primeiro dia é
a da EDO equivalente nas regras "mesmos contatos" e "mesma transmissão por contato"; a fração das
infecções em cada lugar segue tempo × contatos (0,752 contra 0,746); metade do Δt não muda o pico,
e muda a fração em casa em 0,3 ponto percentual. A causa provável é a grade de 2,4 h: ela erra em 0,1% a
fração de tempo de cada um, mas em −0,5% (trabalho), +0,2% (casa) e −18% (mercado) a chance de dois
estarem juntos, que muda mais depressa com a hora. No modo misto, com fauna e bovinos, a incidência do primeiro dia também é a da EDO, dentro
do erro, nos dois pares (`test_abm_animals.gd`).

15. **Rebanho.** Com os mesmos contatos médios, quase não muda a epidemia (pico a −12% da EDO, com ou
    sem coesão). O que ele muda é a **quantidade** de contatos, que quase dobra. Isso depende do
    limite de companhia: com 7 vizinhos, o pico fica a −13%; com 28, grupos densos e separados o
    levam a −27%.
16. **Território.** Sem saídas, a infecção fica entre vizinhos: o pico cai 55%. Com uma saída por dia,
    cai 3%.
17. **Fauna noturna.** O transbordamento só ocorre à noite. A EDO usa a média do dia e não vê a hora.
    O pico nos bovinos depende de quando ocorre o primeiro transbordamento, e a curva média fica bem
    abaixo da EDO, que o supõe contínuo.

**Ruído de c̄** (desvio-padrão entre seeds): 0,1 a 0,9% em geral e 7% no par raro fauna–bovinos. Nos
pares em campo aberto, ele só afeta o β_eq mostrado e a EDO: no ABM, b = β·C/c̄(ref) não depende da
medida.

---

## 10. Medidas, comportamento e eventos

Implementação: `core/model/intervention.gd`, `timeline.gd`, `model_modifiers.gd` e
`core/abm/abm_control.gd`. Cada medida vale de t = dia da decisão + atraso até o fim da duração. A EDO é
integrada por trechos em que as medidas não mudam; um passo que contém uma mudança é dividido nela. A
referência estocástica usa os mesmos trechos (o processo não tem memória, então o sorteio recomeça em cada
mudança). As correspondências abaixo são derivações próprias.

| Medida | EDO e referência | ABM |
|---|---|---|
| Vacinação | S → V a D·ρ indivíduos/dia (ρ = ε na tudo-ou-nada, 1 na *leaky*), até acabar o estoque | D doses/dia a suscetíveis sorteados |
| Máscara | Cada espécie se divide em quem usa (fração a) e quem não usa; quem usa tem infecciosidade e suscetibilidade × (1 − e) | Quem adere (probabilidade a) tem infecciosidade e suscetibilidade × (1 − e) |
| Isolamento | Cada estágio infeccioso se divide em "circulando" e "isolado" (taxa δ), este com infectividade × (1 − e) | Detecção à taxa δ |
| Fechamento | β_eq × c̄(fechado)/c̄(aberto), com c̄ medido no mapa | Quem iria ao lugar fica em casa |
| Abate | Não representado: a EDO mostra a epidemia sem medidas (§10.2) | O grupo do caso detectado é retirado |

- **Isolamento com e = 1:** R = β/(γ + δ).
- **Vacinação:** as doses vão só para suscetíveis, isto é, supõe-se triagem. No SIRV *leaky* (ε = 0,9; 30
  doses/dia; estoque de 500), sem triagem o programa evitaria 52% dos casos em vez de 55%, se começasse no dia
  0, e 12% em vez de 25%, no dia 25 (cálculo da revisão independente, `docs/revisao/12-parecer-fase-3c.md`, §3).
- **Quem cada ação atinge** (`Intervention.resolve`): o abate, só espécies `cullable`; máscara, medo,
  autoisolamento e aglomeração, só espécies `people` (`data/populacoes/*.json`). Com *Uma espécie*, os indivíduos
  são genéricos e aceitam todas, com duas exceções na interface: quem tem rotina de casa e trabalho é pessoa (sem
  abate), e quem vive em baia, rebanho, território ou refúgio é animal (sem as ações de pessoas).
- O R₀, o tamanho final teórico, o equilíbrio e a extinção exibidos são os da epidemia **sem** medidas. Rₜ,
  pico e casos são os observados.

### 10.1 Máscara com adesão parcial

A mesma pessoa se infecta menos **e** transmite menos. Quem não usa se infecta mais, logo a maioria dos
infectados é de quem mais transmite. Com f = 1 − e para quem usa e f = 1 para quem não usa, a matriz de próxima
geração é K_ij = R₀·p_i·f_i·f_j, de posto 1, e

    R = R₀·E[f²] = R₀·(1 − 2ea + ae²)

O fator médio, R₀·(1 − ea)², subestima R em R₀·e²·a(1 − a). A diferença só some com a = 0, a = 1 ou e = 0. Com
R₀ = 3, a = 0,5 e e = 1, R é 1,50, e não 0,75. Por isso a EDO e a referência acompanham os dois grupos (com m
máscaras parciais independentes, 2^m grupos). Derivação da revisão independente (A14), conferida em
`tests/test_timeline.gd`.

### 10.2 Abate

O abate retira **o grupo** de um caso, e a EDO não sabe quem mora com quem. Uma aproximação com o tamanho médio
do grupo dava percentuais parecidos por coincidência: na granja, abatia 792 animais, contra 67 no ABM (revisão
independente, A17). Por isso, com abate na linha do tempo, a EDO e o Rₜ exibidos são os da epidemia sem nenhuma
medida, a referência não aparece, e o efeito é medido só no ABM. Só espécies marcadas com `cullable` em
`data/populacoes/*.json` podem ser abatidas.

### 10.3 Efeito das medidas

A comparação retira só medidas e comportamentos. Os **eventos** (viajantes, aglomeração, trânsito) ficam nos dois
lados, porque a pergunta é o que a medida evita, e não o que aconteceria sem o evento (revisão independente, A24).
O efeito dos eventos aparece à parte: casos e pico com eventos menos os sem eventos, numa epidemia sem nenhuma
medida, em números absolutos, porque sem eventos pode não haver caso nenhum. Como essa comparação não tem medidas, a EDO a
mostra mesmo quando há abate.

Cada réplica do ABM roda com e sem as medidas, com a mesma seed. As duas são idênticas até a primeira medida. A
fração de casos evitados é a razão das médias, r = Σ(evitados)/Σ(casos sem medidas), com IC 95% pelo método
delta: o erro-padrão de r é o da média de (evitados_i − r·casos_i)/média dos casos, que conta a covariância entre
as duas quantidades. O mesmo vale para a redução do pico.

**ABM × EDO** (60 réplicas; `docs/revisao/harness_medidas.gd`):

| Situação | Casos evitados na EDO | No ABM |
|---|---|---|
| Máscara (dia 12) e isolamento (dia 15) | 80% | 78% (75 a 80) |
| As mesmas, 15 dias depois | 26% | 28% (24 a 31) |
| Trabalho fechado do dia 15 em diante, vila | 16% | 45% (43 a 47) |
| Abate do grupo, granja | — | 71% (67 a 75) |

18. **Medida tardia:** as epidemias do ABM estão em momentos diferentes no dia da medida, e as atrasadas
    ainda ganham com ela. O efeito é pequeno: 31% num Gillespie sem espaço, contra 26% na EDO.
19. **Fechamento:** com o trabalho fechado, os contatos que restam se repetem em casa e se esgotam. A EDO só
    vê a queda no número de contatos.

### 10.4 Cansaço (máscara)

Quem usa desiste à taxa 1/τ, então a adesão é a(t) = a₀·e^(−t/τ). Na EDO, cada compartimento passa da camada
que usa para a que não usa, à taxa 1/τ. No ABM, cada pessoa desiste com probabilidade 1 − e^(−Δt/τ) por passo.
Derivação própria.

### 10.5 Medo da doença

Os contatos de quem se infecta são multiplicados por

    φ(t) = 1 − m·P/(P + h),   P = I/N em t − L

com m a redução máxima, h a prevalência que produz metade dela e L o atraso. A saturação com a prevalência segue
a ideia de Capasso & Serio (1978); a forma exata e o atraso são escolhas deste projeto. Só a exposição de quem
se infecta cai: a infecciosidade não muda. Antes do início, P = 0.

- **Por que φ, e não φ².** A definição é "contatos por pessoa × φ". Se todos reduzem a atividade a φ e os contatos
  se repartem entre os que circulam, as chances de encontro são φ·φ/φ = φ. O φ² corresponde a pessoas que deixam
  de ir a um espaço que continua do mesmo tamanho (revisão independente).
- **Várias espécies.** Contato é recíproco, mas aqui só cai a exposição de quem tem medo: com medo nas pessoas, os
  contatos bovino → pessoa caem, e os pessoa → bovino, não.
- **Rₜ** inclui φ. O R₀ exibido, não.
- **EDO:** a prevalência passada é interpolada na grade de tempo. L deve ser zero ou ao menos Δt.
- **Referência:** φ é atualizado uma vez por passo Δt, com a prevalência da própria rodada. Com medo, portanto,
  ela deixa de ser um Gillespie exato. O erro é desprezível: pico médio de 103,49 ± 0,08 com φ fixo por 0,1 dia e
  103,36 ± 0,08 com φ contínuo (revisão independente, 20 000 rodadas).
- **Ondas:** com atraso, as pessoas relaxam depois que a prevalência já caiu. No SIR padrão com m = 0,9, h = 0,01
  e L = 14 dias, a EDO tem picos nos dias 21 (94 infectados) e 100 (13). Sem atraso, há um só.

### 10.6 Aglomeração

Uma fração a da espécie tem, durante o evento, M vezes os contatos normais **entre os participantes**. A
densidade de participantes é aN, logo o par participante–participante tem β·M/a em vez de β:

    λ_participante = β·I/N + β·(M/a − 1)·I_p/N

com I_p os infecciosos que participam. Com a = 1, R = M·R₀. Os contatos com quem não participa não mudam.
Isso vale em campo aberto. Num mapa, quem vai ao evento deixa de encontrar quem ficou em casa, e o ABM se afasta um
pouco da fórmula.

Só acontece uma aglomeração por vez, em toda a população: a que começaria durante outra é descartada, na EDO e no
ABM, com um aviso (revisão independente, A23).

No ABM, os participantes se misturam num quadrado, e cada um volta para onde estaria quando o evento acaba. O lado
do quadrado é o que dá M·c̄ contatos, a partir da densidade exata da distância entre dois pontos ao acaso num
quadrado (*square line picking*; conferimos a integral, 1, e a média, 0,5214). O máximo é todos ao alcance de
todos: a EDO usa M ≤ aN/c̄.

### 10.7 Viajantes

Chegadas de Poisson à taxa ρ. Cada viajante toma o lugar de um indivíduo sorteado na população toda, e só vira
caso se ele era suscetível: na EDO e na referência, S → infectado à taxa ρ·S/N, sem infectante local. Equivale a uma
força de infecção externa constante, ρ/N (Keeling & Rohani, 2008, p. 209–212, conforme a revisão independente).
Viajantes contam como casos, mas não mudam a matriz de próxima geração, nem o R₀.

**Vacina *leaky*.** A força externa também age sobre os vacinados, com o risco deles: V → infectado à taxa
(1 − ε)·ρ·V/N. No ABM, o vacinado sorteado vira caso com probabilidade 1 − ε. Sem isso, com cobertura total a
infecção nunca entraria, mesmo com R efetivo acima de 1: com p₀ = 1 e ε = 0,5 (R = 1,5), 0 casos em vez de 626
(revisão independente, A25). Na tudo-ou-nada, quem está em V é imune, e nada muda.

Sem transmissão local (β = 0), cada pessoa é sorteada ao menos uma vez com probabilidade p = 1 − e^(−ρt/N), e os
casos são binomiais (N, p), quase uma Poisson de média ρ·t enquanto ρt ≪ N.

Até o commit `b13de6b`, cada chegada infectava um suscetível com certeza. No SIR padrão com 0,5 viajante por dia,
isso levava a epidemia a 995 casos em 200 dias, todos os suscetíveis; o correto é 942, contra 936 sem viajantes (A20).

### 10.8 Autoisolamento

Uma fração a dos casos se isola à taxa δ. Sem rotina, é o isolamento da tabela só para quem adere:

    R = R₀·[1 − a·e·δ/(γ + δ)]

Num mapa com rotina, o doente fica em casa, e a eficácia não é digitada: e = 1 − c̄(em casa)/c̄(demais), medido no
mapa (`AbmCalibration.stay_home_ratio`). Na vila, quem fica em casa tem 0,32 dos contatos dos demais.

### 10.9 Trânsito e barreira

- **Trânsito:** cada animal muda de baia à taxa θ, trocando de lugar com outro sorteado. A ocupação das baias não
  varia, logo o número médio de contatos não muda, e a EDO não vê efeito nenhum. (Com mudança para uma baia ao
  acaso, a ocupação passaria a variar, e os contatos médios subiriam 6%: A21.)
- **Barreira de eficácia e:** multiplica por 1 − e as chegadas de viajantes, o trânsito, as saídas do território e
  os desvios de rotina. Quando muda os contatos do mapa, o β_eq é medido de novo.

**ABM × referência × EDO**, em mistura homogênea (I₀ = 20; 160 réplicas do ABM e 1000 da referência; altura média
dos picos; `tests/test_behavior_events.gd`):

| Situação | ABM | Referência | Erro-padrão da diferença | EDO |
|---|---|---|---|---|
| Cansaço | 234,0 | 235,3 | 2,0 | 223,1 |
| Autoisolamento | 156,4 | 159,9 | 2,2 | 147,0 |
| Medo sem atraso | 101,8 | 103,4 | 0,9 | 91,4 |
| Medo com atraso | 162,6 | 159,0 | 2,3 | 152,9 |
| Viajantes e barreira | 336,5 | 335,6 | 1,9 | 326,7 |
| Aglomeração | 386,0 | 382,9 | 2,2 | 376,5 |

A média dos picos fica acima da EDO porque cada rodada tem o pico em outro dia e escolhe o seu máximo.

20. **Autoisolamento em casa:** na vila, com adesão 0,8, ele evita 75% dos casos no ABM, contra 29% na EDO. A
    redução dos contatos está certa: com transmissão muito fraca, os casos caem como o previsto. A diferença
    aparece com transmissão forte, quando o doente em casa só alcança os mesmos poucos moradores, que se esgotam.
    A revisão independente isolou esse mecanismo em casas de 5 pessoas, com o isolado mantendo 0,32 dos contatos:
    sorteados na população toda, evitam-se 33% dos casos; sempre com os mesmos 4 moradores, 72%.
21. **Trânsito entre baias:** sem ele, a infecção fica nas baias iniciais. Com 0,05 troca por animal por dia, o
    pico médio na granja vai a 202 infectados, 7 vezes o de sem trânsito (30); a EDO não muda.

### 10.10 Missões: gatilho, orçamento, vacina por lugar e nota

- **Gatilho:** nas réplicas, uma decisão tomada no dia t vale w dias depois do X-ésimo caso acumulado (com os iniciais e os importados).
  X e w são os que caem no dia t na rodada do jogador. Usamos casos acumulados porque só crescem: o número de
  infecciosos passa duas vezes pelo mesmo valor. Uma réplica que nunca chega a X casos nunca aplica a medida.
  A regra só enxerga casos: quem decide porque "há dez dias não aparece ninguém" vê a decisão virar "dez dias depois
  do X-ésimo caso", mesmo que na outra epidemia os casos continuem. A EDO usa o dia t.
- **Orçamento:** a medida para quando a próxima dose, o próximo abate ou o próximo passo de fechamento passaria do limite. Não existe na EDO.
- **Vacina por lugar:** no ABM, as doses vão só para suscetíveis que estudam (ou trabalham). A EDO recebe as mesmas doses por
  dia, ao acaso: **não representa o alvo**.
- **Nota:** a proporção de réplicas que cumprem a meta, em n = 100, com o intervalo de Wilson (1927) de 95% (z = 1,96):
  centro (k + z²/2)/(n + z²) e meia-largura z·√(k(n − k)/n + z²/4)/(n + z²). Corte de 80% para passar e de 90% para a
  terceira estrela. Um plano com 75% de sucesso real passa em 15% dos sorteios (com 40 réplicas, em 30%). As seeds são
  fixas por missão: a nota não muda se o plano não muda, mas também herda o acaso dessas 100. Quem tenta cinco planos
  parecidos, todos com 75% de sucesso real, passa com algum em 40% a 55% das vezes (`docs/revisao/27-parecer-missoes.md`).
- **Na explicação pela EDO,** a missão com meta de pessoas infectadas mostra só as pessoas: todas menos suscetíveis e
  vacinadas, o que vale porque ninguém volta a ser suscetível. É uma média, e por isso quase nunca é zero.

---

## Referências

- Anderson, R. M., & May, R. M. (1991). *Infectious Diseases of Humans: Dynamics and Control*. Oxford University Press.
- Butcher, J. C. (2016). *Numerical Methods for Ordinary Differential Equations* (3ª ed.). Wiley.
- Capasso, V., & Serio, G. (1978). A generalization of the Kermack-McKendrick deterministic epidemic model. *Mathematical Biosciences*, 42(1–2), 43–61. https://doi.org/10.1016/0025-5564(78)90006-8
- Diekmann, O., Heesterbeek, H., & Britton, T. (2013). *Mathematical Tools for Understanding Infectious Disease Dynamics*. Princeton University Press.
- Diekmann, O., Heesterbeek, J. A. P., & Roberts, M. G. (2010). The construction of next-generation matrices for compartmental epidemic models. *Journal of the Royal Society Interface*, 7(47), 873–885.
- Fraser, C. (2007). Estimating individual and household reproduction numbers in an emerging epidemic. *PLoS ONE*, 2(8), e758.
- Gillespie, D. T. (1977). Exact stochastic simulation of coupled chemical reactions. *The Journal of Physical Chemistry*, 81(25), 2340–2361. https://doi.org/10.1021/j100540a008
- Halloran, M. E., Longini, I. M., & Struchiner, C. J. (2010). *Design and Analysis of Vaccine Studies*. Springer.
- Haydon, D. T., Cleaveland, S., Taylor, L. H., & Laurenson, M. K. (2002). Identifying reservoirs of infection: a conceptual and practical challenge. *Emerging Infectious Diseases*, 8(12), 1468–1473. https://doi.org/10.3201/eid0812.010317
- Hethcote, H. W. (2000). The mathematics of infectious diseases. *SIAM Review*, 42(4), 599–653.
- Hyndman, R. J., & Fan, Y. (1996). Sample quantiles in statistical packages. *The American Statistician*, 50(4), 361–365.
- Keeling, M. J., & Rohani, P. (2008). *Modeling Infectious Diseases in Humans and Animals*. Princeton University Press.
- Kermack, W. O., & McKendrick, A. G. (1927). A contribution to the mathematical theory of epidemics. *Proceedings of the Royal Society of London A*, 115(772), 700–721.
- Lloyd-Smith, J. O., Schreiber, S. J., Kopp, P. E., & Getz, W. M. (2005). Superspreading and the effect of individual variation on disease emergence. *Nature*, 438(7066), 355–359. https://doi.org/10.1038/nature04153
- Ma, J., & Earn, D. J. D. (2006). Generality of the final size formula for an epidemic of a newly invading infectious disease. *Bulletin of Mathematical Biology*, 68(3), 679–702.
- Marsaglia, G., & Tsang, W. W. (2000). A simple method for generating gamma variables. *ACM Transactions on Mathematical Software*, 26(3), 363–372. https://doi.org/10.1145/358407.358414
- Reynolds, C. W. (1987). Flocks, herds and schools: A distributed behavioral model. *ACM SIGGRAPH Computer Graphics*, 21(4), 25–34. https://doi.org/10.1145/37402.37406
- Uhlenbeck, G. E., & Ornstein, L. S. (1930). On the theory of the Brownian motion. *Physical Review*, 36(5), 823–841. https://doi.org/10.1103/PhysRev.36.823
- van den Driessche, P., & Watmough, J. (2002). Reproduction numbers and sub-threshold endemic equilibria for compartmental models of disease transmission. *Mathematical Biosciences*, 180(1–2), 29–48.
- Viswanathan, G. M., Buldyrev, S. V., Havlin, S., da Luz, M. G. E., Raposo, E. P., & Stanley, H. E. (1999). Optimizing the success of random searches. *Nature*, 401(6756), 911–914. https://doi.org/10.1038/44831
- Vynnycky, E., & White, R. G. (2010). *An Introduction to Infectious Disease Modelling*. Oxford University Press.
- Wearing, H. J., Rohani, P., & Keeling, M. J. (2005). Appropriate models for the management of infectious diseases. *PLoS Medicine*, 2(7), e174.
- Whittle, P. (1955). The outcome of a stochastic epidemic — a note on Bailey's paper. *Biometrika*, 42(1/2), 116–122.
- Wilson, E. B. (1927). Probable inference, the law of succession, and statistical inference. *Journal of the American Statistical Association*, 22(158), 209–212. https://doi.org/10.1080/01621459.1927.10502953

**Nota sobre os capítulos citados:** os números de capítulo de Keeling & Rohani
(2: modelos simples; 3: heterogeneidades do hospedeiro; 6: dinâmica estocástica;
8: controle) foram conferidos no sumário do livro pela revisão independente
(`docs/revisao/15-parecer-comportamento.md`).
