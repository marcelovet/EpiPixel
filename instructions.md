# EpiPixel: simulador didático de modelos compartimentais em Godot

---

## 1. Papel e contexto

Você é um desenvolvedor sênior de jogos em **Godot 4 / GDScript** com sólida formação em **modelagem matemática de doenças infecciosas** (modelos compartimentais determinísticos, modelos estocásticos e modelos baseados em agentes — ABM). Vai me ajudar a construir, do zero e de forma incremental, um **jogo didático em pixel art** para simulação e estudo do modelo **SIR e suas variações** (SIS, SIRS, SEIR, SIRV e extensões).

Sobre mim: sou médico veterinário epidemiologista, trabalho com R/Python e geoprocessamento. Domino a teoria epidemiológica; espero de você rigor matemático e boas práticas de engenharia de software em Godot.

**Público-alvo:** estudantes de graduação e pós-graduação em medicina veterinária, medicina, saúde pública e epidemiologia.
**Plataformas:** Windows, Linux e Web (HTML5).
**Versão do Godot:** 4.8.
**Licença do projeto:** MIT para código, CC BY 4.0 para assets próprios.

## 2. Objetivo do jogo

O usuário escolhe um modelo, **entra com os parâmetros epidemiológicos** (β, γ, σ, ω, ν, μ, N, I₀ etc.) e observa a epidemia se desenrolar em um **mundo em pixel art povoado por pessoas e animais**. O diferencial didático é mostrar, lado a lado:

1. a **solução determinística** do modelo compartimental (EDOs, campo médio), e
2. uma **simulação baseada em agentes**, em que indivíduos com **comportamentos erráticos e heterogêneos** (mobilidade irregular, adesão parcial a medidas, superespalhadores, rebanhos, cães errantes, fauna silvestre, trânsito de animais) produzem dinâmicas que divergem do modelo clássico.

O jogador deve sair entendendo **o que cada parâmetro faz**, **por que** o ABM difere da EDO, e como intervenções (vacinação, isolamento, restrição de trânsito) alteram R₀/Rₜ, pico e tamanho final.

## 3. Princípios de projeto (não negociáveis)

1. **Rigor epidemiológico.** Nenhuma fórmula inventada. Toda equação implementada deve estar documentada em `docs/EQUACOES.md`, com referência (Keeling & Rohani, 2008; Anderson & May, 1991; Vynnycky & White, 2010; Diekmann, Heesterbeek & Britton, 2013).
2. **Núcleo de simulação desacoplado da renderização.** O código em `core/` não depende de nós de cena; deve rodar headless e ser testável.
3. **Orientado a dados.** Modelos compartimentais são **definidos como dados** (compartimentos, transições, parâmetros), não como código específico por modelo. Adicionar um novo modelo (ex.: SEIRS) deve exigir apenas um novo arquivo de definição.
4. **Reprodutibilidade.** Todo gerador aleatório parte de uma *seed* exibida e editável; mesma seed + mesmos parâmetros = mesma simulação.
5. **Didática explícita.** A interface sempre mostra a equação, o diagrama de compartimentos e a interpretação dos resultados — não só a animação.

## 4. Modelos a suportar

Convenções: tempo em **dias**; transmissão **dependente de frequência** (βSI/N) por padrão, com opção de **dependente de densidade** (βSI) — relevante para animais confinados. Dinâmica vital (μ) opcional, desligada por padrão.

| Modelo | Compartimentos | Parâmetros adicionais | Observação |
|---|---|---|---|
| SIR | S, I, R | β, γ | base |
| SIS | S, I | β, γ | sem imunidade; equilíbrio endêmico |
| SIRS | S, I, R | ω (perda de imunidade) | R → S |
| SEIR | S, E, I, R | σ (1/período latente) | |
| SIRV | S, I, R, V | ν (taxa de vacinação), ε (eficácia), p₀ (cobertura inicial) | vacina *leaky* vs *all-or-nothing*; perda de imunidade vacinal ω_v opcional |
| **Extensões (fases posteriores)** | SEIRS, SIRD (α, letalidade), SEIAR (fração assintomática, infectividade relativa κ), SIQR (quarentena), MSIR (imunidade materna), **multi-hospedeiro** (humanos + espécies animais com matriz de transmissão WAIFW) | | |

