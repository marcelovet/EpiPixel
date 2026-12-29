# Guia didático

Roteiros de uso em aula, objetivos de aprendizagem e experimentos guiados.

Os números das rodadas de agentes foram obtidos no programa de Linux. No navegador, a mesma seed pode dar outra rodada, com números
diferentes; a curva da EDO é a mesma. Para a turma toda ver a mesma rodada, use a mesma versão do jogo e o mesmo sistema.

## Antes da aula (Fase 5)

- **Navegador:** abra o jogo uma vez em cada computador antes da aula. A primeira visita baixa cerca de 32 MB e recarrega a página sozinha.
- **Tempo:** no navegador, avaliar uma missão levou até uns 30 segundos num computador rápido. Numa simulação de computador fraco (2 núcleos),
  levou mais de 3 minutos: teste antes. Em computadores fracos, prefira o programa ao navegador e use no máximo 1000 indivíduos (ver `PC_FRACO.md`).
- **Progresso:** fica gravado no navegador ou no computador de cada um. Janela anônima e computador que se apaga ao desligar perdem o progresso.

## Idioma e acessibilidade (Fase 5)

No fim do menu. As escolhas ficam gravadas no computador.

| Opção | O que faz |
|---|---|
| Idioma | Português ou inglês, inclusive nos números. Este guia existe só em português; os termos nos dois idiomas estão em [`GLOSSARIO.md`](GLOSSARIO.md) |
| Texto | 100, 125 ou 150%. Em sala, projetado, 125% ajuda quem senta ao fundo |
| Cores para daltônicos | Troca as cores dos compartimentos. As formas (círculo, triângulo, quadrado...) não mudam |
| Menos movimento | Os indivíduos pulam de um passo a outro, sem deslizar nem andar |

**Teclado.** *Tab* e setas percorrem os controles, *Enter* aciona. Espaço toca ou pausa, ponto avança um dia. No gráfico, as setas movem o
cursor um dia (dez com *Shift*), *Home* e *End* vão às pontas. No mapa, as setas passam de um infectado a outro, e *Enter* abre a ficha.
Com o mapa de agentes ligado, o tempo só avança.

**Resumo do gráfico.** No Laboratório, à direita, uma frase diz o pico, o dia e o total de casos. Serve a quem usa leitor de tela, e como
modelo para pedir que a turma descreva um gráfico em palavras.

## Tutoriais do jogo (Fase 4)

No menu, em *Tutoriais*. Cada um leva uns 10 minutos e segue a mesma ordem: prever, experimentar, explicar com a equação e responder a
três perguntas, sem nota. Convém fazer na ordem. O tempo é uma estimativa: ainda não foram testados com estudantes.

| Tutorial | O estudante sai sabendo |
|---|---|
| SIR | que R₀ = β/γ decide se há epidemia, e que ela acaba por falta de suscetíveis, não de força |
| SIS | que sem imunidade a doença se torna endêmica, e que R₀ = 1 é o limiar |
| SIRS | que a perda de imunidade traz ondas e define o nível da doença, sem mudar R₀ |
| SEIR | que o período latente muda a velocidade da epidemia, não o tamanho |
| SIRV | por que não é preciso vacinar todos, e por que a eficácia aumenta a cobertura necessária |
| SIRD | a diferença entre letalidade e mortalidade, e que matar mais depressa encurta a transmissão |

Para a discussão em aula: peça as previsões por escrito antes de abrir o jogo e compare-as depois. Os números citados são da EDO; os
do mapa variam com o acaso.

## Missões (Fase 4)

No menu, em *Missões*. O estudante joga uma epidemia, pausa e decide no dia atual; depois, o plano dele é repetido em 100 epidemias. A
nota é do plano, não da sorte. Uma decisão não pode ser desfeita, mas a missão pode ser repetida à vontade.

