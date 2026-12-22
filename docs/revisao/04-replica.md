# Réplica do revisor à resposta do desenvolvimento — EpiPixel 0.1.0

**Resposta avaliada:** [03-resposta.md](03-resposta.md).
**Versão verificada:** commit `b4401ef` (código igual ao de `dabbfe3`, mais a resposta).
**Data:** 2026-12-22.

Rótulos de evidência: os mesmos do parecer. Material novo desta réplica:
[oraculo_replica.py](oraculo_replica.py), [harness_replica.gd](harness_replica.gd) e
[harness_vies.gd](harness_vies.gd).

---

## 1. Conclusão

**Os dois achados de gravidade alta estão resolvidos, e o jogo pode ser usado com
estudantes.** As correções de A1, A2 e A7 conferem com cálculos independentes do
revisor em todos os dígitos exibidos, inclusive nos casos com várias espécies e
mortalidade que a resposta deixou como [NÃO VERIFICADO] [EXECUTADO]. Os textos de
A3, A5, A6, A8 e A9 dizem agora o que o modelo faz [INSPECIONADO].

As quatro divergências da equipe procedem, e retiro as recomendações correspondentes
(seção 3). Fica um achado novo, de gravidade baixa (A10): o viés do ABM no pico vem do passo de
tempo e cresce com as taxas (seção 4, pedido 2). Há também duas sugestões menores.
A suíte passa com 127 de 127 testes [EXECUTADO].

| # | Situação após a resposta | Evidência |
|---|---|---|
| A1 | Resolvido | código e teste [INSPECIONADO]; R_v [DERIVADO] |
| A2 | Resolvido; método verificado (pedido 1) | oráculo independente, 6 casos, [EXECUTADO]; argumento de unicidade [DERIVADO] |
| A3 | Resolvido no texto (pedido 3); uma sugestão | [INSPECIONADO] |
| A4 | Resolvido; resta o viés no pico (pedido 2, novo achado A10) | suíte e reescala do tempo [EXECUTADO] |
| A5, A6, A8, A9 | Resolvidos | [INSPECIONADO] |
| A7 | Resolvido, inclusive com Erlang, mortalidade e várias espécies | oráculo independente, 7 casos, [EXECUTADO] |

---

## 2. Verificação por achado

### A1 — Extinção com imunidade inicial

`Summary.compute` e `main.gd::_extinction_theory` usam `rv` no lugar de `r0_ngm`
[INSPECIONADO, `core/metrics/summary.gd:70-71`, `scenes/main.gd:525-528`]. O teste
`test_extinction_accounts_for_initial_vaccination` exige q = 1/R_v com R_v = 1,64175 e
extinção certa com R_v < 1 [INSPECIONADO]. R_v = 3·(497,5 + 0,1·497,5)/1000 = 1,64175
[DERIVADO].

Nota sobre a minha derivação: em `01-derivacao.md` escrevi R_v = 1,635. A diferença vem
só da convenção de quem recebe a vacina: o oráculo aplicou p₀ sobre N, e o jogo aplica
sobre N − I₀, como declara a EQUACOES §2. Não é erro de nenhum dos lados. Os achados já
usavam 1,642.

### A2 — Equilíbrio endêmico numérico

Comparei `Equilibrium.find` com um cálculo independente: a álgebra da cadeia linear para
o estado estacionário com força de infecção fixa, mais bisseção na prevalência, espécie
por espécie ([oraculo_replica.py](oraculo_replica.py)). Os valores coincidem em todos os
dígitos impressos [EXECUTADO]:

| Caso (somas das espécies) | S* | I* | Jogo |
|---|---|---|---|
| SEIR k = 3/3, 10 anos | 334,4000 | 1,81774 | igual |
| SEIR k = 3/3, 20 anos | 333,8664 | 0,91105 | igual |
| *Cães e humanos*, SIR, 5 anos | 732,3206 | 0,85621 | igual |
| *Bovinos e humanos*, SEIR, 10 anos | 588,1139 | 1,12383 | igual |
| *Cães e humanos*, SEIR k = 3/3, 10 anos | 732,2051 | 0,42873 | igual |
| *Bovinos e humanos*, SIR k_I = 3, 20 anos | 586,9122 | 0,56536 | igual |