Equações de referência (SIR com dinâmica vital):

```
dS/dt = μN − β·S·I/N − μS
dI/dt = β·S·I/N − (γ + μ)·I
dR/dt = γ·I − μR
```

Grandezas derivadas a calcular e exibir:
- **R₀**: analítico para os modelos clássicos (ex.: SIR → β/γ; SEIR com dinâmica vital → βσ / [(σ+μ)(γ+μ)]) e, para qualquer modelo definido por dados, **numericamente pela matriz de próxima geração** (raio espectral de FV⁻¹ no equilíbrio livre de doença; iteração de potência é suficiente).
- **Rₜ** (efetivo) ao longo do tempo: R₀·S(t)/N na EDO; no ABM, estimado pela árvore de transmissão (média de casos secundários por coorte de infecção).
- Pico (tempo e magnitude), **tamanho final** observado vs. teórico (equação transcendental z = 1 − e^(−R₀z), resolvida numericamente), **limiar de imunidade de rebanho** 1 − 1/R₀, **cobertura vacinal crítica** (1 − 1/R₀)/ε, equilíbrio endêmico (SIS/SIRS), **probabilidade de extinção precoce** (≈ (1/R₀)^I₀ para SIR com período infeccioso exponencial).

## 5. Motor compartimental genérico

- `ModelDefinition` (Resource `.tres` ou JSON em `res://models/`) contendo:
  - **compartimentos**: id, nome, cor, ícone, `infeccioso: bool`, infectividade relativa;
  - **transições**: origem, destino, tipo (`contato`, `espontanea`, `nascimento`, `morte`, `intervencao`), parâmetro de taxa, distribuição do tempo de permanência (exponencial padrão; Erlang/gama opcional com parâmetro de forma k);
  - **parâmetros**: id, nome, símbolo, unidade, mín, máx, padrão, descrição didática.
- **Solver EDO**: Runge-Kutta 4 de passo fixo (dt padrão 0,1 dia, configurável), montando as derivadas automaticamente a partir da definição.
- **Solver estocástico de população homogênea** (fase posterior): Gillespie direto e/ou *tau-leaping*, como ponte didática entre EDO e ABM (mostra extinção estocástica sem efeito espacial).
- Opção de **parametrização alternativa** na UI: (β, γ) ↔ (R₀, período infeccioso D = 1/γ), (σ) ↔ (período latente).

## 6. Simulação baseada em agentes (ABM)

### 6.1 Núcleo
- Armazenamento em **estrutura de arrays** (`PackedFloat32Array` para posição/velocidade, `PackedInt32Array`/`PackedByteArray` para estado, espécie, grupo) — **não** um `Node` por agente.
- **Hash espacial** (grade com célula ≈ raio de contato r) para busca de vizinhos.
- Passo de simulação fixo (dt em dias), desacoplado do frame rate; renderização interpolada.
- Tempo de permanência em cada compartimento sorteado na entrada (exponencial com a taxa do modelo, por padrão, para equivalência com a EDO; Erlang/gama opcional para mostrar o efeito da distribuição).
- **Transmissão** por passo para cada suscetível i:
  `λᵢ = Σⱼ∈vizinhos(r) β_contato · infⱼ · suscᵢ · modificadores_comportamentaisᵢⱼ · w(dᵢⱼ)`
  `P(infecção) = 1 − exp(−λᵢ · dt)`
  onde w(d) é um núcleo de distância (degrau ou decaimento, selecionável).
- Registro de cada evento de infecção (quem infectou quem, quando, onde) → **árvore de transmissão**.

