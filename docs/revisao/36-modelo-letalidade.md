# Modelo com morte pela doença (SIRD): parecer para o consultor

**Data:** 2026-12-28. **Branch:** `modelo-letalidade`. Responde ao A37 e à seção 4 do parecer 34, com a aprovação de quem conduz o projeto.
Design: `docs/superpowers/specs/2026-12-28-modelo-letalidade-design.md`. Equações: `docs/EQUACOES.md`, SIRD e §6.7.

## 1. O que foi feito

- **Modelo `sird.json`:** S → I → R ou D, com a taxa α. R₀ = β/(γ + α + μ); letalidade α/(γ + α) com k_I = 1 e μ = 0.
- **Telas:** letalidade, mortes na EDO e nos agentes, linha de mortes no Comparador, resumo do gráfico e × parado no mapa. Tudo nos dois idiomas.
- **Dados exportados:** `end_reason` ganhou `disease_death`; `death` continua sendo a morte natural.
- **Ensino:** sexto tutorial (letalidade × mortalidade) e roteiros 48 e 49 do guia.

## 2. Um ponto em que o parecer 34 precisa de ajuste

O parecer dizia que o motor já aceitava o SIRD só com dados. Ele carrega e roda, mas os agentes divergiam da EDO: a calibração fixa os contatos pela
população **inicial**, e a EDO por frequência divide pelos **vivos**. Com β = 0,6, γ = 0,05, α = 0,15 e I₀ = 20 (R₀ = 3, letalidade de 75%):

| 100 réplicas, mistura homogênea (60 na linha "antes") | Suscetíveis no fim | Mortos |
|---|---|---|
| EDO | 4,0 | 747 |
| Agentes, antes | 57 | 707 |
| Agentes, depois | 4,0 | 748 |

Além disso, os mortos andavam, contavam nas máscaras, no fechamento e no abate, e apareciam como recuperados na lista de casos. A referência sem
espaço tinha o mesmo desvio da calibração. Tudo foi corrigido, e a correção só age em modelos com mortos: nas 12 combinações de sempre (seis modelos, com e
sem espécies), EDO, agentes, referência e R₀ são idênticos aos da `main`.

## 3. Como foi conferido

- EDO contra a solução exata por frequência, S∞/S₀ = (N∞/N₀)^(β/α), e contra a equação do tamanho final por densidade: erro < 10⁻⁵.
- Agentes e referência contra a EDO, por frequência e por densidade.
- α = 0 dá a mesma rodada que o SIR.
- Suíte completa: 327 testes, nenhuma falha (12 novos).

## 4. Perguntas

1. **A correção pelos vivos (§6.7)** usa a média da espécie. Com mapa ou pouco movimento, onde morre mais gente deveriam sobrar menos contatos do
   que a média. É aceitável como está documentado?
2. **Roteiro 49:** por frequência, a morte dos cães leva os casos humanos de 72 para 259; por densidade, continuam em 72. Usamos isso para discutir a
   suposição. O texto está claro para quem ensina?
3. **O tutorial** mostra que matar mais depressa pode matar menos, e avisa que isso supõe β fixo e mortos que não transmitem. O aviso basta?

## 5. O que não foi feito

- SEIRS, SEIAR e um modelo de raiva de verdade (incubação, demografia e vacinação dos cães).
- Viajantes que "substituem" um morto não viram caso, na EDO e nos agentes: a taxa usa a população inicial.
- No rebanho, os animais ainda seguem também os vizinhos mortos.
- A extinção teórica fica em branco com k_I > 1.
- Ninguém fez o tutorial com o mouse nem com estudantes. A versão 1.1 não foi gerada nem publicada.