| Missão | Meta | Sem agir | O que discutir |
|---|---|---|---|
| Doses contadas | até 100 infecciosos ao mesmo tempo, com 300 doses | 1 de 100 | Por que 200 doses decididas no primeiro dia valem mais que 300 decididas com 30 infectados |
| O surto não chega à vila | nenhuma pessoa infectada | 7 de 100 | Proteger pessoas agindo no reservatório; o que é um hospedeiro terminal |
| Escola aberta | até 100 infecciosos, com 4000 pessoas-dia em casa | 4 de 100 | Por que fechar no primeiro dia só adia a epidemia, e quando adiar é o objetivo (uma vacina a caminho, como em *Doses contadas*) |
| A granja | ao menos 250 animais vivos nunca infectados, com 200 abates | 0 de 100 | Por que abater cedo é abater menos |
| Todos cansados | até 80 infecciosos, contando a segunda onda | 1 de 100 | A adesão que se perde com o tempo |

- **Antes de avaliar,** peça que cada um diga quantas das 100 epidemias o plano vai controlar, e por quê.
- **Sorte e plano.** Quando a rodada do estudante e as 100 discordam, a tela diz se foi sorte ou azar. É a melhor hora de discutir o que uma
  epidemia só pode ensinar sobre uma política.
- **Ajustar demais.** As 100 epidemias são sempre as mesmas em cada missão. Quem repete muitas vezes pode achar um plano que serve a elas e a
  poucas outras.
- **O que o jogo simplifica:** o jogador vê todos os infecciosos, quando na vida real só parte dos casos é notificada; não há internação, e a
  "capacidade" é um número de infecciosos; os custos não se comparam entre missões. As metas foram escolhidas por simulação para dar bom
  jogo: não são recomendações para doenças reais.

## Experimentos sugeridos com o MVP determinístico (Fase 1)

1. **SIR — o papel de γ.** Com β = 0,3, dobre γ de 0,1 para 0,2. O que acontece
   com R₀, com o pico e com o tamanho final? Por que o pico fica mais tardio e menor?
2. **SIR — limiar.** Reduza β até R₀ < 1. O tamanho final teórico vai a zero, e a
   curva de infecciosos só decai.
3. **SIS — equilíbrio endêmico.** Compare I* = N(1 − 1/R₀) com a curva.
4. **SIRS — ondas amortecidas.** Aumente ω e observe oscilações em torno do equilíbrio.
5. **SEIR — latência.** Varie σ mantendo β e γ. R₀ não muda (sem dinâmica vital),
   mas a epidemia fica mais lenta.
6. **SIRV — cobertura crítica.** Ajuste p₀ acima e abaixo de (1 − 1/R₀)/ε e veja R_v
   cruzar 1.
7. **Erlang.** Mude k do período infeccioso de 1 para 5: a média continua 1/γ, mas o
   pico fica mais alto e mais cedo.


## Experimentos sugeridos com agentes (Fase 2)

8. **Quando o ABM reproduz a EDO.** Com o SIR padrão, escolha *Mistura homogênea*
   e modo calibrado. A média das réplicas (tracejada) fica próxima da EDO. Por que
   o pico da curva média é um pouco menor que a média dos picos?
9. **Mobilidade e agrupamento.** Volte ao passeio aleatório e reduza a velocidade
   v de 5 para 1 e depois para 0. Observe no mapa as "ondas" locais de infecção, o
   R₀ emergente e o pico em relação à EDO. O que o quadro "Por que diferem?" aponta?
   Compare o R₀ emergente com o valor previsto ao lado dele, não com 3: por que a
   própria EDO prevê menos que R₀ para os casos iniciais?
10. **Extinção precoce.** Use I₀ = 1, β = 0,2, γ = 0,1 (R₀ = 2) e 100 réplicas.
    Compare a fração de extinções observada com (1/R₀)^I₀ = 50%. Repita com I₀ = 2.
11. **Modo livre.** Mude para *Livre* e aumente o raio de contato r: c̄ cresce, o
    β equivalente cresce e o R₀ emergente também. A EDO "não sabe" quantos contatos
    cada agente tem: no modo calibrado, essa informação está embutida em β.
12. **Seed.** Reinicie com a mesma seed (a rodada se repete exatamente) e depois
    sorteie uma nova seed. O que muda e o que se mantém?
