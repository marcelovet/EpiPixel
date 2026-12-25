# Fase 4 — O jogo (proposta de design)

**Situação: aprovada em 24/12/2026, com as quatro recomendações da seção 10.** Implementação em três entregas (seção 8).

## Intenção

Até aqui, o EpiPixel é um laboratório para quem já sabe o que procurar. A Fase 4 dá ao estudante um caminho:

1. **Aprender:** tutoriais curtos, um por modelo, com um experimento e perguntas.
2. **Comparar:** o que muda quando só um fator muda?
3. **Decidir:** missões com meta, recursos limitados e o acaso contra.

E dá ao mundo a aparência de uma vila rural, no lugar dos quadrados com letras.

**Não pode acontecer:** a arte ou a pontuação mudarem um resultado da simulação; uma missão premiar a sorte; uma resposta de
quiz contradizer o motor.

**Fora do escopo:** exportação de dados, inglês, builds (Fase 5); som; contaminação ambiental; mapa de calor (opcional na
especificação); os modelos de extensão.

## 1. Modos

O jogo abre num menu: **Tutoriais, Missões, Comparador, Laboratório**. O Laboratório é a tela atual, sem perder nada.

Os quatro modos usam o mesmo objeto novo, `Scenario` (em `core/`, sem interface): modelo, parâmetros, população, mapa,
comportamentos, ações e seed, lido de JSON e gravado em JSON. Hoje esse estado está espalhado em `scenes/main.gd` (950 linhas), que
será dividido. Os arquivos de `data/cenarios/`, que só têm ações, continuam valendo.

O progresso (tutoriais e missões concluídos) fica só no computador, em `user://`, sem nome nem conta.

## 2. Arte

**Restrição encontrada:** nos mapas com lugares, um tile ocupa 8 px na tela, e uma casa, 13 px. Tiles de 16×16 não cabem no
tamanho atual do mapa. Por isso:

| Nível | Tile na tela | O que aparece |
|---|---|---|
| Visão geral (a de hoje) | 8 px | Lugares em cores simples e um marcador por indivíduo |
| Mapa ampliado | 16 px | Arte completa; o mapa de 64×36 tiles inteiro ocupa 1024×576 px |
| Aproximado | 32 px | A mesma arte em 2×, com câmera que se move |

O campo aberto e a *Granja*, que têm metade da largura, já estão em 16 px na visão geral. "Mapa ampliado" é um botão que recolhe os
painéis; gráfico e controles de tempo ficam numa faixa estreita.

- **Indivíduos:** pessoas, cães e fauna em 8×8, bovinos em 16×16, com 2 quadros parados e 4 andando. O estado aparece no marcador atual (cor **e**
  forma), sobre a cabeça. A roupa nunca indica estado.
- **Lugares:** casa, escola, trabalho, mercado, pasto, baia, mata e posto de saúde. O desenho segue o retângulo do lugar, sem alterar posição,
  tamanho ou capacidade.
- **Mapa novo, *Vila rural*:** casas, escola, mercado, posto, pasto, curral, galpão, mata e rio, com pessoas, bovinos, cães e
  fauna. O posto é um lugar de trabalho com desenho próprio. O rio é só visual: não bloqueia o movimento, e a ajuda diz isso.
- **Paleta:** DB32, a mesma dos compartimentos.

**Desvio da especificação:** ela pede resolução base de 640×360 para tudo. Proponho isso só para o mundo (no nível aproximado, a
janela mostra 640×360 pixels de arte em 2×). Equações, controles e gráficos continuam em 1280×720, porque não caberiam legíveis em 640×360.

**Fonte:** pixel nos títulos e no mapa; a fonte atual nas equações e nos textos longos. Vou procurar uma com licença livre e
acentuação completa, e pedir sua autorização antes de baixar.

### Quem desenha (decisão A)

1. **Arte própria, desenhada por mim no Pixelwright (recomendo).** É o estúdio de pixel art já conectado a esta sessão; você vê
   o desenho surgir e pode corrigir. Estilo único, na paleta certa, licença CC BY 4.0. Custo: mais tempo. Ainda não verifiquei os termos de uso
   dele sobre os desenhos; faço isso antes de começar.
2. **Pacote CC0 pronto.** Mais rápido e bem-acabado, mas com paleta e tamanhos dos outros, e talvez sem galpão, baia ou fauna.
3. **Arte gerada por código no repositório.** Sem dependência externa; resultado mais simples.