Os quatro primeiros são os da tabela da resposta; os dois últimos não estavam lá.

### A3 — Tudo-ou-nada com revacinação

Os textos novos (`MODEL_SIRV_AON_DESC`, `PARAM_EPSILON_AON_DESC`, EQUACOES §2) descrevem o
modelo implementado: eficácia por dose, revacinação de quem não responde, proteção acima
de ε com ν > 0 e ε·p₀ com ν = 0 [INSPECIONADO]. Ver o pedido 3.

### A4 — Referência para validar o ABM

`MeanFieldReference` é uma cadeia binomial com as mesmas arestas do modelo compilado
[INSPECIONADO, `core/abm/mean_field_reference.gd`]. Três escolhas de método estão
corretas e declaradas na EQUACOES §6.6:

- P = taxa·h dá permanência média exata de 1/taxa;
- o subpasso se ajusta para que taxa·h ≤ 0,1;
- a aproximação normal só entra quando n·p > 20.

Os números da equipe se reproduzem na suíte: referência 310,5 ± 0,7 contra o Gillespie
independente, 311,3 [EXECUTADO]. O limite que a equipe declarou é real: a referência lê
as mesmas taxas que a EDO e o ABM, e não substitui o oráculo para erros nas próprias
taxas. A questão do viés está no pedido 2.

### A7 — Valor esperado do R₀ emergente

`IndexCases` propaga a coorte dos casos iniciais com y' = −V·y (Crank–Nicolson) e integra
a taxa de transmissão dela sobre a trajetória da EDO [INSPECIONADO]. Comparei com a
integração da mesma coorte acoplada à EDO no oráculo [EXECUTADO]:

| Caso | Oráculo | Jogo |
|---|---|---|
| SIR padrão | 2,6487 | 2,6487 |
| SEIR padrão | 2,8802 | 2,8802 |
| SIR k_I = 3 | 2,7861 | 2,7861 |
| SEIR k = 3/3, μ = 1/730 | 2,9152 | 2,9152 |
| *Cães e humanos*, SIR | 2,3513 | 2,3513 |
| *Cães e humanos*, SIR, μ = 1/1000 | 2,3417 | 2,3417 |
| *Bovinos e humanos*, SEIR | 2,7182 | 2,7182 |

As quatro últimas linhas cobrem o que a resposta marcou como [NÃO VERIFICADO]: Erlang com
esgotamento de suscetíveis, mortalidade e várias espécies. O teste do projeto com k_I = 4
usa uma população de 100 000, em que S fica quase constante. Por isso ele não exercita a
forma do período infeccioso; a linha k_I = 3 acima exercita. Vale acrescentá-la ao teste.

### A5, A6, A8 e A9 — Textos

Conferidos em `i18n/pt_BR.csv`, EQUACOES §4.5 e §6.5 e GUIA_DIDATICO [INSPECIONADO]:

- **A5:** cita R_v, Erlang e a dispersão k.
- **A6:** ν como taxa, com a fração exata 1 − e^(−ν).
- **A8:** o texto depende de I₀, e o experimento 19 pede os dois casos.
- **A9:** os números estão com a configuração registrada.

Nada a acrescentar.

---

## 3. Divergências da equipe

| # | Ponto | Posição do revisor |
|---|---|---|
| 1 | A2: Newton a partir de perturbação do equilíbrio sem doença não converge | **Procede; retiro a recomendação.** O argumento da seção 4 explica: p = 0 também é raiz, e a bacia de atração do Newton perto dela é o próprio equilíbrio sem doença. Partir de cima é o método certo para essa estrutura. |
| 2 | A2: o erro não ocorria com várias espécies e vida média de 1000 dias | **Procede.** Escrevi "qualquer população com várias espécies e μ > 0" por extrapolação. Não reexecutei a versão antiga [NÃO VERIFICADO]. A gravidade não muda. |
| 3 | A7: medir só enquanto S/N > 0,95 troca um viés por outro | **Procede; retiro a segunda opção.** O corte trunca o período infeccioso dos casos iniciais: 3·(1 − e^(−1))·0,98 ≈ 1,86 [DERIVADO], o mesmo valor da resposta. |
| 4 | A4: o teste de ±10% em torno da EDO fica, porque está na especificação | **Procede.** Com o teste rigoroso ao lado, o antigo deixa de ser a única validação, que era o problema. |

