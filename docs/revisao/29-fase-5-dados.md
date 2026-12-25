# Fase 5, 1ª entrega — Dados (parecer de desenvolvimento)

**Branch:** `fase-5-dados`. **Data:** 2026-12-25. **Design:** `docs/superpowers/specs/2026-12-25-fase-5-acabamento-design.md` (seção 2),
aprovado pelo usuário e ainda não visto por você.

## 1. O que mudou

- **Exportar dados** no Laboratório, no Comparador e no fim das missões. Sai um ZIP com séries da EDO e do ABM (rodada da tela e
  réplicas), lista de casos, transmissões, metadados e um `LEIA-ME.txt` com o dicionário das colunas e exemplos em R e em Python.
- **Abrir experimento** no Laboratório: refaz a rodada a partir do ZIP ou do `metadados.json`.
- **Motor:** cada infecção guarda o começo da fase infecciosa, o fim, o motivo do fim e a infecção de quem a transmitiu.

O registro não usa números aleatórios. As 12 combinações de sempre continuam idênticas bit a bit.

## 2. Decisões que gostaríamos que você avaliasse

1. **Uma linha por infecção**, e não por indivíduo. Com reinfecção, o indivíduo se repete, e a aresta aponta para a infecção de quem
   transmitiu, não só para a pessoa.
2. **Infecções em curso** têm `end_reason = ongoing` e `t_end` vazio. O `LEIA-ME` avisa que descartá-las encurta o período infeccioso, e
   que contar casos secundários de infecções recentes subestima a média e k. O aviso basta?
3. **Rₜ com o mesmo nome e duas definições.** A coluna `rt` é instantânea na EDO e por coorte no ABM. O `LEIA-ME` explica, mas os nomes são
   iguais. Prefere nomes diferentes (`rt_instant` e `rt_cohort`)?
4. **Data das infecções.** O motor faz as infecções de cada passo em duas metades, datadas no início e no fim do passo. As datadas
   exatamente em `t` podem cair antes ou depois do registro de `t`. Por isso, a curva refeita só com `casos.csv` difere da série em
   alguns indivíduos (até 12 no SIS, com 645 infectados no fim). Ela sempre fica entre contar e não contar essas infecções.

## 3. O que conferimos

- **Em Python, por fora do jogo,** em cinco rodadas exportadas (SIR, SEIR, SIS, *Vila rural* com viajantes e *Fazenda* com abate): o pico e o
  acumulado da EDO, os casos de cada réplica e a contagem de infecções são os da tela. Toda aresta liga duas infecções que existem, com quem
  transmitiu em fase infecciosa naquele momento. O número de infecções em curso é o de infectados da série.
- **Os exemplos do `LEIA-ME`** rodam em R e em Python (pandas) e dão os mesmos números.
- **Suíte completa:** 289 testes, todos aprovados.
- **Reabrir** refaz a mesma rodada, bit a bit, na *Vila rural* com máscara e numa missão com decisão tomada no meio.
- **Arquivos ruins:** 30 arquivos defeituosos (vazios, tipos trocados, valores fora da faixa, ids inexistentes) são recusados. Tudo o que o
  jogo traz (modelos, populações, missões e tutoriais) é aceito.

## 4. Roteiros novos do guia

O 46 mostra a censura. Exportando no dia 20 do SIR padrão, a média do período infeccioso só de quem se curou é 3,9 dias. No fim da epidemia é
10,2, e o valor usado é 10. Dividir o tempo infeccioso de todos pelo número de curas dá 9,2 já no dia 20. O 47 mostra por que a média
de casos secundários da epidemia inteira é quase 1, e não R₀.

Pontos para você conferir: a frase "são justamente os de infecção longa que faltam" (roteiro 46) e o uso dos primeiros 5 dias como
aproximação de R₀ (roteiro 47: 2,7 em 22 infecções; R₀ = 3).

## 5. Limitações

- Casos individuais só da rodada da tela; das réplicas, só as séries.
- Reabrir refaz a rodada na mesma versão e plataforma. Entre o Linux e o navegador, comparamos depois
  desta entrega: a EDO é idêntica, mas a rodada dos agentes pode ser outra. O jogo passou a avisar ao abrir um arquivo de outro sistema.
- As janelas de escolher arquivo não foram usadas com o mouse; gravação, leitura e mensagens foram testadas por script.
- As mensagens de erro ao abrir um arquivo ainda não são traduzíveis. Isso fica para a entrega do inglês.
- O download no navegador só poderá ser testado com o programa web gerado.
