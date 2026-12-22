# Revisão independente do EpiPixel — Etapa 2: derivação prévia

Objeto: commit `36a457b`. Data: 2026-12-22.

Este documento foi escrito **antes** de ler as taxas nos JSON, o corpo de
`docs/EQUACOES.md` e as regras do ABM. As únicas fontes são Keeling & Rohani (2008),
abreviado K&R, com página do livro, e a especificação (`instructions.md` §4 e §14).
Os números vêm do oráculo independente [`oraculo.py`](oraculo.py) (Python + numpy:
Dormand–Prince 5(4) com tolerância 1e-11, Gillespie direto, processo de ramificação).

Rótulos: `[DERIVADO]` cálculo apresentado aqui; `[EXECUTADO]` saída do oráculo;
`[INSPECIONADO]` lido no livro (página indicada); `[NÃO VERIFICADO]` falta material.

Parâmetros padrão (spec §14): N = 1000, I₀ = 5, β = 0,3/d, γ = 0,1/d, σ = 0,2/d,
ω = 1/180 d⁻¹, ν = 0,01/d, ε = 0,9, μ = 0, dt = 0,1 d, t_max = 200 d.

---

## 0. Convenções que a implementação precisa declarar

São escolhas legítimas. Cada uma vira achado só se ficar oculta ou for aplicada de modo
inconsistente entre EDO, métricas e ABM.

| # | Convenção | Opções | O que muda |
|---|---|---|---|
| C1 | Transmissão | frequência βSI/N (padrão) ou densidade βSI (K&R p. 19) | Na densidade, R₀ = βN/γ; ao alternar, β precisa ser reescalado por N para manter R₀ |
| C2 | Demografia | nascimentos μN em S e mortes μX em todos os compartimentos, N constante (K&R p. 27, eq. 2.13–2.15) | R₀ passa a ser β/(γ+μ); surgem equilíbrio endêmico e oscilações amortecidas |
| C3 | Onde entra I₀ no SEIR | em I (K&R) ou em E | Muda o tempo do pico (≈ 4 d com os padrões), não a altura nem o tamanho final |
| C4 | Base de p₀ | p₀·N ou p₀·(N − I₀) | Diferença de ordem I₀/N |
| C5 | Vacina tudo-ou-nada | fração ε dos vacinados vai para V; ou todos vão para V e (1−ε) volta | Mesma dinâmica se feita de forma coerente |
| C6 | "Tamanho final" exibido | relação exata com I₀ finito ou limite z = 1 − e^(−R₀z) | 935,8 contra 940,5 por 1000: precisa dizer qual |
| C7 | Comparação EDO × ABM | pico da curva média, média dos picos, ou condicionada a surto grande | Os três diferem em ±10% **mesmo num ABM correto** (ver §7.3) |
| C8 | Definição de "extinção precoce" | limiar de tamanho, tempo ou geração | Altera a proporção observada quando R₀ é próximo de 1 |
| C9 | Erlang | k inteiro (cadeia linear) | k não inteiro na EDO não é Erlang; precisa ser bloqueado ou declarado |

---

## 1. SIR

**Equações** [INSPECIONADO K&R p. 19, eq. 2.1–2.3; p. 27, eq. 2.13–2.15], em números absolutos e por frequência:

```
dS/dt = μN − βSI/N − μS
dI/dt = βSI/N − (γ+μ)I
dR/dt = γI − μR
```

**Resultados esperados**

- R₀ = β/(γ+μ) [K&R p. 28, eq. 2.16]; com μ = 0, R₀ = β/γ = **3** [DERIVADO].
- Limiar: a infecção cresce se S(0)/N > 1/R₀ [K&R p. 20–21].
- Invariante sem demografia (frações): i + s − ln(s)/R₀ é constante (de K&R eq. 2.5). Logo o pico ocorre em s = 1/R₀ e vale
  i_max = i₀ + s₀ − 1/R₀ − ln(R₀s₀)/R₀ [DERIVADO]. Com os padrões: **302,13** em t = **30,21 d** [EXECUTADO].
- Tamanho final [K&R p. 21–22, eq. 2.6–2.7]: s∞ = s₀·exp(−R₀(1 − s∞)) com r(0) = 0.
  - Novas infecções = **935,84**; S∞ = **59,16**; R(∞) = 940,84, contando os I₀ que se recuperam [EXECUTADO].
  - Limite I₀ → 0: z = **0,94048** [EXECUTADO]. Ver C6.
