# Fase 5, 2ª entrega — Inglês e acessibilidade (parecer de desenvolvimento)

**Branch:** `fase-5-ingles-acessibilidade`. **Data:** 2026-12-25. **Design:** `docs/superpowers/specs/2026-12-25-fase-5-acabamento-design.md`
(seção 3), aprovado pelo usuário e ainda não visto por você. Você também ainda não respondeu ao parecer 29 (Dados).

## 1. O que mudou

- **Inglês:** todos os textos da tela, os tutoriais, as missões e o `LEIA-ME` dos dados exportados (826 textos, cerca de 10.200 palavras).
  Os números seguem o idioma. O guia didático e `EQUACOES.md` continuam só em português.
- **Texto** em 100, 125 e 150%. **Cores para daltônicos.** **Menos movimento.**
- **Teclado:** tudo se alcança sem mouse, inclusive o cursor do gráfico e a ficha de um infectado no mapa.
- **Resumo do gráfico em texto**, no Laboratório.
- **Fonte reserva** (DejaVu Sans) para os símbolos que faltavam.

Nada disso toca o motor. As 12 combinações de sempre continuam idênticas bit a bit.

## 2. O que gostaríamos que você avaliasse

1. **Termos em inglês.** O glossário está em `docs/GLOSSARIO.md`. As escolhas em que temos menos certeza:
   - *movement control* para barreira sanitária;
   - *animal unit* para granja;
   - *mass gathering* para aglomeração, que no jogo pode ser de poucas pessoas;
   - *replicate*, e não *replica* nem *realization*;
   - *susceptible*, *infectious* usados como nome ("302 infectious").
2. **Sentido das explicações.** Uma tradução pode estar em bom inglês e dizer outra coisa. Onde isso mais importa: as respostas dos quizzes
   (`TUT_*_WHY`), as lições das missões (`MISSION_*_LESSON`) e o quadro "Por que diferem?" em `i18n/en.csv`.
3. **Resumo do gráfico.** Diz pico, dia, novas infecções e infecciosos no fim, na EDO e na rodada. Falta algo essencial para quem não vê o
   gráfico?

## 3. O que conferimos

- **Idiomas:** mesmas chaves e mesmos marcadores, na mesma ordem; nenhuma palavra portuguesa comum no inglês; todo símbolo existe nas fontes
  do jogo. Todo número citado nos tutoriais, nas duas línguas, é recalculado pelo motor.
- **Cores:** simulamos os três tipos de daltonismo com as matrizes de Machado, Oliveira & Fernandes (2009), conferidas na página dos autores.
  Como ela não diz se valem em RGB linear ou sRGB, testamos os dois. O menor ΔE entre compartimentos, ou contra o fundo do gráfico, é 34
  (antes, 7). A meta era 20.
- **Tamanho:** o Laboratório cabe em 1280×720 nas duas línguas e nos três tamanhos, com cada modelo, população e mapa trocados um de cada vez.
  Nas outras telas, a largura cabe e a altura que passar rola.
- **Sem mouse:** um teste completa o tutorial SIR e outro joga uma missão até a avaliação, só com eventos de teclado. Os dois partem do menu e usam *Tab*
  para chegar aos botões.
- **Desempenho:** 60 fps com 2000 indivíduos e réplicas rodando, em 100% e em 150%.
- **Suíte completa:** 309 testes, todos aprovados. Depois dela, só mudou o começo dos dois testes sem mouse, que agora partem do menu com *Tab*; o arquivo deles passou de novo.

## 4. Limitações

- **Ninguém de fora conferiu.** Nenhum falante nativo leu o inglês, nenhuma pessoa daltônica viu as cores e ninguém usou um leitor de tela.
- **Várias espécies:** as cores de cada espécie são tons da cor do compartimento, e o teste de ΔE só cobre os tons principais. Com quatro
  espécies, distinguir as linhas pela cor é difícil para qualquer pessoa.
- **Gráfico em letras grandes:** com quatro espécies, a legenda ocupa três linhas. Em 125 e 150%, ela volta ao tamanho de 100% quando passaria
  de duas linhas, para o gráfico não sumir; mesmo assim ele fica com cerca de 60 px de altura. A matriz entre três ou quatro espécies também tem
  letra limitada a 13 px.
- **Mapa ampliado:** continua sem mostrar os avisos da simulação.
- **Fonte em pixel** para os títulos: ainda não foi escolhida; exige um download que o usuário precisa autorizar.
