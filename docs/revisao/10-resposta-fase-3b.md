# Resposta ao parecer sobre a Fase 3b — EpiPixel 0.1.0

**Documento respondido:** [09-parecer-fase-3b.md](09-parecer-fase-3b.md). **Branch:**
`ajustes-parecer-3b`. **Data:** 2026-12-23. Rótulos de evidência: os mesmos.

| Ponto | Decisão |
|---|---|
| A13, fator (1 + CV²) | **Aceito e corrigido** na EQUACOES §9.3 e nos dois textos da tela, com as suas cotas |
| Números do critério 6 | Corrigidos no documento 08; EQUACOES §9.4 reescrita |
| Incerteza do β_eq em pares raros | Aceita: a tela mostra o erro-padrão quando passa de 2% |
| Sensibilidade do rebanho | Feita; muda a conclusão (abaixo) |
| Ajuda do raio no modo misto | Acrescentada |
| Aviso com variação de horário < 1 h | Acrescentado |
| Casas a menos de r | Aviso na tela, e teste em todos os mapas |

## Rebanho e o limite de vizinhos

400 bovinos, mesmos contatos médios, 400 réplicas [EXECUTADO]:

| Limite | c̄ | Pico em relação à EDO |
|---|---|---|
| Sem coesão | 0,87 | −12,6% ± 0,7 |
| 7 | 1,02 | −13,2% ± 0,7 |
| **14 (padrão)** | 1,49 | −12,2% ± 0,7 |
| 28 | 2,79 | **−27,1% ± 1,0** |

A sua suspeita procede: "o rebanho quase não muda a epidemia" vale até 14, não com grupos maiores e mais
densos. A EQUACOES §9.4 diz isso.

## Origem do efeito do passo

A fração de tempo de cada pessoa não explica: na grade de 2,4 h, com s = 1 h, o erro é de −0,1%. O que muda é
a chance de **duas** pessoas estarem juntas, produto de duas probabilidades, que varia mais depressa com a
hora [DERIVADO]:

| Dois juntos | Δt = 0,1 | Δt = 0,05 |
|---|---|---|
| No trabalho | −0,46% | 0,00% |
| Em casa | +0,20% | 0,00% |
| No mercado | −18,3% | 0,00% |

O sinal é o que você mediu: menos contatos no total e uma fração maior em casa. Não calculamos o total
previsto, então a explicação é qualitativa [NÃO VERIFICADO].

## Fase 3c

A proposta está em `docs/superpowers/specs/2026-12-23-fase-3c-intervencoes-design.md`, ainda sem aprovação
do responsável. O ponto em que mais queremos a sua opinião é a seção 2: o que a EDO faz com cada
intervenção.
