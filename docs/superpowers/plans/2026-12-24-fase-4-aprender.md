# Fase 4, entrega 2 — Aprender (plano)

**Design:** `docs/superpowers/specs/2026-12-24-fase-4-jogo-design.md` (aprovado). **Branch:** `fase-4-aprender`.
Testes primeiro em cada tarefa; commits sem coautoria.

## Decisões de detalhe

1. **`scenes/main.tscn` continua sendo o Laboratório.** O jogo abre em `scenes/game.tscn`, que mostra o menu e troca de modo. O Laboratório fica
   em pausa, e não é descartado, quando se sai dele.
2. **`Scenario`** (`core/scenario.gd`) guarda modelo, valores, transmissão, dinâmica vital, população, mapa, comportamentos, ações e seed. As regras
   que dependem só dele (ações disponíveis, comportamento que serve no mapa) saem de `main.gd`.
3. **`ScenarioRun`** (`scenes/scenario_run.gd`) faz a parte da EDO, que hoje é o meio de `recompute()`: o Laboratório e o Comparador usam o mesmo código.
4. **Números exatos em JSON:** o leitor do Godot descarta algarismos de ~28% dos números. Nesses, `Scenario` grava um texto com o decimal e os bits
   exatos.
5. **Um só fator no Comparador:** B é sempre refeito a partir de A com o fator escolhido. Trocar o fator desfaz o anterior. Trocar o mapa traz junto o
   raio de contato e o comportamento que serve nele, e a tela avisa.
6. **Tutorial = Laboratório guiado:** uma instância própria, com o roteiro na coluna direita e os outros controles travados.
7. **Quiz conferido:** cada pergunta numérica declara `verify` (parâmetros, grandeza, valor), e um teste a recalcula com o motor.

## Tarefas

| # | Entrega | Testes |
|---|---|---|
| 1 | `Scenario`, `ScenarioRun`, `main.gd` dividido | ida e volta bit a bit; a suíte da cena continua passando |
| 2 | Menu e modos | abrir cada modo; o Laboratório não perde o estado |
| 3 | `ScenarioFactor` e Comparador | A = B dá diferença zero em toda réplica; só um fator muda; cabe na janela |
| 4 | `Tutorial`, painel e cinco roteiros | concluir cada um passo a passo; números conferidos; chaves de tradução |
| 5 | Janela, documentos, suíte, parecer | critérios 1, 4, 5, 6 e 10 |
