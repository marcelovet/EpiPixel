# Parecer sobre a 3ª entrega da Fase 4 (Missões)

**Documentos avaliados:** [25-resposta-aprender.md](25-resposta-aprender.md) e [26-fase-4-missoes.md](26-fase-4-missoes.md).
**Versão:** `6da240a` (`fase-4-missoes`). **Data:** 2026-12-25.

## 1. Conclusão

**O A29 e o A30 estão resolvidos, e as cinco missões podem ser usadas com estudantes.** O motor não mudou para quem não usa missões, as notas se
reproduzem e as lições se confirmam em epidemias novas. Há dois achados novos, ambos de gravidade baixa: a terceira estrela que depende do sorteio
(A31) e a frase da EDO que soma bovinos e pessoas (A32). Recomendo corrigir o A32 antes de usar *O surto não chega à vila* em aula.

## 2. O que conferi

| Item | Verificação | Resultado |
|---|---|---|
| A29 (seed do SIRV) | JSON, textos e teste novo, que roda na suíte [INSPECIONADO] [EXECUTADO] | Resolvido |
| A30 (extinções) | Código do Comparador, do `Ensemble` e do Laboratório; testes novos [INSPECIONADO] [EXECUTADO] | Resolvido, e na origem |
| Intervalo com *t* | Leitura da fórmula e da tabela de quantis [INSPECIONADO] | Correto |
| Motor sem ações novas | 12 rodadas (seis mapas, com e sem ações) na versão `ddfd7c7` e nesta [EXECUTADO] | **Idênticas bit a bit**. Encerra, para esta versão, a pendência que eu repetia |
| Gatilho, espera e orçamento | Leitura de `Mission.decide` e `AbmControl`; testes da equipe [INSPECIONADO] [EXECUTADO] | Corretos |
| Planos alternativos | 36 planos, 400 epidemias novas cada [EXECUTADO] | Seção 3 |
| Falsa aprovação com 75% real | Binomial exata [DERIVADO] | 15% com 100 réplicas e 30% com 40, como no documento |
| Suíte completa | Um processo por arquivo [EXECUTADO] | 278 aprovados, 0 reprovados |

## 3. As missões em epidemias novas

Sucesso em 400 epidemias que não são as da nota. O erro-padrão é de no máximo 2,5 pontos.

| Missão | Não agir | Referência | Outros planos |
|---|---|---|---|
| Doses contadas | 0,8% | 93,0% | 200 aos 30 casos: 56%; 300 aos 30 casos: 63%; 300 no dia 0: 99,5%, a 10 por dia: 52% |
| O surto não chega à vila | 3,5% | 93,8% | só vacina: 87%; só barreira de 120 dias: 55%; as duas no 1º caso: 76% |
| Escola aberta | 4,0% | 99,0% | dia 0: 29%; 30 casos: 73%; 120 casos: 70%; 200 casos: 9% |
| A granja | 0% | 100% | aos 40 casos: 99%; aos 100: 15%; só abate: 95%; só barreira: 0,8% |
| Todos cansados | 0% | 97,8% | uma campanha no dia 0: 18%; aos 60 casos: 44%; aos 120: 77% |

Os valores de não agir e do plano de referência concordam com as 1000 epidemias da equipe.

## 4. Achados novos

### A31 — Baixa. Em duas missões, a terceira estrela depende do sorteio das 100 epidemias

- Juntando as 1000 epidemias da equipe e as minhas 400, o sucesso real do plano de referência é de 93,9% em *Doses contadas* e de 92,9% em *O surto não
  chega à vila*. Os dois ficam abaixo do corte de 95%, e com esses valores a terceira estrela sairia em 42% e 28% dos sorteios [DERIVADO].
- As alternativas mais seguras que testei custam mais que o alvo: 300 doses (99,5%) e barreira de 120 dias (98,2%) recebem **uma** estrela. Não procurei em
  todos os planos possíveis dentro do alvo.
- Consequência: a tela premia como excelente um plano que, na média, não é, e o faz porque as seeds sorteadas ajudaram.

**Recomendação:** baixar o corte da terceira estrela para 90%. Com ele, os dois planos passariam em cerca de 90% dos sorteios ou mais. É melhor que
trocar as seeds até dar certo, que repetiria o problema.

### A32 — Baixa. Na missão do reservatório, a EDO soma bovinos e pessoas