13. **Densidade × frequência.** Com transmissão por densidade, dobre N: o R₀ da EDO
    dobra e o ABM acompanha, porque o mapa fica mais cheio.

## Experimentos sugeridos com várias espécies e heterogeneidade (Fase 3a)

14. **Cães e humanos: reservatório e hospedeiro terminal.** Escolha a população
    *Cães e humanos*. Na WAIFW, a coluna "de humanos" é zero: humanos se infectam,
    mas não transmitem. O indicador "R₀ dentro de cada espécie" mostra cães 2,25 e
    humanos 0, e o R₀ total é o dos cães. Reduza β cães→cães abaixo de 0,2 (R₀ dos
    cães < 1): o que acontece com os casos humanos, sem mexer em nada nos humanos?
    *Não é um modelo de raiva:* aqui todo cão doente se recupera e fica imune. Na
    raiva, o cão doente morre: veja o roteiro 49.
15. **Transmissão cruzada.** Ainda em *Cães e humanos*, aumente β humanos→cães
    (coluna "de humanos", linha "cães") de 0 para 0,2. O R₀ total passa do R₀ dos
    cães sozinhos: as espécies se reinfectam mutuamente.
16. **Bovinos e humanos: R₀ < 1 numa espécie.** Na população *Bovinos e humanos*,
    o R₀ dos humanos sozinhos é 0,5: a doença não se mantém entre eles. Zere β
    bovinos→humanos e compare a curva de humanos.
17. **Mobilidade diferente por espécie.** Em *Bovinos e humanos*, o rebanho anda
    devagar (v = 2). No painel de agentes, escolha a espécie *bovinos* e aumente v
    para 10. O pico dos bovinos no ABM se aproxima da EDO? E o dos humanos?
18. **Voos de Lévy.** No SIR de uma espécie, passeio aleatório com v = 1: o ABM fica
    bem abaixo da EDO (agrupamento). Troque para *Voos de Lévy* com α = 1,5 e a
    mesma velocidade: os voos longos levam a infecção longe e o ABM se aproxima da
    EDO. Aumente α para 3 e compare.
19. **Superespalhadores.** No SIR com I₀ = 1, β = 0,2, γ = 0,1 (R₀ = 2), mistura
    homogênea e 100 réplicas, ligue *Superespalhadores* com k = 0,5. A extinção
    precoce teórica sobe de 50% para 77%, e as epidemias que escapam tendem a começar
    mais rápido que na EDO. Por que isso é compatível com uma média de casos
    secundários que continua 2? Repita com I₀ = 5: agora o pico tende a atrasar.
    Reduza k para 0,1.
20. **Período Erlang e extinção.** Sem superespalhadores, mude k_I de 1 para 5: a
    extinção precoce teórica cai abaixo de (1/R₀)^I₀, porque a duração da infecção
    varia menos e os casos secundários ficam menos dispersos.
21. **Dois tipos de vacina.** Nos dois SIRV, ponha ν = 0, p₀ = 0,5 e ε = 0,9. O R efetivo
    inicial é igual, mas o tamanho final não: qual vacina deixa mais casos, e por quê?
    (Na *leaky*, cada vacinado continua exposto a cada contato.) Agora ponha ν = 0,01: na
    tudo-ou-nada, quem não respondeu é vacinado de novo e a proteção passa de ε. Por que a
    comparação entre as vacinas deixa de ser justa?

## Experimentos sugeridos com lugares (Fase 3b)

22. **Vila: contatos que se repetem.** No SIR padrão, escolha o mapa *Vila*. O número médio de
    contatos é o mesmo que a EDO supõe, mas em casa e no trabalho eles são sempre com os mesmos. O
    pico cai pouco (cerca de 5%). Por que o trabalho e a escola quase desfazem o efeito das casas?
    Veja em que lugares ocorrem as infecções.
23. **Quantos contatos há na vila?** Mude a calibração para *Mesma transmissão por contato*. O R₀ cai
    para cerca de 0,8, também na EDO. O que mudou: o patógeno ou o ambiente?
