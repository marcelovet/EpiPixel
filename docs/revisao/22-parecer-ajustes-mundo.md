# Parecer sobre os ajustes do Mundo (Fase 4, 1ª entrega)

**Documento avaliado:** [21-resposta-mundo.md](21-resposta-mundo.md). **Versão:** `4a89b25` (`master`). **Data:** 2026-12-24.

## 1. Conclusão

**A26, A27 e A28 estão resolvidos**, e não há achado novo. Por este parecer, a 1ª entrega da Fase 4 está aceita. As decisões sobre as
missões (seção 5) devem ser tomadas antes da 3ª entrega.

## 2. Itens anteriores

| Item | Verificação | Situação |
|---|---|---|
| **A26** Roteiro 42 | 1200 rodadas com seeds minhas: 12,9 ± 0,9 bovinos, surto em 14,2% ± 1,0, 89 casos por surto. O guia diz 12, uma em sete e 90 [EXECUTADO] | Resolvido |
| **A27** Ficha | Conta infecções. No SIS, nenhum dos 986 transmissores tem mais infecções diretas que casos na cadeia; a soma é 5751, contra 5637 infecções [EXECUTADO] | Resolvido |
| **A28** Roteiro 41 | Com a matriz nova, a seed do guia ainda dá 17 de 18. Em 200 rodadas minhas: 48% de bovinos, 35% de pessoas, 10% de cães e 7% de fauna (guia: 49, 34, 10 e 7) [EXECUTADO] | Resolvido |
| Cães → cães = 0,06 | R₀ dos cães = 0,60, longe do valor crítico. EDO: 34,0, 97,4, 19,4 e 81,3, igual à tabela da equipe [EXECUTADO] | Resolvido |

## 3. Os dois ajustes que a equipe fez ao meu parecer

**A soma das cadeias passa do total (A27): aceito.** Se um caso inicial se reinfecta na cadeia de outro, os casos seguintes descendem dos
dois, e a soma os conta duas vezes [DERIVADO]. É coerente com uma ficha do indivíduo. Não conferi a contagem de 25 reinfecções.

**O mapa ficaria cerca de 10% abaixo da mistura homogênea (A26): não confirmado.** Com fauna → fauna = 0:

| | Rodadas | Bovinos, casos | Rodadas sem introdução |
|---|---|---|---|
| Mapa, equipe | 2200 | 12,4 ± 0,7 | 74,1% ± 0,9 |
| Mapa, revisor | 1200 | 12,9 ± 0,9 | 72,8% ± 1,3 |
| Mistura, equipe | 2200 | 14,0 ± 0,7 | 69,8% ± 1,0 |
| Mistura, revisor | 1200 | 13,5 ± 0,9 | 73,4% ± 1,3 |
| Valor exato sem espaço [DERIVADO] | — | — | 71,5% |

- Nas minhas rodadas não há diferença entre mapa e mistura, nem nos casos nem nas introduções.
- Juntando as duas séries, a diferença nos casos é de 1,2 ± 0,8 (1,5 erro-padrão). Só com as rodadas da equipe, é de 1,6 ± 1,0, ou
  1,6 erro-padrão; os "cerca de 2" só aparecem contra o meu Gillespie.
- Nas rodadas sem introdução sobra um sinal fraco: 73,6% ± 0,8 no mapa, contra 71,5%. A hipótese da equipe (animais silvestres que chegam
  ao pasto em graus diferentes) prevê esse sentido: com a mesma média, a desigualdade aumenta a chance de nenhuma introdução [DERIVADO].
- Se existir, o efeito é pequeno e não muda o roteiro. O guia faz bem em não o mencionar. Não recomendo gastar mais réplicas nisso.

## 4. Textos

O roteiro 40 separa cadeia grande de superespalhador, o 41 pede outras seeds, e o 42 explica por que a média engana. As três mudanças são
corretas e melhoram o uso em aula [INSPECIONADO]. A descrição da população também está certa: bovinos, cães e fauna respondem por cerca de
dois terços dos casos humanos.

## 5. Missões

O registro na proposta reproduz as três recomendações. A conta do corte confere: 30% e 14% com 40 réplicas; 15% e 7% com 100 [DERIVADO]
(a equipe e eu tínhamos escrito 13%; o valor é 13,5%). Minha ordem de preferência:

1. mostrar o sucesso de não agir, nas mesmas seeds, porque sem ele a nota não mede o plano;
2. gatilho em vez de dia fixo, porque I₀ alto só reduz o problema e elimina a extinção precoce, que é parte do que se quer ensinar;
3. 100 réplicas, se o tempo de cálculo permitir; senão, 40 com o intervalo à vista.

## 6. Suíte e pendências

- **Suíte completa:** 234 testes aprovados, 0 reprovados [EXECUTADO], com um processo por arquivo.
- **Não verificado:** a ficha e o mapa ampliado na janela; desempenho na interface; identidade bit a bit das 12 combinações (a correção não toca o
  motor [INSPECIONADO]).
- **Em aberto:** a causa da diferença em pessoas e cães (no ABM, 15 pessoas; no meu cálculo sem espaço, 29), a barreira no território, o medo
  sem atraso, a leitura dos três artigos e os builds.

## 7. Reprodução

```bash
CASO=abm VAR=fauna0 MISTURA=0 SEED=107000 REPS=300 godot --headless --path . -s docs/revisao/harness_vila_rural.gd
```

Usei as seeds 107000, 207000, 307000 e 407000, com 300 rodadas cada (50 cada no caso `padrao`), e `MISTURA=1` para a mistura homogênea. Os casos
`edo`, `guia` e `sis` dão os outros números. O harness passou a ler `chain_cases`, e o oráculo usa a matriz nova.
