# Fase 3b, entrega 1 — Lugares, calibração, rotina e confinamento (plano)

**Design:** `docs/superpowers/specs/2026-12-22-fase-3b-lugares-design.md` (aprovado).
**Branch:** `fase-3b-lugares`. Testes primeiro em cada tarefa; commits sem coautoria.

## Decisões de detalhe

1. **Modos de calibração por um modelo de comparação.** b = β·C/c̄(ref) é o mesmo que
   b = β_eq·C/c̄(mapa), com β_eq = β·c̄(mapa)/c̄(ref). Então basta compilar o modelo com β_eq e
   usar a calibração que já existe. EDO, R₀, equilíbrio, casos esperados e referência recebem β_eq
   sem código próprio, e `AbmSim` não muda.
2. **Capacidade é peso, não limite.** Se N passa da capacidade, os lugares recebem gente a mais em
   proporção, e a tela avisa. Recusar deixaria o ABM desligado a cada ajuste de N.
3. **O raio de contato vem com o mapa** (campo `radius`), porque a escala do mapa é arbitrária: com
   r = 2, casas vizinhas se contaminariam através da parede. O usuário pode mudar.
4. **Viagem entre lugares:** posição nova ao acaso dentro do destino. Cabe em um passo.
5. **Horários são contínuos** e amostrados na grade: cada pessoa sorteia o seu dia, e a posição em t
   é a do horário. O ruído faz a fração média de tempo ficar certa com passo de 2,4 h.
6. **Reposição por morte** mantém casa e trabalho do agente: a ocupação não deriva.
7. **c̄ com mapa** usa todos os agentes, em dias inteiros. O caminho sem mapa não muda.
8. **CV² sem o ruído de amostragem:** covariância dos contatos médios de cada agente entre dois
   blocos de dias, sobre a média ao quadrado.
9. **Identificadores em inglês** nos JSON (`home`, `work`...), como no resto do projeto.

## Tarefas

| # | Entrega | Arquivos | Testes que a provam |
|---|---|---|---|
| 1 | `WorldMap`: leitura, validação, repetição de zonas, `zone_at`, distribuição por capacidade | `core/abm/world_map.gd`, `data/mapas/*.json` | mapa inválido dá erro legível; distribuição respeita os pesos; sem zona para a espécie dá erro |
| 2 | `ConfinedWalk` e `DailyRoutine`; relógio do movimento; nascimento em casa | `core/abm/behaviors/`, `abm_sim.gd`, `abm_profile.gd`, `abm_config.gd` | critérios 1, 5, 8, 10 e 14; escala com threads |
| 3 | c̄ em dias inteiros, c̄(ref) pela fórmula, β_eq, CV², saturação | `abm_calibration.gd`, `contact_basis.gd` | critérios 2, 3, 4 e 6; ruído de c̄ ≤ 0,4%; fórmula do retângulo nos dois núcleos |
| 4 | Infecções por tipo de lugar | `abm_metrics.gd`, `ensemble.gd` | critérios 7 e 9 |
| 5 | Interface: seletor de mapa, zonas, hora e noite, modos, parâmetros da rotina, indicadores, quadro | `scenes/`, `ui/` | cena com cada mapa e modo; nada fora da janela; chaves de tradução |
| 6 | Exemplos (vila, granja, fazenda), guia, equações, arquitetura; roteiros executados na interface | `data/`, `docs/` | critério 15; roteiros 14 a 21 e os novos |
