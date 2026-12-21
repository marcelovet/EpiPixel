# Fase 3a — Espécies, WAIFW e heterogeneidade: plano

> Execução: superpowers:executing-plans (inline, com ledger). Passos em TDD.

**Goal:** a mesma doença em várias espécies (EDO e ABM), WAIFW editável, voos de Lévy e
superespalhadores, com testes de aceite headless.

**Architecture:** `Population` (dados) alimenta `CompiledModel` em blocos por espécie
(slot = g·C + c). O ABM usa os mesmos slots, perfis por espécie e componentes de
comportamento. A interface ganha seletor de população, abas por espécie e grade WAIFW.

**Tech Stack:** Godot 4.8, GDScript tipado, testes headless (`tests/run.sh`).

**Spec:** `docs/superpowers/specs/2026-12-21-fase-3a-especies-design.md`
(e `instructions.md` §6.3, §6.4, §15).

## Global Constraints

- Textos da interface em pt-BR via `tr()`; identificadores em inglês; comentários em pt-BR.
- Toda equação nova em `docs/EQUACOES.md` com referência; dúvida dita explicitamente.
- Comportamento do ABM sem equivalente na EDO: sinalizado e explicado.
- Com uma espécie, resultados idênticos aos da Fase 2 (os 76 testes continuam passando).
- 2000 agentes a 60 fps (passo ≤ 10 ms no teste headless).
- Commits pequenos, sem linha de coautoria.

## Review Focus

1. População com parâmetro inexistente no modelo, WAIFW de tamanho errado ou espécie
   com N = 0: erro claro, sem travar.
2. WAIFW toda zero ou só fora da diagonal (hospedeiro terminal): R₀ finito, sem NaN.
3. Densidade com espécies de N muito diferentes (C_h por espécie).
4. Morte/nascimento numa espécie com μ e Erlang: N_g constante no ABM.
5. Trocar de população com o ABM ligado e réplicas em andamento.

---

### Task 1: dados de população
- Create: `core/model/population.gd` (`Population`: id, name_key, description_key,
  species_ids, species_names, species_params: Array[Dictionary], species_abm:
  Array[Dictionary], waifw: PackedFloat64Array, error; `static load_file(path)`,
  `static parse(d)`, `static list_files()`, `count()`, `beta(g, h)`, `set_beta`,
  `copy()`, `validate_for(def) -> String`), `data/populacoes/caes_humanos.json`,
  `data/populacoes/bovinos_humanos.json`.
- Test: `tests/test_population.gd`: leitura dos exemplos; WAIFW não quadrada → erro;
  validate_for com parâmetro de transmissão sobrescrito → erro; parâmetro inexistente
  ignorado; espécie sem N → erro.

### Task 2: EDO multiespécie
- Modify: `compiled_model.gd` (`_init(def, params, density, population = null)`,
  `species`, `slot(g, c)`, `slot_count`, `state_group`, `edge_group`, `group_vars(g)`,
  pressão por espécie, `species_alive(x, g)`), `r0_ngm.gd` (generalizado,
  `r0_within(m, g)`), `equilibrium.gd` (restrição por espécie), `summary.gd`
  (fórmulas de uma espécie → NAN com várias; `r0_species`), `recorder.gd` (totais por slot).
- Test: `tests/test_multispecies_ode.gd`: uma espécie idêntica; R₀ 2×2 fechado
  (frequência e densidade); conservação por espécie com μ; hospedeiro terminal;
  equilíbrio SIS de 2 espécies (Σ = N_g e derivadas ≈ 0).

### Task 3: teoria da heterogeneidade e sorteio Gama
- Modify: `core/rng.gd` (`gamma(shape)`, Marsaglia–Tsang).
- Create: `core/metrics/offspring.gd` (`Offspring.variance(r0, k, m)`,
  `Offspring.extinction(r0, k, m)`; k ≤ 0 = sem heterogeneidade).
- Test: `tests/test_offspring.gd`: média/variância da Gama; m grande → Lloyd-Smith;
  k → ∞, m = 1 → 1/R₀; R₀ ≤ 1 → 1.

### Task 4: ABM multiespécie e comportamentos
- Create: `core/abm/abm_profile.gd`, `core/abm/behaviors/movement_behavior.gd`,
  `random_walk.gd`, `levy_flight.gd`, `well_mixed.gd`, `contact_modifier.gd`,
  `gamma_infectiousness.gd`.
- Modify: `abm_config.gd` (perfis), `abm_rules.gd` (por slot e espécie-fonte),
  `abm_sim.gd` (pressão por espécie, ν, comportamentos, `c_bar` matriz),
  `abm_calibration.gd` (matriz), `ensemble.gd`, `abm_metrics.gd`.
- Test: `tests/test_abm_species.gd`: contagens iniciais por espécie; N_g constante com
  μ; mesma seed com 2 espécies e k; c̄_gh ≈ fórmula do retângulo × (N_h − δ_gh)/(N − 1);
  Lévy desloca mais que o passeio aleatório; ν com média 1.

### Task 5: validação e desempenho
- Modify: `tests/test_abm_validation.gd`, `tests/test_abm_performance.gd`.
- Test: ABM × EDO por espécie (< 10%); casos secundários com k (média e variância);
  extinção com k = q^I₀; desempenho com 2 espécies.

### Task 6: interface
- Modify: `scenes/main.gd`, `ui/parameter_panel`, `ui/abm_panel`, `ui/world`,
  `ui/indicators`, `ui/abm_report`, `ui/equations`, `i18n/pt_BR.csv`.
- Create: `ui/waifw/waifw_grid.gd`.
- Test: `tests/test_main_scene.gd`: trocar para "Cães e humanos" gera séries por
  espécie e R₀ por espécie; editar a WAIFW recalcula; ABM com 2 espécies roda.

### Task 7: documentação e verificação
- `docs/EQUACOES.md` (§7 multiespécie, §8 heterogeneidade e Lévy), `ARQUITETURA.md`,
  `GUIA_DIDATICO.md`, `README.md`; suíte completa; capturas; revisão final.
