# Fase 4, 2ª entrega — Aprender (parecer de desenvolvimento)

**Branch:** `fase-4-aprender`. **Data:** 2026-12-24. **Design:** `docs/superpowers/specs/2026-12-24-fase-4-jogo-design.md`.

## 1. O que mudou

- **Menu** com os modos: Tutoriais, Comparador, Laboratório (a tela de antes) e Missões (ainda não disponível).
- **Cinco tutoriais** com previsão, experimento, explicação e quiz (`data/tutoriais/`; textos em `i18n/pt_BR.csv`, chaves `TUT_`).
- **Comparador:** dois cenários que diferem em um único fator, com as mesmas seeds.
- **Cenário completo em JSON** (`core/scenario.gd`), que os modos usam.

**O motor não mudou.** Nas 12 combinações de sempre, os resultados são idênticos bit a bit. `Ensemble` passou a devolver os casos de
cada réplica, que já calculava. A parte da EDO saiu de `scenes/main.gd` para `scenes/scenario_run.gd`; `res://scenes/main.tscn` e os métodos
que os seus harnesses chamam continuam iguais.

## 2. O que interessa à epidemiologia

**Comparador.** A diferença B − A do ABM é calculada réplica a réplica (réplica *i* de A e de B com a mesma seed), com média e IC 95%
(±1,96 erro-padrão). A = B dá zero em toda réplica. Trocar o mapa traz junto o raio de contato e o comportamento que serve nele, e a
tela avisa. Quando a EDO não representa a ação (abate), mostra um traço.

| SIR padrão, γ de 0,1 para 0,105 | Pico, B − A | Casos, B − A |
|---|---|---|
| EDO | −17,8 | −10,6 |
| ABM, 20 réplicas | −12,4 (−25,8 a +1,0) | −8,9 (−17,1 a −0,8) |
| ABM, 100 réplicas | −20,7 (−28,3 a −13,1) | −21,5 (−40,0 a −3,1) |

**Tutoriais.** Os números citados estão ligados ao motor em `facts` e são recalculados por um teste. São todos da EDO.

## 3. Pontos para avaliação

1. **Intervalo com poucas réplicas.** Usamos a aproximação normal, também com 20 réplicas. Os casos por réplica são bimodais quando há
   extinção precoce, e nesse caso o intervalo pode ser otimista. Vale trocar por *t* ou *bootstrap*?
2. **Conteúdo dos tutoriais.** As alternativas erradas pretendem ser erros comuns, mas vêm do nosso julgamento, não da literatura. Alguma
   induz ao erro?
3. **SIRV:** usa vacina tudo-ou-nada, dada antes da epidemia (ν = 0), para chegar a (1 − 1/R₀)/ε. A versão *leaky* fica de fora. É
   suficiente para um primeiro contato?
4. **SEIR:** "o total de infectados não depende de σ" vale sem nascimentos nem mortes. A ressalva está na pergunta 1 do quiz, não na
   explicação. Basta?

## 4. Testes e pendências

- **Testes:** @SUITE@
- **Janela real:** percorremos os cinco tutoriais por script numa janela real, com capturas de tela, mas não com o mouse. Isso
  mostrou que a tela entregava as respostas antes da previsão (curva da EDO inteira, equilíbrio, indicadores); foi corrigido e tem teste.
- **Desempenho:** Comparador a 60 fps com 2 × 2000 indivíduos, com e sem réplicas. Laboratório, com 2000 na *Vila*: 60 fps com as réplicas
  concluídas e 53 com elas rodando, dentro da faixa anterior (51 a 60).
- **Não feito:** os tutoriais não foram testados com estudantes; a duração de 10 minutos é uma estimativa. A verificação "uma ação foi
  criada", prevista no design, ficou para as missões, porque nenhum tutorial a usa.
- **Continuam em aberto:** as pendências do parecer 19.