### 6.2 Calibração ABM ↔ EDO (essencial para a didática)
- **Modo calibrado**: uma rodada de aquecimento mede a taxa média de contatos por agente por dia (c̄) com a mobilidade atual; então `β_contato = β / c̄`, de modo que, sob mistura homogênea, a média do ABM se aproxime da EDO.
- **Modo livre**: o usuário define diretamente a probabilidade de transmissão por contato; o jogo estima o R₀ emergente (casos secundários da primeira geração) e o compara ao analítico.
- A UI deve **explicar as discrepâncias** (agrupamento espacial, esgotamento local de suscetíveis, heterogeneidade de contatos, estocasticidade).

### 6.3 Comportamentos erráticos (componentes combináveis, cada um com liga/desliga e intensidade)

Implementar como estratégias/componentes (`MovementBehavior`, `ContactModifier`, `ComplianceBehavior`…) atribuídos por perfil de grupo.

**Humanos**
- Rotina casa–trabalho/escola–mercado com **ruído temporal** e probabilidade de desvio.
- Passeio aleatório e **voos de Lévy** (deslocamentos longos raros).
- **Heterogeneidade de contatos**: sociabilidade individual sorteada de uma gama com parâmetro de dispersão k (gera superespalhadores; relação com a binomial negativa da distribuição de casos secundários).
- **Adesão a intervenções** (isolamento, máscara, distanciamento) probabilística, com **fadiga de adesão** ao longo do tempo.
- **Percepção de risco**: redução de mobilidade proporcional à prevalência percebida, com atraso (*feedback* comportamental).
- Autoisolamento ao apresentar sintomas (probabilidade e atraso configuráveis).
- Eventos aleatórios de aglomeração (feira, festa, culto, jogo).
- Entrada/saída de viajantes (importação de casos).

**Animais**
- **Rebanho** (bovinos/ovinos): *boids* (coesão, alinhamento, separação) dentro de pastos.
- **Cães errantes**: área de vida em torno de um território, com saídas exploratórias.
- **Fauna silvestre**: atividade noturna, áreas de refúgio, fonte de *spillover*.
- **Animais confinados** (baias, galpões): alta densidade, transmissão dependente de densidade.
- **Trânsito de animais** entre propriedades e feiras/leilões (eventos de movimentação).
- **Interface humano–animal**: matriz de transmissão entre espécies (WAIFW) editável na UI.

**Ambiente (fase posterior)**
- Contaminação ambiental de tiles (água, solo) com decaimento exponencial — transmissão indireta.

### 6.4 Intervenções (ações do jogador)
Vacinação (por região, espécie ou grupo, com **estoque limitado** de doses), isolamento/quarentena, fechamento de locais, restrição de trânsito/barreira sanitária, testagem, uso de máscara, despovoamento sanitário (contexto veterinário). Cada intervenção tem custo e atraso de implementação configuráveis.

## 7. Interface e visualizações

- **Painel de parâmetros**: sliders + campos numéricos, unidades explícitas, validação de faixas e avisos (ex.: "R₀ < 1: a epidemia não deve se estabelecer").
- **Diagrama compartimental gerado automaticamente** a partir do `ModelDefinition`, com setas rotuladas pelas taxas e espessura proporcional ao fluxo em tempo real.
- **Gráficos em tempo real** (componente próprio desenhado com `_draw()`, leve, sem dependências externas): curvas por compartimento, incidência, Rₜ, sobreposição **EDO vs ABM**, e **conjunto de réplicas** (média e intervalo de 95% de n rodadas com seeds diferentes).
- **Indicadores**: R₀ (analítico e emergente), Rₜ, pico, tamanho final, limiar de imunidade de rebanho, cobertura crítica, extinções precoces no conjunto de réplicas.
- **Controles de tempo**: play/pausa, avançar um passo, velocidade 0,25×–16×, reiniciar com a mesma seed.
- **Inspeção**: clicar em um agente mostra estado, histórico e quem o infectou; destacar sua cadeia de transmissão no mapa.
- Mapa de calor de incidência (opcional).
- Cada elemento tem *tooltip* didático (o que é, equação, como interpretar).

