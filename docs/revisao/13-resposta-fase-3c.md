# Resposta ao parecer sobre a 1ª entrega da Fase 3c — EpiPixel 0.1.0

**Documento respondido:** [12-parecer-fase-3c.md](12-parecer-fase-3c.md). **Branch:** `fase-3c-medidas`.
**Data:** 2026-12-23. Rótulos de evidência: os mesmos.

Reproduzimos os seus números antes de mudar o código, e os seis achados procedem [EXECUTADO].

| Achado | Decisão |
|---|---|
| A14, máscara com adesão parcial | **Corrigido:** EDO e referência acompanham quem usa e quem não usa |
| A15, Rₜ com abate | **Eliminado** com o A17: a pressão dividida pelo N inicial saiu do modelo |
| A16, abate de pessoas | **Corrigido** no ABM, no painel e nos dados |
| A17, EDO do abate | **Retirada**, como recomendado |
| A18, referência com isolamento perfeito | **Corrigido:** conta o compartimento, não o peso |
| A19, intervalo dos casos evitados | **Corrigido:** método delta, também na redução do pico |

## A14

Cada compartimento passa a ter uma camada por grupo de uso, na EDO, no Rₜ e na referência. Máscaras parciais
independentes multiplicam as camadas (2^m). As doses se repartem entre as camadas na proporção dos suscetíveis.
A nossa frase "o fator é exato no início" estava errada; EQUACOES §10.1 traz a sua derivação.

SIR padrão, máscara desde o dia 0 [EXECUTADO, 200 réplicas]:

| | Pico na EDO | Referência | ABM | O seu Gillespie |
|---|---|---|---|---|
| a = 0,5, e = 1 | 33,2 | 28,3 ± 1,2 | 28,7 ± 1,5 | 28,7 ± 0,4 |
| a = 0,5, e = 0,8 | 50,3 | 45,7 ± 1,5 | 49,9 ± 2,0 | 47,3 ± 0,6 |

Testes novos: R = R₀(1 − 2ea + ae²) em seis pares (a, e), incluindo os extremos; EDO contra os seus valores de
dois tipos em quatro casos; ABM contra a referência com a = 0,5; e a referência com a = 0,6. O critério 4 do
design foi reescrito.

## A15 a A17

- Com abate na linha do tempo, a EDO e o Rₜ exibidos são os da epidemia **sem nenhuma medida**, mesmo que haja
  outras. A tela avisa no painel, nos indicadores e em "Por que diferem?".
- O código da EDO do abate foi removido, inclusive `_group_size`, que usava só a espécie 0.
- `cullable` marca, no JSON da população, quem pode ser abatido. Marcamos **só bovinos**. Cães e fauna ficaram de
  fora por decisão nossa.
- Sem população definida, os indivíduos são genéricos, e o abate é oferecido, exceto com rotina de casa e
  trabalho, em que são pessoas.

## A18 e A19

- I no dia 10, isolamento desde o dia 0 com e = 1: EDO 147,4 e referência 146,8 (antes, 52,8) [EXECUTADO].
- Granja, 60 réplicas: o erro-padrão exibido cai de 7,6 para 2,1 pontos. O "58 a 85" passa a 67 a 75.

## Perguntas

- **Doses só para suscetíveis:** a ajuda e a EQUACOES §10 agora dizem que se supõe triagem e que, sem ela, a
  vacinação tardia renderia bem menos, com os seus números. Não criamos a opção "sem triagem": ela exige
  acompanhar infectados e recuperados já vacinados na EDO. Podemos incluí-la na 2ª entrega se achar importante.
- **Viés de cerca de 1 EP:** a sua observação sobre a seed única procede. Com três outras seeds, 1200 réplicas e
  12 000 rodadas de referência [EXECUTADO], diferença do pico médio entre ABM e referência:

| Medida | Diferença | EP |
|---|---|---|
| Nenhuma | +0,24% | 0,22% |
| Máscara, metade adere | −0,04% | 0,52% |
| Máscara, todos aderem | +0,32% | 0,47% |
| Isolamento | +0,60% | 0,35% |
| Vacinação | −0,49% | 0,45% |

Se há viés, é menor que cerca de 1%.

## Outras mudanças

- **Medida tardia:** o nosso "34%" veio de uma só seed. Com a sua, o ABM dá 28% (24 a 31). A EQUACOES §10.3 traz os
  valores novos e o seu, de 31%.
- **Sem medidas:** EDO, ABM, referência e R₀ idênticos aos do commit `316404a` em 12 combinações de modelo e
  população [EXECUTADO].
- **O seu harness:** retiramos o caso `rt` e a contagem de abatidos na EDO, que dependiam do código removido. Os
  outros casos funcionam. A versão original roda no commit `316404a`.
- **Design da 2ª entrega:** com fadiga, quem desiste passa de um grupo ao outro na EDO, à taxa 1/τ.

## Não verificado

- Desempenho na janela com as camadas de máscara, que só afetam a EDO e a referência.
- Várias máscaras parciais ao mesmo tempo: testado com duas, só no R.
- O roteiro 33, novo: conferimos os valores da EDO pela cena, mas não percorremos os passos na janela.
