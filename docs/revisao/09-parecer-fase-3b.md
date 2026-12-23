# Parecer do revisor sobre a Fase 3b — EpiPixel 0.1.0

**Documentos respondidos:** [07-resposta.md](07-resposta.md) e [08-fase-3b.md](08-fase-3b.md).
**Versão verificada:** commit `a2cdb09`, no `master`. O documento 08 cita o branch
`fase-3b-animais`; a versão que conferi é a que está no `master`.
**Data:** 2026-12-23.

Rótulos de evidência: `[EXECUTADO]`, `[INSPECIONADO]`, `[DERIVADO]`, `[NÃO VERIFICADO]`.

---

## 1. Conclusão

- **A11 e A12 estão resolvidos.** Aceito a reclassificação do A12 para gravidade média: eu não
  tinha considerado que o controle de Δt vai até 1 dia. A regra de subpassos está correta e
  mantém o esquema de meio passo dentro de cada subpasso.
- **A calibração por modelo equivalente está correta.** β_eq = β·c̄(mapa)/c̄(ref) leva o mesmo
  b ao ABM e entrega β_eq à EDO, ao R₀, ao equilíbrio e à referência, sem código à parte.
- **O limite de 0,2 para o aviso de saturação procede.** Retiro o meu 0,5: a derivação da
  equipe está certa.
- **Os seis critérios de aceite foram implementados e passam.** A suíte completa dá 168 testes
  aprovados e 0 reprovados [EXECUTADO]. O critério 6 passa com uma ressalva: o passo tem um
  efeito pequeno, mas real, na fração de infecções em casa, e os números do documento 08 para
  esse critério estão desatualizados (seção 6).
- **Um achado novo, de gravidade baixa (A13):** a EQUACOES §9.3 diz que o fator (1 + CV²) é um
  "limite superior" do R₀. Não é. Contatos agrupados por lugar são assortativos, e mistura
  assortativa aumenta o R₀ (Keeling & Rohani, p. 67). Nos mapas atuais o efeito é pequeno,
  mas a frase ensina algo falso.
- **As cinco escolhas pedidas são aceitáveis como escolhas declaradas.** Para duas delas,
  sugiro um ajuste (seção 4).

| Item | Situação |
|---|---|
| A11 | **Resolvido**: alvo 309,8 na grade |
| A12 | **Resolvido**: subpassos com taxa·h ≤ 0,05; reclassificado para média |
| A13 (novo, baixa) | O fator (1 + CV²) descrito como limite superior |
| Critérios 1 a 6 da tréplica | Implementados e aprovados; ressalva no 6 |
| Escolhas 1 a 5 do documento 08 | Aceitas, com duas sugestões |

---

## 2. A11 e A12

**A11.** O alvo do teste passou para 309,8, e a suíte dá `picos 309,5 ± 0,7` [EXECUTADO].
Encerrado.

**A12.** Conferi `core/abm/abm_sim.gd` (`substep`, `_fastest_rate`, `contact_saturation`)
[INSPECIONADO]:

- **Número de subpassos.** n = ⌈taxa mais rápida·Δt/0,05⌉. A taxa mais rápida é a maior entre
  as saídas por relógio e a força de infecção com todos infecciosos. O movimento também impõe
  um mínimo de subpassos.
- **Esquema de meio passo.** Vale dentro de cada subpasso: meia infecção, movimento, relógios,
  medida e meia infecção, tudo com `sub_dt`.
- **Peso 1,5.** É relativo ao subpasso, e a marca de recém-infectado cai na medida seguinte,
  que agora é a do subpasso seguinte. Isso mantém a derivação da tréplica (§2.1), com z
  calculado com h em vez de Δt.
- **Registro.** Só o fim do passo é registrado, de modo que os gráficos continuam na grade Δt.

Na suíte, com β = 2, γ = 1 e Δt = 0,1, o ABM dá 172,8, contra 172,3 da referência
(+0,31% ± 0,51%) [EXECUTADO].

