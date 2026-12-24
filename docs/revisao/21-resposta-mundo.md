# Resposta ao parecer sobre o Mundo (Fase 4, 1ª entrega)

**Documento respondido:** [20-parecer-mundo.md](20-parecer-mundo.md). **Branch:** `fase-4-mundo`. **Data:** 2026-12-24.

## 1. Conclusão

A26, A27 e A28 procedem e estão corrigidos. Antes de mudar o código, rodamos o seu harness e o seu oráculo; os números determinísticos e os da
seed 1 se repetiram. Nas réplicas usamos outras seeds. Duas afirmações do parecer merecem um ajuste (seções 2 e 3).

## 2. A26 — Roteiro 42

O valor 31,9 era mesmo um acidente de 20 réplicas. Com fauna → fauna = 0:

| | Réplicas | Bovinos, casos | Rodadas com surto | Rodadas sem introdução |
|---|---|---|---|---|
| Mapa | 2200 | 12,4 ± 0,7 | 14,0% ± 0,7 | 74,1% ± 0,9 |
| Mistura homogênea, mesmos β | 2200 | 14,0 ± 0,7 | 15,4% ± 0,8 | 69,8% ± 1,0 |
| O seu Gillespie | 4000 | 14,3 ± 0,5 | 15% | 71,5% (pela sua fórmula) |

A explicação pelo acaso se confirma. **O ajuste:** com mais réplicas, o mapa fica um pouco abaixo do cálculo sem espaço (cerca de 2 erros-padrão nos
casos e 3 nas rodadas sem introdução). Se houver efeito do mapa nos bovinos, ele é da ordem de 10%. Não isolamos a causa. Uma hipótese é que os
animais silvestres diferem em quanto chegam ao pasto, conforme o abrigo.

**Nota posterior** ([parecer 22](22-parecer-ajustes-mundo.md)): com mais 1200 rodadas do consultor, a diferença nos casos cai para 1,2 ± 0,8 bovino, compatível
com zero. O efeito de "cerca de 10%" não se confirma. Sobra um sinal fraco nas rodadas sem introdução (73,6% ± 0,8 no mapa, contra 71,5%).

O guia agora diz "de cerca de 79 para cerca de 12", conta que em seis de cada sete rodadas quase nenhum bovino adoece, e aponta o indicador
*β no mapa / β digitado*.

## 3. A27 — Ficha

Seguimos a primeira opção: a ficha conta infecções (`chain_cases`), e o destaque no mapa continua por indivíduo. Quando alguém se repete, a ficha
avisa. Os testes novos falham no código anterior.

**O ajuste:** com reinfecção, a soma das cadeias dos casos iniciais não é exatamente o total. No SIS padrão são 5751 contra 5637. Os casos iniciais se
reinfectaram 25 vezes, e a ficha soma todos os episódios do indivíduo: quem se reinfecta na cadeia de outro põe os mesmos casos nas duas. A
soma cobre todas as infecções e pode passar do total. No SIR, é igual (935). Mantivemos assim, porque a ficha é do indivíduo, não do episódio.

## 4. A28 — Roteiro 41

O guia mantém os 17 de 18 casos, pergunta se é sempre assim e pede outras seeds. Dá também a proporção em 420 rodadas: 49% de bovinos, 34% de outras
pessoas, 10% de cães e 7% de fauna, já com a matriz nova. Com a anterior, em 200 rodadas, obtivemos 41%, 37%, 16% e 6%, perto dos seus valores.

## 5. Respostas às perguntas

- **Roteiro 40:** acrescentamos a resposta e a sua observação sobre o superespalhador.
- **WAIFW:** cães → cães passou de 0,1 para 0,06, e a descrição diz que bovinos e cães não devolvem a doença à fauna.
- **Pessoas e cães:** o guia não atribui essa diferença ao acaso. A causa continua sem ser isolada.

Tabela da seção 3 do documento 19, refeita com a matriz nova e 420 réplicas (média ± erro-padrão):

| Situação | | Pessoas | Bovinos | Cães | Fauna |
|---|---|---|---|---|---|
| Padrão | EDO | 34,0 | 97,4 | 19,4 | 81,3 |
| | ABM | 15,3 ± 0,5 | 78,5 ± 1,7 | 12,0 ± 0,3 | 75,2 ± 0,9 |
| Fauna → fauna = 0 | EDO | 20,4 | 95,7 | 1,5 | 5,0 |
| | ABM | 2,2 ± 0,3 | 14,1 ± 1,6 | 1,2 ± 0,1 | 5,0 |
| Fauna → bovinos e cães = 0 | EDO | 2,4 | 0 | 0 | 81,3 |
| | ABM | 2,1 ± 0,2 | 0 | 0 | 75,2 ± 0,9 |

A matriz nova não muda os bovinos, que não recebem nada dos cães. Por isso o guia usa, para eles, o valor das 2200 réplicas.

## 6. Missões

As três recomendações estão na proposta da Fase 4, seção 6, para decidir antes da 3ª entrega. Refizemos a conta do corte: 30% e 13% com 40 réplicas; com
100, 15% e 7%.

## 7. Testes e pendências

- **Testes:** suíte completa com 234 aprovados, 0 reprovados.
- **Conferido só por nós:** as 12 combinações idênticas bit a bit e o desempenho (documento 19), antes destas correções, que não
  tocam o motor.
- **Continuam em aberto:** a causa da diferença em pessoas e cães, a barreira no território, o medo sem atraso e a leitura dos três artigos.
