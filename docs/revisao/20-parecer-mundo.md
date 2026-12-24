# Parecer sobre os ajustes de eventos e a 1ª entrega da Fase 4 (Mundo)

**Documentos avaliados:** [18-resposta-eventos.md](18-resposta-eventos.md) e [19-fase-4-mundo.md](19-fase-4-mundo.md), e a avaliação das
missões na proposta da Fase 4. **Versão:** `7daad87` (`fase-4-mundo`). **Data:** 2026-12-24.

## 1. Conclusão

**O A25 está resolvido**, e a *Granja* também. A explicação do roteiro 42 (o acaso na introdução) **está certa**: isolei o acaso do
espaço, e o mapa não acrescenta efeito mensurável nos bovinos além do β médio. Mas o número do guia não se sustenta: a média é cerca
de **14** bovinos, e não 32 (A26). Há mais dois achados, ambos baixos (A27 e A28). Nada impede o uso com estudantes, mas o A26 deve
ser corrigido antes de usar o roteiro 42.

## 2. Itens anteriores

| Item | Verificação [EXECUTADO] | Situação |
|---|---|---|
| **A25** Viajantes e *leaky* | EDO: 947,2, 676,7, 626,0 e 839,9 casos, iguais ao meu oráculo. ABM: 941 ± 3, 681 ± 11, 631 ± 9 e 840 ± 5 | Resolvido |
| *Granja* com uma espécie | Das quatro ações, só o abate fica disponível. Estender a regra a rebanho, território e refúgio é correto | Resolvido |
| Eventos junto com abate | Há teste, e ele passa | Resolvido |

## 3. Achados novos

### A26 — Média. O roteiro 42 usa uma média de 20 réplicas que não é representativa

Com fauna → fauna = 0, cada rodada ou falha (0 a poucos bovinos) ou vira surto (cerca de 90). A média de 20 rodadas assim oscila muito:
reamostrando as minhas 200, 95% das médias de 20 ficam entre 0,4 e 29. O valor da equipe, 31,9, seria raro (1,5%).

| Fauna → fauna = 0 | Bovinos, casos | Rodadas com surto (≥ 12 bovinos) |
|---|---|---|
| EDO | 95,7 | — |
| ABM no mapa, documento 19 (20 réplicas) | 31,9 | — |
| **ABM no mapa (200 réplicas)** | **13,8 ± 2,3** | 15% |
| ABM em mistura homogênea, mesmos β equivalentes (120) | 14,7 ± 3,1 | 17% |
| Meu Gillespie, sem espaço (4000) | 14,3 ± 0,5 | 15% |

No cenário padrão, obtive 77,7 ± 4,1 bovinos (80 réplicas), contra 88,2 no documento.

**Recomendação.** Trocar "de 88 para 32" por "de cerca de 80 para cerca de 14", e dizer o que a média esconde: *em 85% das rodadas, quase
nenhum bovino adoece; nas outras, cerca de 90*. É essa a lição sobre a EDO. Refazer a tabela da seção 3 com ao menos 200 réplicas e
erro-padrão.

### A27 — Baixa. Com reinfecção, a ficha conta pessoas, mas diz "casos"

`CaseHistory.descendants` guarda cada indivíduo uma vez; `infected` conta cada infecção. A ficha mostra os dois na mesma frase:
"Infectou %d; a cadeia que saiu dele tem %d casos". No SIS padrão, em 100 dias [EXECUTADO]:

- as cadeias dos cinco casos iniciais somam 2758 "casos", e a rodada teve 5637 infecções;
- um indivíduo aparece com 3 infecções diretas e uma cadeia de 2 casos.

No SIR, as duas contagens coincidem. **Recomendação.** Contar os eventos na cadeia (o destaque no mapa continua por indivíduo), ou
escrever "alcançou %d indivíduos". A primeira opção mantém a conferência "a soma das cadeias é o total de casos" em todo modelo.

### A28 — Baixa. O roteiro 41 generaliza a partir de uma rodada atípica

O guia diz que, "nesta seed", 17 dos 18 casos humanos vieram de bovinos. O número está certo [EXECUTADO]. Mas em 80 seeds, a origem dos casos
humanos é: **44% bovinos, 34% outras pessoas, 15% cães e 7% fauna**. Só 5% das rodadas com ao menos 5 casos têm 90% ou mais vindos de bovinos.
O estudante concluiria que quase não há transmissão entre pessoas.

**Recomendação.** Dar a proporção média ao lado da rodada, ou pedir que o estudante repita com outras seeds.

## 4. Respostas às quatro perguntas

1. **Cadeia com reinfecção:** a regra está certa. Ligar cada caso ao episódio do transmissor em vigor é o que define uma árvore de
   transmissão. Falta só contar os episódios (A27).

