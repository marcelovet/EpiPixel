# Fase 5 — Acabamento (proposta de design)

**Situação: aprovada em 25/12/2026, com as quatro recomendações da seção 7.** Implementação em três entregas (seção 5).

## Intenção

O EpiPixel já ensina, mas só roda no editor do Godot, só em português, e os dados não saem dele. A Fase 5 leva o jogo a outras
pessoas:

1. **Dados:** o estudante analisa no R ou no Python a epidemia que viu na tela.
2. **Textos e acessibilidade:** inglês, daltonismo, letras maiores, teclado.
3. **Programas:** Windows, Linux e navegador, sem instalar o Godot.

A especificação (seção 13) pede "exportação de dados, i18n (PT-BR/EN), acessibilidade, builds para as plataformas-alvo", sem
critério de aceite. A seção 6 propõe um.

**Não pode acontecer:** um arquivo exportado discordar da tela; a versão no navegador mostrar outra epidemia ou outra nota sem
avisar; uma tradução mudar o sentido de um conceito epidemiológico.

**Fora do escopo:** som; celular; modelos de extensão; guia didático e `EQUACOES.md` em inglês; publicar o jogo em algum site
(é outra decisão, depois dos builds).

## 1. O que foi medido antes de propor

| Pergunta | Resultado |
|---|---|
| Os JSON de `models/` e `data/` entram no pacote? | **Sim, os 37, sem filtro especial.** As fases anteriores registraram o contrário como pendência; não procede no Godot 4.8. O pacote abre os 5 mapas, as 5 missões e os 5 tutoriais fora da pasta do projeto |
| Há modelos de exportação instalados? | **Não.** Sem eles não se gera nenhum programa, só o pacote. É um download do site do Godot |
| A fonte embutida tem todos os símbolos? | **Faltam 18:** `→ ↔ ↓ ⁻ ∅ ∝ ᵢ ⱼ ☰ ▶ ▸ ✔ ✘ ★ ☆ ⏮ ⏭ ⏸`. No computador, o sistema empresta a fonte; no navegador não há de onde emprestar |
| Quanto demora avaliar uma missão sem threads? | De **6 a 64 s**, contra 1 a 12 s em paralelo (tabela abaixo) |
| As cores bastam para daltônicos? | **Não sozinhas.** Ver seção 3 |

Avaliação de 100 epidemias neste computador (24 threads), com o plano de referência:

| Missão | Em paralelo | Numa thread só |
|---|---|---|
| Doses contadas | 9,0 s | 51,8 s |
| O surto não chega à vila | 5,6 s | 35,1 s |
| Escola aberta | 10,1 s | 60,1 s |
| A granja | 1,1 s | 5,6 s |
| Todos cansados | 11,6 s | 63,6 s |

São medidas no programa nativo. **No navegador**, medidas em 25/12/2026 com uma versão de teste, no mesmo computador:

| Missão | Chrome, 4 threads (padrão) | Chrome, 16 threads | Chrome, sem threads | Firefox, 4 threads |
|---|---|---|---|---|
| Doses contadas | 78,0 s | 20,9 s | 71,5 s | 65,0 s |
| O surto não chega à vila | 48,4 s | 13,0 s | 43,5 s | 40,7 s |
| Escola aberta | 90,5 s | 23,7 s | 82,4 s | 75,1 s |
| A granja | 8,0 s | 2,1 s | 7,2 s | 6,9 s |
| Todos cansados | 93,8 s | 24,9 s | 84,6 s | 78,1 s |

- **Fluidez:** com threads, 60 fps durante as avaliações e de 57 a 60 no Laboratório com 2000 indivíduos. Sem threads, a tela congela
  durante a avaliação inteira.
- **Réplicas do Laboratório (20):** com 4 threads e 2000 indivíduos, ainda faltavam de 51 a 63 s depois dos 6 s de animação medidos.
- **Threads:** com 4, o tempo é parecido com o de uma só; com 16, cai a cerca de um quarto. É o que se espera se o Godot reservar às
  tarefas de baixa prioridade, como as nossas, 30% das threads (1 de 4; 4 de 16). Confirmado na
  entrega 3: com 3 das 4 threads para as tarefas, *Todos cansados* foi avaliada em cerca de 30 s no Chrome, a 60 fps.
- **Limite da medida:** um computador só, de 24 threads. Um computador de laboratório de ensino pode ser bem mais lento.

## 2. Entrega 1: dados

Um botão **Exportar dados** no Laboratório, no Comparador (cenários A e B) e no fim de uma missão. Gera **um arquivo ZIP**: um só
download também no navegador.

| Arquivo | Conteúdo |
|---|---|
| `serie_edo.csv` | t, cada compartimento, incidência, Rₜ |
| `serie_abm.csv` | o mesmo, com uma coluna `replica` (0 = a rodada da tela) |
| `casos.csv` (*line list*) | uma linha por **infecção** da rodada da tela |
| `transmissao.csv` | arestas infectante → infectado, com os dois tempos |
| `metadados.json` | cenário completo, seed de cada réplica, versão do jogo, plataforma |
| `LEIA-ME.txt` | dicionário das colunas e um exemplo curto em R e em Python |