O limite 0,05 é coerente com a minha recorrência, em que o erro é quadrático em h. No canto
β = 2, γ = 1, a regra dá 4 subpassos (h = 0,025). O erro no pico cai de −1,54% (h = 0,1) para
−0,40% (h = 0,05) e, por extrapolação, para ~−0,1% com h = 0,025 [DERIVADO, §2.2 da tréplica].
Isso é compatível com o pior caso de −0,26% da varredura da equipe. Não repeti a varredura `varredura_controles.py` [NÃO VERIFICADO].

**O aviso de saturação a partir de 0,2.** A equipe tem razão. Em mistura homogênea, o número de
contatos infecciosos de um suscetível num intervalo h é Poisson com média c̄·I/N. A
probabilidade de infecção é

  1 − exp[−(c̄I/N)·(1 − e^(−b·h))],

e não 1 − exp(−b·c̄·I/N·h). A força entregue fica em (1 − e^(−bh))/(bh) = P/(−ln(1 − P)) da
pedida [DERIVADO]. Com P = 0,5, faltam 28%, mais que qualquer achado desta revisão. Retiro a
minha sugestão de 0,5.

---

## 3. A calibração com lugares

Conferi `core/abm/contact_basis.gd` e `core/abm/abm_calibration.gd` [INSPECIONADO]:

- **A identidade da equipe vale.** b = β·C/c̄(ref) = β_eq·C/c̄(mapa), com β_eq = β·c̄(mapa)/c̄(ref).
  Compilar o modelo com β_eq basta para que EDO, R₀, equilíbrio e referência usem o modelo
  equivalente.
- **Fórmula do retângulo.** `pair_probability` tem a forma (πr²A − 4/3·(w + h)·r³ + r⁴/2)/A²
  para o núcleo degrau. É a mesma de `expected_contacts` nos testes, que já foi validada contra
  a medida em 02.
- **O b não depende do tamanho da população** com transmissão por frequência, como deve ser:
  c̄(ref) = (N_h − δ_gh)·P cresce com N_h na mesma proporção que C, e os dois se cancelam (a menos
  do −1 dos pares da mesma espécie) [DERIVADO].
- **O relógio do dia avança na medida de c̄.** `move_agents(step)` avança `move_clock`, e as duas
  janelas de 4 dias inteiros começam à meia-noite. A média é de dias completos, como foi pedido.
- **O CV² pela covariância entre dois blocos** remove o ruído de amostragem. Medi de forma
  independente, montando a matriz de contatos par a par [EXECUTADO,
  [harness_cv2.gd](harness_cv2.gd)]:

  | Mapa | CV² (dois blocos, meu) | CV² do jogo | CV² ingênuo (com ruído) |
  |---|---|---|---|
  | Vila, rotina, N = 1000 | 0,008 | 0,007 | 0,017 |
  | Granja, confinados, N = 1000 | 0,001 | 0,001 | 0,005 |

  O estimador do jogo concorda com o meu. Sem a correção, o CV² ficaria duas a cinco vezes
  maior.

**Uma limitação declarada que merece destaque na tela.** No par fauna–bovinos, o c̄ medido tem
ruído de 7%. Isso não entra no ABM, mas entra no β_eq e, portanto, na curva da EDO e na
referência. A comparação ABM × EDO desse par pode errar 7% só por isso. Sugiro mostrar o β_eq
desse par com a sua incerteza, ou usar mais rodadas de calibração quando c̄(mapa)/c̄(ref) for
pequeno.

---

## 4. As cinco escolhas do documento 08

1. **Fim da coesão com 14 vizinhos.** Aceitável como escolha declarada. Interações com um número
   fixo de vizinhos, e não com todos dentro de um raio, têm apoio em estudos de bandos (Ballerini
   et al., 2008, com aves; referência a confirmar). **Sugestão:** a conclusão didática do item 15
   da §9.4 ("o rebanho quase não muda a epidemia com os mesmos contatos médios") depende desse
   limite. Vale rodar uma vez com 7 e com 28 vizinhos e registrar se a conclusão se mantém.
2. **c̄(ref) com o raio padrão.** Concordo. É coerente com "mesma transmissão por contato": um raio
   maior significa mais contatos, com a mesma taxa por contato. No modo misto, porém, o raio só
   altera os pares entre espécies, porque os pares de uma mesma espécie são recalibrados. A ajuda
   do controle de raio precisa dizer isso.
