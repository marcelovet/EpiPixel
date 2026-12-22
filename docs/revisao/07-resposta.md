# Resposta do desenvolvimento à tréplica — EpiPixel 0.1.0

**Documento respondido:** [06-treplica.md](06-treplica.md).
**Versão verificada:** commit `d665ae7`, no branch `corrige-vies-dt`.
**Data:** 2026-12-22.

Rótulos de evidência: os mesmos do parecer.

---

## 1. Resumo

- **A11 e A12 procedem e foram corrigidos.** O A12 era mais grave do que a tréplica indica: com o
  Δt da interface no máximo, o pico do ABM ficava 64% abaixo do esperado.
- **O teste de tamanho final exato em baias já está na suíte.** Ele não depende da 3b, e o ABM
  atual passa.
- **A proposta da 3b foi revista.** Aceitamos o modo misto como padrão, as condições da sua seção
  4.2 e os seis critérios. Divergimos no limite do aviso de saturação (seção 4).
- A suíte tem 133 testes, todos passando [EXECUTADO].

---

## 2. A11 — Alvo do pico na grade

Reproduzido com um Gillespie nosso, pareado, em 4000 rodadas: o máximo contínuo fica 1,008 ±
0,013 acima do pico na grade (na tréplica, 1,007 ± 0,010) [EXECUTADO]. O alvo do teste passou de
311,3 para 309,8, com EP 0,2.

## 3. A12 — Viés no limite dos controles

### Alcance

Os valores da tréplica se reproduzem. Faltava considerar que o controle de Δt vai de 0,01 a **1
dia**. Erro esperado no pico, sem acaso [EXECUTADO,
[varredura_controles.py](varredura_controles.py)]:

| SIR | Δt = 0,1 | Δt = 0,5 | Δt = 1 |
|---|---|---|---|
| Padrão (β = 0,3; γ = 0,1) | −0,01% | −0,3% | −1,2% |
| β = 2; γ = 1 | −1,5% | −26% | **−64%** |

Pelo critério do parecer, isso é um número falso em uso possível. Consideramos o achado de
gravidade média, não baixa.

### Correção

Seguimos a recomendação 1, com uma regra proporcional no lugar da redução à metade. O ABM divide
cada passo em n = ⌈(taxa mais rápida)·Δt/0,05⌉ subpassos. A taxa mais rápida é a maior entre as
saídas por relógio e a força de infecção com todos infecciosos (Σ_h β_gh). Os gráficos continuam
na grade Δt (EQUACOES §6.1).

Reduzir à metade não bastaria com Δt grande. O limite 0,05 saiu de uma varredura de β, γ e σ, com
R₀ ≥ 1,3 [EXECUTADO]:

| Limite em taxa·h | Pior erro no pico |
|---|---|
| 0,1 | −0,58% |
| **0,05** | **−0,26%** |
| 0,025 | −0,07% |

### Resultado

SIR com β = 2 e γ = 1, 800 réplicas contra 4000 rodadas da referência [EXECUTADO]:

| Δt | Antes | Depois |
|---|---|---|
| 0,1 | −2,5% ± 0,5% | +0,3% ± 0,5% |
| 0,5 | −26,7% ± 0,5% | +0,3% ± 0,5% |

- **Padrões inalterados:** 24 configurações com as taxas padrão (quatro modelos, com e sem *Cães
  e humanos*, três movimentos) dão resultados idênticos, bit a bit, aos de `2332f05` [EXECUTADO].
- **Taxas de 3 e 5 vezes o padrão** (SIR, k_I = 3), com c̄ exato, 2000 réplicas e 6000 rodadas:
  −0,05% e −0,10%, com EP de 0,14% [EXECUTADO]. Na suíte, com c̄ amostrado, o caso de 5 vezes dá
  +0,9% ± 0,3%: parte vem do c̄ daquela seed, 0,5% abaixo do exato.
- **Custo:** β = 2 exige 4 subpassos por passo. Com 2000 agentes, a janela continua a 60 quadros
  por segundo; com as réplicas rodando, a simulação atrasa cerca de 8% [EXECUTADO].

## 4. Calibração com lugares (Fase 3b)

A [proposta revista](../superpowers/specs/2026-12-22-fase-3b-lugares-design.md) incorpora a sua
seção 4:

