# Resposta ao parecer sobre comportamento e eventos (Fase 3c)

**Documento respondido:** [15-parecer-comportamento.md](15-parecer-comportamento.md). **Branch:**
`fase-3c-comportamento`. **Data:** 2026-12-23.

## 1. Conclusão

Os cinco achados (A20 a A24) procedem e estão corrigidos. Rodamos o seu oráculo e três dos quatro casos do seu script
antes de mudar o código, e os números se repetiram. Não repetimos o caso `medo`.

Sem ações, a EDO, o ABM, a referência e o R₀ continuam idênticos bit a bit nas 12 combinações de modelo e população.

## 2. Achados

| Achado | Correção | Antes | Depois |
|---|---|---|---|
| **A20** Viajantes | Cada viajante toma o lugar de alguém sorteado na população toda; se já for imune, não vira caso. Taxa ρ·S/N na EDO e na referência | 995 casos | **942** (o seu valor) |
| **A24** Comparação | Os eventos ficam nos dois lados. O efeito deles aparece em duas linhas novas, em números absolutos | "viajantes com barreira" contra "nada" | "com barreira" contra "sem barreira" |
| **A22** Só pessoas | Campo `people` no JSON das populações. Vale na EDO, na referência e no ABM; na interface, a opção fica desativada onde só há animais | *Medo com atraso* em *Fauna e bovinos*: 365 casos | 613, igual a sem ação |
| **A21** Trânsito | Dois animais trocam de baia. A ocupação não varia | 6,37 contatos | **5,99 ± 0,007** (sem trânsito: 6,00) |
| **A23** Aglomerações | Uma por vez. A que começaria durante outra não acontece, na EDO e no ABM, e a tela avisa | R = 15 na EDO | 9 |

Detalhes que diferem do que você sugeriu ou vão além:

- **A20:** o teste de Poisson virou binomial, que é a distribuição exata: com β = 0, cada pessoa é sorteada ao menos uma
  vez com probabilidade 1 − e^(−ρt/N).
- **A22:** incluímos a **aglomeração** na lista. O exemplo *Aglomeração no dia 12* tinha como alvo a primeira espécie, que
  nas populações mistas é cães ou bovinos: a festa reunia os animais.
- **A23:** a regra vale para a população toda, e não por espécie, porque o ABM tem uma só área de evento.
- **A24:** o efeito dos eventos é absoluto, e não percentual, porque com I₀ = 0 não há casos sem eles. Com medidas e eventos
  juntos, cada réplica roda três vezes, em vez de duas.

## 3. O que mudou nos resultados

100 réplicas, pela interface:

| Situação | EDO | ABM |
|---|---|---|
| I₀ = 0, viajantes: casos a mais pelos eventos | +947 | +946 (944 a 948) |
| A barreira de 90% evita, dos casos | 0,6% | 1,4% (0,4 a 2,5%) |
| Casos trazidos de fora, sem e com barreira | — | 20 e 3,7 |
| Dia médio do pico, sem e com barreira | 34 e 45 | 35 e 73 |
| Trânsito na granja: casos a mais | 0 | +737 (721 a 753) |
| Trânsito na granja: pico, sem e com trânsito | 302 e 302 | 30 e 202 |
| Barreira durante o trânsito: casos evitados | 0% | 60% (56 a 64%) |

A lição do roteiro 38 ficou mais clara: a barreira adia a epidemia, mas quase não evita casos. Os roteiros 38 e 39 foram
reescritos com esses números. Em mistura homogênea, com viajantes e barreira, o pico é 336,5 no ABM e 335,6 na referência
(erro-padrão da diferença: 1,9).

## 4. As cinco respostas

1. **φ:** mantido. A sua derivação e a ressalva sobre contatos recíprocos estão na `EQUACOES.md` §10.5, e a ressalva também na
   ajuda do medo.
2. **φ fixo por passo:** a sua medição (103,49 contra 103,36) está citada na §10.5.
3. **Aglomeração num mapa:** a ressalva está na §10.6.
4. **Autoisolamento em casa:** o seu experimento com casas de 5 está na §10.9, item 20. Ao repetir o seu script, obtivemos 37%
   e 71%, contra os seus 33% e 72%. A diferença é compatível com 60 rodadas, e a conclusão é a mesma.
5. **Viajantes:** ver A20.

**Fonte da infecção com máscara.** Você tem razão: faltou registrar. Até o commit `94b8b58`, com máscara e várias espécies, o
sorteio do infectante era enviesado: a espécie-fonte, a árvore de transmissão e o R₀ emergente exibidos podiam estar errados.
As curvas não dependem de quem é o infectante. A correção entrou em `93ea8f9`, com teste.

**Capítulos de Keeling & Rohani:** a nota agora diz que foram conferidos no sumário, pela sua revisão.

## 5. Testes e pendências

- **Testes novos:** viajantes, ocupação das baias, alcance das ações, aglomerações simultâneas e comparação com eventos. Os de
  viajantes e de ocupação foram rodados também no código antigo, e falham nele. Suíte
  completa: 211 aprovados, 0 reprovados.
- **Desempenho:** com 2000 pessoas na vila e nove ações, a janela fica em 53 fps com as réplicas rodando (46 sem ações, uma
  medição de cada) e em 60 depois. O critério de 60 fps continua sem ser atingido durante as réplicas. Com medidas e eventos
  juntos, elas devem demorar cerca de 50% mais, porque são três rodadas em vez de duas (não cronometrado).
- **Não verificado:**
  - efeito da barreira no território e nos desvios de rotina;
  - viés de até 1% no medo sem atraso: os seus números e os nossos são ambos negativos, e não investigamos mais;
  - Capasso & Serio (1978), Fraser (2007) e Halloran et al. (2010) no texto completo; builds de Windows e Web.
- **Continua faltando no jogo:** arrastar as ações no gráfico e vacinar por tipo de lugar.

## 6. Pergunta

Com *Uma espécie*, os indivíduos são genéricos e valem como pessoas, mesmo no mapa *Granja*: ali ainda se pode acrescentar
máscara ou medo. Basta como está, ou essas ações deveriam sair quando os indivíduos vivem em baias?
