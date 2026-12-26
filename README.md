# EpiPixel

*[Short version in English](README.en.md)*

Simulador didático, em pixel art, de modelos compartimentais de doenças
infecciosas (SIR e variações), feito em **Godot 4.8 / GDScript**. Público-alvo:
graduação e pós-graduação em medicina veterinária, medicina, saúde pública e
epidemiologia.

Especificação completa: [`instructions.md`](instructions.md).

## Estado atual

- **Fase 0 — Fundação**: estrutura do projeto, executor de testes headless, documentação inicial.
- **Fase 1 — MVP determinístico**: motor compartimental genérico definido por dados
  (JSON), solver RK4, modelos SIR, SIS, SIRS, SEIR, SIRV (vacina tudo-ou-nada e
  *leaky*), R₀ analítico e por matriz de próxima geração, Rₜ, pico, tamanho final,
  limiar de imunidade de rebanho, cobertura crítica, equilíbrio endêmico e
  probabilidade de extinção precoce; interface com parâmetros, gráfico, diagrama,
  equações e indicadores.
- **Fase 2 — ABM básico**: simulação baseada em agentes do mesmo modelo, num mapa
  de 32×18 tiles: passeio aleatório ou mistura homogênea, hash espacial, relógios
  exponenciais/Erlang, árvore de transmissão, calibração pela EDO (c̄) ou modo
  livre, sobreposição EDO × ABM com média e faixa de 95% de réplicas em paralelo,
  R₀ emergente, Rₜ de coorte, extinções precoces e o quadro "Por que diferem?".
  2000 agentes a 60 fps.
- **Fase 3a — Espécies, WAIFW e heterogeneidade**: populações com várias espécies
  (`data/populacoes/`, exemplos *Cães e humanos* e *Bovinos e humanos*), matriz de
  transmissão entre espécies (WAIFW) editável, R₀ total e dentro de cada espécie,
  EDO e ABM por espécie (calibração c̄_gh), perfis de comportamento por espécie
  (passeio aleatório, mistura homogênea, voos de Lévy) e superespalhadores
  (infecciosidade individual Gama, com a teoria da extinção precoce de
  Lloyd-Smith et al. generalizada para período Erlang).
- **Fase 3b, 1ª entrega — Lugares e rotinas**: mapas com casas, trabalho, escola, mercado e baias
  (`data/mapas/`: *Vila*, *Granja*, *Fazenda*), rotina diária e confinamento, três regras de
  calibração que levam o β do mapa à EDO e ao R₀, onde ocorrem as infecções e desigualdade de
  contatos.
- **Fase 3b, 2ª entrega — Animais**: rebanho (*boids*), território com saídas exploratórias e fauna
  noturna, com as populações *Fauna silvestre e bovinos* e *Cães e pessoas na vila*.
- **Fase 3c, 1ª entrega — Medidas de controle**: vacinação com estoque, máscara, isolamento, fechamento de
  lugares e abate sanitário, na EDO (menos o abate) e no ABM, com o efeito medido réplica a réplica e os custos.
- **Fase 3c, 2ª entrega — Comportamento e eventos**: cansaço da máscara, medo da doença com atraso,
  autoisolamento, aglomerações, viajantes infectados, trânsito entre baias e barreira sanitária.
- **Fase 4, 1ª entrega — Mundo**: pixel art própria, mapa em três níveis (geral, ampliado e aproximado), mapa e
  população *Vila rural* e ficha do indivíduo clicado, com a cadeia de infecção destacada.
- **Fase 4, 2ª entrega — Aprender**: menu, cinco tutoriais (SIR, SIS, SIRS, SEIR, SIRV) com previsão, experimento e quiz, e
  Comparador de dois cenários que diferem em um único fator. A tela de antes virou o *Laboratório*.