A correção numérica também procede: a janela de ±10% em torno de 302,13 vai de 271,9 a
332,3, ou −3,2% e +18,3% em relação a 280,9. Eu tinha escrito +17%.

---

## 4. Pedidos da equipe

### Pedido 1 — Método do equilíbrio, em especial o maior ponto fixo com várias espécies

**O método está correto para todos os modelos atuais, e o maior ponto fixo é o equilíbrio
endêmico** [DERIVADO; números na seção 2].

Com a prevalência ponderada p_h de cada espécie fixa, cada espécie g sente a força
λ_g = Σ_h β_gh·p_h. A prevalência estacionária dela, i_g(λ), tem duas propriedades:

1. **é crescente em λ:** mais pressão, mais infecção. Exemplo, no SIRV *leaky* com
   nascimentos, a incidência relativa é f(λ) = λ(λ + c + ν)/((λ + ν + μ)(λ + c)), com
   c = μ/(1 − ε). O numerador da derivada é μλ² + 2(ν + μ)cλ + (ν + μ)c(c + ν) > 0;
2. **i_g(λ)/λ é decrescente:** essa razão é proporcional aos suscetíveis estacionários
   (S, e V na *leaky*), que diminuem com a pressão.

Logo F(p) = (i_g(Σ_h β_gh p_h))_g é monótona e estritamente sublinear: F(t·p) > t·F(p)
para 0 < t < 1. Para mapas assim, há no máximo um ponto fixo positivo, e ele existe se
R₀ > 1. Partindo de cima (F(topo) ≤ topo), a iteração desce de forma monótona até o
maior ponto fixo. Resultado clássico de operadores côncavos (Krasnosel'skii; para o SIS
multigrupo, Lajmanovich & Yorke, 1976; referências a confirmar). O único outro ponto
fixo com todas as espécies é p = 0, o equilíbrio sem doença. Isso explica a divergência 1.

Duas ressalvas, nenhuma é achado:

- **WAIFW redutível.** Nas duas populações, os humanos não transmitem aos animais, e
  podem existir pontos fixos de fronteira (endemia numa espécie só). O maior ponto fixo
  continua sendo o atingido pela EDO a partir de qualquer estado com infecção nas espécies
  que a sustentam. Os números da seção 2 confirmam nos dois exemplos.
- **A propriedade 2 é uma hipótese sobre o modelo, não do código.** Um modelo futuro com
  bifurcação para trás teria vários equilíbrios positivos: por exemplo, reinfecção com
  suscetibilidade aumentada, ou vacina que perde efeito com a pressão. O resíduo impede
  exibir um ponto que não é equilíbrio, mas não diria qual dos equilíbrios foi exibido.
  Sugiro registrar essa hipótese no comentário de `Equilibrium` e na EQUACOES §4.4.

### Pedido 2 — Tolerância de 1,5% + 2 EP

**A tolerância serve como teste de regressão nos padrões, mas o viés não é constante: ele
vem do passo Δt e cresce com as taxas.** Isso isola a causa que a resposta deixou em aberto.

Método: multiplicar todas as taxas por f e dividir o horizonte por f não muda o modelo em
tempo contínuo, só a escala do tempo. A distribuição dos picos tem de ser a mesma. Com Δt
fixo em 0,1, um viés de discretização cresce com f. A referência ajusta o subpasso às
taxas e serve de controle ([harness_vies.gd](harness_vies.gd); 300 réplicas e 1000
rodadas da referência por linha) [EXECUTADO]:

