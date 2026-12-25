# Fase 4, 3ª entrega — Missões (parecer de desenvolvimento)

**Branch:** `fase-4-missoes`. **Data:** 2026-12-24. **Design:** `docs/superpowers/specs/2026-12-24-fase-4-jogo-design.md`; plano em
`docs/superpowers/plans/2026-12-24-fase-4-missoes.md`.

## 1. As suas três recomendações

| Recomendação | Como ficou |
|---|---|
| Mostrar o sucesso de não agir | Aparece junto do resultado do plano, nas mesmas 100 epidemias. O valor vem no arquivo da missão, e um teste o recalcula |
| Gatilho em vez de dia fixo | "w dias depois do X-ésimo **caso acumulado**", e não "ao chegar a X infecciosos" (seção 3, ponto 1) |
| 100 réplicas | Sim: de 10 a 17 s por avaliação, com barra de progresso. A tela mostra o intervalo de Wilson e avisa quando ele inclui os 80% |

## 2. O que mudou

- **Cinco missões** (`data/missoes/`): o jogador decide no dia atual, sem voltar atrás, e o plano é repetido em 100 epidemias.
- **Motor:** ação acrescentada com a rodada em curso, gatilho, orçamento e vacina só para quem estuda ou trabalha.
- **Laboratório:** as ações são arrastadas no gráfico, e a vacina pode ser dirigida a um lugar. A EDO não representa esse alvo, e a tela avisa.
- **Desempenho:** alguns laços por agente chamavam funções que travam as threads em paralelo. Resolvido, sem mudar os números.

**Sem ações novas, o motor não mudou:** as 12 combinações de sempre são idênticas bit a bit. Acrescentar a ação em curso dá o mesmo
resultado, bit a bit, que nascer com ela; testado nos seis mapas.

Sucesso do plano de referência e de não agir nas 100 epidemias da nota e em 1000 outras, com seeds que não usamos no ajuste:

| Missão | Não agir (100) | Não agir (1000 novas) | Referência (100) | Referência (1000 novas) |
|---|---|---|---|---|
| Doses contadas | 1% | 0% | 96% | 94,2% |
| O surto não chega à vila | 7% | 3,3% | 96% | 92,5% |
| Escola aberta | 4% | 3,7% | 98% | 99,5% |
| A granja | 0% | 0% | 100% | 100% |
| Todos cansados | 1% | 0,8% | 98% | 97,2% |

Nas duas primeiras, o plano de referência ganha a terceira estrela (95%) por causa das 100 epidemias sorteadas: o sucesso real fica um
pouco abaixo. É o efeito que você apontou no parecer 20, agora no corte de cima.

## 3. Pontos para avaliação

1. **Casos acumulados no gatilho.** O número de infecciosos passa duas vezes pelo mesmo valor; o de casos só cresce. A espera w faz a regra
   cair no dia exato da decisão na rodada do jogador. Uma réplica que nunca chega a X casos nunca aplica a medida. Conta também importados
   e, com duas espécies, as duas. É aceitável?
2. **Seeds fixas por missão.** O mesmo plano recebe sempre a mesma nota, mas quem repete muitas vezes pode ajustar o plano a essas 100
   epidemias. Preferimos isso a uma nota que muda sozinha. Concorda?
3. **As lições** (chaves `MISSION_*_LESSON`) saíram da comparação de 12 a 29 planos por missão, com 100 réplicas cada. Alguma generaliza demais?
   As que mais nos preocupam: "fechar no primeiro dia só adia" (*Escola aberta*: 27% de sucesso, contra 99% ao chegar a 60 casos) e "a vacina
   decidida no primeiro dia quase basta" (*O surto não chega à vila*: 80 de 100).
4. **A comparação com a EDO** usa os dias da rodada do jogador, não o gatilho, e não conhece o limite de pessoas-dia em casa. A tela avisa quando ele acaba. É suficiente?

## 4. Testes e pendências

- **Suíte completa:** 277 aprovados, 0 reprovados (18 novos). Depois dela entrou só o aviso do limite de pessoas-dia, com um teste; os testes das
  missões e da tela principal passaram de novo.
- **Janela real:** cinco missões abertas e duas jogadas até a nota, por script, com capturas. O arraste no gráfico foi feito com eventos de
  mouse simulados. Ninguém jogou com o mouse na mão, nem com estudantes; a dificuldade foi medida por simulação, não por jogadores.
- **Desempenho:** 60 fps com 2000 pessoas na *Vila*, nove ações e réplicas rodando (antes, 45 a 54). A pendência de fps está encerrada nessa
  configuração. O fps durante uma missão (até 600 indivíduos) não foi medido.
- **Continuam em aberto:** pessoas e cães adoecem menos na *Vila rural* do que sem espaço (causa não isolada); efeito da barreira no
  território e nos desvios de rotina; possível viés de até 1% no medo sem atraso; três referências sem leitura do texto completo.
