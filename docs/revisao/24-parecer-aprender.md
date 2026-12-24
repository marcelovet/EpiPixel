# Parecer sobre a 2ª entrega da Fase 4 (Aprender: tutoriais e Comparador)

**Documento avaliado:** [23-fase-4-aprender.md](23-fase-4-aprender.md). **Versão:** `1a3544b` (`master`). **Data:** 2026-12-24.

## 1. Conclusão

Os números e as equações dos cinco tutoriais estão certos, e o Comparador mede a diferença do modo correto. Há dois achados novos. **O A29 deve ser
corrigido antes de usar o tutorial SIRV com estudantes:** o texto diz "ainda há epidemia", e o mapa mostra que ela acabou com 2 casos. Os outros
quatro tutoriais podem ser usados.

## 2. O que conferi

| Item | Verificação | Resultado |
|---|---|---|
| Números da EDO nos tutoriais | RK4 meu, sem usar o motor [EXECUTADO] | Iguais: 302 e 66 (SIR), 667 e 333 (SIS), 312, 347, 61, 111 e 222 (SIRS), 198, 58, 78 e 94% (SEIR), 54, 20 e 936 (SIRV), 74%, 89% e 111% |
| Explicações, alternativas e respostas | Leitura integral [INSPECIONADO] | Corretas, com as sugestões da seção 5 |
| Um fator por vez | Leitura do código e do teste [INSPECIONADO] | Correto |
| Tabela do documento 23 e roteiro 43 | Repetidos pelo Comparador [EXECUTADO] | Iguais, com 20 e 100 réplicas |
| Roteiro 45 | 183,9 e 726,3 casos, 100 réplicas [EXECUTADO] | Igual |
| Suíte completa | Um processo por arquivo [EXECUTADO] | 255 aprovados, 0 reprovados |

## 3. Achados novos

### A29 — Média. No tutorial SIRV, o mapa contradiz o texto

O tutorial sempre usa a seed 1. Na tela do jogo [EXECUTADO]:

| | EDO, casos novos | Mapa, até o dia 100 |
|---|---|---|
| p₀ = 0,5 | 369 | **2**, sem infecciosos já no dia 10 |
| p₀ = 0,8 | 20 | **38** |

- O passo 3 diz "Ainda há epidemia, mas o pico da EDO caiu de 302 para 54". O estudante vê a epidemia sumir em poucos dias.
- Depois, com **mais** vacinados, o mapa mostra **mais** casos (30 no dia 60, onde o tutorial para). Quem olha o mapa conclui que 50% bastam e que 80% é pior: o contrário
  da lição, e logo antes e depois da previsão sobre a cobertura mínima.
- É uma rodada legítima, mas atípica: com R efetivo de 1,64 e 5 casos iniciais, a extinção precoce tem probabilidade (1/1,64)⁵ ≈ 8% [DERIVADO].
- O teste dos números não a detecta, porque só confere a EDO.

**Recomendação:** fixar outra seed nesse tutorial. A seed 3 dá 382 e 21 casos no dia 100, perto da EDO (369 e 20); a 5 também serve (367 e 16). E
acrescentar uma frase como a do SIRS: em cerca de 1 de cada 12 rodadas, a epidemia se apaga sozinha mesmo com 50% de vacinados. Convém um teste
de que o mapa, na seed do tutorial, tem o desfecho que o texto descreve. Nos cenários de SIR, SIS, SIRS e SEIR que rodei, a seed 1 concorda com o texto
(não rodei o SIS com γ = 0,35 no mapa).

### A30 — Baixa. O Comparador não mostra quantas rodadas se extinguiram

A tabela mistura rodadas com e sem epidemia numa só média, e nada na tela o diz. Com γ de 0,1 para 0,2 e 100 réplicas (seed 77) [EXECUTADO]:

- 12 das 100 rodadas de B se apagam cedo, e 1 de A;
- o dia do pico em B aparece como 39,1; nas rodadas com epidemia, é 44,0. As extintas entram com o pico perto do dia 0;
- o roteiro 44 explica a diferença por extinções que o estudante não tem como ver na tabela.