24. **Granja: barreiras.** Escolha o mapa *Granja*. O β e os contatos médios são os mesmos, mas o pico
    cai 90%. Aumente o raio de contato de 1 para 1,5: a cerca deixa de proteger. Reduza para 0,5: em
    mais da metade das rodadas, a infecção some logo.
25. **Fazenda: separação entre espécies.** Escolha a população *Fazenda*. No modo *Misto*, a EDO já
    mostra poucos casos humanos, porque só parte das pessoas entra nas baias. Mude para *Mesmos
    contatos médios*: os casos humanos disparam. Que erro essa calibração comete quando duas espécies
    quase não se encontram?

## Experimentos sugeridos com animais (Fase 3b)

26. **Fauna e bovinos: transbordamento.** Escolha a população *Fauna silvestre e bovinos*. Quantos dias a
    infecção demora para passar aos bovinos? Reduza o alcance noturno de 12 para 6: a epidemia nos
    bovinos quase some no ABM, mas não na EDO. Por que a EDO não enxerga a chance de o transbordamento
    não acontecer?
27. **Rebanho.** Com *Uma espécie*, N = 400 e o mapa *Campo e mata*, escolha a calibração *Mesma
    transmissão por contato* e β = 1,5. Anote o R₀. Zere coesão e alinhamento: o R₀ cai para pouco mais da
    metade. Repita com *Mesmos contatos médios*: por que agora o rebanho quase não faz diferença?
28. **Cães com território.** Escolha *Cães e pessoas na vila* e zere as saídas: a infecção fica entre
    vizinhos e o pico cai mais da metade. Aumente para 1 saída por dia: o ABM quase coincide com a EDO.
    Que medida de controle isso sugere para cães errantes?

## Experimentos sugeridos com medidas de controle (Fase 3c)

29. **Quinze dias.** No SIR padrão, escolha o exemplo *Máscara e isolamento*. As medidas evitam cerca de 80%
    dos casos. Adie as duas em 15 dias: sobra cerca de um terço desse efeito. Veja o Rₜ no dia em que cada
    medida começa.
30. **O que fechar?** No mapa *Vila*, compare o fechamento da escola e do trabalho por 40 dias: casos
    evitados e pessoas-dia em casa. Depois, feche o trabalho por 1000 dias. Por que o ABM evita muito mais
    casos do que a EDO?
31. **Vacina que chega tarde.** No SIRV *leaky*, ponha ν = 0 e escolha *Vacina que chega tarde*. Mude a decisão
    e o atraso para 0. Por que as mesmas doses evitam o dobro dos casos? E por que, com atraso, nem todo o
    estoque é usado?
32. **Abate ou isolamento?** No mapa *Granja*, compare *Abate sanitário* com só o isolamento: casos evitados e
    custo. Quantos animais foram abatidos para cada caso evitado? Por que a EDO não mostra o efeito do abate?
33. **Metade usa máscara.** No SIR padrão, acrescente *Máscara* no dia 0, com adesão 0,5 e eficácia 0,8. A EDO
    evita 56% dos casos. Troque por adesão 1 e eficácia 0,4, que têm a mesma proteção média: agora são 86%.
    Quem são, na maioria, os infectados no primeiro caso, e quanto cada um transmite?

## Experimentos sugeridos com comportamento e eventos (Fase 3c)

34. **A máscara cansa.** No SIR padrão, escolha *Máscara que cansa*. A EDO evita só 11% dos casos. Ponha o
    cansaço em 0 (ninguém desiste): são 81%. O pico, porém, cai mais da metade nos dois casos. O que a máscara
    que cansa conseguiu: evitar casos ou adiá-los?
35. **Medo e ondas.** Escolha *Medo com atraso: ondas*. A EDO tem um pico no dia 21 e outro, menor, por volta do
    dia 100. Ponha o atraso em 0: o pico cai de 94 para 23 infectados. Por que reagir à epidemia de duas semanas
    atrás cria uma nova onda?
36. **Doente fica em casa.** No mapa *Vila*, acrescente *Autoisolamento* no dia 0, por 1000 dias, com adesão 0,8. O
    ABM evita cerca de 75% dos casos, e a EDO, 29%. Quem o doente encontra em casa, e quantas vezes?
