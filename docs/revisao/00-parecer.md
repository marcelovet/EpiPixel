# Parecer de revisão independente — EpiPixel 0.1.0

**Objeto:** commit `36a457b` (branch `master`). **Data:** 2026-12-22.
**Escopo:** modelos SIR, SIS, SIRS, SEIR, SIRV (tudo-ou-nada e *leaky*); métricas derivadas;
ABM (mistura homogênea, passeio aleatório, voos de Lévy, superespalhadores, várias espécies).
**Fora do escopo:** builds Windows e Web (não existem); interface visual (sem captura de tela).

Material de apoio nesta pasta:

- [01-derivacao.md](01-derivacao.md): equações e resultados esperados, escritos antes de ler o código;
- [02-achados.md](02-achados.md): evidência completa de cada achado;
- [oraculo.py](oraculo.py): oráculo independente (Python + numpy);
- harnesses headless que rodam o núcleo do jogo sem modificá-lo.

Rótulos de evidência: `[EXECUTADO]` rodado e observado; `[INSPECIONADO]` lido no código
ou no livro; `[DERIVADO]` cálculo apresentado; `[NÃO VERIFICADO]` falta material.

---

## 1. Conclusão

O núcleo determinístico do EpiPixel está **correto**. Nos seis modelos, as trajetórias
da EDO, R₀ pela matriz de próxima geração (inclusive Erlang com mortalidade), tamanho
final, pico, equilíbrios analíticos e cobertura crítica coincidem com um oráculo
independente até a 4ª casa decimal [EXECUTADO]. O ABM em mistura homogênea é
**estatisticamente compatível** com um modelo estocástico de referência (Gillespie)
em extinção, altura e tempo do pico e tamanho final, com uma e com duas espécies
[EXECUTADO]. A documentação de equações é cuidadosa, cita as fontes e declara a maioria
das escolhas de modelagem.

Encontrei **dois erros que fazem a interface exibir números falsos** (A1, A2). Recomendo
corrigi-los antes do uso com estudantes. Há ainda **três pontos médios** em que um texto
ou um teste ensina ou valida algo diferente do que o modelo faz (A3, A4, A7), e **quatro
pontos menores** de texto.

| Modelo | Parecer |
|---|---|
| SIR | Correto. Corrigir A1 e A2 nos casos em que se aplicam. |
| SIS | Correto. |
| SIRS | Correto. |
| SEIR | Correto, exceto o equilíbrio numérico com Erlang e μ > 0 (A2). |
| SIRV tudo-ou-nada | Correto com p₀; com ν > 0, a interface descreve outro modelo (A3); extinção errada com p₀ > 0 (A1). |
| SIRV *leaky* | Correto; extinção errada com p₀ > 0 (A1). |
| ABM | Calibração e transmissão corretas; validação e textos de interpretação precisam de ajuste (A4, A7, A8). |

---

## 2. Achados, por prioridade

### Alta: a interface exibe número falso

**A1. A extinção precoce ignora a vacinação inicial.**

- **Onde:** `core/metrics/summary.gd:68` e `scenes/main.gd:516-526`.
- **O erro:** o cálculo usa o R₀ da população toda suscetível, não o R efetivo inicial R_v, que o jogo já calcula. Keeling & Rohani (2008, p. 206) afirmam que uma população parcialmente resistente aumenta a extinção.
- **Medido** (SIRV, p₀ = 0,5) [EXECUTADO]: o jogo exibe **0,41%**. O próprio ABM observa 7–11%, e a teoria correta dá 8,4%.
- **Efeito:** o estudante conclui que o ABM "erra" por um fator de 20 justamente no cenário de vacinação.
- **Correção:** usar R_v nos dois lugares e acrescentar um teste.

**A2. O equilíbrio endêmico numérico pode exibir um ponto que não é equilíbrio.**

- **Onde:** `core/metrics/equilibrium.gd:52-59`.
- **O erro:** sem convergência do método de Newton, a função devolve o estado da trajetória e o rotula como "Equilíbrio endêmico (numérico)", sem aviso. Ocorre com Erlang (k > 1) e μ > 0, e em qualquer população com várias espécies e μ > 0.
- **Medido** (SEIR k = 3/3, expectativa de vida de 10 anos, t_max = 3000) [EXECUTADO]: o jogo exibe **S* = 380, I* = 0,0025**. O correto é S* = 334 e I* ≈ 1,8. O resíduo é 0,17/dia, e o resultado muda com t_max.
- **Efeito:** expectativas de vida de 10 a 20 anos são as de cães e bovinos, as populações de exemplo do jogo.
- **Correção:**
  - verificar o resíduo antes de exibir e, sem convergência, mostrar "não convergiu";
  - nos modelos de uma espécie, calcular o equilíbrio de forma fechada (S* = N/R₀ vale também com Erlang);
  - nas populações com várias espécies, partir de uma perturbação do equilíbrio sem doença.

### Média: o texto ou o teste não corresponde ao modelo

**A3. Vacina tudo-ou-nada com revacinação ilimitada.**

- **O que o modelo faz:** S → V a ε·ν. Com vacinação contínua, a proteção tende a 100% para qualquer ε (com ε = 0,5, chega a 63% em 200 dias, contra 43% num tudo-ou-nada por indivíduo) [DERIVADO].
- **O que a interface diz:** "os demais não têm proteção alguma" (`PARAM_EPSILON_AON_DESC`). `EQUACOES.md` declara a revacinação, mas o texto da interface não.
- **Efeito colateral:** a comparação com a vacina *leaky* fica confundida quando ν > 0.
- **Correção:** criar um compartimento de vacinados não protegidos, ou reescrever o texto como "eficácia por dose".

