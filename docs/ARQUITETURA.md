# Arquitetura

## Camadas

```
models/*.json ──► ModelLoader ──► ModelDefinition ──► CompiledModel ──► OdeRK4 ──► Recorder
data/populacoes/*.json ──► Population ─────────────────────┤                        │
                                       │                   │                        │
                                       │                   └──► R0Ngm, Equilibrium  │
                                       │                                            ▼
                                       └──► EquationText                Summary (R₀, Rₜ, pico, ...)
                                                                                    │
scenes/main.gd (Laboratório) ◄────────────────────────────────────────────────────────┘
   ├─► ui/ (ParameterPanel, LineChart, CompartmentDiagram, EquationView, IndicatorsPanel, TimeControls,
   │        WorldView, AbmPanel, AbmReport, WaifwGrid)
   └─► scenes/abm_controller.gd ──► AbmRules(CompiledModel) ──► AbmCalibration (c̄_gh)
                                        │                        │
                                        ├──► AbmSim (rodada visível, ao vivo) ──► AbmMetrics
                                        │      └──► MovementBehavior, ContactModifier (por perfil)
                                        └──► Ensemble (n réplicas em WorkerThreadPool)
```

- **`core/`** só contém `RefCounted` (nenhum `Node`, cena ou `SceneTree`): roda
  headless e é testado por `tests/`.
  - `model/`: definição (`ModelDefinition`, `CompartmentDef`, `TransitionDef`,
    `ParameterDef`), leitura e validação (`ModelLoader`), compilação para um
    conjunto de parâmetros (`CompiledModel`), expressões (`Expr`), texto das
    equações (`EquationText`), reparametrização (`Reparam`) e populações com várias
    espécies (`Population`). Com G espécies, o estado tem um bloco de compartimentos
    por espécie: slot s = g·C + c (com uma espécie, slot = compartimento).
  - `solvers/ode_rk4.gd`: Runge-Kutta 4 de passo fixo.
  - `metrics/`: NGM (`R0Ngm`), álgebra linear (`Linalg`), tamanho final
    (`FinalSize`), equilíbrio numérico (`Equilibrium`), casos secundários
    esperados dos casos iniciais (`IndexCases`), teoria dos casos
    secundários e da extinção precoce (`Offspring`) e resumo (`Summary`).
  - `abm/`: simulação baseada em agentes. `AbmRules` traduz o `CompiledModel` em
    saídas por contato e relógios por compartimento; `AbmSim` guarda os agentes em
    estrutura de arrays (`PackedFloat32Array` para posição e direção,
    `PackedInt32Array` para compartimento e id) e usa `SpatialHash` para os
    vizinhos; `AbmCalibration` mede c̄; `AbmMetrics` calcula R₀ emergente, Rₜ de
    coorte e extinção precoce; `MeanFieldReference` é o modelo estocástico sem espaço
    que serve de referência; `Ensemble` roda réplicas e referência em paralelo, com
    resultado idêntico ao sequencial; `AbmConfig` reúne as opções e `AbmCancel` é o
    sinal de cancelamento entre threads.
  - `abm/behaviors/`: comportamentos atribuídos por perfil (`AbmProfile`, um por
    espécie). `MovementBehavior` move os agentes de uma espécie a cada passo
    (`RandomWalk`, `WellMixed`, `LevyFlight`); `ContactModifier` sorteia a
    infecciosidade individual ν ao nascer (`GammaInfectiousness`, superespalhadores).
    Um comportamento novo é uma subclasse e uma entrada em `for_profile`.
  - `rng.gd`: gerador com seed central; toda aleatoriedade passa por ele.
  - `recorder.gd`: séries temporais (a mesma grade de tempo na EDO e no ABM).
- **`data/populacoes/`**: populações com várias espécies (ver abaixo).
- **`data/mapas/`**: mapas com lugares (`WorldMap`). Cada zona tem `kind` (`home`, `work`, `school`,
  `market`, `pasture`, `pen`, `refuge`), `x`, `y`, `w`, `h`, `capacity` (peso na distribuição dos
  moradores), `species` (ids; ausente = todas) e, para uma grade, `repeat` (`cols`, `rows`, `dx`,
  `dy`). `look` (`clinic`, `barn`) troca só o desenho, e `scenery` (`river`, `path`, em tiles inteiros) é só
  cenário: a simulação não os lê. `radius` é o raio de contato do mapa. Uma população escolhe o seu com `"map"`.