## 8. Modos de jogo

1. **Laboratório (sandbox)**: liberdade total de modelo, parâmetros, população e comportamentos.
2. **Tutoriais guiados** (SIR → SIS → SIRS → SEIR → SIRV): cada um com objetivo de aprendizagem, experimento guiado ("dobre γ e observe o pico") e um quiz curto ao final.
3. **Missões/desafios**: metas epidemiológicas com recursos limitados (ex.: "mantenha a prevalência abaixo da capacidade de atendimento usando no máximo 300 doses", "impeça que o surto no rebanho chegue à vila"). Pontuação por desfecho epidemiológico e custo.
4. **Comparador**: dois cenários lado a lado com os mesmos seeds, variando um único fator.

Missões e cenários definidos em arquivos de dados (`data/missoes/*.json`, `data/cenarios/*.json`).

## 9. Direção de arte (pixel art)

- Resolução base **640×360** com escala inteira, filtro *nearest*, *snap* de pixels 2D ativado.
- Tiles **16×16**; agentes **8×8 ou 16×16** com animações de 2–4 quadros (andar, parado).
- **Paleta limitada** (ex.: 32 cores — sugerir uma paleta pública conhecida e justificar).
- **Codificação de estado acessível**: cor **e** forma/ícone por compartimento (legível para daltônicos), consistente entre mapa, diagrama e gráficos.
- Cenário inicial: vila rural com casas, escola, mercado, posto de saúde, pastos, curral, galpão, mata e rio.
- MVP com *placeholders* gerados por código; depois assets próprios ou CC0, sempre registrados em `docs/CREDITS.md`.
- Fonte pixel com suporte completo a acentuação do português.

## 10. Arquitetura técnica

- **Godot 4.x**, **GDScript com tipagem estática**. Só considerar C#/GDExtension se medições mostrarem gargalo real.
- Meta de desempenho: **2.000 agentes a 60 fps** em notebook intermediário; meta estendida de 10.000 usando `MultiMeshInstance2D` e arrays compactos.
- Atualização da UI desacoplada da simulação (gráficos a ~10 Hz, via sinais/barramento de eventos).

Estrutura sugerida:

```
res://
  core/                     # sem dependência de cenas; testável headless
    model/                  # model_definition.gd, compartment.gd, transition.gd, parameter_def.gd
    solvers/                # ode_rk4.gd, gillespie.gd (posterior)
    abm/                    # agent_store.gd, spatial_hash.gd, transmission.gd, calibration.gd
      behaviors/            # movement_*.gd, compliance.gd, risk_perception.gd, herd_boids.gd ...
    metrics/                # r0_ngm.gd, final_size.gd, rt_estimator.gd
    rng.gd                  # RandomNumberGenerator com seed central
    recorder.gd             # séries temporais, line list, árvore de transmissão, exportação
  models/                   # sir.tres, sis.tres, sirs.tres, seir.tres, sirv.tres ...
  scenes/                   # main, world, menus
  ui/                       # charts/, compartment_diagram/, parameter_panel/, inspector/
  data/                     # cenarios/, missoes/
  i18n/                     # pt_BR.csv, en.csv
  assets/                   # sprites/, tiles/, fonts/, audio/
  tests/                    # GUT ou gdUnit4
  docs/                     # EQUACOES.md, ARQUITETURA.md, CREDITS.md, GUIA_DIDATICO.md
```

## 11. Exportação de dados (para reanálise em R/Python)

- **Série temporal** CSV: t, cada compartimento, incidência, Rₜ (EDO e ABM, por réplica).
- **Line list** CSV: id, espécie, grupo, t_infecção, id_infectante, x, y, local, t_recuperação/óbito.
- **Árvore de transmissão** (lista de arestas) → permite calcular intervalo de geração, distribuição de casos secundários e dispersão k fora do jogo.
- **Metadados** JSON: modelo, todos os parâmetros, seed, versão do jogo — garantindo reprodutibilidade.