- Conservação: |S+I+R−N| ≈ 0 com tolerância numérica (oráculo: 6e-12) [EXECUTADO].
- Imunidade de rebanho 1 − 1/R₀ = **0,6667** [K&R p. 21; p. 293, eq. 8.4].
- Crescimento inicial r = β − γ = **0,2/d**; tempo de duplicação 3,47 d [DERIVADO].
- Com μ > 0: S* = N/R₀, I* = (μN/β)(R₀ − 1) [K&R p. 29, eq. 2.19], equilíbrio estável se R₀ > 1, com aproximação oscilatória amortecida [K&R p. 29].
- Densidade (C1): mesmas trajetórias se β_dens = β_freq/N [DERIVADO].

**Precisão esperada do RK4 com dt = 0,1:** erro global O(dt⁴). Com |β − γ|·dt = 0,02,
espero diferença relativa de ~1e-6 ou menor em relação ao oráculo. Diferença acima de 1e-4
indicaria erro de montagem das derivadas [DERIVADO, a confirmar na Etapa 3].

## 2. SIS

**Equações** [INSPECIONADO K&R p. 39, eq. 2.43–2.44]; com demografia, nascimentos em S e
mortes em S e I [DERIVADO]:

```
dS/dt = μN − βSI/N + γI − μS
dI/dt = βSI/N − (γ+μ)I
```

**Resultados esperados**

- R₀ = β/(γ+μ).
- Solução logística exata (μ = 0) [K&R p. 39, eq. 2.45]:
  I(t) = I*/[1 + (I*/I₀ − 1)e^(−(β−γ)t)], com I* = N(1 − 1/R₀).
- Valores: I* = **666,67**, S* = **333,33**; I(10) = **35,2559**, I(50) = **662,6853** [EXECUTADO].
- Convergência **monotônica**, sem oscilação [K&R p. 39]. Uma curva SIS que oscile é erro.
- Com μ > 0 vale a mesma forma, I* = N(1 − 1/R₀) com R₀ = β/(γ+μ): a recuperação devolve a S, assim como os nascimentos [DERIVADO].
- "Imunidade de rebanho" e "tamanho final" **não se aplicam** ao SIS sem vacina. Exibir esses números sem ressalva ensina algo falso; mostrar "não se aplica" é correto.

## 3. SIRS

**Equações** [INSPECIONADO K&R p. 40, eq. 2.46–2.48]:

```
dS/dt = μN + ωR − βSI/N − μS
dI/dt = βSI/N − (γ+μ)I
dR/dt = γI − (ω+μ)R
```

**Resultados esperados**

- R₀ = β/(γ+μ) [K&R p. 40]; ω não entra em R₀.
- Equilíbrio [DERIVADO]: S* = N/R₀; I* = N(ω+μ)(1 − 1/R₀)/(ω+μ+γ); R* = γI*/(ω+μ).
  Com os padrões: S* = **333,33**, I* = **35,09**, R* = **631,58** (oráculo em t = 5000 confere) [EXECUTADO].
- Primeiro pico: **307,41** em t = **30,46 d** [EXECUTADO]. É maior que no SIR porque a perda de imunidade já começa durante a primeira onda.
- **Oscilações amortecidas** mesmo com μ = 0: autovalores −0,00804 ± 0,03235i, período ≈ **194 d**, amortecimento ≈ 124 d por fator e [EXECUTADO]. A fórmula de K&R p. 40 para o período pressupõe μ > 0. Com μ = 0, A não é a idade média; usar o jacobiano.
- Limites: ω → 0 dá SIR; ω → ∞ dá SIS [K&R p. 40].
- Com t_max = 200 d (padrão), o estudante vê só a primeira onda e o começo da segunda. O equilíbrio endêmico exibido não aparece no gráfico. Não é erro, mas a interface precisa deixar isso claro.

## 4. SEIR (com Erlang k_E, k_I)

**Equações** [INSPECIONADO K&R p. 41, eq. 2.49–2.52; cadeia linear p. 94–95, eq. 3.13]:
k_E estágios latentes com taxa k_Eσ e k_I estágios infecciosos com taxa k_Iγ, todos sujeitos a μ.

**Resultados esperados**

