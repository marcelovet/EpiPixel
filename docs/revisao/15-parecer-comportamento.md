# Parecer do revisor sobre a 2ª entrega da Fase 3c — EpiPixel 0.1.0

**Documentos respondidos:** [13-resposta-fase-3c.md](13-resposta-fase-3c.md) e
[14-fase-3c-comportamento.md](14-fase-3c-comportamento.md). **Versão verificada:** commit `b13de6b`, branch
`fase-3c-comportamento`. **Data:** 2026-12-23.

Rótulos de evidência: `[EXECUTADO]`, `[INSPECIONADO]`, `[DERIVADO]`, `[NÃO VERIFICADO]`.

---

## 1. Conclusão

- **A14 a A19 estão resolvidos.**
- **A 2ª entrega está correta no essencial.** As sete ações novas têm o efeito descrito, e os números da EDO nos
  roteiros 34, 35 e 37 se repetem num modelo escrito por mim.
- **A explicação do autoisolamento em casa procede.** Isolei o mecanismo (seção 3, pergunta 4).
- **Há cinco achados novos, um deles médio.** Nenhum impede o uso com estudantes. Recomendo corrigir o A20
  antes, porque ele muda o tamanho final num exemplo pronto.

| Achado | Gravidade | Resumo |
|---|---|---|
| **A20** | Média | Viajantes infectam suscetíveis a uma taxa que não cai quando eles acabam: todos se infectam |
| **A21** | Baixa | O trânsito aumenta os contatos médios em 6%; a documentação diz que não muda |
| **A22** | Baixa | Medo, máscara e autoisolamento atingem também bovinos e fauna |
| **A23** | Baixa | Aglomerações simultâneas somam na EDO, mas no ABM só vale uma |
| **A24** | Baixa | "Casos evitados" trata os eventos como medidas e não mostra o efeito da barreira |

---

## 2. Achados

### A20 — Viajantes (média; responde à pergunta 5)

Trocar um suscetível em vez de somar uma pessoa a N é uma boa escolha. O problema é a taxa. Cada chegada infecta um
suscetível com certeza, mesmo que restem poucos. Nenhum sobra no fim.

SIR padrão, I₀ = 5, 0,5 viajante por dia [EXECUTADO, EDO]:

| | Casos em 200 dias | Trazidos de fora |
|---|---|---|
| Sem viajantes | 936 | 0 |
| Como no jogo | **995 (todos)** | 76 |
| Chegadas × S/N | 942 | 17 |

O estudante concluiria que meio viajante por dia faz a epidemia atingir todos. Isso contradiz a lição do tamanho
final: a epidemia acaba antes de esgotar os suscetíveis.

Keeling & Rohani (p. 210) descrevem duas formas. Na primeira, infectados entram a uma taxa constante, e a saída que
compensa cada entrada é de um suscetível **ou de um recuperado**. Na segunda, há uma força de infecção externa, e a
taxa é proporcional aos suscetíveis. O jogo junta a taxa constante da primeira com a troca só de suscetíveis.

**Recomendação:** cada viajante é uma pessoa sorteada na população toda; se já for imune, não vira caso. Equivale a ρ·S/N na
EDO e na referência. No início, quando S ≈ N, nada muda. O teste de Poisson deixa de ser exato, pois S diminui: com 12 casos em
1000, a média cai cerca de 0,6% [DERIVADO]. Os números do roteiro 38 mudam.

### A21 — O trânsito muda os contatos médios (baixa)

A ajuda e a EQUACOES §10.9 dizem que os contatos médios não mudam. Mudam um pouco. As baias começam com ocupação igual.
Com trocas ao acaso, a ocupação passa a variar, e o animal típico está numa baia mais cheia. O número médio de companheiros
vai de 14,9 para (N − 1)/63 = 15,9 [DERIVADO].