Decisões:

- **Colunas do `casos.csv`:** `infection_id, agent_id, species, group, t_infection, t_infectious, t_end, end_reason, infector_id,
  infector_infection_id, x, y, place`. A especificação pede id, espécie, grupo, tempos, infectante, posição e local. Acrescento:
  - `group` é a casa, a baia ou o rebanho de origem; vazio quando não há;
  - `infection_id`, porque com SIS e SIRS a mesma pessoa se infecta mais de uma vez;
  - `t_infectious`, que no SEIR difere de `t_infection`;
  - `end_reason`: recuperação, óbito, abate ou **em curso**. Quem ainda está infectado no último dia fica com `t_end` vazio. Tratar
    esses casos como curados encurtaria o período infeccioso; o `LEIA-ME` avisa, e avisa o mesmo sobre casos secundários e k.
- **Casos iniciais e trazidos de fora** entram com `infector_id` vazio. Hoje os iniciais não estão nos eventos.
- **Nomes em inglês, sem acento, iguais nos dois idiomas**, para um script funcionar com arquivos de qualquer turma. Vírgula separa
  colunas e ponto separa decimais. O dicionário vem no idioma da tela.
- **Casos individuais só da rodada da tela.** Das outras réplicas vão as séries; a seed de cada uma está nos metadados.
- **Abrir experimento:** o `metadados.json` pode ser reaberto no Laboratório e refaz a rodada. O leitor de cenários já existe. Como o
  arquivo vem de fora, valores fora da faixa são recusados com uma mensagem, e nenhuma expressão do arquivo é avaliada.

**No motor:** hoje a infecção é registrada, mas o fim dela não. É preciso registrar o início da fase infecciosa e o fim, sem sortear
nada a mais: as 12 combinações de controle devem continuar idênticas.

## 3. Entrega 2: inglês e acessibilidade

### Inglês

- São **776 textos, cerca de 9.100 palavras**. Vão para `i18n/en.csv`. O seletor de idioma fica no menu; na primeira vez, vale o idioma
  do sistema.
- **Glossário antes da tradução**, com os termos de Keeling & Rohani (*herd immunity threshold*, *final size*, *attack rate*), para o
  mesmo conceito ter sempre o mesmo nome.
- **Números:** hoje a vírgula decimal é fixa em `ui/fmt.gd`; passa a seguir o idioma.
- **Teste:** as duas línguas têm as mesmas chaves e os mesmos marcadores (`%d`, `%s`) na mesma ordem, e nenhum texto estoura o painel.
- **Quem revisa:** eu traduzo; o consultor confere os termos. Não substitui a leitura por um falante nativo.

### Cores