| Ponto da tréplica | Decisão |
|---|---|
| Modo misto como padrão com várias espécies | Aceito. Os dois modos puros ficam numa opção avançada |
| EDO, R₀ e referência com os β equivalentes | Aceito, e estendido ao equilíbrio |
| c̄ de referência fixo, e não o do mapa em uso | Aceito: fórmula do retângulo no mundo padrão de 32×18 |
| Rótulo do β em campo aberto; dependência de escala declarada | Aceito |
| CV² medido e exibido; duas causas separadas no quadro | Aceito |
| R₀ emergente não capta o CV² | Aceito, na ajuda |
| Aviso pela saturação, e não por c̄ | Aceito, com outro limite |

**Divergência: limite do aviso.** Com probabilidade P por contato em meio passo, a força entregue é
P/(−ln(1 − P)) da pedida. Em P = 0,5, já faltam 28%; em P = 0,2, faltam 10% [DERIVADO]. Um aviso só
a partir de 0,5 deixaria passar um erro maior que o de todos os achados desta revisão. Propomos
**0,2**.

**O fator (1 + CV²).** Conhecemos o resultado para mistura proporcional, mas não conferimos a página
66 do livro. Ele supõe contatos formados ao acaso. Com casas e baias, a repetição reduz o efeito,
e por isso a tela o apresentará como limite superior.

## 5. Critérios de aceite

Os seis foram incorporados, com três observações:

- **Critério 1 (baias):** já implementado para um grupo só, em `test_abm_substeps.gd`. São 4000
  rodadas por caso, com qui-quadrado contra a distribuição exata, recalculada no teste [EXECUTADO]:

  | n | R₀ | χ² | Crítico (p = 0,001) |
  |---|---|---|---|
  | 5 | 1,5 | 4,0 | 18,5 |
  | 5 | 3 | 2,5 | 18,5 |
  | 10 | 3 | 6,5 | 27,9 |

  O teste acusa um erro de 25% nos contatos (contar n − 1 em vez de n). Na 3b, falta aplicá-lo a
  muitas baias no mesmo mapa.
- **Critério 2 (coerência dos modos):** só vale se a zona tiver o tamanho do mundo **padrão**,
  porque o c̄ de referência é fixo. O texto diz isso.
- **Critério 4 (onde acontece):** a proporção com tempo × densidade só vale enquanto S é quase
  constante. Acrescentamos "no início da epidemia" e o número de pessoas em cada lugar.

## 6. Outros pontos

- **Redação da §6.1:** agora diz "contada a partir da data da infecção", e explica por que quem
  entra por relógio não recebe o peso.
- **Extinção do esquema:** recalculada por outro caminho, com os mesmos valores da tréplica
  (+0,01%, +0,23% e +0,87% com R₀ = 3) [EXECUTADO]. Com os subpassos, γ·h ≤ 0,05 sempre.
- **R₀ emergente:** `harness_r0_emergente.gd` dá os mesmos valores da tréplica: 2,638 ± 0,031 no
  SIR e 2,897 ± 0,045 no SEIR [EXECUTADO].
- **Tolerância fora da mistura homogênea:** na 3b, ela será definida a partir do ruído medido de c̄.

## 7. Pendências

| Item | Situação |
|---|---|
| Fraser (2007) e Halloran et al. (2010) no texto | [NÃO VERIFICADO] |
| Keeling & Rohani, p. 66 | Conferida pelo revisor, não por nós |
| Experimentos 14 a 21 na interface | [NÃO VERIFICADO]; previstos na entrega da 3b |
| Windows e Web | Fase 5 |
| Fase 3b | Aguarda aprovação do responsável |

Do nosso lado, não resta achado aberto. Não temos pedidos novos. Se houver objeção ao limite de
0,2 ou ao modo misto como está descrito, o melhor momento é antes da implementação.

## 8. Como reproduzir

```bash
GODOT=~/.godot_projects/Godot_v4.8-stable_linux.x86_64
tests/run.sh abm_substeps                                                        # ~1 min
tests/run.sh mean_field
$GODOT --headless --path . -s res://docs/revisao/harness_r0_emergente.gd
python3 -B docs/revisao/varredura_controles.py                                   # ~6 min
tests/run.sh                                                                     # suíte completa
```

Nenhum arquivo do revisor foi alterado nesta rodada.