- R₀ = β · [k_Eσ/(k_Eσ+μ)]^(k_E) · [1 − (k_Iγ/(k_Iγ+μ))^(k_I)]/μ [DERIVADO].
  - Com k = 1: βσ/((σ+μ)(γ+μ)) [K&R p. 42, eq. 2.53].
  - Com μ = 0: **β/γ = 3**, independente de σ, k_E e k_I.
  - Exemplo com μ = 1/730: 2,9393 (k = 1) e 2,9525 (k_E = k_I = 3) [EXECUTADO].
- **Tamanho final idêntico ao do SIR** com μ = 0, para quaisquer σ, k_E, k_I: 935,84 novas infecções [EXECUTADO; resultado geral em Ma & Earn 2006, referência a confirmar].
- Picos (I = soma dos estágios infecciosos, I₀ semeado em I) [EXECUTADO]:

| k_E | k_I | Pico I | t do pico (I₀ em I) | t do pico (I₀ em E) | r (1/d) |
|---|---|---|---|---|---|
| 1 | 1 | 197,53 | 58,09 | 62,15 | 0,1000 |
| 3 | 1 | 200,13 | 61,61 | 66,26 | 0,0939 |
| 1 | 3 | 252,94 | 48,82 | 52,75 | 0,1191 |
| 3 | 3 | 256,39 | 52,69 | 57,28 | 0,1101 |

- Crescimento: (r+σ)(r+γ) = βσ, logo r = 0,1/d com k = 1, contra 0,2/d no SIR [DERIVADO]. A latência atrasa e achata o pico, mas não muda R₀ nem o tamanho final quando μ = 0 [K&R p. 94].
- Menos variabilidade no período infeccioso (k_I maior) dá epidemia mais rápida e mais curta [K&R p. 95–96].
- Equilíbrio com μ > 0: K&R p. 42, eq. 2.53–2.55. **Atenção:** o livro imprime "R* = 1 − S* + E* + I*", o que é erro tipográfico; o correto é R* = 1 − (S* + E* + I*) [DERIVADO]. Se a implementação ou a documentação copiou a forma impressa, é achado.

## 5. SIRV (tudo-ou-nada e *leaky*)

Pela especificação (§4): ν é a taxa de vacinação **de S**, ε a eficácia, p₀ a cobertura
inicial, ω_v a perda de imunidade vacinal.

**Equações** [DERIVADO, seguindo a distinção clássica; Halloran et al. 2010, referência a confirmar]:

```
Tudo-ou-nada                          Leaky
dS/dt = μN − βSI/N − εν S + ω_v V − μS   dS/dt = μN − βSI/N − ν S + ω_v V − μS
dI/dt = βSI/N − (γ+μ)I                  dI/dt = β(S + (1−ε)V)I/N − (γ+μ)I
dR/dt = γI − μR                         dR/dt = γI − μR
dV/dt = εν S − ω_v V − μV               dV/dt = ν S − (1−ε)βVI/N − ω_v V − μV
V(0) = ε p₀ N                           V(0) = p₀ N
```

**Resultados esperados**

- Reprodução efetiva inicial [DERIVADO]:
  - tudo-ou-nada: R₀·S(0)/N;
  - *leaky*: R₀·(S(0) + (1−ε)V(0))/N.
  - Os dois valem R₀(1 − εp₀) − termo de I₀. Com p₀ = 0,5: **1,635** em ambos [EXECUTADO].
- **Rₜ no *leaky* precisa incluir V:** Rₜ = R₀(S + (1−ε)V)/N. Usar R₀·S/N, como a spec §4 escreve para o caso geral, subestima Rₜ [DERIVADO].
- Cobertura crítica (ν = 0, sem perda): p_c = (1 − 1/R₀)/ε = **0,7407** [K&R p. 299, eq. 8.14 com δ = 0; p. 293, eq. 8.4 com ε = 1]. Se p_c > 1, a eliminação é impossível só com vacinação, e a interface deve dizer isso.
- **Mesmo R_eff(0), tamanhos finais diferentes** (p₀ = 0,5, ν = 0) [EXECUTADO]:

| Vacina | R(∞) | V(∞) |
|---|---|---|
| Tudo-ou-nada | 370,85 | 450,00 |
| *Leaky* | 417,27 | 441,17 |

  Essa é a assinatura didática da distinção. Se os dois modelos derem o mesmo tamanho final, a distinção não foi implementada.
- Padrões (p₀ = 0, ν = 0,01) [EXECUTADO]:

| Vacina | Pico I | t do pico | R(200) |
|---|---|---|---|
| Tudo-ou-nada | 192,60 | 31,47 | 675,17 |
| *Leaky* | 197,58 | 31,83 | 708,72 |

