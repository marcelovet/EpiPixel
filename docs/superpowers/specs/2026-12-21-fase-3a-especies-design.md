# Fase 3a — Espécies, WAIFW e heterogeneidade (design)

Aprovado pelo usuário em 2026-12-21 (divisão da Fase 3 em 3a/3b/3c e os itens 1–7
abaixo). Este documento registra também as decisões de detalhe tomadas ao ler o código.

## Intenção

O estudante deve ver o que muda quando a mesma doença circula em mais de uma espécie
(reservatório, hospedeiro terminal, transbordamento) e como a heterogeneidade
individual (superespalhadores) e a mobilidade de longo alcance (voos de Lévy) afastam
o ABM da EDO. Fora do escopo: lugares, rotinas, rebanhos e intervenções (3b/3c);
vetores (a especificação os exclui).

## 1. Dados: populações

`data/populacoes/*.json` descreve quem está exposto à doença, independente do modelo:

```json
{"id": "caes_humanos", "name": "POP_DOGS_HUMANS", "description": "POP_DOGS_HUMANS_DESC",
 "species": [
   {"id": "dog", "name": "SPECIES_DOG", "params": {"N": 400, "I0": 2, "gamma": 0.2},
    "abm": {"movement": "levy", "speed": 8}},
   {"id": "human", "name": "SPECIES_HUMAN", "params": {"N": 600, "I0": 0}}],
 "waifw": [[0.5, 0.0], [0.05, 0.0]]}
```

- `waifw[g][h]` = β_gh: taxa de transmissão de h (fonte, coluna) para g (quem se
  infecta, linha), na unidade do parâmetro de transmissão do modelo.
- `params` sobrescreve qualquer parâmetro do modelo, exceto o de transmissão
  (`"transmission": true`) e os do grupo `sim` (t_max, Δt), que são globais.
  Parâmetros que o modelo não tem são ignorados.
- Sem população escolhida, tudo funciona como antes (uma espécie).

## 2. EDO multiespécie

- Estado: um bloco de compartimentos (com seus subestágios Erlang) por espécie;
  "slot" s = g·C + c. Com uma espécie, slot = compartimento: nada muda.
- Força de infecção sobre g: λ_g = Σ_h β_gh · Σ κ Y_h / N_h (frequência) ou sem /N_h
  (densidade). Cada transição por contato é avaliada com o parâmetro de transmissão
  igual a β_gh (as expressões são lineares em β, ex.: (1 − ε)·β).
- Nascimentos: μ_g · N_g na própria espécie.
- R₀ pela NGM generalizada; também "R₀ dentro de cada espécie" (raio espectral do
  bloco g de K), que mostra reservatório (> 1) e hospedeiro terminal (0).
- Fórmulas de uma espécie (R₀ analítico, tamanho final, limiar de rebanho, cobertura
  crítica, (1/R₀)^I₀) só valem com uma espécie: com várias, mostram "—" e explicam.
- Equilíbrio numérico: uma restrição Σ x = N_g por espécie.

## 3. ABM multiespécie e comportamentos

- Cada agente guarda o slot (espécie + compartimento). Contagens, relógios e regras
  por slot; a morte recicla na mesma espécie.
- Pressão por espécie-fonte: p_{i,h} = Σ_{j∈h} κ_j·ν_j·w(d_ij); risco
  λ_i = Σ_h Σ_t b_{t,gh}·p_{i,h}. Transição, espécie-fonte e infectante são sorteados
  proporcionalmente às contribuições.
- Calibração: matriz c̄_gh = E[Σ_{j∈h} w(d_ij)] para focais de g; b = r_gh·C_h/c̄_gh,
  com C_h = 1 (frequência) ou N_h (densidade). Modo livre: b = unidade·β_c·β_gh/β_max
  (p vale para o par mais transmissível; o formato da WAIFW é mantido).
- Perfil por espécie (`AbmProfile`): movimento, velocidade, desvio de direção,
  expoente de Lévy α e dispersão k. Comportamentos em `core/abm/behaviors/`:
  `MovementBehavior` (`RandomWalk`, `LevyFlight`, `WellMixed`), aplicados a lotes de
  agentes por espécie; `ContactModifier` (`GammaInfectiousness`).
- **Voos de Lévy**: direção uniforme, comprimento L ~ Pareto(ℓ_min = 0,5 tile, α),
  percorrido à velocidade v, com reflexão nas bordas e L limitado a 2·max(W, H).
- **Heterogeneidade**: cada indivíduo sorteia ν ~ Gama(k, 1/k) (média 1) ao nascer;
  ν multiplica só a infecciosidade. Sem equivalente na EDO.

### Decisão ao detalhar (registrada para o usuário)

As fórmulas aprovadas (variância R₀ + R₀²/k e q = (1 + R₀(1 − q)/k)^(−k), Lloyd-Smith
et al., 2005) supõem que o número reprodutivo individual é Gama(k). No ABM ele é
R₀·X·Y, com Y ~ Gama(k, 1/k) e X = duração infecciosa relativa ~ Gama(m, 1/m)
(m = estágios Erlang de I; m = 1 é exponencial). Então:

- Var(Z) = R₀ + R₀²·[(1 + 1/m)(1 + 1/k) − 1];
- q = E_Y[(1 + R₀·Y·(1 − q)/m)^(−m)] (integral numérica).

Com m → ∞ volta-se exatamente a Lloyd-Smith. Os testes e a interface usam as
fórmulas gerais; a documentação mostra o limite.

## 4. Interface

- Seletor "População" no painel do modelo: "Uma espécie" + arquivos de
  `data/populacoes/`.
- Com várias espécies: parâmetros em abas por espécie; grade WAIFW editável; a
  alternância (β, γ) ↔ (R₀, D) some (R₀ vem da NGM).
- Gráfico e mapa: cor e forma por compartimento, tom por espécie (a 2ª espécie mais
  escura), legenda com o nome da espécie. Diagrama e equações: soma das espécies e a
  linha λ_g.
- Painel ABM: seletor da espécie cujo perfil se edita; movimento com "Voos de Lévy"
  e α; caixa "Superespalhadores" com k.
- Indicadores: R₀ dentro de cada espécie; com k, extinção precoce teórica geral.

## 5. Exemplos

"Cães e humanos" (doença hipotética do tipo raiva, humano hospedeiro terminal) e
"Bovinos e humanos" (zoonose com transmissão humana fraca), com roteiros no guia.

## 6. Aceite (testes headless)

1. EDO com uma espécie idêntica à de antes.
2. R₀ da NGM = fórmula fechada 2×2 (SIR, frequência e densidade).
3. Conservação de N_g por espécie; hospedeiro terminal: R₀ da espécie = 0.
4. ABM: mesma seed → mesmas séries; paralelo = sequencial (com 2 espécies e k).
5. ABM × EDO por espécie (mistura homogênea, 2 espécies): pico da curva média < 10%.
6. Com k: média e variância dos casos secundários dos casos iniciais batem com as
   fórmulas gerais; extinção precoce = q^I₀ (3 erros-padrão).
7. 2000 agentes: passo ≤ 10 ms (meta de 60 fps).
