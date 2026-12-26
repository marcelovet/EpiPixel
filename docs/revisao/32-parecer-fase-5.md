# Parecer sobre a Fase 5 (Dados, Inglês e acessibilidade, Programas)

**Documentos avaliados:** [28-resposta-missoes.md](28-resposta-missoes.md), [29-fase-5-dados.md](29-fase-5-dados.md),
[30-fase-5-ingles-acessibilidade.md](30-fase-5-ingles-acessibilidade.md) e [31-fase-5-programas.md](31-fase-5-programas.md).
**Versão:** `ec8aec0` (`master`), programa 1.0.0. **Data:** 2026-12-25.

## 1. Conclusão

**O A31 e o A32 estão resolvidos, e os dados exportados são fiéis à rodada.** Refazendo as contas com eles, porém, apareceu um erro antigo, da
Fase 2, que eu também não tinha visto: **com reinfecção, o R₀ emergente e o Rₜ de coorte estão errados (A33)**. No SIS padrão, o painel mostra
14,54 onde o valor é perto de 2,7. Recomendo corrigi-lo **antes de distribuir a versão 1.0.0**. SIR, SEIR e SIRV não são afetados.

## 2. O que conferi

| Item | Verificação | Resultado |
|---|---|---|
| A31 | Corte de 90% no código e na tela [INSPECIONADO] [EXECUTADO] | Resolvido |
| A32 | Missão jogada na tela: "iriam de 4 para 0,1", e o aviso de que é uma média [EXECUTADO] | Resolvido |
| Casos iniciais na frase da EDO | *Doses contadas*: 565 e 351, antes 559 e 345 [EXECUTADO] | Correto |
| Motor | As 12 rodadas que comparei na revisão anterior [EXECUTADO] | Idênticas bit a bit |
| Arquivos exportados | Cinco rodadas (SIR no dia 20 e no fim, SIS, SIRS, abate), lidas em Python por fora do jogo [EXECUTADO] | Contagens e arestas corretas; nenhuma transmissão fora da fase infecciosa |
| Roteiros 46 e 47 | Refeitos [EXECUTADO] | 3,9; 10,2; 9,2; 222 de 411; 0,99; 2,7 em 22: iguais |
| Erro do diagrama | Leitura da correção [INSPECIONADO] | Correta. Nenhum parecer meu cita valores do diagrama com ações |
| Inglês | Tutoriais, missões e quase todas as explicações da tela, comparados pelo sentido [INSPECIONADO] | Seção 5.2 |
| Programa de Linux | Aberto fora da pasta do projeto, sem janela [EXECUTADO] | Abre sem erro |
| Programa web | Aberto num navegador baseado no Chromium, com os cabeçalhos: menu, Laboratório, troca de modelo e rodada [EXECUTADO] | Funciona |
| Suíte completa | Um processo por arquivo [EXECUTADO] | 310 aprovados, 0 reprovados |

## 3. Achados novos

### A33 — Alta. Com reinfecção, o R₀ emergente e o Rₜ de coorte somam infecções diferentes

`AbmMetrics.emergent_r0` e `cohort_rt` contam os casos secundários por **indivíduo**. Quem se infecta várias vezes leva, em cada uma, a soma das
transmissões de todas. No SIS padrão [EXECUTADO]:

| | O jogo mostra | Por infecção (valor certo) | EDO |
|---|---|---|---|
| R₀ emergente (painel, 20 réplicas) | **14,54** (13,49 a 15,59) | 2,58 ± 0,20 (EP; 20 seeds minhas) | 2,74 esperado |
| Rₜ de coorte, dia 0 (rodada da tela) | 16,62 | 3,62 | 2,98 |
| Rₜ de coorte, dia 100 | **11,65** | 0,91 | 1,00 |

- No equilíbrio do SIS, cada caso gera em média um caso. É a lição central do modelo, e o gráfico de Rₜ mostra cerca de 12.
- O erro cresce com a duração: o R₀ emergente contado por indivíduo dá 6,0 em 70 dias e 14,5 em 200. Um R₀ não pode depender disso.
- Vale também para o SIRS, em menor grau (dia 50: 0,75 em vez de 0,50). Lá, o R₀ emergente quase não muda: 2,67.
- **A coluna `rt` de `serie_abm.csv` repete o erro**, e contradiz `transmissao.csv` no mesmo ZIP.
- É a mesma causa do A27, que corrigimos só na ficha. O teste das duas funções não tem reinfecção.

**Recomendação:** contar por `case_source`, que já existe desde esta fase e identifica a infecção. O R₀ emergente usa só as primeiras linhas (os casos
iniciais). Teste: no SIS, a média de casos secundários por infecção no equilíbrio deve ficar perto de 1.

### A34 — Baixa. O exemplo do LEIA-ME encurta o período infeccioso quando há abate

O exemplo exclui só `ongoing` e trata `culled` e `death` como se a infecção tivesse terminado sozinha. No exemplo *Abate*, dá **4,2 dias**; o valor usado
é 10. Tirar os abatidos também não resolve: só com os curados, dá 3,6, porque os de infecção longa são os que mais chegam a ser abatidos [EXECUTADO].

