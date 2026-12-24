# Parecer sobre a resposta de comportamento e eventos (Fase 3c)

**Documento avaliado:** [16-resposta-comportamento.md](16-resposta-comportamento.md). **Versão:** `237b5fd` (`master`).
**Data:** 2026-12-23.

## 1. Conclusão

**A20 a A24 estão resolvidos.** Os números dos roteiros 38 e 39 se repetem pela interface. Há um achado novo, de gravidade
baixa: com a vacina *leaky*, os viajantes nunca viram caso entre os vacinados (A25). Nada impede o uso com estudantes.

## 2. Achados anteriores

| Achado | Verificação | Situação |
|---|---|---|
| **A20** Viajantes | Meu oráculo: 942 casos; o teste da equipe usa esse alvo e passa. Com duas espécies e β = 0, o ABM reparte os casos como a EDO: 72,2 ± 1,0 e 109,1 ± 1,2, contra 72,5 e 108,8 [EXECUTADO] | Resolvido |
| **A21** Trânsito | 5,992 ± 0,007 contatos com trânsito e 6,001 ± 0,004 sem; companheiros de baia: 14,88 nos dois casos [EXECUTADO] | Resolvido |
| **A22** Só pessoas | *Fauna e bovinos*: 613 casos sem ação, com *ondas* e com *cansaço* [EXECUTADO]. Incluir a aglomeração na lista foi acertado | Resolvido |
| **A23** Aglomerações | Duas simultâneas: R = 9 na EDO [EXECUTADO]. EDO e ABM usam a mesma função [INSPECIONADO] | Resolvido |
| **A24** Comparação | Os eventos ficam nos dois lados; o efeito deles aparece à parte [EXECUTADO, INSPECIONADO] | Resolvido |

O teste binomial está correto [DERIVADO]: com chegadas de Poisson repartidas ao acaso, cada pessoa recebe uma Poisson de média ρt/N,
independente das outras. Logo p = 1 − e^(−ρt/N), e os casos são Binomial(N, p).

A troca de baias também dá a taxa certa [DERIVADO]: cada animal inicia trocas à taxa θ/2 e é escolhido à taxa θ/2.

**Roteiros, pela interface, com 100 réplicas** [EXECUTADO]. Todos os valores coincidem com os do documento 16:

| Situação | EDO | ABM |
|---|---|---|
| 38: casos a mais pelos viajantes | +947 | +946 (944 a 948) |
| 38: a barreira evita | 0,6% | 1,4% (0,4 a 2,5%) |
| 38: dia do pico, sem e com barreira | 34 e 45 | 35 e 73 |
| 38: casos de fora, sem e com barreira | — | 20,3 e 3,7 |
| 39: casos a mais pelo trânsito | 0 | +737 (721 a 753) |
| 39: a barreira evita | 0% | 60% (56 a 64%) |

## 3. Achado novo

### A25 — Baixa. Na vacina *leaky*, o viajante nunca vira caso no lugar de um vacinado

O viajante só vira caso se o sorteado está em S (`core/abm/abm_control.gd`, `_import`; `core/model/compiled_model.gd`,
`exposure_transition` e `_build_modifiers`). Na vacina *leaky*, porém, o vacinado também se infecta, com risco 1 − ε. A
EQUACOES §10.7 diz que a regra equivale a uma força de infecção externa ρ/N. Para isso, V também deveria receber (1 − ε)·ρ/N.

SIRV *leaky*, I₀ = 0, ν = 0, sem perda de proteção, 0,5 viajante por dia, 200 dias [EXECUTADO]:

| p₀ | ε | R_eff inicial | EDO do jogo | ABM do jogo (20 réplicas) | Com (1 − ε)·ρ/N em V |
|---|---|---|---|---|---|
| 0 | 0,5 | 3,00 | 947 | 941 ± 3 | 947 |
| 0,9 | 0,5 | 1,65 | 641 | 604 ± 25 | 677 |
| 1 | 0,5 | 1,50 | **0** | **0** | **626** |
| 1 | 0,3 | 2,10 | **0** | **0** | **840** |

Com cobertura total, o jogo mostra que a doença não entra, embora R_eff > 1. É a lição oposta à da vacina *leaky*. O efeito só
é grande com cobertura quase total e vacina fraca; com os padrões (p₀ = 0, ε = 0,9), é pequeno. Por isso a gravidade é baixa.

**Recomendação.** Na EDO e na referência, acrescentar o fluxo V → infectado à taxa (1 − ε)·ρ/N. No ABM, se o sorteado é um
vacinado *leaky*, ele vira caso com probabilidade 1 − ε. Na tudo-ou-nada, nada muda. Alternativa mínima: declarar na ajuda e na §10.7.

## 4. Resposta à pergunta da equipe

**Indivíduos genéricos na *Granja*:** as ações de pessoas deveriam sair. Quem vive em baia é animal de criação, e *máscara em animais
confinados* é o que o A22 quis evitar. Há também uma incoerência: com *Uma espécie*, o abate já some quando há rotina de casa e
trabalho, porque "aí são pessoas" (`scenes/main.gd`, `_can_cull`). A regra simétrica é: com confinamento, são animais. Hoje, na
*Granja*, máscara, medo, aglomeração e abate estão disponíveis ao mesmo tempo [EXECUTADO]. Em campo aberto, genérico está bem.

## 5. Observação, sem virar achado

- **Eventos junto com abate:** a tela omite a EDO também no efeito dos eventos. Essa comparação não tem medidas, então a EDO
  poderia mostrá-la.

## 6. Suíte e pendências

- **Suíte completa:** 211 testes aprovados, 0 reprovados [EXECUTADO], com um processo por arquivo de teste.
- **Não verificado:** desempenho e aparência na janela; efeito da barreira no território e nos desvios de rotina; identidade bit a
  bit das 12 combinações sem ações; possível viés de até 1% no medo sem atraso; Capasso & Serio (1978), Fraser (2007) e
  Halloran et al. (2010), referências a confirmar; builds de Windows e Web.

## 7. Reprodução

```bash
python3 -I docs/revisao/oraculo_comportamento.py leaky
```

```bash
CASO=leaky godot --headless --path . -s docs/revisao/harness_eventos.gd
```

Outros casos: `especies`, `roteiro38`, `roteiro39` e `granja`. A21 a A23: `harness_comportamento.gd`, casos `transito` e `alvos`.
