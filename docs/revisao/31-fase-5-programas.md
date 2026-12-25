# Fase 5, 3ª entrega — Programas (parecer de desenvolvimento)

**Branch:** `fase-5-programas`. **Data:** 2026-12-25. **Design:** `docs/superpowers/specs/2026-12-25-fase-5-acabamento-design.md` (seção 4).
Os pareceres 29 (Dados) e 30 (Inglês e acessibilidade) também esperam a sua leitura.

## 1. O que mudou

- **Versão 1.0.0** para Linux, Windows e navegador, gerada por `tools/exportar.sh`. Testes, documentos e a pasta de referências ficam de fora.
- **Modo gráfico *Compatibility*** em todos.
- **Avaliação mais rápida no navegador:** a missão mais lenta caiu de 94 s para cerca de 30 s no mesmo computador, sem mudar o número de réplicas.
- **Nada muda no motor.**

## 2. Um erro que os testes nos programas revelaram

**Diagrama com ações (desde a Fase 3c).** Com máscara ou outra ação de adesão parcial, o diagrama do Laboratório mostrava números trocados: no
dia 0 do exemplo *Máscara e isolamento*, S = 298,5 e I = 696,5, em vez de 995 e 5. O estado da EDO é dividido entre quem adere e quem não, e o
diagrama somava as partes erradas. **O gráfico, os indicadores e a avaliação das missões não foram afetados:** usam outra soma. Está corrigido, e um
teste compara diagrama e gráfico em três dias.

Vale conferir se algum roteiro ou captura seus citam valores do diagrama com ações.

## 3. O que conferimos

- **Linux e Chrome, jogando de fato** com mouse e teclado simulados, fora da pasta do projeto: tutorial SIR completo, missão *Todos cansados* até a
  nota, progresso gravado.
- **Mesma decisão, mesmo resultado:** na missão, os dois deram 17 sucessos em 100, com custo médio de 9486 (Linux) e 9487 (navegador) pessoas-dia.
- **Dados no navegador:** o ZIP baixado traz os 540 casos da tela. Reabri-lo carrega o cenário; um arquivo inválido é recusado.
- **Firefox:** o jogo abre até o menu, também sem os cabeçalhos especiais.
- **60 fps** com 2000 indivíduos no conteúdo do programa de Linux, com réplicas rodando, em 100% e em 150% de letra.
- **Suíte completa:** 310 testes passaram, nenhum falhou. Sem ações, a simulação segue idêntica nas 12 combinações que comparamos; com ações não fizemos essa comparação, mas o motor não mudou.

## 4. Limitações

- **Windows:** o programa foi gerado, mas ninguém o abriu num Windows.
- **Firefox:** com esta versão, só foi até o menu. A missão no Firefox foi medida antes, com a versão de teste.
- **Computador:** tudo num só, rápido. Não sabemos como se comporta num laboratório de ensino.
- **Linux:** a janela de gravar arquivos não foi usada com o mouse.
- **Seed:** a rodada dos agentes pode diferir entre o navegador e o Linux, como já registrado. O jogo avisa ao abrir um arquivo de outro sistema.
