# EpiPixel — Design das Fases 0 e 1

Data: 2026-12-17. Especificação de origem: `instructions.md` (na raiz).

## Intenção

Simulador didático em Godot 4.8 para estudantes de medicina veterinária, medicina e
saúde pública. Nas Fases 0–1 entregamos o **núcleo determinístico** (EDOs genéricas
definidas por dados) com interface didática: parâmetros, gráfico, diagrama
compartimental, equações e indicadores. Sem mapa e sem agentes (Fase 2).

## Decisões aprovadas (respostas às perguntas de esclarecimento)

1. **Testes**: executor próprio `tests/run_tests.gd` (`extends SceneTree`), sem addons;
   `godot --headless --path . -s res://tests/run_tests.gd`; código de saída ≠ 0 em falha.
2. **Formato dos modelos**: JSON em `res://models/*.json`.
3. **SIRV**: dois modos, *tudo-ou-nada* (padrão) e *leaky*, publicados como **dois arquivos
   de modelo** (`sirv_aon.json`, `sirv_leaky.json`), para que equações e diagrama sejam
   exatos em cada modo. Vacinação atinge apenas S. Perda de imunidade vacinal ω_v opcional
   (padrão 0).
   - Tudo-ou-nada: S → V a ε·ν·S; V totalmente imune; V(0) = ε·p₀·N.
   - Leaky: S → V a ν·S; V → I a (1−ε)·β·V·I/N; V(0) = p₀·N.
4. **R₀ com vacinação**: R₀ é calculado na população totalmente suscetível (S = N, sem
   vacina). Também se exibem R_v = Rₜ(0) (com a cobertura inicial) e Rₜ(t).
5. **Resolução**: interface em 1280×720 (stretch `canvas_items`, aspecto `expand`); o mundo
   em pixel art 640×360 entra num viewport próprio na Fase 2. Filtro *nearest* e *snap* 2D
   ativados desde já.
6. **Interação**: cada alteração de parâmetro recalcula a trajetória inteira (curvas
   respondem na hora). Play/pausa/passo/velocidade (0,25×–16×)/reiniciar movem um cursor de
   tempo que anima diagrama (fluxos) e indicadores instantâneos.
7. **Dinâmica vital**: nascimentos μ·N(t) entram em S; mortes naturais μ em todos os
   compartimentos vivos (N constante). Desligada por padrão (μ = 0, controle oculto).

## Objetivos / não objetivos

- Objetivos: motor genérico por dados; RK4; SIR, SIS, SIRS, SEIR, SIRV (2 modos);
  R₀ analítico e por matriz de próxima geração (NGM); Rₜ; pico; tamanho final observado e
  teórico; limiar de imunidade de rebanho; cobertura crítica; equilíbrio endêmico;
  probabilidade de extinção precoce; Erlang(k) via cadeia linear; transmissão por
  frequência ou densidade; testes 1–5 headless; `docs/EQUACOES.md` com referências.
- Não objetivos (fases futuras): ABM, mapa, seed visível na UI (nenhum gerador aleatório é
  usado na Fase 1; `core/rng.gd` existe e é testado), Gillespie, exportação CSV, inglês.
- Antiobjetivo: fórmula sem documentação/referência; lógica específica por modelo no código.

## Abordagens consideradas

- **(Escolhida) Motor genérico + JSON + `Expression` do Godot para taxas compostas.**
  Taxas são um id de parâmetro ou uma expressão (ex.: `epsilon*nu`), avaliadas uma vez por
  conjunto de parâmetros (constantes durante a integração). Rótulo didático (`label`)
  obrigatório quando a taxa é expressão.
- Uma classe por modelo: rejeitada (viola o princípio 3).
- `.tres` com Resources tipados: rejeitado (pergunta 2).

## Formato do modelo (JSON)

```json
{
  "id": "sir", "name": "MODEL_SIR_NAME", "description": "MODEL_SIR_DESC",
  "compartments": [
    {"id": "S", "name": "COMP_S", "color": "#6abe30", "shape": "circle"},
    {"id": "I", "name": "COMP_I", "color": "#ac3232", "shape": "triangle",
     "infected": true, "infectivity": 1.0},
    {"id": "R", "name": "COMP_R", "color": "#5b6ee1", "shape": "square"}
  ],
  "parameters": [ {"id": "beta", "name": "PARAM_BETA", "symbol": "β", "unit": "UNIT_PER_DAY",
                   "min": 0.0, "max": 2.0, "default": 0.3, "step": 0.005,
                   "description": "PARAM_BETA_DESC", "transmission": true} ],
  "transitions": [
    {"from": "S", "to": "I", "type": "contact", "rate": "beta"},
    {"from": "I", "to": "R", "type": "spontaneous", "rate": "gamma", "erlang_k": 1},
    {"to": "S", "type": "birth", "rate": "mu"},
    {"from": "*", "type": "death", "rate": "mu"}
  ],
  "initial": {"seed": "I", "remainder": "S", "values": {}},
  "analytic": {"r0": "beta*C/(gamma+mu)", "endemic": null}
}
```