- Equilíbrio livre de doença vacinado e ν crítico com ω_v > 0 [DERIVADO]:
  - tudo-ou-nada: S* = (ω_v+μ)/(ω_v+μ+εν), ν_c = (ω_v+μ)(R₀−1)/ε;
  - *leaky*: ν_c = (ω_v+μ)(R₀−1)/(1 − R₀(1−ε)), impossível se R₀(1−ε) ≥ 1.
  - Exemplo com ω_v = 1/365, μ = 0: 0,00609/d e 0,00783/d [EXECUTADO].
  - Caso perfeito com demografia: ν_c = μ(R₀−1) [K&R p. 296].
- Equivalências que devem valer exatamente:
  - ε = 1 torna tudo-ou-nada idêntico a *leaky*;
  - ν = p₀ = 0 torna SIRV idêntico a SIR [DERIVADO].
- R₀ do SIRV pela NGM: no equilíbrio sem doença **e sem vacina**, R₀ = β/(γ+μ). O valor "com vacinação" é um número de reprodução de controle (R_c ou R_v) e precisa ter outro nome na interface [DERIVADO; van den Driessche & Watmough 2002, referência a confirmar].

## 6. Transversais

### 6.1 Matriz de próxima geração

R₀ = ρ(FV⁻¹) no equilíbrio sem doença [van den Driessche & Watmough 2002, referência a confirmar].
Precisa reproduzir os valores analíticos das seções 1 a 5, inclusive Erlang com μ > 0
(fórmula da §4). Teste discriminante: SEIR com k_E = k_I = 3 e μ = 1/730 deve dar
**2,9525** [EXECUTADO].

### 6.2 Extinção precoce (processo de ramificação, μ = 0)

- Um caso índice, período exponencial: q = 1/R₀ [INSPECIONADO K&R p. 205–206]. Com I₀ casos: q^I₀.
- Período Erlang k_I: os casos secundários seguem binomial negativa, G(s) = (1 + R₀(1−s)/k_I)^(−k_I), e q resolve q = G(q) [DERIVADO]. Valores [EXECUTADO]:

| R₀ | k_I = 1 | 2 | 3 | 10 | fixo |
|---|---|---|---|---|---|
| 2 | 0,5000 | 0,3820 | 0,3305 | 0,2451 | 0,2032 |
| 3 | 0,3333 | 0,2092 | 0,1607 | 0,0893 | 0,0595 |

  Período mais variável aumenta a extinção [K&R p. 206]. A fórmula (1/R₀)^I₀ **só vale para k_I = 1**; aplicá-la com k_I > 1 é erro.
- Latência (qualquer k_E) não muda q quando μ = 0. SIS e SIRS têm o mesmo q que o SIR no início [DERIVADO].
- Superespalhadores, com ν individual ~ Gama(k_s, média 1) e período exponencial: Var(Z) = R₀ + R₀²[(1+1/k_s)(1+1/k_I) − 1] [DERIVADO]. Com R₀ = 2 e k_s = 0,5: Var = **22**, q ≈ **0,7695** [EXECUTADO; Lloyd-Smith et al. 2005, referência a confirmar].
  - Observação da Etapa 1 encerrada: a variância de 25,2 medida no teste do projeto, com 2000 casos índice, tem p ≈ 0,19 sob a teoria. O desvio padrão da variância amostral é ≈ 4,3 [EXECUTADO]. **Não é achado.**

### 6.3 Rₜ

- EDO: R₀·S(t)/N para SIR, SIS, SIRS e SEIR (instantâneo).
- *Leaky*: inclui (1−ε)V (§5).
- ABM: Rₜ "de coorte" pela árvore de transmissão é o número de casos de quem se infectou no tempo t. Esse valor está deslocado no tempo em relação ao Rₜ instantâneo (cerca de um intervalo de geração) e sofre censura à direita no fim da série [DERIVADO; Fraser 2007, referência a confirmar]. Se os dois forem mostrados como a mesma grandeza, é achado didático.

## 7. ABM: o que esperar

### 7.1 Transmissão discreta

P(infecção em dt) = 1 − exp(−λdt) é exata para λ constante no passo. Com dt = 0,1 e
λ ≤ β = 0,3, o erro de manter λ fixo no passo é desprezível [DERIVADO].

### 7.2 Calibração β_contato = β/c̄