- **`data/cenarios/`**: exemplos de medidas, comportamento e eventos (`actions`: `kind`, `start`, `delay`,
  `duration`, `coverage`, `efficacy`, `rate`, `stock`,
  `fatigue`, `threshold`, `lag`, `place`, `species`).
- **Medidas**: `ActionsPanel` edita as `Intervention`; `AbmController.plan` monta a `Timeline`, que a EDO e a
  referência integram por trechos; `AbmControl` as aplica aos agentes. Com adesão ou participação
  parcial, o `CompiledModel` de cada trecho tem camadas (quem adere e quem não). O medo depende do passado: é um
  fator dos contatos (`contact_scale`) que a `Timeline` atualiza a cada avaliação. O abate só existe no ABM e só atinge
  espécies com `"cullable": true` na população.
  `Intervention.resolve` aplica as regras de alcance num ponto só, para EDO, referência e ABM: máscara, medo,
  autoisolamento e aglomeração só atingem espécies com `"people": true`, e só há uma aglomeração por vez.
- **Efeito**: `Ensemble` compara cada réplica com ela mesma sem as medidas, mantendo os eventos, e mostra à parte o
  efeito dos eventos. Com medidas e eventos juntos, cada réplica roda três vezes.
- **Calibração com lugares**: `AbmController.prepare` mede c̄ e devolve o modelo com os β do mapa
  (`ContactBasis`); a cena integra a EDO com ele, e o ABM usa o mesmo modelo.
- **Mundo**: `WorldView` desenha o mapa em três níveis. `WorldArt` diz onde fica cada desenho em `assets/mundo.png`, pinta o
  chão e os lugares numa imagem só, uma vez por mapa, e escolhe o quadro de cada indivíduo a partir de `px − prev_x`.
  Arte e marcadores ficam numa textura única. Nada disso escreve no `AbmSim` nem sorteia dele.
- **Ficha do indivíduo**: `CaseHistory` (em `core/abm/`) reconstrói a cadeia a partir dos eventos de infecção;
  `Inspector` a mostra. Com reinfecção, cada caso é ligado ao episódio certo de quem o transmitiu.
- **Modos**: `scenes/game.tscn` abre o jogo com o menu (`GameMenu`) e troca de modo. O Laboratório e o Comparador ficam em
  pausa, com o estado guardado, quando se sai deles.
- **Cenário**: `Scenario` (em `core/`) reúne modelo, valores, população, mapa, comportamentos, ações e seed, e vai e volta em JSON
  sem perda. O leitor de JSON do Godot descarta algarismos de parte dos números; nesses, grava-se um texto com o
  decimal e os bits exatos. `ScenarioRun` faz a parte da EDO de um cenário, para o Laboratório e o Comparador.
- **Comparador**: `ScenarioFactor` lista o que pode mudar (parâmetro, WAIFW, mapa, comportamento, ação). B é sempre refeito a partir
  de A com o fator escolhido, então nunca há duas diferenças. A diferença do ABM é calculada réplica a réplica, com a mesma seed.
- **Tutoriais** (`data/tutoriais/*.json`): `scenario`, `steps` (`text`, `predict`, ou `do` com `unlock` e `check`: `param` e
  `value`, ou `day`), `quiz` (`options`, `answer`) e `facts`. Os textos ficam no CSV, com chaves montadas pelo id e pela posição
  (`TUT_SIR_Q1_O2_WHY`). Cada item de `facts` liga um número citado (`in`, `shown`) à grandeza do motor (`get`, `set`), e um teste o
  recalcula. Enquanto o estudante não prevê, a tela esconde os indicadores e o equilíbrio, e o gráfico só vai até o dia atual.
