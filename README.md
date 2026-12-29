# EpiPixel

*[English version](README.en.md)*

**Um jogo didático de epidemiologia em pixel art.** Você solta uma doença numa vila, numa granja ou numa fazenda, acompanha quem infecta
quem e tenta controlá-la com recursos limitados. Ao lado do mapa, as equações dos modelos compartimentais (SIR e variações) contam a mesma
história de outro jeito.

![Vila rural com casas, rio, pasto e mata; à direita, a ficha de uma pessoa infectada e o gráfico da epidemia](docs/imagens/vila-rural.png)
*O mapa Vila rural: pessoas, bovinos, cães e fauna silvestre. A ficha mostra que a pessoa marcada em branco se infectou no pasto, e de quem.*

**[Baixar o jogo](https://github.com/marcelovet/EpiPixel/releases/latest)** (Linux e navegador) · [Guia para o professor](docs/GUIA_DIDATICO.md) · [Equações](docs/EQUACOES.md)

## A ideia

A mesma epidemia aparece sempre duas vezes, com os mesmos parâmetros:

- **Pelas equações (EDO):** uma população homogênea, sem acaso, em curvas lisas. É o modelo dos livros.
- **Por indivíduos (ABM):** cada pessoa ou animal se move, encontra outros, adoece e se recupera. Há acaso, lugares, rotinas e
  comportamentos, e a mesma doença pode explodir ou se apagar sozinha.

Quando as duas concordam, o estudante vê de onde vêm as equações. Quando discordam, a pergunta "por que diferem?" é a aula: a tela
compara a curva da EDO com uma rodada e com a média e a faixa de 95% de várias réplicas.

É feito para graduação e pós-graduação em medicina veterinária, medicina, saúde pública e epidemiologia. Está em português e inglês.

## O que dá para fazer

### Tutoriais

Seis modelos, um de cada vez. Em cada um, o estudante prevê o que vai acontecer, experimenta, vê a explicação na equação e responde a três
perguntas.

| Tutorial | Pergunta central |
|---|---|
| **SIR** | Por que a epidemia acaba antes de atingir todos? |
| **SIS** | O que acontece quando a doença não deixa imunidade? |
| **SIRS** | E quando a imunidade passa com o tempo? |
| **SEIR** | O que muda se há um período latente, entre se infectar e transmitir? |
| **SIRV** | Quantos é preciso vacinar? |
| **SIRD** | Uma doença que mata mais depressa mata mais gente? |

### Missões

Uma meta, recursos limitados e o acaso contra. Você pausa, decide no dia em que está e não pode voltar atrás. No fim, o seu plano é repetido em
**100 epidemias**: a nota, de até três estrelas, é do plano, e não da sorte.

| Missão | O problema |
|---|---|
| **Doses contadas** | Vila de 600 pessoas e no máximo 300 doses, que demoram a chegar. Não passe de 100 infecciosos ao mesmo tempo |
| **O surto não chega à vila** | Bovinos infectados chegam de fora, e não há vacina para pessoas. Nenhuma pessoa pode se infectar |
| **Escola aberta** | Fechar a escola ou o trabalho ajuda, mas só há 4000 pessoas-dia de casa para gastar |
| **A granja** | 500 animais, 20 já infectados e no máximo 200 abates. Salve ao menos 250 que nunca se infectaram |
| **Todos cansados** | Só há máscaras, e as pessoas desistem delas com o tempo. Controle também a segunda onda |

![Fim da missão Doses contadas: meta não cumprida, com o plano funcionando em 14 de 100 epidemias](docs/imagens/missao.png)
*Nesta partida o limite não foi ultrapassado, mas foi sorte: o mesmo plano só funciona em 14 de 100 epidemias.*

### Comparador

Dois cenários lado a lado que diferem em **um único fator**: um parâmetro, o mapa, o movimento ou uma medida de controle. A tabela traz a
diferença nas equações e nos indivíduos, com intervalo de 95%.

![Comparador: a mesma doença em campo aberto e na Vila, com mapas, curvas e tabela de diferenças](docs/imagens/comparador.png)

### Laboratório

Liberdade total, para experimentar e para preparar aulas.

![Laboratório: parâmetros à esquerda, mapa e gráfico no centro, diagrama e equações à direita](docs/imagens/laboratorio.png)

- **Modelos:** SIR, SIS, SIRS, SEIR, SIRD (com morte pela doença) e SIRV (com vacina tudo-ou-nada ou *leaky*, que protege todos em parte). Todos aceitam nascimentos e mortes.
- **Espécies:** humanos, bovinos, cães e fauna silvestre, com uma matriz editável de quem transmite para quem.
- **Mapas:** *Campo aberto*, *Vila*, *Granja*, *Fazenda*, *Campo e mata* e *Vila rural*, com casas, escola, trabalho, mercado, baias, pasto e mata.
- **Comportamento:** rotina diária, passeio ao acaso, rebanho, território, fauna noturna, saltos longos e superespalhadores.
- **Medidas de controle:** vacinação, máscara, isolamento dos casos, fechamento de lugares, abate sanitário e barreira sanitária.
- **Reações e eventos:** medo da doença, cansaço da máscara, autoisolamento, aglomerações, viajantes infectados e trânsito de animais.
- **Indicadores:** R₀, Rₜ, pico, tamanho final, imunidade de rebanho, cobertura vacinal crítica, equilíbrio endêmico e chance de a
  epidemia se apagar cedo.
- **Investigação:** clique num indivíduo para ver quando, onde e por quem ele se infectou, e a cadeia de casos que saiu dele.

### Dados para a aula de análise

O Laboratório, o Comparador e as missões exportam um ZIP com as séries, a lista de casos, quem infectou quem e um guia das colunas,
com exemplos em R e Python. O arquivo exportado pelo Laboratório pode ser reaberto nele, para refazer a mesma simulação.

### Acessibilidade

Letras em 100, 125 e 150%, cores para daltônicos (cada estado tem também uma forma própria), menos movimento, uso completo pelo teclado e resumo do
gráfico em texto.

## Como jogar

Baixe na [página de versões](https://github.com/marcelovet/EpiPixel/releases/latest):

| Versão | Como abrir |
|---|---|
| **Linux** (64 bits) | extraia o ZIP e execute `EpiPixel.x86_64` |
| **Navegador** | é para hospedar: ponha a pasta `web` num site com HTTPS. Abrir o `index.html` direto do disco não funciona. Para testar no próprio computador, rode `python3 -m http.server` dentro da pasta e abra `http://localhost:8000` |
| **Windows** | ainda não publicada, porque não foi testada num Windows. Dá para [gerar o programa](#gerar-os-programas) |

- **Para uma turma, no navegador:** prefira um site que envie os cabeçalhos `Cross-Origin-Opener-Policy: same-origin` e
  `Cross-Origin-Embedder-Policy: require-corp`. Sem eles, a página tenta resolver sozinha e recarrega uma vez, mas nem todo navegador aceita.
- **Computadores fracos:** prefira o programa ao navegador e use até 1000 indivíduos. Sem placa de vídeo, o jogo fica lento demais. As
  medições, feitas por simulação, estão em [PC_FRACO.md](docs/PC_FRACO.md).
- **Primeira vez?** Comece pelo tutorial SIR e siga a ordem do menu.

## Para professores

O [guia didático](docs/GUIA_DIDATICO.md) traz o preparo da aula, o que discutir em cada tutorial e missão e 49 experimentos com roteiro, dos
modelos básicos à análise dos dados exportados. O [glossário](docs/GLOSSARIO.md) traz os termos em português e inglês.

## Limites

- **É material de ensino.** As doenças são hipotéticas e os valores, ilustrativos. O jogo não serve para prever epidemias reais nem para orientar
  decisões de saúde.
- **Ainda não foi testado com estudantes**, e o inglês não foi revisado por um falante nativo.
- **O que ele simplifica:** o jogador vê todos os infecciosos, quando na vida real só parte dos casos é notificada; não há internação;
  só o SIRD tem morte pela doença; e os custos das medidas não se comparam entre si.

## Para desenvolvedores

Feito em [Godot 4.8](https://godotengine.org), em GDScript. O núcleo de simulação não depende das telas, e modelos, populações, mapas, tutoriais e
missões são arquivos JSON: um modelo novo é um arquivo novo em `models/`.

### Executar a partir do código

```bash
godot --path .
```

Ou abra a pasta no editor do Godot e pressione F5.

### Testar

```bash
GODOT=/caminho/do/godot tests/run.sh
```

São 331 testes, que comparam a simulação com resultados teóricos e a EDO com os indivíduos. A suíte completa leva cerca de 25 minutos; para rodar uma parte, passe um
filtro, como `tests/run.sh ode`.

### Gerar os programas

Com os modelos de exportação do Godot 4.8 instalados:

```bash
GODOT=/caminho/do/godot tools/exportar.sh
```

Saem em `build/` os ZIP de Linux, Windows e navegador. O de Windows não tem assinatura digital, então o sistema deve mostrar um aviso na primeira vez.

### Estrutura

```
core/      simulação: equações, indivíduos (abm/), indicadores e exportação (data_io/)
models/    modelos compartimentais em JSON
data/      populações, mapas, medidas prontas, tutoriais e missões em JSON
scenes/    menu, Laboratório, Comparador e missões
ui/        componentes de interface
assets/    pixel art e fonte
i18n/      textos em português e inglês
tests/     testes automáticos
tools/     geração dos programas e simulação de computador fraco
docs/      documentação
```

### Documentação

| Documento | Conteúdo |
|---|---|
| [EQUACOES.md](docs/EQUACOES.md) | Todas as equações, suposições e referências |
| [ARQUITETURA.md](docs/ARQUITETURA.md) | Organização do código, formato dos arquivos, testes e desempenho |
| [revisao/](docs/revisao) | Pareceres do revisor e as respostas, entrega por entrega |
| [instructions.md](instructions.md) | Especificação original do projeto |

## Licença

Código sob [MIT](LICENSE) e arte própria sob [CC BY 4.0](LICENSE-ASSETS.md). Autoria da arte e material de terceiros em [CREDITS.md](docs/CREDITS.md).