| Granja, depois de 100 dias [EXECUTADO, 6 seeds] | Companheiros de baia | Contatos médios |
|---|---|---|
| Sem trânsito | 14,88 | 6,00 ± 0,004 |
| 0,05 troca por dia | 15,82 ± 0,06 | **6,37 ± 0,03 (+6%)** |

Não explica o pico 7 vezes maior, que vem da mistura entre baias. **Recomendação:** trocar dois animais de lugar entre si, o que
mantém a ocupação e torna a frase verdadeira. Ou então corrigir o texto.

### A22 — Comportamento humano em animais (baixa)

O alvo padrão é "todas as espécies". Em *Fauna e bovinos*, onde não há pessoas, o exemplo *Medo com atraso* reduz os casos na EDO
de 613 para 365, e o da máscara, para 550 [EXECUTADO]. Medo, máscara, cansaço e autoisolamento por decisão própria só fazem
sentido em pessoas. **Recomendação:** um campo no JSON, como o `cullable`.

### A23 — Aglomerações simultâneas (baixa)

A EDO soma os contatos extras de cada evento: duas aglomerações de todos com M = 3 dão R = 15 [EXECUTADO]. No ABM, `_set_event`
guarda um só evento, e o segundo substitui o primeiro [INSPECIONADO], o que daria 9. **Recomendação:** permitir uma por vez na
mesma espécie, ou avisar.

### A24 — Com o que se compara (baixa)

A réplica "sem medidas" também fica sem os eventos. No exemplo *Viajantes e barreira*, "casos evitados" compara "viajantes com
barreira" com "nem viajantes nem barreira". O estudante quer saber o que a **barreira** evita. O mesmo vale para trânsito com barreira
(roteiro 39) e para máscara numa aglomeração. A ajuda diz que o valor pode ser negativo, mas não que a pergunta é outra.
**Recomendação:** manter os eventos na comparação e retirar só medidas e comportamentos. O efeito do evento seria mostrado à parte.

---

## 3. Respostas às cinco perguntas

1. **Medo: φ ou φ²?** Mantenham φ.
   - A definição é "contatos por pessoa × φ". Se todos reduzem a sua atividade a φ e os contatos se repartem entre os que
     circulam, as chances de encontro são φ·φ/φ = φ [DERIVADO]. O φ² corresponde a pessoas que deixam de ir a um espaço que
     continua do mesmo tamanho. As duas são legítimas; a de vocês combina com transmissão dependente da frequência.
   - **Ressalva com várias espécies.** Contato é recíproco. Com medo só nas pessoas, os contatos bovino → pessoa caem, e os
     pessoa → bovino, não: no dia 40 do meu teste, o fator é 1 para bovinos e 0,25 para humanos [EXECUTADO]. Basta declarar.
   - **Sobre Capasso & Serio.** Com m = 1, a sua forma dá β·S·I·h/(P + h), a incidência saturada. Com m < 1, ela não satura.
     Também não li o artigo; a relação exata continua como referência a confirmar.
2. **Medo com φ fixo em cada passo.** O erro é desprezível. Meu Gillespie com φ atualizado a cada evento dá pico médio de
   103,36 ± 0,08; com φ fixo por 0,1 dia, 103,49 ± 0,08 [EXECUTADO, 20 000 rodadas cada]. A referência do jogo dá 103,4.
3. **Aglomeração.** A definição e a fórmula estão corretas, e a mistura perfeita dentro do quadrado é adequada para um evento
   curto. Uma ressalva: num mapa, quem vai ao evento deixa de encontrar quem ficou em casa. "Os contatos com quem não participa
   não mudam" vale só em campo aberto [INSPECIONADO].