## 3. Inspecionar um indivíduo

Clicar num indivíduo mostra espécie, estado, histórico (quando se infectou, onde, por quem) e quantos infectou. A cadeia dele é destacada
no mapa. É um item da especificação (§7) que ficou para trás na Fase 2; os dados já são registrados. Casos de fora aparecem como "veio de fora".

## 4. Comparador

Dois cenários, A e B, que diferem em **um único fator** escolhido numa lista (um parâmetro, o mapa, um comportamento ou uma ação). A tela
impede uma segunda diferença. Os dois usam as mesmas seeds.

- **Lado a lado:** os dois mapas em visão geral, com o mesmo relógio.
- **Sobrepostos:** curvas da EDO e médias das réplicas, com faixa de 95%.
- **Diferença B − A:** casos, pico e dia do pico, com o intervalo das réplicas pareadas, o mesmo método da Fase 3c.

A tela explica o limite: a mesma seed só mantém as rodadas iguais até a primeira diferença; depois disso, elas se separam também pelo acaso.
Por isso a conclusão vem das réplicas, não das duas rodadas visíveis.

## 5. Tutoriais

Cinco, na ordem da especificação: SIR, SIS, SIRS, SEIR, SIRV. Cada um leva cerca de 10 minutos e segue o mesmo roteiro:

1. **Objetivo**, em uma frase. Ex. (SIR): "entender por que a epidemia acaba antes de infectar todos".
2. **Prever:** o estudante responde antes de ver.
3. **Experimentar:** "dobre γ e observe o pico". A tela destaca o controle, bloqueia os outros e reconhece quando foi feito.
4. **Explicar:** o que aconteceu, com a equação.
5. **Quiz** de três perguntas, com a explicação de cada alternativa. Sem nota: errar mostra o porquê e deixa tentar de novo.

Os tutoriais são dados (`data/tutoriais/*.json`), com um conjunto pequeno de verificações (parâmetro mudou para x, a rodada chegou ao dia t, uma
ação foi criada). Toda resposta numérica do quiz é **conferida contra o motor por um teste**.

## 6. Missões

### Como se joga (decisão B)

1. **Decidir durante a epidemia (recomendo).** O jogador vê a epidemia avançar, pausa e age a partir do dia atual; a ação vale após o
   atraso dela. Não dá para agir no passado. Isso é possível porque acrescentar uma ação no dia t não altera nada antes de t: medi nas 11 ações,
   sem mapa, com 1000 e 2000 indivíduos. O recálculo levou de 0,6 a 2 s para 60 dias.
2. **Planejar tudo antes.** Mais simples, porém é um exercício de planilha, sem a tensão do atraso.

### Como se avalia (decisão C)

Uma rodada só pode dar certo por sorte. Por isso, ao fim, o plano do jogador é repetido em **40 réplicas** com outras seeds:

- **Meta cumprida** se der certo em pelo menos 80% delas. A tela mostra "deu certo em 34 de 40".
- **Três estrelas:** meta cumprida; custo até o alvo da missão; as duas coisas **e** 90% de sucesso (eram 95%; mudou com o parecer 27). Sem soma de pontos: juntar casos e custo
  num número exigiria inventar um peso entre eles.
- A tela separa plano e sorte: "na sua epidemia funcionou, mas o plano falha em 14 de 40".

Com 40 réplicas, um plano de 80% oscila cerca de ±6 pontos (um erro-padrão). As seeds da avaliação são fixas por missão: o mesmo plano recebe
sempre a mesma nota.

A mensagem final explica o resultado também pela EDO, e avisa quando ela não representa a medida.

### As cinco primeiras

| Missão | Meta | Recurso limitado | Ideia |
|---|---|---|---|
| Doses contadas | Infecciosos ao mesmo tempo nunca acima da capacidade do posto | 300 doses, que chegam com atraso | Vacinar cedo vale mais que vacinar muito |
| O surto não chega à vila | Nenhuma pessoa infectada em 120 dias | Barreira e vacina para bovinos | Agir no reservatório protege o hospedeiro terminal |
| Escola aberta | Pico abaixo do limite | Pessoas-dia em casa | Fechar um lugar tem custo, e o momento importa |
| A granja | Salvar o máximo do plantel | Animais abatidos | Abater cedo e pouco contra tarde e muito |
| Todos cansados | Evitar a segunda onda | Máscara com adesão que cai | Medidas longas perdem força |

