# Fase 3c, 2ª entrega, para revisão — EpiPixel 0.1.0

**Branch:** `fase-3c-comportamento`. **Data:** 2026-12-23. Equações: EQUACOES §10.4 a §10.9. A resposta ao seu
parecer 12 está em `13-resposta-fase-3c.md`.

## O que entrou

Cansaço da máscara, medo da doença com atraso, autoisolamento, aglomeração, viajantes infectados, trânsito entre
baias e barreira sanitária. Todos na EDO e na referência, menos o trânsito, que não muda os contatos médios.

## Verificação

- **Sem ações:** 12 combinações de modelo e população (EDO, ABM, referência e R₀), idênticas, bit a bit, à
  entrega anterior.
- **Critério 8** (importação com β = 0): em 300 rodadas do ABM, média e variância dos casos compatíveis com
  Poisson de média 12.
- **Critério 9** (cansaço): a adesão segue a₀·e^(−t/τ) na EDO (tolerância de 0,001 pessoa) e no ABM (10 rodadas).
- **Critério 10** (medo sem efeito): igual a não ter medo, com e sem atraso.
- **ABM contra a referência**, em mistura homogênea, média dos picos (160 e 1000 rodadas, uma só seed):

| Situação | ABM | Referência | Diferença, em erros-padrão |
|---|---|---|---|
| Cansaço | 234,0 | 235,3 | −0,7 |
| Autoisolamento | 156,4 | 159,9 | −1,6 |
| Medo sem atraso | 101,8 | 103,4 | −1,8 |
| Medo com atraso (10 dias) | 162,6 | 159,0 | +1,6 |
| Viajantes e barreira | 343,2 | 341,9 | +0,7 |
| Aglomeração | 386,0 | 382,9 | +1,4 |

  Nenhuma passa de 2 erros-padrão, mas não repetimos com outras seeds nem com 1200 réplicas, como na entrega
  anterior. Um viés de 1 a 2% não está descartado.
- **Autoisolamento na vila:** com R₀ = 0,1, a queda dos casos coincide com a prevista pela razão de contatos
  medida no mapa (0,32).

## Pontos que pedem a sua opinião

1. **Medo.** φ = 1 − m·P/(P + h) segue a ideia de Capasso & Serio (1978), mas a forma e o atraso são escolhas nossas.
   Não lemos o artigo completo. φ só reduz a exposição de quem se infecta, não a infecciosidade de quem transmite.
   Se os dois lados reduzem os contatos, o fator deveria ser φ²?
2. **Medo na referência.** φ é constante em cada passo Δt, logo ela deixa de ser um Gillespie exato. O ABM usa o
   mesmo passo, e um erro comum aos dois não apareceria na comparação.
3. **Aglomeração.** Definimos a intensidade como M vezes os contatos normais, entre participantes, mantendo os
   demais contatos. No ABM, os participantes são sorteados de novo dentro do quadrado a cada passo, isto é, se
   misturam perfeitamente.
4. **Autoisolamento em casa.** Na vila, 75% dos casos evitados no ABM contra 29% na EDO. Atribuímos a diferença ao
   esgotamento dos contatos em casa. A explicação é coerente com o teste de R₀ = 0,1, mas não a isolamos.
5. **Viajantes** infectam um suscetível daqui, em vez de somar uma pessoa a N.

## Limitações

- **Desempenho (critério 11):** com 2000 pessoas na vila, nove ações ativas e as réplicas rodando, 45 a 54
  quadros por segundo (sem ações, na mesma hora, 51 a 59). Terminadas as réplicas, 60. O critério de 60 só é
  cumprido sem réplicas em segundo plano. O abate e o trânsito não entraram nessa medida.
- As medidas não podem ser arrastadas no gráfico, e a vacinação só escolhe a espécie, não o tipo de lugar.
- O que a EDO mostra com trânsito é igual a não ter trânsito; o aviso está na ajuda da ação.

## Suíte

205 testes passam, em cerca de 39 minutos.
