# Fase 3c — Intervenções e eventos (proposta de design)

**Situação: aprovado pelo usuário em 2026-12-23.** Implementação em duas entregas (seção 6).

## Intenção

O estudante passa a agir sobre a epidemia. Três perguntas:

1. Quanto cada medida reduz o Rₜ, e quando ela chega tarde demais?
2. Por que a mesma medida funciona na EDO e falha no ABM, ou o contrário?
3. O que acontece quando as pessoas se cansam, têm medo ou não aderem?

**Fora do escopo:** missões, pontuação e orçamento de jogo (Fase 4); contaminação ambiental.

## 1. Linha do tempo de ações

Uma lista de ações, cada uma com tipo, alvo, intensidade, dia da decisão, **atraso** até valer, duração e
custo. A mesma lista alimenta a EDO, o ABM e a referência estocástica. Sem ações, os resultados são idênticos
aos atuais, bit a bit. Exemplos em `data/cenarios/*.json`.

## 2. Cada medida e o seu correspondente na EDO (a decisão mais importante)

| Medida | No ABM | Na EDO |
|---|---|---|
| Vacinação, com estoque e doses por dia | Doses para indivíduos sorteados no alvo (espécie ou tipo de lugar) | Fluxo de suscetíveis para vacinados, limitado pelas doses |
| Máscara | Quem adere transmite e se infecta menos | Dois grupos, quem usa e quem não usa: R = R₀(1 − 2ea + ae²). *Revisto (parecer 12, A14)* |
| Isolamento e testagem | Casos detectados param de circular após o atraso | Infecciosos detectados à taxa δ deixam de transmitir em proporção à eficácia |
| Fechar lugares | Quem iria ao lugar fica em casa | β_eq recalculado com os contatos do mapa **com o lugar fechado** |
| Barreira sanitária | Sem saídas, desvios ou trânsito | β_eq recalculado com o movimento restrito |
| Despovoamento sanitário | Retira a baia ou o grupo dos casos detectados | Não representado: a EDO mostra a epidemia sem medidas, e a tela avisa. Só espécies de criação. *Revisto (A16, A17)* |

Princípio: quando a medida muda **contatos**, a EDO recebe o β do novo mapa, medido como na 3b. Quando muda a
**transmissão por contato**, recebe um fator. Quando depende de **quem está perto de quem**, a EDO não a
representa, e a tela diz isso.

## 3. Comportamento

- **Adesão:** cada pessoa adere com probabilidade a; a adesão cai com o tempo, a(t) = a₀·e^(−t/τ) (fadiga).
  Na EDO, quem desiste passa do grupo que usa para o que não usa, à taxa 1/τ.
- **Percepção de risco:** a mobilidade cai com a prevalência percebida, com atraso. Também na EDO, como β(I
  atrasado); pode gerar ondas.
- **Autoisolamento:** uma fração dos casos fica em casa, após um atraso.
- **Eventos:** aglomerações num dia e lugar, viajantes infectados (importação) e trânsito de animais entre
  baias.

## 4. Interface

- Faixa de ações sob o gráfico: acrescentar, arrastar no tempo e ajustar. Marcas verticais nos gráficos.
- **Comparação com "sem intervenção"** (mesma seed): casos evitados, redução do pico e atraso do pico, com
  intervalo das réplicas pareadas.
- Custos sem juízo de valor: doses, pessoas-dia em casa, animais abatidos.

## 5. Critério de aceite (testes headless)

1. Sem ações, resultados idênticos aos atuais, bit a bit.
2. Em mistura homogênea, o ABM com cada medida de fator (vacina, máscara, isolamento) coincide com a referência
   estocástica com a mesma linha do tempo.
3. Vacinar p·N antes de t = 0 dá o mesmo que a cobertura inicial p₀; acima da cobertura crítica, R_v < 1.
4. Máscara: R = R₀(1 − 2ea + ae²), e ABM = referência com 0 < a < 1. *Revisto (A14)*
5. Isolamento perfeito e imediato: nenhuma transmissão após a detecção.
6. O estoque nunca fica negativo, e doses aplicadas = queda do estoque.
7. Fechar um lugar: nenhuma infecção nele; a incidência no dia seguinte é a da EDO com o novo β_eq.
8. Importação sem transmissão local (β = 0): casos ~ Poisson com a média dada.
9. Fadiga: a adesão média observada segue a curva.
10. Percepção de risco com atraso zero e efeito zero: igual a não ter.
11. 2000 agentes, com todas as medidas: 60 fps na janela.

## 6. Entregas

1. **Medidas:** linha do tempo, vacinação, máscara, isolamento, fechamento, despovoamento e comparação.
2. **Comportamento e eventos:** adesão com fadiga, percepção de risco, autoisolamento, aglomerações, viajantes,
   trânsito e barreira.

## 7. Riscos

- **Calibrar cada configuração de lugares** leva de 0,2 a 0,7 s. Só recalcular quando a configuração mudar, e
  guardar os resultados.
- **Vacina em modelos sem compartimento V.** Proposta: as medidas de vacina só aparecem nos modelos SIRV.