- **Fase 4, 3ª entrega — Missões**: cinco missões com meta e recursos limitados. O jogador decide com a epidemia em curso, e o plano
  é repetido em 100 epidemias. No Laboratório, as ações podem ser arrastadas no gráfico, e a vacina pode ir só para quem frequenta
  a escola ou o trabalho.

- **Fase 5, 1ª entrega — Dados**: o Laboratório, o Comparador e as missões exportam um ZIP com as séries, a lista de casos, a árvore de
  transmissão e os metadados, para R, Python ou planilha. O arquivo pode ser reaberto no Laboratório e refaz a mesma rodada.
- **Fase 5, 2ª entrega — Inglês e acessibilidade**: português e inglês, letras em 100, 125 e 150%, cores para daltônicos, menos
  movimento, uso completo pelo teclado e resumo do gráfico em texto.
- **Fase 5, 3ª entrega — Programas**: versão 1.0.0 para Linux, Windows e navegador, gerada por `tools/exportar.sh`.

## Como gerar os programas

Com os modelos de exportação do Godot 4.8 instalados:

```bash
tools/exportar.sh
```

Saem três ZIP em `build/`, cada um com as licenças do que leva dentro.

| Programa | Como abrir |
|---|---|
| Linux (64 bits) | extrair e executar `EpiPixel.x86_64` |
| Windows (64 bits) | extrair e executar `EpiPixel.exe`. Não tem assinatura digital, então o Windows deve mostrar um aviso na primeira vez. **Ainda não foi aberto num Windows** |
| Navegador | pôr a pasta `web` num site com **HTTPS**. Abrir o `index.html` direto do disco não funciona. No próprio computador: `python3 -m http.server` dentro da pasta e `http://localhost:8000` |

Para uma turma, prefira um site que envie os cabeçalhos `Cross-Origin-Opener-Policy: same-origin` e
`Cross-Origin-Embedder-Policy: require-corp`. Sem eles, a página tenta resolver sozinha e recarrega uma vez, na primeira visita; nem todo
navegador aceita. Depois de publicar uma versão nova, quem já visitou precisa fechar
todas as abas do jogo e abrir de novo.

## Como executar

```bash
~/.godot_projects/Godot_v4.8-stable_linux.x86_64 --path .
```

Ou abra a pasta no editor do Godot 4.8 e pressione F5.

## Como testar (headless)

```bash
tests/run.sh
```

O script importa o projeto, roda `res://tests/run_tests.gd` e sai com código ≠ 0
se algum teste falhar ou se houver erro de script. Para outro binário do Godot,
defina `GODOT=/caminho/do/godot`. Para rodar só alguns testes: `tests/run.sh ode`.
A suíte completa leva cerca de 25 minutos, quase todo o tempo na validação estatística do
ABM (`tests/run.sh abm_validation`).

## Estrutura

```
core/      núcleo de simulação, sem dependência de cenas (testável headless)
  abm/     simulação baseada em agentes (behaviors/: movimento e infecciosidade por perfil)
  data_io/ exportação dos dados e leitura de um experimento exportado
models/    definições de modelos em JSON (um arquivo por modelo)
data/      populações (populacoes/), mapas com lugares (mapas/), ações prontas (cenarios/), tutoriais (tutoriais/) e missões (missoes/)
ui/        componentes de interface
assets/    pixel art (CC BY 4.0) e a fonte DejaVu
tools/     geração dos programas
scenes/    cenas: game (menu e modos), main (Laboratório), comparator e mission_play
i18n/      textos em português e inglês (chaves → texto)
tests/     testes headless
docs/      EQUACOES.md, ARQUITETURA.md, CREDITS.md, GUIA_DIDATICO.md, GLOSSARIO.md (termos pt–en)
```

Para adicionar um modelo, basta criar um novo JSON em `models/` (veja
[`docs/ARQUITETURA.md`](docs/ARQUITETURA.md)).

## Licença

Código sob [MIT](LICENSE); assets próprios sob [CC BY 4.0](LICENSE-ASSETS.md).
