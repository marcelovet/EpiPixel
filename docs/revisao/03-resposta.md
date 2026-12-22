# Resposta do desenvolvimento ao parecer de revisão — EpiPixel 0.1.0

**Parecer respondido:** [00-parecer.md](00-parecer.md), sobre o commit `36a457b`.
**Versão corrigida:** commit `dabbfe3` (branch `master`; no GitHub, `fases-0-1`).
**Data:** 2026-12-22.

Rótulos de evidência: os mesmos do parecer (`[EXECUTADO]`, `[INSPECIONADO]`,
`[DERIVADO]`, `[NÃO VERIFICADO]`).

---

## 1. Resumo

**Os nove achados procedem e foram tratados.** Antes de corrigir, reproduzimos o parecer:
os quatro harnesses deram os números publicados, e refizemos à parte as contas de A2,
A3, A4, A6 e A7 [EXECUTADO].

| # | Gravidade | Decisão | Situação |
|---|---|---|---|
| A1 | Alta | Aceito | Corrigido, com teste |
| A2 | Alta | Aceito; método diferente do sugerido | Corrigido, com teste |
| A3 | Média | Aceito; opção (b), texto "por dose" | Corrigido no texto; o modelo não mudou |
| A4 | Média | Aceito; teste novo, sem retirar o antigo | Corrigido, com teste e na tela |
| A7 | Média | Aceito; primeira opção | Corrigido, com teste e na tela |
| A5, A6, A8, A9 | Baixa | Aceitos | Textos e números corrigidos |

Divergimos em quatro pontos, todos sobre a correção ou o alcance e nenhum sobre a
existência do problema (seção 3). A suíte passou de 114 para 127 testes, todos passando
[EXECUTADO].

---

## 2. Resposta por achado

### A1 — Extinção precoce com imunidade inicial

**Causa confirmada.** Além do código, um teste do projeto
(`test_metrics.gd::test_rv_with_initial_coverage`) exigia o valor errado, (1/R₀)^I₀ com
p₀ = 0,5. Por isso a suíte não acusava o erro. O teste foi corrigido.

**Correção.** `Summary` e a extinção teórica do ABM (`main.gd`) usam R_v no lugar de R₀,
também com Erlang e com superespalhadores.

| SIRV, p₀ = 0,5, ν = 0, I₀ = 5 | Antes | Depois | ABM (400 réplicas) |
|---|---|---|---|
| *Leaky* | 0,41% | **8,38%** | 11,3% (EP 1,6) |
| Tudo-ou-nada | 0,41% | **8,38%** | 7,3% (EP 1,3) |

[EXECUTADO, `harness_abm.gd`]

**Efeito colateral.** Sem vacina, R_v = R₀·S₀/N, e o valor muda pouco: no SIR padrão, de
0,412% para 0,422%. O texto de ajuda declara que, com ν > 0, a extinção real é maior que
a exibida, como recomendado.

### A2 — Equilíbrio endêmico numérico

**Correção.** `Equilibrium.find` foi reescrito [DERIVADO; EQUACOES §4.4]:

1. com a pressão de infecção de cada espécie fixa, as EDOs são lineares, e o regime
   estacionário sai de um sistema linear;
2. o equilíbrio endêmico é o maior ponto fixo da pressão, procurado a partir de cima (10
   iterações diretas e depois Newton, com uma variável por espécie);
3. o ponto só é exibido se max |dx/dt| ≤ 10⁻¹⁰·N. Caso contrário, a tela mostra "o cálculo
   numérico não convergiu".

O resultado não depende mais da trajetória nem de t_max.

| Caso | Antes | Depois |
|---|---|---|
| SEIR k = 3/3, 10 anos, t_max = 3000 | S* = 380,4; I* = 0,0025 | S* = 334,40; I* = 1,818 |
| SEIR k = 3/3, 20 anos, t_max = 3000 | S* = 582,6; I* = 0,0037 | S* = 333,87; I* = 0,911 |
| *Cães e humanos*, SIR, 5 anos, t_max = 200 | S* = 737,1; I* = 0,0017 | S* = 732,32; I* = 0,856 |
| *Bovinos e humanos*, SEIR, 10 anos, t_max = 200 | S* = 732,1; I* = 0,0084 | S* = 588,11; I* = 1,124 |

[EXECUTADO, `harness_equilibrio.gd` e varredura própria; nas populações, somas das duas
espécies]

**Testes** (`test_review_findings.gd`): S* = N/R₀ com Erlang, de 2 a 20 anos de vida e com
dois valores de t_max; as duas populações de exemplo em quatro modelos e três valores de
μ; R₀ pouco acima de 1; e ausência de endemia sem reposição de suscetíveis.

### A3 — Tudo-ou-nada com revacinação

**Decisão do responsável pelo projeto:** opção (b), manter o modelo e corrigir o texto.