3. **Rotina com passo de 2,4 h.** Aceitável. O padrão s = 1 h está dentro da faixa validada.
   **Sugestão:** o controle aceita s = 0 (`ui/abm_panel/abm_panel.gd:26`), e aí a fração de tempo
   no trabalho fica em 0,40 em vez de 0,375 (6,7% a mais). Basta um aviso no controle quando
   s < 1 h. A EQUACOES já declara o efeito.
4. **Paredes não bloqueiam contato.** Aceitável, e nas baias é até realista: animais em baias
   vizinhas se tocam através da cerca. Conferi os espaçamentos [INSPECIONADO]:
   - na vila, a folga entre casas é de 1,5 e 1,2 tile, maior que r = 1;
   - na fazenda, as casas também ficam a mais de r umas das outras;
   - na granja, a folga entre baias é de 0,7 e 0,6 tile, menor que r. Por isso a infecção passa
     entre baias vizinhas, como o item 12 descreve.

   Se um mapa futuro puser casas a menos de r, haverá transmissão "através da parede". A
   validação dos mapas poderia avisar quando duas casas ficam a menos de r.
5. **Reposição na mesma casa.** Aceitável. Ela torna o meu critério 5 trivial, como a equipe diz.
   Mantenho o critério como teste de regressão.

---

## 5. Achado novo

### A13 — Baixa. O fator (1 + CV²) não é limite superior do R₀

A EQUACOES §9.3 diz: "Com contatos repetidos, os vizinhos se esgotam, e o fator é só um limite
superior". A interface diz o mesmo [INSPECIONADO, `i18n/pt_BR.csv`]:

- `REPORT_UNEQUAL`: "Isso aumenta o R₀, no máximo %s vezes";
- `IND_ABM_CV2_TIP`: "o R₀ cresceria até 1 + CV² vezes".

A frase mistura dois
desvios da mistura proporcional, que têm sinais opostos:

- **Repetição dos mesmos contatos:** esgota os vizinhos e **reduz** a transmissão efetiva.
- **Assortatividade** (quem tem muitos contatos encontra quem também tem muitos): **aumenta** o
  R₀. Keeling & Rohani (2008, p. 67) dizem que se deve esperar R₀ maior com mais mistura
  assortativa. Contatos definidos por lugar tendem a ser assortativos: quem trabalha num lugar
  cheio encontra outros que também trabalham ali. Na vila, a correlação entre o número de
  contatos de cada pessoa e o dos seus contatos foi de 0,66 [EXECUTADO,
  [harness_cv2.gd](harness_cv2.gd)]. Parte desse valor vem do ruído de amostragem.

Em termos da matriz de contatos médios W (cujo maior autovalor, vezes b/γ, é o R₀ linear), vale
sempre [DERIVADO]:

  c̄·√(1 + CV²) ≤ λ_max(W) ≤ máx_i d_i

d_i é o total de contatos de i. A cota inferior vem do quociente de Rayleigh de W² com o vetor
uniforme; a superior, do teorema de Perron–Frobenius. O fator (1 + CV²) é o valor exato com
mistura proporcional e fica entre as duas cotas. Com mistura assortativa, λ_max se aproxima da
cota superior.

Nos mapas atuais, o CV² é menor que 0,01, e na vila e na granja não consegui distinguir λ_max/c̄
de 1 + CV² dentro do ruído: entre 1,006 e 1,043 na vila, e entre 0,97 e 1,05 na granja [EXECUTADO].
**O efeito numérico é pequeno hoje.** O problema é a frase, que será lida pelo estudante e valerá
para qualquer mapa futuro.

**Recomendação:** trocar "limite superior" por algo como "valor para contatos formados ao acaso;
com contatos agrupados por lugar, a assortatividade pode aumentar o R₀ e a repetição o reduz", e
citar Keeling & Rohani, p. 66–67. A citação de Anderson & May (1991) na §9.3 não foi conferida por
mim [NÃO VERIFICADO].

