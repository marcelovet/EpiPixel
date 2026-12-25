# Fase 4, entrega 3 — Missões (plano)

**Design:** `docs/superpowers/specs/2026-12-24-fase-4-jogo-design.md` (aprovado, com as três recomendações do consultor aceitas em 24/12/2026).
**Branch:** `fase-4-missoes`. Testes primeiro em cada tarefa; commits sem coautoria.

## Decisões de detalhe

1. **Gatilho = casos acumulados + espera.** Uma decisão tomada no dia t vira "w dias depois do X-ésimo caso" (X conta os casos iniciais). O
   número de infecciosos sobe e desce, e o mesmo valor ocorre duas vezes; o de casos acumulados só cresce. A espera w faz a regra cair
   exatamente no dia t na rodada do jogador, mesmo sem casos novos há dias. A EDO continua usando o dia t.
2. **Ação acrescentada com a rodada em curso** (`AbmSim.add_action`), sem recalcular: nada é sorteado antes da primeira ação, e o resultado é
   igual, bit a bit, ao de uma rodada que já nascesse com ela. Um teste confere em todos os mapas.
3. **Orçamento no motor** (`AbmConfig.budget`: doses, pessoas-dia em casa, abatidos): a medida para quando ele acaba, em toda réplica.
4. **100 réplicas** com o plano e 100 sem ação nenhuma, nas mesmas seeds, fixas por missão. Intervalo de Wilson na tela.
5. **A calibração usa sempre a seed da missão;** cada tentativa muda só a seed da rodada visível.
6. **Tela própria** (`scenes/mission_play.gd`), como o Comparador. Durante a rodada só aparece o ABM; a EDO entra na explicação final.
7. **Vacinar por lugar:** `Intervention.site` (escola ou trabalho) restringe quem recebe a dose no ABM. A EDO recebe as mesmas doses ao acaso.
8. **Arrastar no gráfico** vale no Laboratório; numa missão, as decisões são sempre no dia atual.

## Tarefas

| # | Entrega | Testes |
|---|---|---|
| 1 | Gatilho, ação em curso, orçamento, vacina por lugar | passado inalterado em todos os mapas; gatilho cai no dia da decisão; orçamento nunca passa |
| 2 | `Mission` e `MissionEvaluation` | mesma nota sempre; paralelo = sequencial; estrelas |
| 3 | Cinco missões | não agir falha; plano de referência ≥ 90%; textos conferidos |
| 4 | Tela, menu, progresso | jogar uma missão inteira por teste; cabe na janela |
| 5 | Marcas arrastáveis no gráfico do Laboratório | arrastar muda o dia; EDO e ABM acompanham |
| 6 | Janela, fps, documentos, suíte, parecer | critérios 1, 2, 7, 8, 9 e 10 |