- **Missões** (`data/missoes/*.json`, `core/mission.gd`): `scenario`; `goal` (`measure`: `peak`, `cases` ou `healthy`; `max` ou `min`;
  `species`); `budget` (`doses`, `home_days`, `culled`); `cost` e `cost_target` (segunda estrela); `tools` (`kind`, `uses`, `fixed`,
  `choices`); `reference` (um plano que cumpre a meta) e `idle_successes` (sucessos sem agir). `test_missions.gd` recalcula os dois últimos.
  Textos no CSV, com chaves pelo id (`MISSION_DOSES_BRIEF`).
- **Decidir em curso**: `AbmSim.add_action` acrescenta uma medida sem recalcular o passado: o resultado é igual, bit a bit, ao de uma
  rodada que já nascesse com ela. `Mission.decide` grava a decisão como regra (`trigger` casos acumulados + `wait` dias), que
  `AbmControl` confere no início de cada passo. O orçamento (`AbmConfig.budget`) é imposto pelo motor.
- **Avaliação**: `MissionEvaluation` roda o plano em 100 réplicas em segundo plano, com seeds que dependem só da missão: o mesmo plano
  recebe sempre a mesma nota. A calibração é sempre a da seed da missão; cada tentativa muda só a rodada visível.
- **Progresso**: `user://progresso.json` guarda os ids dos tutoriais concluídos e as melhores estrelas de cada missão.
- **`core/data_io/`**: `RunExport` monta os arquivos como texto (séries, casos, transmissões, avaliação e `metadados.json`);
  `ZipFile` grava e lê; `ExperimentFile` reabre um experimento. O arquivo vem de fora, então tipos, ids e faixas são conferidos
  antes de qualquer cálculo, os nomes na tela só podem ser chaves de tradução e nada é avaliado como expressão. `ui/data_files`
  cuida das janelas (no navegador, gravar é baixar).
- **Registro das infecções**: `AbmSim.case_*` tem uma linha por infecção: casos iniciais e, depois, os eventos `ev_*`, na mesma ordem.
  Guarda começo da fase infecciosa, fim, motivo do fim e a linha de quem transmitiu. Não usa números aleatórios: as rodadas
  são as mesmas de antes do registro.
- **`calibration_seed`**: numa missão, a calibração é a da primeira tentativa e só a rodada muda. A seed da calibração vai no arquivo
  exportado, com os limites de recursos, para a rodada poder ser refeita no Laboratório.
- **Preferências**: `Settings` (em `core/`) guarda idioma, tamanho do texto, cores e menos movimento em `user://opcoes.json`. Trocar uma
  opção no menu refaz as telas (`Game.apply_options`) e devolve o cenário ao Laboratório. Todo tamanho de letra passa por
  `Settings.font`, e a cor de um compartimento, por `CompartmentDef.color`.
- **Idiomas**: um CSV por idioma, com as mesmas chaves e os mesmos marcadores, na mesma ordem (`test_translation.gd`). Termos em
  [`GLOSSARIO.md`](GLOSSARIO.md). As mensagens sobre erros nos arquivos que vêm com o jogo só interessam a quem desenvolve e ficam em português.
- **Teclado**: `FocusRing` desenha a moldura do foco, só quando a última entrada foi pelo teclado. O gráfico emite `cursor_requested`, e o
  mapa, `agent_clicked`, como fazem com o mouse.
- **Programas**: `export_presets.cfg` e `tools/exportar.sh`. Todos usam o modo gráfico *Compatibility*, o único do navegador.
- **Navegador**: as threads exigem isolamento de origem. Se o site não manda os cabeçalhos, o *service worker* do Godot os acrescenta. O
  primeiro registro feito pela página do Godot 4.8 falhou no Chrome; `tools/navegador.html`, copiado para `html/head_include` em
  `export_presets.cfg`, o refaz depois do *load*. Abrir experimento usa o seletor do navegador (`DataFiles`).
- **Threads**: o Godot dá só 30% das threads às tarefas de baixa prioridade, como as réplicas, o que é uma só com 4 núcleos.
  `low_priority_thread_ratio` sobe isso para 75%. Efeito medido em `PC_FRACO.md`.