**Recomendação:** trocar o exemplo pela conta que o roteiro 46 já ensina, tempo infeccioso total dividido pelo número de **curas**. Ela dá 10,3 no abate,
9,2 no SIR do dia 20 e 10,2 no fim. Serve em todos os casos, com período infeccioso exponencial.

## 4. Respostas sobre os dados (documento 29)

1. **Uma linha por infecção:** a escolha certa. Foi ela que permitiu achar o A33.
2. **Aviso sobre infecções em curso:** bom, mas incompleto. Faltam:
   - a coluna `rt`, que cai a zero nos últimos dias só por censura (no SIR do dia 20, o último valor é 0,00);
   - o intervalo de geração, que o exemplo calcula sem aviso: 3,5 dias no dia 20 e 6,2 no fim. Mesmo no fim fica abaixo de 10, porque os suscetíveis
     se esgotam e as transmissões tardias não acontecem.
3. **Nomes de Rₜ:** prefiro diferentes, `rt_instant` e `rt_cohort`. Quem junta os dois arquivos numa tabela não vai reler o `LEIA-ME`. Se mudarem, façam-no
   antes de distribuir, porque depois quebra scripts.
4. **Data das infecções:** aceitável e bem declarada.

**Roteiro 46.** A frase está certa: as 222 infecções em curso no dia 20 acabaram durando 14,9 dias em média, contra 9,8 no conjunto dos 411. Falta a outra
metade da explicação: 65% delas tinham menos de 5 dias. Sugestão: "muitas são recentes, e as que faltam terminar são, em média, as mais longas".

**Roteiro 47.** Usar os primeiros 5 dias é razoável, mas o alvo não é 3. Os suscetíveis já diminuem enquanto esse grupo transmite, e a EDO prevê **2,57**
para ele [DERIVADO, com RK4 meu]. O 2,7 está perto do valor esperado; a diferença para 3 não é só variação entre seeds. O texto deveria dizer isso.

## 5. Respostas sobre inglês e acessibilidade (documento 30)

### 5.1 Termos

| Termo | Parecer |
|---|---|
| *animal unit* (granja) | **Trocar.** Em produção animal, *animal unit* é uma medida de rebanho (cerca de 450 kg de peso vivo). Um estudante de veterinária lerá errado. Sugiro *livestock farm*, ou *pig farm* se for o caso |
| *movement control* (barreira) | Bom. *Movement restrictions* também serve |
| *mass gathering* (aglomeração) | *Gathering* basta. *Mass gathering* sugere grandes eventos |
| *replicate* | Certo |
| *infectious*, *susceptible* como nomes | Aceitável na área. Nos resumos com número, "302 infectious individuals" é mais claro |

São sugestões, não achados. A equivalência de *animal unit* é de conhecimento geral da área; referência a confirmar.

### 5.2 Sentido das explicações

Li as respostas dos quizzes, as lições das missões e o quadro "Por que diferem?". **Não achei nenhuma que diga outra coisa em inglês.** Não sou falante nativo;
uma leitura por um continua recomendável.

### 5.3 Resumo do gráfico

Pico, dia, total e situação final são o essencial. Acrescentaria duas coisas: o **valor de equilíbrio**, no SIS e no SIRS, onde "pico no dia 190" engana
(a curva só se aproxima do platô); e, com várias espécies, um resumo por espécie, porque a soma repete o problema do A32.

## 6. Programas (documento 31)

- **Web sem os cabeçalhos:** no navegador que usei, o *service worker* não foi aceito, e o jogo mostrou a mensagem de erro prevista. Pode ser
  limitação desse navegador: não concluo que falhe no Chrome, onde a minha tentativa sem janela não foi conclusiva. Para a turma, é mais seguro hospedar
  num site que mande os cabeçalhos.
- **Windows:** continua sem teste. Não o distribuam como testado.
- Se o A33 for corrigido, os três programas precisam ser gerados de novo.

## 7. Não verificado

- Cores para daltônicos, tamanhos de letra, uso pelo teclado e leitor de tela, além dos testes da suíte. Não refiz as contas de ΔE.
- Se os programas em `build/` correspondem exatamente a este commit. Não os gerei de novo.
- Programa de Windows; Firefox; download do ZIP no navegador; tempo de avaliação de missões no navegador; desempenho.
- Exemplos em R e pandas do `LEIA-ME`: refiz as mesmas contas em Python puro, sem rodar os exemplos.
- **Em aberto de antes:** a causa da diferença em pessoas e cães na *Vila rural*, a barreira no território, o medo sem atraso, a leitura dos três artigos
  e o piloto com estudantes.

## 8. Reprodução

```bash
MODELO=sis REPS=20 SAIDA=/tmp/sis godot --headless --path . -s docs/revisao/harness_dados.gd
```

```bash
python3 -I docs/revisao/oraculo_dados.py /tmp/sis
```

O harness aceita também `POP`, `CENARIO` (como `abate`), `DIA` e `SEED`.