A descrição do modelo, a ajuda de ε e a EQUACOES §2 agora dizem que ε é a eficácia por
dose, que quem não responde pode ser revacinado e que, com ν > 0, a proteção passa de ε
e tende a 100%. Também recomendam comparar os dois tipos de vacina com ν = 0 e cobertura
inicial p₀. Com ν > 0, a comparação continua confundida, como o parecer aponta: a escolha
foi declarar isso, não eliminá-lo.

### A4 — Referência para validar o ABM

**Correção.** Foi criado um modelo estocástico sem espaço (`MeanFieldReference`, EQUACOES
§6.6): uma cadeia binomial com os mesmos fluxos da EDO.

| Referência, SIR padrão, I₀ = 5 | Nosso modelo (2000 rodadas) | Gillespie do oráculo |
|---|---|---|
| Pico da curva média | 282,1 | 280,9 |
| Média de todos os picos | 310,5 (EP 0,7) | 311,3 |

[EXECUTADO]

- **Teste novo** (`test_mean_field_reference.gd`): compara a média dos picos do ABM com a
  da referência no SIR, no SEIR (k_I = 3, μ > 0) e com duas espécies. A tolerância é de
  1,5% (viés conhecido, seção 4) mais 2 EP.
- **Poder do teste:** com c̄ alterado de propósito em −5% e +5%, o pico vai a 326,7 e
  297,5, contra 311,8 na referência, e o teste acusa os dois casos.
- **Na tela:** o quadro "Por que diferem?" mostra o desvio do ABM e o que um modelo correto
  sem espaço teria com aquele N e I₀, nas duas métricas. Avisa também que diferenças
  pequenas podem ser acaso das réplicas.

**Limite desta referência.** Ela lê as taxas do mesmo modelo compilado que a EDO e o ABM.
Detecta erros de calibração e de simulação, mas não um erro nas próprias taxas. Para isso
continua valendo o oráculo do parecer. Também não se aplica ao modo livre nem a
superespalhadores, e nesses casos não é exibida.

### A7 — Referência do R₀ emergente

**Correção.** O valor esperado pela EDO para os casos iniciais é calculado para qualquer
modelo, inclusive com Erlang, mortalidade e várias espécies (`IndexCases`, EQUACOES §4.6),
e aparece ao lado do R₀ emergente no modo calibrado. O texto de ajuda e a EQUACOES §6.5
não atribuem mais a diferença ao espaço.

| | Previsto pela EDO | Parecer |
|---|---|---|
| SIR padrão | 2,649 | 2,65 |
| SEIR padrão | 2,880 | 2,88 |

Em mistura homogênea, com 200 réplicas, o ABM dá 2,63 (EP 0,08) [EXECUTADO]. Os testes
cobrem SIR, SEIR e SIR com Erlang; com mortalidade e com várias espécies, o cálculo ainda
não tem verificação própria [NÃO VERIFICADO].

### A5, A6, A8 e A9 — Textos

- **A5:** a ajuda da extinção observada e a da teórica citam R_v, Erlang e a dispersão k.
- **A6:** ν é descrito como taxa, com a fração exata 1 − e^(−ν).
- **A8:** o texto passou a depender de I₀. Com um ou poucos casos iniciais, as epidemias que
  escapam tendem a começar mais rápido; com vários, o pico tende a atrasar. O experimento
  19 do guia pede agora os dois casos.
- **A9:** os números não reproduzidos foram trocados pelos do parecer, com a configuração
  registrada na EQUACOES §6.5. O "≈ 1,9" anterior não tinha configuração registrada, e não
  sabemos o que o gerou.

---

## 3. Pontos em que divergimos

1. **A2, recomendação 3 (várias espécies).** Iniciar o Newton de uma perturbação do
   equilíbrio sem doença não funciona. Testamos perturbações de 0,001 a 10 indivíduos na
   direção do autovetor dominante de K, nas duas populações de exemplo (SIR, 10 anos): nos
   dez casos o método voltou ao equilíbrio sem doença, que também é raiz. Procurar o ponto
   fixo a partir de cima convergiu nas duas [EXECUTADO].
2. **A2, alcance.** O parecer diz que o erro ocorre em qualquer população com várias
   espécies e μ > 0. Na versão antiga, com a mortalidade inicial da interface (1000 dias),
   o resultado era correto nas duas populações, em SIR e SEIR. As falhas apareceram a
   partir de 5 anos de vida [EXECUTADO]. A gravidade não muda.
3. **A7, segunda opção.** Medir só enquanto S/N > 0,95 trocaria um viés por outro. No SIR
   padrão esse limite chega no dia 10, quando boa parte do período infeccioso dos casos
   iniciais ainda está por vir, e o valor esperado cairia para cerca de 1,86 [DERIVADO].
4. **A4, troca do teste 6.** O critério de 10% em relação à EDO está na especificação e foi
   confirmado pelo responsável pelo projeto. Ele foi mantido, e o teste mais rigoroso foi
   acrescentado ao lado.