- **Filtro das texturas**: suave na interface, para o texto não se deformar quando a janela não tem 720 px de altura, e por pixel só em
  `WorldView`.
- **`ui/`**: componentes de interface, sem lógica epidemiológica. O gráfico e o
  diagrama são desenhados com `_draw()`.
- **`scenes/main.gd`**: o Laboratório; liga núcleo e interface. Constrói a
  interface em código, recalcula a trajetória inteira da EDO quando um parâmetro
  muda (no máximo uma vez por quadro) e reinicia o ABM com a mesma seed. Sem ABM,
  os controles de tempo movem um cursor sobre a EDO; com ABM, o tempo é o da
  simulação de agentes, que só avança.
- **`scenes/abm_controller.gd`**: roda a rodada visível ao vivo (passo fixo, no
  máximo 8 ms de simulação por quadro; acima disso a simulação atrasa e a interface
  mostra a velocidade efetiva), guarda a matriz c̄_gh em cache (só recalibra quando
  os N por espécie, r, os perfis de movimento, núcleo, Δt ou seed mudam) e inicia as réplicas 0,4 s depois da última
  mudança, cancelando as anteriores. Ao fechar, espera as threads terminarem.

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

**Compartimentos**: `shape` ∈ circle, triangle, square, diamond, cross, hexagon, x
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

## Formato das populações (JSON)

Um arquivo por população em `data/populacoes/`. Vale para qualquer modelo com
transmissão por contato:

```json
{
  "id": "caes_humanos", "name": "POP_DOGS_HUMANS", "description": "POP_DOGS_HUMANS_DESC",
  "species": [
    {"id": "dog", "name": "SPECIES_DOG", "params": {"N": 400, "I0": 2, "gamma": 0.2},
     "abm": {"movement": "levy", "speed": 8, "levy_alpha": 1.6}},
    {"id": "human", "name": "SPECIES_HUMAN", "params": {"N": 600, "I0": 0},
     "abm": {"movement": "random_walk", "speed": 4}}
  ],
  "waifw": [[0.45, 0.0], [0.03, 0.0]]
}
```

- `params`: valores da espécie que substituem os do modelo (N, I₀, γ, σ, μ, k...).
  O parâmetro de transmissão (β) não entra aqui: vem da WAIFW. Os de simulação
  (t_max, Δt) são globais. Parâmetros que o modelo não tem são ignorados.
- `waifw[g][h]`: β da espécie h (fonte) para a espécie g (quem se infecta), na
  transmissão por frequência.
- `abm`: perfil de comportamento da espécie (`movement`: `random_walk`,
  `well_mixed` ou `levy`; `speed`, `turn_sd`, `levy_alpha`, `dispersion_k`).

`Population.validate_for(def)` rejeita populações que definem β por espécie e
modelos sem parâmetro de transmissão; o erro aparece como aviso na interface.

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
que descobre `tests/test_*.gd`, chama os métodos `test_*` a partir do primeiro
quadro, aguardando os que usam `await`, e sai com código ≠ 0 em falha). Testes sem asserções, erros de script e linhas `ERROR:`
do Godot também falham a suíte. Testes da especificação:

| # | Teste | Arquivo |
|---|---|---|
| 1 | Conservação de N | `test_ode.gd::test_conservation_all_models` |
| 2 | RK4 vs logística do SIS | `test_ode.gd::test_sis_logistic` |
| 3 | Tamanho final do SIR | `test_metrics.gd::test_sir_final_size_matches_ode` |
| 4 | Equilíbrios SIS e SIRS | `test_metrics.gd::test_endemic_sis_sirs` |
| 5 | R₀ por NGM = analítico | `test_metrics.gd::test_r0_ngm_matches_analytic` |
| 6 | ABM → EDO (pico da curva média de 400 réplicas < 10%) | `test_abm_validation.gd::test_6_abm_converges_to_ode` |
| 7 | Extinção precoce ≈ (1/R₀)^I₀ | `test_abm_validation.gd::test_7_early_extinction_probability` |
| 8 | Mesma seed → séries idênticas; paralelo = sequencial | `test_abm_sim.gd::test_same_seed_same_series`, `test_abm_ensemble.gd::test_parallel_equals_sequential` |