"Capacidade do posto" é o número de infecciosos ao mesmo tempo. O modelo não tem internação, e a tela diz isso. Metas e limites numéricos serão
escolhidos por simulação, com duas exigências: **não fazer nada** falha, e existe um plano que cumpre a meta. Se uma ideia da tabela não se
confirmar na simulação, a missão muda, não o motor.

### Pendências da Fase 3 que entram aqui

- **Arrastar as ações no gráfico.**
- **Vacinar por tipo de lugar** (escola, trabalho). A EDO recebe as mesmas doses ao acaso, e a tela avisa que o alvo não é representado.

### Recomendações do consultor (pareceres 20 e 22), aprovadas em 24/12/2026

Valem as três: sucesso de não agir ao lado do plano, gatilho em vez de dia fixo e 100 réplicas. Onde este documento diz 40 réplicas, leia 100.
Os motivos:

- **Gatilho em vez de dia fixo:** nas réplicas, a epidemia começa antes ou depois, e um bom plano reativo pode ser reprovado só por isso.
  Opções: gravar a ação com a condição em que foi tomada ("20 infecciosos") ou usar I₀ alto o bastante para sincronizar as réplicas.
- **Sucesso de não agir** ao lado do sucesso do plano, nas mesmas seeds: com poucos casos iniciais, a epidemia pode sumir por acaso.
- **Corte de 80%:** com 32 acertos em 40, um plano de 75% passa em 30% dos sorteios de seeds, e um de 85% é reprovado em 14%. Com 80 em 100,
  15% e 7%. Mostrar o intervalo ou usar 100 réplicas; planos de referência com pelo menos 90%.

Ordem de preferência do consultor: mostrar o sucesso de não agir; gatilho (I₀ alto eliminaria a extinção precoce, que é parte do que se quer
ensinar); 100 réplicas se o tempo permitir, senão 40 com o intervalo à vista.

## 7. Critério de aceite

1. A arte não muda a simulação: resultados idênticos bit a bit nas 12 combinações atuais.
2. 2000 indivíduos animados no mapa ampliado: 60 fps com as réplicas concluídas. **Com elas rodando, hoje o jogo já fica abaixo disso** (53 fps na última
   medição); a meta é não piorar.
3. Cada compartimento é reconhecível sem cor, no mapa, no gráfico e no diagrama.
4. Um cenário gravado e lido dá o mesmo resultado, bit a bit.
5. Comparador com A = B: diferença zero em toda réplica. A interface recusa um segundo fator.
6. Todo tutorial pode ser concluído por um teste que executa os passos; toda resposta numérica confere com o motor.
7. Acrescentar uma ação no dia t não altera os dias anteriores, **em todos os mapas** (falta medir com lugares: fechamento, barreira e trânsito).
8. Em cada missão, não fazer nada falha, e o plano de referência cumpre a meta. O orçamento nunca é ultrapassado.
9. O mesmo plano recebe sempre a mesma avaliação.
10. Cada tutorial e cada missão percorridos por mim na janela, com captura de tela.

## 8. Entregas

1. **Mundo:** arte, mapa ampliado, *Vila rural* e inspeção.
2. **Aprender:** `Scenario`, menu, comparador e tutoriais.
3. **Missões:** decisões durante a rodada, avaliação, cinco missões, arrastar ações e vacinar por lugar.

Cada entrega termina com um parecer para o consultor. Para ele interessam sobretudo a avaliação das missões e os textos dos tutoriais.

## 9. Riscos

- **Dividir `main.gd`** pode quebrar a tela atual. Faço isso antes dos modos novos, com os testes da cena como rede.
- **Espera:** 40 réplicas levam alguns segundos, mais nos mapas com lugares. A tela mostra progresso. Fechar um lugar também pode exigir nova calibração.
- **Suíte longa** (cerca de 40 min). As missões acrescentam simulações; os testes delas usarão populações pequenas.
- **Tempo de arte** é o mais difícil de prever. Se faltar algo, o desenho simples atual continua no lugar.

## 10. Decisões (aprovadas: a primeira opção de cada uma)

- **A. Arte:** desenhada por mim no Pixelwright, pacote CC0 ou gerada por código.
- **B. Missões:** decidir durante a epidemia ou planejar antes.
- **C. Avaliação:** 40 réplicas com 80% de sucesso e estrelas, sem soma de pontos.
- **D. Resolução:** 640×360 só para o mundo, interface em 1280×720.
