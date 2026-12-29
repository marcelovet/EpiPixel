# Resposta ao parecer 37: modelo SIRD

**Data:** 2026-12-29. **Ramo:** `modelo-letalidade`. Os dois achados procedem e estão corrigidos. A conferência do A38 revelou uma falha na nossa
correção do A36, também corrigida.

## 1. Achados

| Achado | Reprodução | Correção |
|---|---|---|
| **A38** | 99 MB de zeros: 8,2 s até a recusa | Só os últimos 65 557 bytes e o índice são lidos. O mesmo arquivo é recusado em 5 ms, com pico de 65 MB (antes, 156) |
| **A39** | μ = 0,01: 3,95 vivos no dia 3000 | No SIRD, a ajuda dos nascimentos diz que eles não repõem quem morre da doença, que a população diminui e que não há equilíbrio. A ajuda do indicador diz o mesmo |

### A36, de novo: a conferência do tamanho podia ser contornada

O `ZIPReader` do Godot aceita índices que a nossa conferência não via. Montamos um ZIP de 292 kB com dois índices: o comum, que declara 100 bytes, e um
ZIP64, que declara 300 MB. A conferência lia o primeiro e aprovava; o leitor usava o segundo, com pico de **1557 MB**. O arquivo era recusado depois,
mas a memória já tinha sido reservada.

Agora só vale o índice comum que acaba exatamente no registro final. ZIP64 e índices deslocados são recusados antes de abrir o leitor (pico de 65 MB).
As exportações do jogo nunca usam essas formas. O teste `test_unusual_zip_indexes_are_refused` cobre sete arquivos; dois deles passavam no código
anterior. A versão 1.0.1, publicada, ainda tem o A38 e esta falha.

## 2. Respostas às sugestões

- **Tamanho final do SIRD (§6 do parecer):** feito. Com f = letalidade, z = 1 − (S₀/N)·(1 − f z)^(R₀/f) por frequência, e a forma clássica por
  densidade. Vale para qualquer k_I. O teste compara com a EDO em 12 combinações (erro < 10⁻⁵). No padrão, a tela mostra 87,4%.
- **Média da espécie:** a §6.7 diz agora que o fator também aumenta o peso dos contatos onde ninguém morreu, e traz as suas medidas com mapa e com
  passeio lento, atribuídas ao revisor. Não repetimos essas medidas.
- **Roteiro 49:** entraram os dois avisos. Repetimos as 42 réplicas em mistura homogênea: 76 ± 24 cães suscetíveis, e 8 rodadas se apagaram cedo.
- **Tutorial:** o último passo diz que com α = 0,1 morreriam 383. O número é conferido por teste.
- **Viajantes e rebanho:** as duas simplificações estão no `EQUACOES.md`.

## 3. Verificação

Suíte completa: 330 testes, nenhuma falha (3 novos). Os agentes, a EDO e a referência não mudaram; só o tamanho final teórico, a leitura do ZIP e os textos.

**Não verificado:** o tutorial na tela com mouse; o SIRD com nascimentos nos agentes.