Regressões da revisão independente ([`revisao/00-parecer.md`](revisao/00-parecer.md)):
`test_review_findings.gd` (extinção com imunes, equilíbrio, R₀ emergente) e
`test_mean_field_reference.gd` (ABM contra a referência estocástica exata, inclusive com
taxas altas; detecta 5% de erro de calibração, que o teste 6 não detecta) e
`test_abm_substeps.gd` (subpassos no limite dos controles; tamanho final exato em grupos
fechados).

Critérios da Fase 3a:

| Critério | Arquivo |
|---|---|
| Uma espécie = modelo sem população | `test_multispecies_ode.gd::test_single_species_population_matches_plain_model` |
| R₀ 2×2 = fórmula fechada (frequência e densidade) | `test_multispecies_ode.gd::test_r0_two_species_*_closed_form` |
| ABM → EDO por espécie (< 10%) | `test_abm_validation_species.gd::test_two_species_converge_to_ode_per_species` |
| Casos secundários com variância da binomial negativa | `test_abm_validation_species.gd::test_secondary_cases_follow_negative_binomial_mixture` |
| Extinção precoce com superespalhadores | `test_abm_validation_species.gd::test_early_extinction_with_superspreaders` |
| 2000 agentes, 2 espécies, Lévy e k: passo < 10 ms | `test_abm_performance.gd::test_step_time_2000_agents_two_species` |

A validação estatística (`test_abm_validation*.gd`, `test_mean_field_reference.gd`)
ocupa a maior parte dos ~24 minutos da suíte numa máquina de 24 núcleos; para pular: `tests/run.sh` com um filtro (ex.: `tests/run.sh ode`).

## Desempenho

**ABM** (`test_abm_performance.gd`): com 2000 agentes em passeio aleatório e ~1/3
infecciosos, um passo leva ~5,7 ms (6,1 ms com duas espécies, voos de Lévy e
superespalhadores). Na velocidade 1× (5 dias/s, Δt = 0,1 → 50 passos/s) isso dá
60 fps numa janela real, também com as réplicas em segundo plano (medido: 60 fps na
média, com quadros isolados de até ~65 ms enquanto as réplicas rodam ou terminam).
A partir de ~4× a simulação não acompanha e roda o máximo que cabe em 8 ms por
quadro. Cada réplica com N = 1000 e 200 dias leva alguns segundos; o conjunto roda
em paralelo em segundo plano.

**Subpassos.** Com taxas acima de 0,5/dia (ou Δt maior), `AbmSim` divide o passo
(`substeps`, EQUACOES §6.1) e o custo cresce na mesma proporção. A janela avança um subpasso
por vez, então o quadro não trava: a simulação é que atrasa.

**Laços por agente** (`abm/behaviors/`, `AbmSim`): copie os arrays para variáveis
locais, percorra num laço só e devolva-os no fim. Acessar `sim.px[i]` ou chamar uma
função por agente faz as threads das réplicas disputarem recursos do interpretador:
o movimento chegou a ficar 10× mais lento em paralelo e derrubou a janela para 33 fps.
`test_movement_scales_with_threads` protege contra isso. Também disputam recursos, mesmo sem função própria, os métodos de
objetos (`rng.randf()` pelo nosso `Rng`; use `rng.native`) e conversões como `int(floor(x))`, até ~10× mais lentas com 24 threads;
`cos`, `sqrt`, `maxf` e `floorf` não. Com isso resolvido, a janela fica a 60 fps com 2000 pessoas na *Vila*, nove ações e as réplicas rodando
(antes, 45 a 54).

**Navegador** (versão de teste, 25/12/2026): 60 fps com threads; avaliar uma missão leva de 7 a 94 s com as 4 threads padrão. Tabela
completa na proposta da Fase 5, seção 1.

**EDO:**

Uma trajetória padrão (200 dias, Δt = 0,1) e as métricas levam poucas dezenas de
milissegundos. A NGM guarda V⁻¹ em cache por modelo compilado, e Rₜ em cada ponto
custa um produto de matrizes pequenas.