Joguei o plano de referência na tela [EXECUTADO]. A meta é "0 pessoas infectadas", e o resultado diz: "o pico de infecciosos iria de 62 para 0, e os
casos, de 193 para 4". Os 4 casos são quase todos de **bovinos**: na EDO, as pessoas infectadas somam 0,1. Quem lê logo depois de "Meta cumprida" entende que
a EDO prevê 4 pessoas doentes.

**Recomendação:** mostrar a grandeza da espécie da meta (`Mission.species`), com uma casa decimal quando for menor que 1. Convém dizer também que a
EDO dá uma média, e por isso quase nunca dá zero.

## 5. Respostas às perguntas

### 5.1 Casos acumulados no gatilho

Aceitável, e melhor que o número de infecciosos, pelo motivo que vocês dão. A réplica que nunca chega a X casos não aplicar a medida também está certo:
um gestor de verdade faria o mesmo, e o custo médio reflete isso. Contar importados e as duas espécies é coerente com o que a tela mostra ("infectados
desde o início").

**Um limite a declarar:** a regra só enxerga casos. Quem decide porque "faz dez dias que não aparece ninguém" vê a decisão virar "dez dias depois do
X-ésimo caso", mesmo que na outra epidemia os casos continuem aparecendo.

### 5.2 Seeds fixas

Concordo: a mesma nota para o mesmo plano vale mais que o risco. Mas o risco existe. Com sucesso real de 75%, um plano passa em 15% dos sorteios; quem tenta
cinco planos parecidos passa com algum em 40% a 55%, e com dez, em 49% a 80% [EXECUTADO, simulação; a faixa vai de planos meio correlacionados a
independentes]. Sugestão opcional, sem mudar a nota: um botão "conferir em outras 100", que mostra o resultado em epidemias novas. Ensina, na prática, o que é
ajustar demais um plano aos dados.

### 5.3 As lições

Todas se confirmam nos meus sorteios. Quatro ajustes de texto:

- **Escola aberta.** "Fechar no primeiro dia só adia" está certo aqui (29% contra 99%), porque nada chega enquanto se espera. **Generaliza demais** se o
  estudante levar para uma doença com vacina a caminho: aí, adiar é o objetivo. *Doses contadas* ensina justamente que o tempo vale. Acrescentar: "Sem vacina
  ou tratamento a caminho, ...".
- **O surto não chega à vila, a vacina.** "Quase basta" contradiz a nota: só com vacina o sucesso é de 87%, e nas 100 da nota, 80 (documento 26). Ou seja, **cumpre a
  meta**, e com zero dias de barreira. Melhor: "sozinha, falha em cerca de 1 de cada 8 epidemias".
- **O surto não chega à vila, a barreira.** "Um basta" é forte demais: um infectado **pode** bastar. A barreira de 120 dias deixa passar 1,2 em média, e nenhum só em 30%
  das vezes [DERIVADO], mas a meta é cumprida em 55%.
- **Doses contadas.** O ritmo pesa tanto quanto a data: 300 doses no primeiro dia, a 10 por dia, funcionam menos (52%) que 200 a 40 por dia (93%). Uma
  frase sobre isso completa a lição.

### 5.4 Comparação com a EDO

O aviso do limite de pessoas-dia é suficiente. Usar os dias da rodada do jogador também: a tela diz "com as datas da sua epidemia". Falta só o A32.

## 6. Não verificado

- As missões jogadas com o mouse, a dificuldade para estudantes e o fps durante uma missão.
- O arraste das ações no gráfico: só os testes da suíte.
- Os números de 60 fps no Laboratório, que a equipe mediu.
- **Em aberto de antes:** a causa da diferença em pessoas e cães na *Vila rural*, a barreira no território e nos desvios de rotina, o medo sem atraso, a leitura
  dos três artigos, o piloto com estudantes e os builds.

## 7. Reprodução

```bash
CASO=planos MISSAO=school REPS=400 SAL=rev godot --headless --path . -s docs/revisao/harness_missoes.gd
```

```bash
CASO=tela MISSAO=reservoir godot --headless --path . -s docs/revisao/harness_missoes.gd
```

```bash
CASO=estado godot --headless --path . -s docs/revisao/harness_missoes.gd
```

```bash
python3 -I docs/revisao/oraculo_missoes.py
```

As missões são `doses`, `reservoir`, `school`, `farm` e `fatigue`. O caso `estado` também roda em versões anteriores às missões, para comparar.