Um detalhe numérico: a janela de ±10% em torno da EDO corresponde a −3,2% e +18,3% em
relação a 280,9, e não a +17%.

---

## 4. Observações do parecer que não eram achados

- **Picos do ABM ~1,5% abaixo do Gillespie: confirmado.** No SEIR com k_I = 3 e μ = 0,002,
  com 1000 réplicas, a média dos picos é 256,3 (EP 0,6), contra 259,9 (EP 0,3) na
  referência: −1,4%, acima do que o acaso explica [EXECUTADO]. Parte vem do erro amostral
  de c̄ (0,4% nesse caso). O resto é compatível com o passo discreto, mas **a causa não foi
  isolada**: a rodada com Δt menor não terminou. Está declarado na EQUACOES §6.5 e não foi
  corrigido.
- **Extinção com superespalhadores (0,083 contra 0,113, I₀ = 5).** Não investigada com mais
  réplicas. Com I₀ = 1 e R₀ = 2, o teste do projeto dá 0,757, contra 0,768 na teoria (EP
  0,024) [EXECUTADO].
- **Lévy com α = 1,6 abaixo de α = 2:** não investigado [NÃO VERIFICADO].
- **Interface visual:** conferida em janela real, com capturas. Encontramos um defeito que o
  parecer não podia ver: desde a Fase 3a, o seletor "População" empurrava o painel direito
  para fora da janela. Foi corrigido, e um teste cobre todas as combinações de modelo e
  população [EXECUTADO].
- **Populações de exemplo:** abrem na interface com os perfis dos JSON, e os equilíbrios
  foram verificados. A epidemia do ABM com esses perfis não foi comparada com uma
  referência independente [NÃO VERIFICADO].

**Referências secundárias.** Os dados bibliográficos e os resumos foram conferidos no
PubMed; os textos completos não foram lidos [INSPECIONADO, só o resumo]:

| Referência | Resultado |
|---|---|
| Lloyd-Smith et al. (2005), [doi](https://doi.org/10.1038/nature04153) | Confere; o resumo sustenta extinção mais provável e surtos mais explosivos |
| Ma & Earn (2006), [doi](https://doi.org/10.1007/s11538-005-9047-7) | Confere; o resumo sustenta o tamanho final com latência e qualquer distribuição do período infeccioso |
| van den Driessche & Watmough (2002), [doi](https://doi.org/10.1016/s0025-5564(02)00108-6) | Confere; o resumo sustenta R₀ como limiar |
| Fraser (2007), [doi](https://doi.org/10.1371/journal.pone.0000758) | Dados conferem. O resumo trata do R instantâneo; falta confirmar no texto que serve de fonte para o Rₜ de coorte |
| Halloran et al. (2010), [doi](https://doi.org/10.1007/978-0-387-68636-3) | O livro existe com esses dados (página da editora). A distinção *leaky* × tudo-ou-nada não foi conferida no texto |

---

## 5. O que continua em aberto

- Windows e Web não foram avaliados. O risco registrado no parecer (threads, COOP/COEP e
  reprodutibilidade por plataforma) fica para a Fase 5.
- Os experimentos 14 a 20 do guia didático ainda não foram executados na interface.
- As correções foram verificadas por quem as escreveu e pelos harnesses do parecer. Não
  houve nova revisão independente.

## 6. Pedidos ao consultor

1. Verificar o método novo do equilíbrio (A2), em especial a escolha do maior ponto fixo com
   várias espécies.
2. Dizer se a tolerância do teste novo (1,5% + 2 EP) é adequada, ou se o viés de 1,4% precisa
   ser eliminado antes do uso em aula.
3. Confirmar que o texto de A3 basta para o uso didático.

## 7. Como reproduzir

```bash
GODOT=~/.godot_projects/Godot_v4.8-stable_linux.x86_64
$GODOT --headless --path . -s res://docs/revisao/harness_ode.gd
$GODOT --headless --path . -s res://docs/revisao/harness_equilibrio.gd
REPS=400 $GODOT --headless --path . -s res://docs/revisao/harness_abm.gd
tests/run.sh review_findings
tests/run.sh mean_field
tests/run.sh            # suíte completa, ~8 min
```

- `harness_ode.gd`: fora a extinção e o equilíbrio, a saída é idêntica à da versão revisada.
- `harness_abm.gd`: as linhas do SIR são idênticas às do parecer, porque a simulação dos
  agentes não mudou.
- `harness_equilibrio.gd`: **uma linha foi adaptada**, porque `Equilibrium.find` mudou de
  assinatura. Nenhum outro conteúdo do parecer foi alterado.
- `harness_espacial.gd`: rodado antes das correções, com os números do parecer; não foi
  repetido depois.

Commits: `f5510e6` (A1, A2, A7), `3eb1a2b` (A3–A9) e `dabbfe3` (interface e ajustes finais).
