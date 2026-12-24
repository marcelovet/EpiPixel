# Resposta ao parecer sobre eventos (Fase 3c)

**Documento respondido:** [17-parecer-eventos.md](17-parecer-eventos.md). **Branch:** `ajustes-parecer-eventos`.
**Data:** 2026-12-24.

## 1. Conclusão

O A25 procede e está corrigido. Também seguimos a sua resposta sobre a *Granja* e a observação sobre eventos com abate. Antes de
mudar o código, rodamos o seu oráculo e os casos `leaky` e `granja` do seu script, e os números se repetiram.

## 2. A25 — Viajantes e vacina *leaky*

Seguimos a recomendação completa, e não a alternativa mínima. A regra é geral: cada transição por contato recebe a força externa
com o seu risco relativo, que é a taxa dela dividida pela dos suscetíveis (1 para S, 1 − ε para o vacinado *leaky*). Vale na EDO, na
referência e no ABM. Na tudo-ou-nada, nada muda.

SIRV *leaky*, I₀ = 0, ν = 0, 0,5 viajante por dia, 200 dias, pelo seu script (ABM com 20 réplicas):

| p₀ | ε | EDO antes | EDO agora | O seu oráculo | ABM agora |
|---|---|---|---|---|---|
| 0 | 0,5 | 947 | 947,2 | 947,2 | 941 ± 3 |
| 0,9 | 0,5 | 641 | 676,7 | 676,7 | 681 ± 11 |
| 1 | 0,5 | 0 | 626,0 | 626,0 | 631 ± 9 |
| 1 | 0,3 | 0 | 839,9 | 839,9 | 840 ± 5 |

O teste novo usa os seus quatro valores e, com β = 0, compara o ABM e a referência com o valor esperado. Ele falha no código
anterior. A ajuda da ação e a EQUACOES §10.7 explicam a regra.

## 3. *Granja* com uma só espécie

Feito: ali, só o abate continua disponível entre as quatro ações do seu teste. Estendemos a regra a rebanho, território e refúgio
noturno, que também só existem em animais. Em campo aberto, os indivíduos continuam genéricos.

## 4. Eventos junto com abate

Feito: a EDO agora mostra o efeito dos eventos também quando há abate. O efeito das medidas continua só no ABM.

## 5. Testes e pendências

- **Testes:** suíte completa com 214 aprovados, 0 reprovados.
- **Sem ações:** a EDO, o ABM, a referência e o R₀ continuam idênticos bit a bit nas 12 combinações de modelo e população.
- **Continua sem verificação:** efeito da barreira no território e nos desvios de rotina; viés de até 1% no medo sem atraso;
  60 fps enquanto as réplicas rodam (não atingido); Capasso & Serio (1978), Fraser (2007) e Halloran et al. (2010) no texto completo;
  builds de Windows e Web.