**A4. O teste 6 valida o ABM contra a referência errada.**

- **O problema:** um ABM estocástico correto já fica cerca de 7% abaixo da EDO no pico da curva média. A janela de ±10% em torno da EDO aceita, na prática, um viés de −3% a +17% [EXECUTADO].
- **A boa notícia:** contra a referência certa (Gillespie), o ABM do jogo concorda: 279,5 contra 280,9; 311,4 contra 312,6; extinção 0,50% contra 0,43%.
- **Correção:**
  - validar contra os valores esperados do modelo estocástico, com tolerância pelo erro padrão;
  - em `REPORT_PEAK`, dizer quanto um ABM correto já difere da EDO com aquele N e I₀.

**A7. A referência do R₀ emergente está errada.**

- **O que o jogo diz:** o texto manda comparar com R₀ = 3 e atribui a diferença ao espaço.
- **O que a teoria prevê:** os casos-índice transmitem enquanto a epidemia já esgota suscetíveis em toda a população. A própria EDO prevê **2,65** (SIR) e **2,88** (SEIR) [DERIVADO].
- **Medido** [EXECUTADO]: 2,51 sem espaço; 2,44 com passeio lento (que mesmo assim reduz o pico em 40%); 2,88 no SEIR.
- **Correção:** exibir o valor esperado sem espaço, ou medir só enquanto S/N > 0,95, e corrigir o texto.

### Baixa: texto impreciso

- **A5.** Os textos de ajuda da extinção citam (1/R₀)^I₀, mas o cálculo usa Erlang e a dispersão k.
- **A6.** ν é descrito como "fração por dia"; é uma taxa (no máximo permitido, 18,1% ao dia, não 20%).
- **A8.** "As epidemias que escapam crescem mais rápido que a EDO" (superespalhadores) vale com I₀ = 1, como no experimento 19 do guia, onde 72–77% ficam à frente da EDO. Com o I₀ = 5 padrão, só 40% ficam à frente, e o pico chega mais tarde (35,0 d contra 30,2 d na EDO) [EXECUTADO].
- **A9.** Dois números de EQUACOES §6.5 não se reproduzem com os padrões: R₀ emergente "≈ 1,9" (medi 2,44) e pico da curva média do SEIR "−13%" (medi −8,6%).

---

## 3. O que foi confirmado

| Verificação | Resultado |
|---|---|
| RK4 (Δt = 0,1) contra o oráculo adaptativo | SIR 302,1334 em ambos; SEIR (k = 1/1, 3/1, 1/3, 3/3) iguais até 4 casas |
| SIS contra a logística exata | idêntico em 6 casas |
| Tamanho final | relação exata com I₀ finito; 0,940842 em ambos |
| R₀ por NGM com Erlang e μ > 0 | 2,952541 em ambos |
| Equilíbrios analíticos SIS, SIRS e SEIR | corretos; a documentação **não** copiou o erro tipográfico de Keeling & Rohani (p. 42) |
| SIRV | ε = 1 torna tudo-ou-nada ≡ *leaky*; ν = p₀ = 0 torna SIRV ≡ SIR; R_t do *leaky* inclui (1−ε)V |
| Extinção com Erlang k_I = 2, 3, 10 | igual à teoria de ramificação |
| ABM homogêneo contra Gillespie (uma e duas espécies) | compatível em extinção, picos e tamanho final |
| Passeio lento contra rápido; voos de Lévy | efeitos na direção e magnitude declaradas |
| Reprodutibilidade (mesma seed; paralelo = sequencial) | teste do projeto passa; suíte com 114 de 114 [EXECUTADO] |
| Capítulos de Keeling & Rohani citados de memória | conferidos no PDF: 2, 3, 6 e 8 corretos |

## 4. Limites deste parecer

- **Windows e Web:** não avaliados; não há builds. Registrado como risco para a Fase 5. Em HTML5, as réplicas paralelas exigem export com threads e cabeçalhos COOP/COEP no servidor. O resultado idêntico com a mesma seed deve ser conferido em cada plataforma.
- **Interface visual e populações de exemplo** com os perfis dos JSON: [NÃO VERIFICADO].
- **Observações no limite da significância** (~2 EP), que não viraram achado: a extinção com superespalhadores no ABM (0,083 contra 0,113); Lévy com α = 1,6 ligeiramente abaixo de α = 2; e os picos do ABM com I₀ = 1, ~1,5% abaixo do Gillespie.
- **Referências secundárias** (Halloran et al. 2010; Lloyd-Smith et al. 2005; Ma & Earn 2006; van den Driessche & Watmough 2002): referência a confirmar. Keeling & Rohani (2008) foi conferido página a página nos pontos citados.

## 5. Ordem sugerida de correção

1. **A1:** uma linha em dois arquivos, mais um teste.
2. **A2:** verificação de convergência e equilíbrio em forma fechada.
3. **A7 e A4:** referências corretas para o R₀ emergente e para a validação do ABM.
4. **A3:** decidir entre o novo compartimento e o texto "por dose".
5. **A5, A6, A8, A9:** textos.

Os harnesses em `docs/revisao/` servem como testes de regressão para A1, A2 e A4. Depois de cada correção, basta rodá-los de novo.
