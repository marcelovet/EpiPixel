# Arquitetura

## Camadas

```
models/*.json ──► ModelLoader ──► ModelDefinition ──► CompiledModel ──► OdeRK4 ──► Recorder
                                       │                   │                        │
                                       │                   └──► R0Ngm, Equilibrium  │
                                       │                                            ▼
                                       └──► EquationText                Summary (R₀, Rₜ, pico, ...)
                                                                                    │
scenes/main.gd (orquestra) ◄────────────────────────────────────────────────────────┘
   └─► ui/ (ParameterPanel, LineChart, CompartmentDiagram, EquationView, IndicatorsPanel, TimeControls)
```

- **`core/`** só contém `RefCounted` (nenhum `Node`, cena ou `SceneTree`): roda
  headless e é testado por `tests/`.
  - `model/`: definição (`ModelDefinition`, `CompartmentDef`, `TransitionDef`,
    `ParameterDef`), leitura e validação (`ModelLoader`), compilação para um
    conjunto de parâmetros (`CompiledModel`), expressões (`Expr`), texto das
    equações (`EquationText`) e reparametrização (`Reparam`).
  - `solvers/ode_rk4.gd`: Runge-Kutta 4 de passo fixo.
  - `metrics/`: NGM (`R0Ngm`), álgebra linear (`Linalg`), tamanho final
    (`FinalSize`), equilíbrio numérico (`Equilibrium`) e resumo (`Summary`).
  - `rng.gd`: gerador com seed central (usado a partir da Fase 2).
  - `recorder.gd`: séries temporais.
- **`ui/`**: componentes de interface, sem lógica epidemiológica. O gráfico e o
  diagrama são desenhados com `_draw()`.
- **`scenes/main.gd`**: único ponto que liga núcleo e interface. Constrói a
  interface em código, recalcula a trajetória inteira quando um parâmetro muda (no
  máximo uma vez por quadro) e move um cursor de tempo nos controles de reprodução.

Equações e referências: [`EQUACOES.md`](EQUACOES.md).

## Formato dos modelos (JSON)

Um arquivo por modelo em `models/`. Os parâmetros de `models/common.json`
(N, I₀, μ, t_max, Δt) são mesclados a todos os modelos.

```json
{
  "id": "sir",
  "name": "MODEL_SIR_NAME",              // chave de tradução (i18n/pt_BR.csv)
  "description": "MODEL_SIR_DESC",
  "compartments": [
    {"id": "S", "name": "COMP_S", "color": "#6abe30", "shape": "circle"},
    {"id": "I", "name": "COMP_I", "color": "#d95763", "shape": "triangle",
     "infected": true, "infectivity": 1.0}
  ],
  "parameters": [
    {"id": "beta", "name": "PARAM_BETA", "symbol": "β", "unit": "UNIT_PER_DAY",
     "min": 0.0, "max": 2.0, "default": 0.3, "step": 0.005,
     "transmission": true, "description": "PARAM_BETA_DESC"}
  ],
  "transitions": [
    {"from": "S", "to": "I", "type": "contact", "rate": "beta"},
    {"from": "I", "to": "R", "type": "spontaneous", "rate": "gamma", "erlang_k": "k_I"},
    {"to": "S", "type": "birth", "rate": "mu"},
    {"from": "*", "type": "death", "rate": "mu"}
  ],
  "initial": {"seed": "I", "remainder": "S", "values": {"V": "p0*(N-I0)"}},
  "analytic": {"r0": "beta*C/(gamma+mu)", "final_size": true,
               "endemic": {"S": "N/R0", "I": "..."}}
}
```

(Comentários `//` só ilustram; JSON não os aceita.)

**Compartimentos**: `shape` ∈ circle, triangle, square, diamond, cross, hexagon
(cor **e** forma por estado, para daltônicos). `infected`: entra na matriz de
próxima geração (ex.: E e I). `infectivity` (κ): número ou id de parâmetro;
todo compartimento com κ > 0 precisa de `"infected": true`. `alive: false` exclui
de N (ex.: óbitos por doença).

**Parâmetros**: `group` ∈ epi, intervention, population, vital, advanced, sim
(agrupamento no painel). `integer` para contagens e k. `transmission` marca β,
convertido β ↔ β/N ao alternar frequência ↔ densidade.

**Transições**: `type` ∈ contact, spontaneous, intervention, birth, death.
`rate` é um id de parâmetro ou uma expressão (`Expression` do Godot, ex.:
`"epsilon*nu"`); expressões exigem `label` com o símbolo da taxa (ex.: `"ε·ν"`).
`"from": "*"` em mortes expande para todos os compartimentos vivos. `erlang_k`
(número ou id de parâmetro): no máximo uma transição Erlang por compartimento.

`analytic.endemic`: fórmulas por compartimento; `{}` pede o cálculo numérico;
`null` indica que o modelo não tem equilíbrio endêmico (ex.: SIRV).

**Expressões** podem usar os ids dos parâmetros, `C` (1 na frequência, N na
densidade) e, em `analytic.endemic`, `R0`. Atenção: literais inteiros dividem como
inteiros na `Expression` do Godot (`1/180` = 0); escreva `1.0/180.0`.

`ModelLoader` valida tudo isso e devolve `error` legível em vez de falhar.

### Exemplo: adicionar um SEIRS

Copie `models/seir.json` para `models/seirs.json`, troque `id`/`name`/`description`,
acrescente o parâmetro `omega` e a transição

```json
{"from": "R", "to": "S", "type": "spontaneous", "rate": "omega"}
```

troque `"endemic": null` por `"endemic": {}` (pede o equilíbrio endêmico calculado
numericamente, já que não há fórmula declarada) e acrescente as chaves de tradução novas em `i18n/pt_BR.csv`. Nenhum código muda: o modelo
aparece no seletor, com equações, diagrama, R₀ por NGM e indicadores. O teste
`test_translation_keys_exist` acusa chaves faltantes.

## Testes

`tests/run.sh` importa o projeto e roda `tests/run_tests.gd` (um `SceneTree`
que descobre `tests/test_*.gd`, chama os métodos `test_*` no primeiro quadro e sai
com código ≠ 0 em falha). Testes sem asserções, erros de script e linhas `ERROR:`
do Godot também falham a suíte. Testes da especificação:

| # | Teste | Arquivo |
|---|---|---|
| 1 | Conservação de N | `test_ode.gd::test_conservation_all_models` |
| 2 | RK4 vs logística do SIS | `test_ode.gd::test_sis_logistic` |
| 3 | Tamanho final do SIR | `test_metrics.gd::test_sir_final_size_matches_ode` |
| 4 | Equilíbrios SIS e SIRS | `test_metrics.gd::test_endemic_sis_sirs` |
| 5 | R₀ por NGM = analítico | `test_metrics.gd::test_r0_ngm_matches_analytic` |
| 6–8 | ABM | Fase 2 |

## Desempenho

Uma trajetória padrão (200 dias, Δt = 0,1) e as métricas levam poucas dezenas de
milissegundos. A NGM guarda V⁻¹ em cache por modelo compilado, e Rₜ em cada ponto
custa um produto de matrizes pequenas.