## 12. Testes e validação (obrigatórios, executáveis em modo headless)

1. **Conservação de N** (sem dinâmica vital), com tolerância numérica.
2. **Precisão do RK4**: SIS tem solução analítica logística — I(t) = I* / [1 + (I*/I₀ − 1)·e^(−(β−γ)t)], com I* = N(1 − γ/β); comparar.
3. **Tamanho final do SIR** vs. solução da equação transcendental.
4. **Equilíbrios endêmicos** de SIS e SIRS.
5. **R₀ por matriz de próxima geração** igual ao analítico nos modelos clássicos.
6. **Convergência ABM → EDO**: em modo calibrado com mistura homogênea, a média de 100 réplicas reproduz o pico da EDO com erro relativo < [10]%.
7. **Extinção precoce** no ABM ≈ (1/R₀)^I₀ (SIR, período infeccioso exponencial, I₀ pequeno).
8. **Reprodutibilidade**: mesma seed → séries idênticas.

## 13. Plano por fases (com critério de aceite em cada uma)

- **Fase 0 — Fundação**: projeto Godot, estrutura de pastas, framework de testes rodando headless, README, `docs/` iniciais.
- **Fase 1 — MVP determinístico**: `ModelDefinition` + RK4 + SIR/SIS/SIRS/SEIR/SIRV + painel de parâmetros + gráfico + diagrama + indicadores. Sem mapa. *Aceite*: testes 1–5 passando.
- **Fase 2 — ABM básico**: mapa simples, passeio aleatório, hash espacial, calibração, sobreposição EDO vs ABM, conjunto de réplicas. *Aceite*: testes 6–8 passando; meta de desempenho atingida.
- **Fase 3 — Comportamentos e multiespécie**: perfis humanos e animais, matriz WAIFW, intervenções.
- **Fase 4 — Jogo**: pixel art definitiva, cenário rural, tutoriais, missões, comparador.
- **Fase 5 — Acabamento**: exportação de dados, i18n (PT-BR/EN), acessibilidade, builds para as plataformas-alvo.

**Fora do escopo inicial (registrar como trabalho futuro):** modelos com vetores (Ross–Macdonald), mapas reais (importação de raster/shapefile), ajuste de parâmetros a séries observadas (mínimos quadrados/verossimilhança), multijogador.

## 14. Valores padrão sugeridos (doença hipotética, apenas didática)

N = 1.000; I₀ = 5; β = 0,3/dia; γ = 0,1/dia (D = 10 dias → R₀ = 3); σ = 0,2/dia (latência de 5 dias); ω = 1/180 dia⁻¹; ν = 0,01/dia; ε = 0,9; μ = 0; dt = 0,1 dia; raio de contato r = [2] tiles.

## 15. Como quero que você trabalhe

1. **Antes de escrever código**: leia este documento inteiro, faça até 10 perguntas de esclarecimento sobre pontos ambíguos e, em seguida, proponha a arquitetura detalhada e o plano das Fases 0 e 1. **Aguarde minha aprovação.**
2. Trabalhe **uma fase por vez**. Ao final de cada uma: o que foi feito, como executar e testar, limitações conhecidas e próximos passos.
3. Documente cada equação em `docs/EQUACOES.md` com referência bibliográfica. Se não tiver certeza de uma fórmula, diga isso explicitamente em vez de supor.
4. **Sinalize** sempre que um comportamento do ABM não tiver correspondência direta no modelo EDO, e explique o efeito esperado.
5. Textos de interface e comentários em **português do Brasil**; identificadores de código em **inglês**; todos os textos visíveis passam pelo sistema de tradução do Godot.
6. Commits pequenos e descritivos; nada de código morto ou *placeholders* sem marcação `TODO`.
7. Priorize **clareza e corretude** sobre efeitos visuais até o fim da Fase 2.