4. **Autoisolamento em casa.** A atribuição está certa. Simulei casas de 5, com o isolado mantendo 0,32 dos contatos, e mudei só
   com quem ele os tem [EXECUTADO, 60 rodadas]:

   | Contatos de casa | Casos evitados |
   |---|---|
   | Sorteados na população toda (a hipótese da EDO) | 33% |
   | Sempre os mesmos 4 moradores | **72%** |
   | *No jogo: EDO e ABM* | *29% e 75%* |

   A repetição dos contatos basta para explicar a diferença. O mesmo mecanismo torna plausível o caso do trabalho fechado, que deixei
   em aberto no parecer anterior.
5. **Viajantes:** trocar um suscetível, sim; com certeza, não (A20).

**Viés no medo.** Repeti com outras seeds [EXECUTADO]:

| | ABM | Referência | Diferença |
|---|---|---|---|
| Sem atraso, 400 réplicas, 4 seeds | 102,7 ± 0,6 | 103,5 ± 0,1 | −0,8% ± 0,6% |
| Atraso de 10 dias, 100 réplicas | 155,7 ± 2,7 | 160,0 ± 0,4 | −2,7% ± 1,7% |

Com atraso, a diferença da equipe era positiva, e a minha é negativa: parece acaso. Sem atraso, as duas são negativas; se houver viés, é
de cerca de 1%. Não é um achado.

---

## 4. O que conferi e está correto

- **A14:** cansaço, máscara parcial e autoisolamento usam camadas na EDO, no Rₜ e na referência, com os dois fatores em cada uma
  [INSPECIONADO]. Os testes comparam com os meus valores de dois tipos.
- **A15 a A17:** com abate, a EDO é a da epidemia sem medidas, e o abate só atinge bovinos. Marcar só bovinos é uma escolha prudente.
- **A18 e A19:** corrigidos como recomendado.
- **Roteiros, na minha EDO** [EXECUTADO]:

  | Exemplo | Meu resultado | Guia |
  |---|---|---|
  | Máscara que cansa / não cansa | evita 11% / 81% | 11% / 81% |
  | Medo com atraso de 14 dias | picos nos dias 21 (94) e 100 (13) | igual |
  | Medo sem atraso | pico de 23 | 23 |
  | Festa no dia 12 | pico de 316 (+5%), dia 27 em vez de 30 | igual |
  | Festa no dia 40 | pico não muda | igual |

- **Fonte da infecção com máscara.** O código novo sorteia o infectante pela pressão sem o fator de quem se infecta, e há um teste
  para isso. Antes, o sorteio era enviesado com máscara e várias espécies. Os documentos 13 e 14 não citam essa correção; vale
  registrá-la, porque muda a espécie-fonte exibida em versões anteriores.
- **"Sem triagem"** na vacinação: declarar na ajuda basta. Não é preciso criar a opção.
- **Capítulos de Keeling & Rohani:** a nota da EQUACOES pede conferência. Conferi no sumário: 2 (modelos simples), 3 (heterogeneidades),
  6 (dinâmica estocástica) e 8 (controle) estão certos. A nota pode sair.

---

## 5. Suíte e pendências

- **Suíte completa:** 205 testes aprovados, 0 reprovados [EXECUTADO], com os arquivos de teste em processos paralelos e o de desempenho sozinho no fim.
- **Não verificado:** desempenho e aparência na janela; roteiros 36, 38 e 39 na interface; efeito da barreira no território e nos desvios;
  a identidade bit a bit das 12 combinações; builds de Windows e Web.

## 6. Ordem sugerida

A20, A24, A22, A21 e A23. Os dois primeiros mudam o que o estudante conclui dos exemplos prontos.

## 7. Reprodução

```bash
python3 -I docs/revisao/oraculo_comportamento.py
```

```bash
CASO=transito godot --headless --path . -s docs/revisao/harness_comportamento.gd
```

Outros casos: `alvos`, `barreira` e `medo` (com `ATRASO`, `SEED` e `REPS`).

**Referência.** Keeling, M. J. & Rohani, P. (2008). *Modeling Infectious Diseases in Humans and Animals*, seção 6.3.3.1, p. 209–212
(importação de casos).