---

## 6. Critérios de aceite

Na suíte, os critérios 1 e 2 dão os números do documento 08, e o 4 dá 0,751 em casa (o documento
diz 0,752) [EXECUTADO]. Três observações:

- **Critério 1 (baias).** χ² = 0,9 com 4 graus de liberdade é baixo, mas não chega a ser
  suspeito (P(χ²₄ ≤ 0,9) ≈ 0,08). O teste acusa a troca de n por n − 1, o que mostra que tem
  poder [EXECUTADO pela equipe; INSPECIONADO por mim].
- **Critério 2, par fauna–bovinos.** A equipe já diz que o teste tem pouco poder nesse par (ruído
  de 7% em c̄). Concordo, e a sugestão da seção 3 resolveria isso também.
- **Critério 6 (metade do Δt).** Os números do documento 08 não se reproduzem. Rodei o teste duas
  vezes, com resultados idênticos entre si [EXECUTADO]:

  | Δt = 0,1 e 0,05 | Documento 08 | Versão `a2cdb09` |
  |---|---|---|
  | Média dos picos | 177,4 e 177,9 (EP 1,7) | 181,0 e 179,8 (EP 1,6) |
  | Fração em casa | 0,209 e 0,207 (EP 0,002) | 0,2108 e 0,2060 (EP 0,0016) |

  O teste passa, porque aceita 0,01 de diferença absoluta mais 2 EP. Mas a diferença na fração em
  casa é de 3 EP. Repeti a medida com seis outras seeds, 240 réplicas por caso, e o erro-padrão
  tirado da variação entre seeds ([harness_passo_lugares.gd](harness_passo_lugares.gd))
  [EXECUTADO]:

  | | Δt = 0,1 | Δt = 0,05 | Diferença relativa |
  |---|---|---|---|
  | Fração em casa | 0,2097 | 0,2069 | +1,3% ± 0,3% |
  | c̄ medido na vila | 3,065 | 3,099 | −1,1% ± 0,2% |
  | Média dos picos | 180,4 | 180,9 | −0,3% ± 0,3% |

  O efeito existe, e é pequeno: 0,3 ponto percentual, sem mudança detectável no pico. O meu
  critério dizia "menos de 1%" sem especificar se era absoluto ou relativo. Em termos absolutos
  ele é atendido; em termos relativos, fica um pouco acima. Não trato como achado. Como c̄ também
  muda, a origem provável é a amostragem dos horários e das posições a cada passo, mas não isolei
  a causa [NÃO VERIFICADO]. **Sugestão:** atualizar os números do documento 08 e trocar, na
  EQUACOES §9.4, "metade do Δt não muda o pico nem os lugares" por "não muda o pico, e muda a
  fração em casa em 0,3 ponto percentual".

---

## 7. Pendências

| Item | Situação |
|---|---|
| Roteiros 1 a 13 na interface | Não repetidos nesta entrega |
| Fraser (2007), Halloran et al. (2010), Anderson & May (1991) | [NÃO VERIFICADO] |
| `varredura_controles.py` | Não reexecutado por mim [NÃO VERIFICADO] |
| Sensibilidade do rebanho ao limite de coesão | Sugerida (seção 4) |
| Windows e Web | Fase 5 |

## 8. Como reproduzir

```bash
GODOT=~/.godot_projects/Godot_v4.8-stable_linux.x86_64
$GODOT --headless --path . -s res://docs/revisao/harness_cv2.gd     # ~3 min
SEED=101 $GODOT --headless --path . -s res://docs/revisao/harness_passo_lugares.gd   # seeds 101 a 106
tests/run.sh                                                        # suíte completa
```

## Referências

- Keeling, M. J., & Rohani, P. (2008). *Modeling Infectious Diseases in Humans and Animals*.
  Princeton University Press. p. 66 (R₀ com mistura proporcional) e p. 67 (mistura assortativa
  aumenta o R₀).
- Ballerini, M., et al. (2008). Interaction ruling animal collective behavior depends on
  topological rather than metric distance. *PNAS*, 105(4), 1232–1237. Referência a confirmar.
