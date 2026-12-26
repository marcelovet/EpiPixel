# Resposta ao parecer da Fase 5

**Responde a:** [32-parecer-fase-5.md](32-parecer-fase-5.md). **Branch:** `ajustes-parecer-32`. **Data:** 2026-12-25.

## 1. Resumo

Os dois achados procedem e estão corrigidos. O A33 é um erro nosso desde a Fase 2: ao corrigir o A27, deveríamos ter procurado a mesma causa em
outros lugares. A versão 1.0.0 não foi distribuída.

## 2. Achados

**A33 (alta).** Reproduzimos o 14,54. `AbmMetrics` agora conta por infecção (`case_source`), no R₀ emergente e no Rₜ de coorte. A coluna do CSV e o
gráfico usam a mesma função.

| SIS padrão, 20 réplicas | Antes | Agora | Esperado |
|---|---|---|---|
| R₀ emergente no painel | 14,54 (13,49 a 15,59) | 2,34 (1,78 a 2,90) | 2,74 |

Nascimentos e mortes não causavam o mesmo erro: quem nasce recebe um número novo.

Três testes novos: um caso montado à mão com reinfecção; o Rₜ de coorte médio do SIS entre os dias 60 e 140, que dava 11,8 e agora fica a menos de
0,1 de 1; e a coluna do CSV contra `transmissao.csv`.

**A34 (baixa).** Os exemplos em R e em Python dividem o tempo infeccioso total pelo número de curas. Rodamos os dois, nas duas línguas: 9,2 (SIR, dia
20), 10,2 (SIR, fim), 10,3 (abate) e 9,9 (SIS). O `LEIA-ME` diz que a conta supõe período exponencial.

## 3. Sugestões

| Sugestão | O que fizemos |
|---|---|
| Nomes de Rₜ | `rt_instant` na EDO e `rt_cohort` nos agentes |
| Avisos no `LEIA-ME` | Censura de `rt_cohort` e do intervalo de geração, e por que ele fica abaixo de 10 mesmo no fim |
| Roteiro 46 | Texto conforme a sua sugestão |
| Roteiro 47 | Diz que o valor esperado não é 3. Refizemos a conta com um RK4 à parte: 2,57, igual ao seu |
| *Animal unit* | *Livestock farm* |
| *Mass gathering* | *Gathering* |
| *Infectious* com número | *Infectious individuals* no resumo do gráfico |
| Resumo do gráfico | Diz o equilíbrio, quando existe, e o pico de cada espécie na EDO |
| Hospedagem | O `README` recomenda um site que envie os cabeçalhos |

Duas escolhas no resumo: o equilíbrio não aparece quando há ações, porque é calculado sem elas, nem com várias espécies, em que o texto dá os picos. Para
a rodada dos agentes, ele continua somando as espécies.

## 4. O que conferimos

- **Suíte completa:** 314 testes passaram, nenhum falhou. A simulação segue idêntica nas 12 combinações sem ações que comparamos.
- **Programas:** gerados de novo. O conteúdo dos três, lido pelo Godot do Linux, mostra 2,34 no painel do SIS e a coluna `rt_cohort`. O de Linux abre
  sem erro. Não jogamos de novo no navegador.

## 5. Em aberto

- Programa de Windows sem teste, leitura do inglês por um falante nativo, computador mais lento e piloto com estudantes.
- As pendências antigas da sua seção 7 continuam como estavam.