37. **A festa.** No SIR padrão, escolha *Aglomeração no dia 12*. O pico sobe 5% na EDO e chega três dias antes, mas
    o total de casos quase não muda. Mude a festa para o dia 40: o pico não se altera. Por quê?
38. **Fechar a fronteira.** No SIR padrão, ponha I₀ = 0 e escolha *Viajantes e barreira*. Os eventos acrescentam
    mais de 900 casos: sem viajantes, não haveria epidemia. Quantos desses casos a barreira de 90% evita? (Cerca de
    1%.) Agora remova a barreira e compare: ela reduz os casos trazidos de fora de 20 para 4 e atrasa o pico do ABM
    do dia 35 para o 73. O que uma barreira consegue, e o que não consegue?
39. **Animais em trânsito.** No mapa *Granja*, escolha *Trânsito entre baias*. O pico no ABM fica cerca de 7 vezes
    maior, e a EDO não muda nada. Acrescente uma *Barreira sanitária* no dia 0, por 1000 dias: ela evita 60% dos
    casos no ABM e nenhum na EDO. O que a EDO não sabe sobre as baias?

## Experimentos sugeridos com o mapa ampliado (Fase 4)

Escolha *Ampliado* ao lado dos controles de tempo, ou use a roda do mouse sobre o mapa. *Esc* volta à visão geral.

40. **Quem começou?** No SIR padrão, avance até o dia 200 e clique em alguns indivíduos. Cada caso leva, de infecção em
    infecção, a um dos cinco casos iniciais. Nesta seed, um deles deu origem a 413 dos 935 casos, e outro, a 19. Eles são
    iguais no modelo: o que explica a diferença? (O acaso: cada infecção dura um tempo sorteado, e as diferenças entre as
    primeiras transmissões se multiplicam.) Ter uma cadeia de 413 não faz dele um superespalhador: veja quantos ele infectou
    **diretamente**.
41. **De onde vem a doença das pessoas?** Escolha a população *Vila rural* e avance até o dia 200. Clique nas pessoas
    infectadas (mapa *Aproximado*) e veja quem as infectou. Nesta seed, 17 dos 18 casos humanos vieram de bovinos. É sempre
    assim? Repita com outras seeds. Em 420 rodadas, 49% dos casos humanos vieram de bovinos, 34% de outras pessoas, 10% de cães
    e 7% da fauna. O que uma rodada só pode esconder?
42. **Agir na fauna basta?** Na *Vila rural*, ponha em 0 a transmissão de fauna para fauna. Na EDO, os bovinos têm quase os
    mesmos casos (de 97 para 96). No ABM, a média cai de cerca de 79 para cerca de 12, e essa média engana: em seis de cada sete
    rodadas, quase nenhum bovino adoece; nas outras, cerca de 90. Por isso ela varia muito entre conjuntos de 20 réplicas. O que
    a EDO não representa? O indicador *β no mapa / β digitado* mostra que a transmissão da fauna para os bovinos vale
    muito menos aqui: 0,2 na matriz, 0,006 na prática. Volte a 0,2 e zere agora a fauna → bovinos e a fauna → cães. Por que isso protege os dois
    por completo?

## Experimentos sugeridos com o Comparador (Fase 4)

O cenário A é o que está no Laboratório. Escolha o fator que muda em B.

43. **Quase nada mudou?** No SIR padrão, escolha γ e ponha 0,105 em B. Aperte ▶: os dois mapas logo ficam diferentes. Isso é efeito de
    γ? Olhe a tabela. Com 20 réplicas, o pico cai 12 no ABM, com intervalo de −27 a +2: inclui zero. Volte ao Laboratório, ponha 100
    réplicas e compare de novo: cai 21, de −28 a −13. A EDO dá −18. O que mudou foi o efeito ou a precisão com que o medimos?
44. **Curar mais depressa.** No SIR padrão, ponha γ = 0,2 em B. O pico cai de cerca de 300 para cerca de 65 na EDO e no ABM. Mas os
    casos evitados diferem: 352 na EDO e cerca de 440 no ABM, com 100 réplicas (com 20, varia mais). Por quê? Veja a linha
    "Rodadas que se apagaram cedo": com R₀ = 1,5, mais de uma em cada dez rodadas de B não vira epidemia, e a EDO não
    representa isso. O dia do pico usa só as rodadas com epidemia.