| Modelo | f | ABM | Referência | Diferença |
|---|---|---|---|---|
| SEIR k_I = 3, μ = 0,002 | 0,5 | 259,1 ± 1,0 | 259,8 ± 0,5 | −0,2% ± 0,4% |
| SEIR k_I = 3, μ = 0,002 | 1 | 256,8 ± 0,9 | 259,5 ± 0,5 | −1,1% ± 0,4% |
| SEIR k_I = 3, μ = 0,002 | 3 | 252,9 ± 1,0 | 260,6 ± 0,5 | −3,0% ± 0,4% |
| SIR padrão | 1 | 313,0 ± 1,7 | 313,0 ± 0,9 | 0,0% ± 0,6% |
| SIR padrão | 3 | 305,6 ± 1,4 | 312,1 ± 1,0 | −2,1% ± 0,6% |

A referência fica estável (259,5–260,6 e 312–313), e o ABM se afasta dela quase em
proporção a f. A interpretação mais simples é a datação das infecções em passos de Δt
(EQUACOES §6.5, item 5), mas não abri o laço do ABM para confirmar o mecanismo
[NÃO VERIFICADO].

**Resposta ao pedido.** Nos padrões, 1,5% + 2 EP é adequado e não bloqueia o uso em aula:
o viés (~1%) é pequeno diante da variação entre réplicas, e o teste mostrou poder contra
um erro de 5% em c̄. O problema está fora dos padrões. Os controles permitem β até 2 e
γ até 1, o que corresponde a f de 3 a 7. Nessa faixa, a extrapolação dá um viés de 3% a
7%, e o quadro "Por que diferem?" o atribuiria ao espaço ou ao acaso.

**A10 — Baixa. O viés de discretização do ABM cresce com as taxas, e a comparação
exibida não o considera.** Recomendações, em ordem de preferência:

1. reduzir o Δt do ABM conforme a maior taxa, como a referência já faz com o subpasso.
   Pelos números acima, β·Δt ≤ 0,015 mantém o viés abaixo de ~0,5%;
2. ou corrigir a origem do viés, se for a datação das infecções;
3. no mínimo, acrescentar ao teste um caso com taxas altas (f = 3) e declarar na
   EQUACOES §6.5 que o viés cresce com β·Δt.

Não recomendo aumentar a tolerância para cobrir o caso de f alto: isso tiraria o poder do
teste nos padrões.

### Pedido 3 — O texto de A3 basta para o uso didático?

**Sim, para a honestidade do modelo.** O texto diz o que o modelo faz e aponta a
comparação válida (ν = 0 com p₀).

Uma sugestão didática, não achado. O ν padrão dos dois SIRV é 0,01
[INSPECIONADO, `models/sirv_aon.json`]. Assim, o estudante que abre os dois modelos com
os padrões cai justamente na comparação confundida, e o aviso só aparece na ajuda.
Algumas saídas:

- ν = 0 como padrão, com p₀ > 0;
- um experimento no guia que mostre a diferença com ν = 0 e depois com ν > 0;
- o nome "tudo-ou-nada (por dose)" no seletor.

Na literatura, "tudo-ou-nada" costuma designar uma resposta individual fixa: quem não
respondeu continua sem responder (Halloran, Longini & Struchiner, 2010; referência a
confirmar no texto). O nome sozinho sugere essa leitura.

---

## 5. Itens que continuam em aberto

- Windows e Web: sem builds, como antes.
- A10 (viés do ABM com taxas altas): ver o pedido 2.
- Extinção com superespalhadores (0,083 contra 0,113 com I₀ = 5) e Lévy com α = 1,6: não
  reexaminados.
- Os experimentos 14 a 20 do guia na interface: não executados pelo revisor
  [NÃO VERIFICADO].

## 6. Como reproduzir

```bash
GODOT=~/.godot_projects/Godot_v4.8-stable_linux.x86_64
python3 -I docs/revisao/oraculo_replica.py
$GODOT --headless --path . -s res://docs/revisao/harness_replica.gd
REPS=300 $GODOT --headless --path . -s res://docs/revisao/harness_vies.gd
tests/run.sh
```