- Parâmetros comuns (N, I₀, μ, t_max, dt) ficam em `models/common.json` e são mesclados.
- Variáveis disponíveis nas expressões: ids dos parâmetros, `N`, `C` (= 1 frequência,
  = N densidade) e `R0` (analítico) para expressões de equilíbrio.
- `infected`: compartimento que carrega infecção (entra na NGM). `infectivity` κ (número ou
  id de parâmetro): contribuição para a força de infecção.
- `erlang_k` (número ou id de parâmetro): no máximo uma transição de saída por compartimento
  com k > 1; o compartimento é expandido em k subestágios com taxa k·r cada (truque da
  cadeia linear); outras saídas (mortes) aplicam-se a cada subestágio.
- Força de infecção: λ = β_c · Σⱼ κⱼ Xⱼ / N_vivo (frequência) ou sem /N (densidade).
  Compartimentos com `"alive": false` (ex.: D, futuro SIRD) não contam em N.
- Em modo densidade a UI converte β → β/N ao alternar e mostra a unidade
  “por indivíduo por dia” (parâmetros com `"transmission": true`).

## Arquitetura

```
core/
  model/   parameter_def.gd, compartment_def.gd, transition_def.gd,
           model_definition.gd (carrega/valida JSON), compiled_model.gd
           (expande Erlang, avalia taxas, derivadas, força de infecção), expr.gd
  solvers/ ode_rk4.gd
  metrics/ linalg.gd, r0_ngm.gd, final_size.gd, equilibrium.gd, summary.gd
  rng.gd, recorder.gd (séries: t, compartimentos, incidência, prevalência, Rₜ)
models/    common.json, sir.json, sis.json, sirs.json, seir.json, sirv_aon.json, sirv_leaky.json
ui/        charts/line_chart.gd, compartment_diagram/compartment_diagram.gd,
           parameter_panel/parameter_panel.gd, indicators/indicators_panel.gd,
           equations/equation_view.gd, time_controls/time_controls.gd
scenes/    main.tscn + main.gd (orquestra; único lugar que liga core ↔ UI)
i18n/      pt_BR.csv (chaves → texto)
tests/     run_tests.gd, test_*.gd
docs/      EQUACOES.md, ARQUITETURA.md, CREDITS.md, GUIA_DIDATICO.md
```

- Estado: `PackedFloat64Array` com os subestágios + 1 acumulador de incidência cumulativa.
- NGM: F[i][j] = Σ (contatos que entram no infectado i) r_c · x_origem/N^(freq) · κⱼ;
  V = saídas dos infectados (diagonal) menos transições entre infectados. K = F·V⁻¹;
  ρ(K) por iteração de potência sobre K + I (contorna periodicidade), subtraindo 1.
  R₀ = ρ em S = N; Rₜ = ρ com os suscetíveis atuais.
- Tamanho final teórico: z = 1 − (S₀/N)·e^(−R₀ z) (Newton com bisseção de salvaguarda);
  forma clássica z = 1 − e^(−R₀ z) quando I₀/N → 0. Exibido só para SIR sem demografia.
- Equilíbrio endêmico: expressão analítica do JSON quando existir; numérico por integração
  até ‖f(x)‖ < tolerância.
- Extinção precoce ≈ (1/R₀)^I₀ (R₀ > 1), com aviso de que vale para período infeccioso
  exponencial.
- Cores: paleta DawnBringer 32; cada compartimento tem cor **e** forma.

## Interface (1280×720)

```
+--------------------------------------------------------------------------------+
| Modelo [SIR v]  Transmissão [frequência|densidade]  [x] Dinâmica vital  (β,γ)↔(R₀,D) |
+----------------+----------------------------------------+----------------------+
| Parâmetros     |  Gráfico [Compartimentos|Incidência|Rₜ]  | Diagrama             |
| β  [====o--]   |                                        | [S]--βSI/N-->[I]-γI->[R]|
| γ  [==o----]   |                                        +----------------------+
| N, I₀, t_max…  |                                        | Equações             |
| avisos         |  ⏮ ⏯ ⏭  velocidade 1×   t = 37,4 d      +----------------------+
|                |                                        | Indicadores          |
+----------------+----------------------------------------+----------------------+
```

Todos os elementos têm *tooltip* didático (o que é, equação, como interpretar).

## Testes (aceite da Fase 1)

1. Conservação de N (todos os modelos, μ = 0 e μ > 0), erro < 1e-6·N.
2. SIS vs solução logística, erro relativo máx < 1e-6.
3. Tamanho final do SIR vs equação transcendental (com S₀), erro < 1e-4; solver vs valores
   conhecidos (R₀ = 2 → z ≈ 0,7968).
4. Equilíbrios endêmicos SIS e SIRS (analítico vs integração longa e vs solver numérico).
5. R₀ por NGM = analítico (SIR, SIS, SIRS, SEIR com μ > 0, SIRV, densidade, Erlang).
Extras: carga/validação dos JSON, chaves de tradução existentes, Rₜ = R₀·S/N no SIR, rng.

## Deixado ao construtor

Layout fino do diagrama, decimação do gráfico, textos didáticos dos tooltips.