45. **O mapa protege?** No Laboratório, escolha a população *Vila rural*. No Comparador, troque o mapa por *Campo aberto*. Sem os
    lugares, os casos sobem de 184 para cerca de 730 (100 réplicas). As matrizes de transmissão digitadas são iguais. O que os lugares
    impedem?

## Experimentos sugeridos com os dados exportados (Fase 5)

Os dois usam o SIR padrão (seed 1) no Laboratório. O `LEIA-ME.txt` do ZIP descreve as colunas e traz um exemplo em R e em Python.

46. **Quanto dura a infecção?** Avance até o dia 20 e exporte. Em `casos.csv`, calcule a média de `t_end − t_infectious` só de quem já se
    curou: 3,9 dias. Exporte de novo no fim da epidemia: 10,2 dias, perto do valor usado (1/γ = 10). Por que a primeira conta erra tanto?
    No dia 20, 222 dos 411 infectados ainda não se curaram: muitos são recentes, e as infecções que faltam terminar são, em média, as mais longas. Agora some o tempo infeccioso de
    todos até o dia 20, curados ou não, e divida pelo número de curas: 9,2 dias. Por que essa conta funciona melhor?
47. **Quem infecta quem.** Com o arquivo do fim da epidemia, conte em `transmissao.csv` quantos casos cada infecção gerou. A média é quase 1
    (0,99), e não R₀ = 3. Por quê? Pista: toda infecção, menos as cinco iniciais, foi gerada por outra. Refaça a conta só com quem
    se infectou nos primeiros 5 dias: 2,7. Também não é 3: os suscetíveis já diminuem enquanto esse grupo transmite, e a EDO prevê cerca
    de 2,6 para ele. São só 22 infecções, então o valor também varia de uma seed para outra.

## Experimentos sugeridos com morte pela doença

Use o modelo *SIRD — com morte pela doença*. Os números são da EDO, em 200 dias.

48. **A letalidade que mais mata.** No SIRD padrão, mude α e anote a letalidade e as mortes: com 0,02, 17% e 153 mortes; com 0,05, 33% e 291;
    com 0,1, 50% e 383; com 0,15, 60% e 340; com 0,3, 75% e 15. Por que as mortes sobem e depois caem? (Mortes = letalidade × infectados, e
    α maior diminui R₀ = β/(γ + α).) O que teria de mudar no modelo para uma doença muito letal também matar muita gente? Pense em quem
    transmite antes de adoecer e no contato com os mortos.
49. **O reservatório que morre.** Escolha a população *Cães e humanos* no SIRD e, nos cães, ponha γ = 0,005 e α = 0,195. O período infeccioso
    continua de 5 dias e o R₀ dos cães continua 2,25, como no roteiro 14, mas agora 97,5% dos cães doentes morrem. Na transmissão por
    frequência, os cães infectados vão de 342 (SIR) para 400, isto é, todos, e os casos humanos, de 72 para 259. Troque para densidade: voltam
    a 342 e 72. Por quê? Por frequência, cada cão vivo mantém o mesmo número de contatos, mesmo quando restam poucos, e cada pessoa também.
    Por densidade, menos cães são menos contatos. Qual das duas suposições convém a cães de rua? E a um canil?
    *Para o professor:* a escolha pesa mais para as pessoas. É pouco plausível que cada pessoa encontre o mesmo número de cães quando quase todos
    morreram, e é dessa suposição que vêm os 259 casos. Esses números são da EDO: com só 2 cães iniciais, cerca de 1 em cada 5 rodadas dos
    agentes se apaga cedo (1/2,25²), e nelas quase nenhum cão se infecta. Rode várias seeds.
    *Ainda não é um modelo de raiva:* faltam o período de incubação longo, o nascimento de cães e a vacinação deles. E as mortes humanas usam o
    α padrão (letalidade de 33%), enquanto a raiva humana quase sempre mata.