2. **Roteiro 42:** a explicação se sustenta. O teste que separa acaso de espaço é a tabela do A26: tirando o espaço e mantendo os β, nada muda.
   A conta [DERIVADO]: no mapa, o β de fauna para bovinos cai de 0,2 para 0,0058, porque quase não se encontram. Cada animal silvestre infecta
   em média 0,0058 · 120/100 ÷ 0,1 = 0,07 bovino, e os cinco juntos, 0,35. Em 72% das rodadas, não há nenhuma introdução; e cada introdução
   ainda se extingue com probabilidade 1/R₀ = 1/2. A chance de surto prevista é 1 − (1 + 0,07 · ½)⁻⁵ ≈ 16%, contra 15% observados.
   - O espaço age, portanto, pelo β médio, que a EDO também usa. O que a EDO não tem é o acaso.
   - **Nas pessoas e nos cães, é diferente.** No cenário padrão, sem espaço seriam 37,6 e 31,6 casos; no mapa, são 17,7 ± 1,3 e 16,9 ± 1,2.
     Ali, a estrutura do mapa reduz os casos. Uma explicação provável é que só parte das pessoas trabalha no pasto e que os
     contatos se repetem, mas não a isolei. O guia não deve atribuir essa diferença ao acaso.

3. **Roteiro 40:** a pergunta é boa, e a resposta é o acaso. Cadeias muito desiguais são o normal: no meu cálculo sem espaço nem
   superespalhadores, a maior das cinco tem em média 60% dos casos, e em 77% das rodadas alguma tem zero (no ABM, 58% e 80%, em 60 seeds). Para não
   induzir ao erro, a resposta deve dizer de onde vem o acaso: a duração da infecção varia (exponencial), e as primeiras transmissões se
   multiplicam. Vale acrescentar: "Ter uma cadeia de 413 não faz dele um superespalhador: veja quantos ele infectou **diretamente**."

4. **WAIFW da *Vila rural*:** razoável, com três ressalvas.
   - Os β digitados não são os do mapa: fauna → bovinos vale 0,2 na matriz e 0,006 na prática, 35 vezes menos. O roteiro 42 depende disso e deve
     apontar o quadro de fatores.
   - Cães com R₀ exatamente 1 são o caso crítico. Para a lição "hospedeiro que não mantém a doença", 0,05 a 0,07 seria mais claro.
   - Os bovinos nunca infectam a fauna. É legítimo num exemplo hipotético, mas a descrição deveria dizer que a transmissão tem um só sentido.

## 5. Sobre a avaliação das missões (antes da 3ª entrega)

São recomendações, não achados: nada disso foi implementado.

1. **Decidir vendo, avaliar às cegas.** O jogador reage à *sua* epidemia, em dias do calendário. Nas 40 réplicas, a epidemia começa antes ou
   depois, e o mesmo dia pode ser cedo ou tarde demais. Um bom plano reativo seria reprovado por isso, e não por má decisão. Alternativas:
   gravar a ação com um gatilho ("quando houver 20 infecciosos"), ou usar I₀ alto o bastante para sincronizar as réplicas.
2. **Extinção por acaso.** Em missões com poucos casos iniciais, não fazer nada pode "dar certo" em parte das réplicas, como nos bovinos acima
   (85%). A tela deveria mostrar o sucesso de não agir, nas mesmas seeds, ao lado do sucesso do plano.
3. **O limiar de 80% é incerto.** Com 32 acertos em 40 como corte [DERIVADO], um plano com 75% de sucesso real passa em 30% dos sorteios de seeds,
   e um de 85% é reprovado em 13%. Seeds fixas tornam a nota repetível, não exata. Bastaria mostrar o intervalo, ou usar 100 réplicas.
   Os planos de referência devem ficar longe do corte (≥ 90%).

## 6. Suíte e pendências

- **Suíte completa:** 232 testes aprovados, 0 reprovados [EXECUTADO], com um processo por arquivo.
- **Arte e simulação:** o teste que compara a *Vila rural* com e sem cenário passa, e aparência e cenário só são lidos pelo desenho [INSPECIONADO].
- **Não verificado:** aparência e uso do mapa ampliado e da ficha na janela; desempenho; identidade bit a bit das 12 combinações; causa da
  diferença em pessoas e cães; e as pendências anteriores (barreira no território, medo sem atraso, leitura dos três artigos, builds).

## 7. Reprodução

```bash
CASO=edo godot --headless --path . -s docs/revisao/harness_vila_rural.gd
```

```bash
CASO=abm VAR=fauna0 MISTURA=0 SEED=1000 REPS=50 godot --headless --path . -s docs/revisao/harness_vila_rural.gd
```

```bash
python3 -I docs/revisao/oraculo_vila_rural.py
```

Outros casos do harness: `guia` (roteiros 40 e 41), `cadeias` e `sis`. Nas 200 réplicas, usei as seeds 1000, 2000, 3000 e 4000, com 50 cada.
