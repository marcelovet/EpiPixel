# Fase 4, 1ª entrega — Mundo (parecer de desenvolvimento)

**Branch:** `fase-4-mundo`. **Data:** 2026-12-24. **Design:** `docs/superpowers/specs/2026-12-24-fase-4-jogo-design.md`.

## 1. O que mudou

- **Mapa em três níveis:** geral (o de antes), ampliado e aproximado, os dois últimos com pixel art própria.
- **Mapa e população *Vila rural*:** 500 pessoas, 120 bovinos, 100 cães e 100 animais silvestres, com WAIFW 4×4 ilustrativa.
- **Ficha do indivíduo:** clicar em alguém mostra quando, onde e por quem se infectou, quantos infectou e a cadeia dele.

**O motor não mudou.** Nas 12 combinações que comparamos desde a Fase 3c, os resultados são idênticos bit a bit. O rio, os caminhos e
a aparência dos lugares são só desenho: um teste roda a *Vila rural* com e sem eles e exige as mesmas posições após 20 dias.

## 2. O que interessa à epidemiologia: a cadeia de infecção

A cadeia é lida dos eventos de infecção já registrados (`core/abm/case_history.gd`).

- **Com reinfecção** (SIS, SIRS), cada caso é ligado ao episódio do transmissor em vigor naquele instante, não ao primeiro nem ao último
  dele. "De quem veio" segue a última infecção do indivíduo clicado. "Quem veio dele" soma todos os episódios dele.
- **Casos de fora** abrem uma cadeia própria.
- **Indivíduo reposto** (morte e nascimento) recebe outro número. A ficha diz que o anterior morreu.
- **Conferência:** no SIR padrão, as cadeias dos cinco casos iniciais têm 59, 413, 49, 19 e 395 casos e somam 935, o total da rodada.

## 3. Números novos do guia (roteiros 40 a 42)

*Vila rural*, SIR, 200 dias. Casos acumulados, contando os iniciais; ABM com 20 réplicas.

| Situação | | Pessoas | Bovinos | Cães | Fauna |
|---|---|---|---|---|---|
| Padrão | EDO | 45,0 | 97,4 | 38,2 | 81,3 |
| | ABM | 13,9 | 88,2 | 16,1 | 76,2 |
| Fauna → fauna = 0 | EDO | 24,6 | 95,7 | 8,6 | 5,0 |
| | ABM | 3,8 | 31,9 | 2,4 | 5,0 |
| Fauna → bovinos e cães = 0 | EDO | 2,4 | 0 | 0 | 81,3 |
| | ABM | 3,7 | 0 | 0 | 73,8 |

A leitura que o guia sugere para a segunda linha: com só cinco animais silvestres infectados, a introdução nos bovinos muitas vezes
falha no ABM, e a EDO não representa isso. **Não isolamos a causa.** A separação espacial entre fauna e bovinos também pode contribuir,
embora a calibração mista desconte dela a diferença média de contatos entre espécies.

## 4. Pontos para avaliação

1. A regra da cadeia com reinfecção (seção 2) é a que se espera de uma árvore de transmissão?
2. A explicação do roteiro 42 se sustenta? Vale um teste que separe acaso de espaço?
3. O roteiro 40 pergunta por que casos iniciais idênticos geram cadeias de 19 e de 413 casos. A resposta esperada é o acaso, sem
   superespalhadores. A pergunta pode induzir ao erro?
4. A WAIFW da *Vila rural* (R₀ total 2,0; a fauna e os bovinos mantêm a doença, cada um com R₀ 2 sozinho) é razoável como exemplo didático?

## 5. Testes e pendências

- **Testes:** suíte completa com 232 aprovados, 0 reprovados (18 novos).
- **Desempenho:** com 2000 indivíduos na *Vila*, 60 fps nos três níveis com as réplicas concluídas. Com elas rodando, de 51 a 60, contra 53 a
  60 na versão anterior, medida na mesma hora: não piorou de forma mensurável, mas continua abaixo da meta em parte das medições.
- **Avisos no mapa ampliado:** os avisos da simulação ficam no painel de parâmetros, que some nesse nível.
- **Continuam em aberto da Fase 3:** o efeito da barreira no território dos cães e nos desvios de rotina, um possível viés de até 1% no medo
  sem atraso, e a leitura completa de Capasso & Serio, Fraser e Halloran.