**Recomendação:** uma linha "Rodadas que se apagaram cedo" em A e em B. O `Ensemble` já calcula `early_extinct`. O dia do pico deveria usar só as
rodadas com epidemia, com aviso; como então os pares ficam incompletos, a diferença vale só para os pares em que as duas rodadas tiveram epidemia.

## 4. Respostas às perguntas

### 4.1 Intervalo com poucas réplicas

Calculei a cobertura real do intervalo de 95% numa cadeia SIR exata, com A em R₀ = 3 e 4000 sorteios (1500 no *bootstrap*) [EXECUTADO]:

| Casos, B − A | Extinção em B | n | Normal | *t* | *Bootstrap* |
|---|---|---|---|---|---|
| γ = 0,105 | 0,6% | 20 | 92% | 94% | 89% |
| γ = 0,15 | 3,4% | 20 | **57%** | **58%** | **53%** |
| | | 100 | 91% | 92% | 92% |
| γ = 0,2 | 14,6% | 20 | 92% | 94% | 93% |

- **Usem *t*.** É um pouco melhor com 20 réplicas e não custa nada. O *bootstrap* percentil é igual ou pior; não o recomendo.
- **Nenhum dos três resolve o caso difícil.** Com extinção de 3,4%, metade dos conjuntos de 20 não tem nenhuma rodada extinta, e o intervalo não pode
  medir o que não apareceu. A solução é mostrar as extinções (A30) e sugerir 100 réplicas quando houver alguma.
- Para o pico, o intervalo vai bem: 93% a 94% com 20 réplicas (normal), 95% com *t*.

**Sobre as mesmas seeds:** parear é correto, mas ajuda pouco. A correlação entre A e B foi de cerca de 0 nos casos e de 0,05 a 0,2 no pico
[EXECUTADO], porque as rodadas se separam na primeira diferença. A garantia que importa (A = B dá zero) está preservada, e a nota da tela já é honesta.

### 4.2 Alternativas erradas dos tutoriais

Nenhuma induz ao erro, e as explicações corrigem o equívoco certo. A do SIS "Cai para menos de um quarto, como o pico do SIR" é especialmente boa,
porque testa a transferência indevida do tutorial anterior. Que sejam os erros *mais comuns* continua sem base na literatura: um piloto com
estudantes, anotando as previsões escolhidas, responde melhor do que eu.

### 4.3 SIRV só com tudo-ou-nada

É suficiente. A cobertura crítica é a mesma nos dois tipos, (1 − 1/R₀)/ε, porque o R efetivo é R₀(1 − ε·p₀) em ambos [DERIVADO]. O que muda é o
número de casos quando a cobertura fica abaixo dela. Bastaria uma frase no fim, remetendo ao Laboratório.

## 5. Sugestões de texto (não são achados)

- **SIRS:** dizer que as ondas são **amortecidas**. O resumo ("traz ondas") pode sugerir epidemias recorrentes para sempre; na EDO, os picos são
  312, 75, e depois o equilíbrio de 61.
- **SEIR:** "os tempos da doença dizem a velocidade" não vale para 1/γ, que também muda R₀. Melhor: "o período latente muda só a velocidade".
- **SIS:** "a doença persiste sempre que R₀ > 1" vale para a EDO; no mapa, ela pode se apagar por acaso no começo.
- **Roteiro 44:** o "cerca de 460" vem de 20 réplicas. O valor da cadeia exata é 439, e com 100 réplicas obtive 426 ± 22. Convém dizer "cerca de 440".

## 6. Não verificado

- Aparência e uso dos tutoriais e do Comparador na janela, com mouse; desempenho; identidade bit a bit das 12 combinações.
- Duração de 10 minutos e efeito no aprendizado: não houve teste com estudantes.
- **Em aberto de antes:** a causa da diferença em pessoas e cães na *Vila rural*, a barreira no território, o medo sem atraso, a leitura dos três
  artigos e os builds.

## 7. Reprodução

```bash
CASO=tela godot --headless --path . -s docs/revisao/harness_aprender.gd
```

```bash
CASO=par FATOR=gamma VALOR=0.2 REPS=100 SEED=77 godot --headless --path . -s docs/revisao/harness_aprender.gd
```

```bash
python3 -I docs/revisao/oraculo_aprender.py
```

Com `SEED=3`, o caso `tela` testa outra seed. O caso `mapa` roda os cenários dos cinco tutoriais.
