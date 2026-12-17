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

### SIRV — vacina tudo-ou-nada (`models/sirv_aon.json`)

  dS/dt = μN − βSI/N − εν S + ω_v V − μS
  dI/dt = βSI/N − (γ + μ)I
  dR/dt = γI − μR
  dV/dt = εν S − (ω_v + μ)V

Uma fração ε dos vacinados fica totalmente protegida; os demais permanecem em S
(e podem ser revacinados). Cobertura inicial p₀: V(0) = ε·p₀·(N − I₀).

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
exibidas quando todos os períodos são exponenciais (k = 1). Com k > 1, o
equilíbrio é calculado numericamente: integração por 3000 dias seguida de
Newton com Jacobiana por diferenças centrais; em modelos conservativos uma
equação é substituída pela restrição Σ X = N (a Jacobiana completa é singular).

### 4.5 Probabilidade de extinção precoce

  P(extinção) ≈ (1/R₀)^I₀   (R₀ > 1; 1 se R₀ ≤ 1)

No início da epidemia (S ≈ N), a transmissão é aproximada por um processo de
ramificação; com período infeccioso exponencial, o número de casos secundários
de cada infeccioso é geométrico com média R₀, e a probabilidade de extinção de
cada linhagem é 1/R₀ (Whittle, 1955; Keeling & Rohani, 2008, cap. 6; Diekmann,
Heesterbeek & Britton, 2013). Com período Erlang (k > 1) a distribuição de casos
secundários é menos dispersa e a fórmula superestima a extinção — por isso é
apresentada como aproximação.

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

## Referências

- Anderson, R. M., & May, R. M. (1991). *Infectious Diseases of Humans: Dynamics and Control*. Oxford University Press.
- Butcher, J. C. (2016). *Numerical Methods for Ordinary Differential Equations* (3ª ed.). Wiley.
- Diekmann, O., Heesterbeek, H., & Britton, T. (2013). *Mathematical Tools for Understanding Infectious Disease Dynamics*. Princeton University Press.
- Diekmann, O., Heesterbeek, J. A. P., & Roberts, M. G. (2010). The construction of next-generation matrices for compartmental epidemic models. *Journal of the Royal Society Interface*, 7(47), 873–885.
- Halloran, M. E., Longini, I. M., & Struchiner, C. J. (2010). *Design and Analysis of Vaccine Studies*. Springer.
- Hethcote, H. W. (2000). The mathematics of infectious diseases. *SIAM Review*, 42(4), 599–653.
- Keeling, M. J., & Rohani, P. (2008). *Modeling Infectious Diseases in Humans and Animals*. Princeton University Press.
- Kermack, W. O., & McKendrick, A. G. (1927). A contribution to the mathematical theory of epidemics. *Proceedings of the Royal Society of London A*, 115(772), 700–721.
- Ma, J., & Earn, D. J. D. (2006). Generality of the final size formula for an epidemic of a newly invading infectious disease. *Bulletin of Mathematical Biology*, 68(3), 679–702.
- van den Driessche, P., & Watmough, J. (2002). Reproduction numbers and sub-threshold endemic equilibria for compartmental models of disease transmission. *Mathematical Biosciences*, 180(1–2), 29–48.
- Vynnycky, E., & White, R. G. (2010). *An Introduction to Infectious Disease Modelling*. Oxford University Press.
- Wearing, H. J., Rohani, P., & Keeling, M. J. (2005). Appropriate models for the management of infectious diseases. *PLoS Medicine*, 2(7), e174.
- Whittle, P. (1955). The outcome of a stochastic epidemic — a note on Bailey's paper. *Biometrika*, 42(1/2), 116–122.

**Nota sobre os capítulos citados:** os números de capítulo de Keeling & Rohani
(2: modelos simples; 3: heterogeneidades do hospedeiro; 6: dinâmica estocástica;
8: controle) foram citados de memória e devem ser conferidos no livro antes de
uso em material didático.