Só iguala a **taxa média** de contatos. Não reproduz a mistura homogênea. Com passeio
aleatório espera-se:

- esgotamento local de suscetíveis;
- crescimento sub-exponencial;
- pico menor e mais tardio que na EDO.

O resultado converge para a EDO apenas no modo de mistura homogênea [DERIVADO].
Voos de Lévy devem aproximar o resultado do caso homogêneo à medida que a fração de
saltos longos cresce.

### 7.3 Referência estocástica sem espaço

Gillespie SIR, N = 1000, 4000 réplicas, surto grande = tamanho ≥ 50 [EXECUTADO]:

| I₀ | Extinção observada | Teoria (1/R₀)^I₀ | Pico da curva média | Média dos picos (todas) | Média dos picos (surtos grandes) |
|---|---|---|---|---|---|
| 1 | 0,3375 | 0,3333 | 170,6 | 206,6 | 311,2 |
| 2 | 0,1067 | 0,1111 | 233,9 | 279,0 | 312,1 |
| 5 | 0,0043 | 0,0041 | 280,9 | 311,3 | 312,6 |

Consequências para a Etapa 3:

- Mesmo um ABM **perfeitamente** homogêneo e correto mostra, com I₀ = 5:
  - pico da curva média ≈ 7% **abaixo** da EDO (302,1), porque a variação no tempo de cada réplica achata a média;
  - média dos picos ≈ 3,5% **acima** da EDO.

  Um critério de aceite de "erro < 10%" passa com qualquer uma das duas métricas. Por isso o teste não discrimina bem um viés de calibração de ±5%. A métrica e o seu viés esperado precisam estar declarados.
- O quadro "Por que diferem?" deve atribuir parte da diferença à **estocasticidade e ao tamanho finito**, não só ao espaço.

### 7.4 Várias espécies (WAIFW)

Por frequência normalizada pela espécie-fonte, a força de infecção sobre g é
λ_g = Σ_h β_gh I_h/N_h. A NGM fica K_gh = β_gh(N_g/N_h)/(γ_h+μ_h), com R₀ = ρ(K)
[DERIVADO; K&R §4.2, p. 128 em diante, referência de página a confirmar na Etapa 3].

A normalização pode ser por N_h (fonte), por N_g (alvo) ou por N total. É uma escolha
(C1 estendida) com consequências: muda qual espécie "dirige" a transmissão quando os
tamanhos diferem. Precisa estar declarada.

---

## 8. Lista de verificação para a Etapa 3

Cada item compara implementação e derivação. Os valores numéricos vêm do oráculo.

1. RK4 com dt = 0,1 contra o oráculo, nos seis modelos (pico, tempo do pico, R(200)): erro relativo ≤ 1e-5.
2. SIS contra a logística: erro ≤ 1e-6·N.
3. Tamanho final: qual relação é exibida (C6) e se bate com 935,84 ou 940,48.
4. Equilíbrios SIS e SIRS; SEIR com μ > 0 (conferir a fórmula de R*).
5. NGM: os seis modelos e o caso Erlang com μ > 0 (2,9525).
6. SIRV: equivalências com ε = 1 e com ν = p₀ = 0; distinção de tamanho final; Rₜ do *leaky*; nome do R com vacina.
7. Extinção precoce: fórmula usada com k_I > 1; definição operacional no ABM (C8).
8. Erlang com k não inteiro (C9).
9. Densidade: reescala de β e R₀ = βN/γ (C1).
10. ABM: métrica de comparação (C7); o quadro "Por que diferem?" inclui estocasticidade; Rₜ de coorte rotulado como tal.
11. Interface: grandezas que não se aplicam (rebanho e tamanho final no SIS, equilíbrio fora do horizonte no SIRS) são marcadas como tal.
12. Reprodutibilidade: mesma seed dá séries idênticas, com e sem threads.

## Referências

- Keeling, M. J., & Rohani, P. (2008). *Modeling Infectious Diseases in Humans and Animals*. Princeton University Press. ISBN 978-0-691-11617-4. Páginas conferidas no PDF do projeto: 19–22, 27–29, 39–42, 94–96, 205–206, 293, 296, 299.
- Fraser (2007); Halloran, Longini & Struchiner (2010); Lloyd-Smith et al. (2005); Ma & Earn (2006); van den Driessche & Watmough (2002): referência a confirmar (citadas pela própria documentação do projeto; ainda não conferidas por mim).