Simulei os três tipos de daltonismo (matrizes de Machado, Oliveira & Fernandes, 2009, conferidas na [página dos autores](https://www.inf.ufrgs.br/~oliveira/pubs_files/CVD_Simulation/CVD_Simulation.html)) e medi a
distância entre as cores dos compartimentos (ΔE 1976; abaixo de uns 10, difíceis de separar em linhas finas):

| Par | Visão comum | Pior caso |
|---|---|---|
| Suscetível × Exposto | 88 | **7** (deuteranopia) |
| Exposto × Infeccioso | 40 | **8** (tritanopia) |
| Suscetível × Recuperado | 130 | 21 (tritanopia) |
| Suscetível × Infeccioso | 109 | 31 (deuteranopia) |

As formas já separam os estados no mapa e na legenda, mas entre dois marcadores uma linha do gráfico só tem a cor. Proponho uma opção
**Cores para daltônicos**, que troca as cores dos compartimentos em todas as telas de uma vez, com teste exigindo ΔE ≥ 20 em todos os
pares e nos três tipos. A paleta atual continua padrão. As sprites não mudam: o estado é desenhado por cima.

*Resultado:* a paleta nova tem ΔE ≥ 34 em todos os pares e contra o fundo do gráfico, na visão comum e nos três tipos.

### Leitura e controle

- **Tamanho do texto:** 100%, 125% e 150%. Hoje há rótulos de 11 px. Em 150% os painéis precisam rolar, e o gráfico não pode sumir.
- **Teclado:** o mapa e o gráfico só respondem ao mouse. Setas movem o cursor do gráfico; no mapa, passam de um infectado a outro e
  *Enter* abre a ficha. Atalhos: espaço (tocar/pausar), ponto (um passo). Foco sempre visível.
- **Menos movimento:** opção que tira a animação das sprites e a interpolação.
- **Leitor de tela:** botões e campos com nome, e um **resumo em texto do gráfico** (pico, dia, tamanho final), útil a todos. Não prometo
  uso completo sem visão: mapa e diagrama são desenhos, e não tenho como testar com quem usa leitor.

As preferências ficam em `user://`, como o progresso.

### Fontes

A **DejaVu Sans** (licença livre, já instalada neste computador) cobre 15 dos 18 símbolos; os três de tocar (`⏮ ⏭ ⏸`) viram desenhos.
Ela entra como reserva da fonte atual, com registro em `CREDITS.md`. A fonte em pixel que a especificação pede (seção 9), com todos os
acentos, fica só nos títulos e exige um download (decisão B).

## 4. Entrega 3: programas

| Plataforma | Como | Limite conhecido |
|---|---|---|
| Linux | executável de 64 bits | — |
| Windows | gerado aqui, no Linux | sem assinatura digital, o Windows mostra um aviso na primeira vez. Não tenho Windows para testar |
| Navegador | WebAssembly, testado no Chrome e no Firefox deste computador | ver abaixo |

**Navegador, com ou sem threads.** Com threads, a avaliação roda ao lado da tela, mas a página precisa ser servida com dois cabeçalhos
de isolamento (COOP e COEP), e nem todo site permite. Sem threads, abre em qualquer lugar, mas a janela **congela** durante a conta,
que em nativo já levaria até 64 s. Recomendo **com threads** (decisão A).

**Mesma seed, outra plataforma.** Seno, cosseno e logaritmo podem diferir no último algarismo entre sistemas, e numa simulação de
contatos isso basta para mudar quem infecta quem. As médias não mudam; a rodada e, no limite, uma estrela podem mudar. Vou comparar o
Linux com o navegador. Se diferirem, o guia e os metadados dizem que a seed só repete a rodada na mesma plataforma.

*Resultado:* a EDO é idêntica nas 12 combinações testadas. A rodada dos agentes difere do programa de Linux, mas Chrome e Firefox, com ou
sem threads, dão a mesma. Os sucessos dos planos de referência, de 100, vão de 96, 96, 98, 100 e 98 (Linux) para 96, 98, 98, 100 e 100
(navegador), na ordem da tabela da seção 1: nenhuma estrela muda. O jogo avisa ao abrir um experimento de outro sistema ou versão.

**Gráficos.** O navegador usa o modo *Compatibility* do Godot, diferente do atual. Proponho usá-lo em todas as plataformas, para a
aparência ser uma só e notebooks antigos abrirem o jogo, **se** as capturas e os 60 fps se mantiverem.

Um roteiro `tools/exportar.sh` gera os três programas, sem testes nem documentos internos dentro. A versão passa a **1.0.0**. Os programas
ficam em `build/`, fora do Git. Publicar em GitHub Releases ou num site é outra autorização.

**O risco vai na frente:** se a decisão B for aprovada, um build de navegador de teste sai antes da entrega 1, para medir a lentidão.
Se uma missão passar de 2 minutos para avaliar, volto com alternativas em vez de cortar réplicas por conta própria.

*Resultado da entrega 3:* as capturas nos dois modos gráficos diferem em até 0,01% dos pixels, e os 60 fps se mantêm. A exigência de
cabeçalhos no site caiu: um *service worker* os acrescenta, e basta HTTPS.

## 5. Ordem

1. Teste do navegador (só medir) e **Dados**.
2. **Inglês e acessibilidade**.
3. **Programas**, com os textos já definitivos.

Cada entrega termina com a suíte completa, conferência na janela, documentação e parecer ao consultor, como antes.

## 6. Critérios de aceite

1. **Dados:** séries e contagens recalculadas a partir dos CSV, em Python, iguais às da tela; reabrir `metadados.json` refaz a rodada
   idêntica; as 12 combinações de controle não mudam.
2. **Casos:** toda aresta liga dois casos existentes, com o infectante infeccioso naquele momento; nenhuma infecção em curso aparece como
   encerrada.
3. **Inglês:** nenhuma chave faltando e nenhum marcador trocado; capturas de todas as telas sem corte.
4. **Cores:** ΔE ≥ 20 entre todos os compartimentos nos três tipos de daltonismo, com a opção ligada.
5. **Teclado:** um tutorial e uma missão completos sem mouse.
6. **Programas:** os de Linux e do navegador abrem fora da pasta do projeto, completam um tutorial e avaliam uma missão; nenhum símbolo
   faltando no navegador; 60 fps com 2000 indivíduos no programa de Linux. O de Windows é gerado, mas só vale como testado depois que
   alguém o abrir no Windows.

## 7. Decisões

| | Recomendo | Alternativa |
|---|---|---|
| **A. Navegador** | Com threads, em site que permita os cabeçalhos | Sem threads: abre em qualquer site, mas congela durante as avaliações |
| **B. Downloads** | Autorizar os modelos de exportação do Godot 4.8 (site oficial) e uma fonte em pixel de licença livre; informo arquivo, origem e tamanho antes de cada um | Só DejaVu, sem fonte em pixel; sem os modelos não há programas |
| **C. Inglês** | Interface, tutoriais e missões, mais um README curto | Traduzir também o guia didático (mais 2.900 palavras) |
| **D. Reabrir experimento** | Incluir: dá uso ao "garantindo reprodutibilidade" da especificação | Só exportar |

**Opcional, sugerido pelo consultor:** o botão "conferir em outras 100", que testa o plano de uma missão em epidemias novas sem mudar a
nota. Caberia na entrega 1. Não está incluído sem o seu pedido.
