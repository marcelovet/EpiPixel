# Parecer do revisor: resposta sobre o SIRD (documento 38)

**Data:** 2026-12-29. **Versão avaliada:** `5202584`. A 1.1.0 (`f7914c9`) foi publicada durante a revisão e só difere no número da versão.
Rótulos: `[EXECUTADO]`, `[INSPECIONADO]`, `[DERIVADO]`, `[NÃO VERIFICADO]`.

## 1. Resultado

A38 e A39 estão resolvidos, e as sugestões do parecer 37 foram atendidas. O tamanho final do SIRD está correto. Há um achado novo, de gravidade
baixa (A40): ainda existe um jeito de contornar a conferência do ZIP. Do ponto de vista epidemiológico, nada depõe contra a versão 1.1.0. Ela foi publicada com o A40.

## 2. Conferência

- **A38** `[EXECUTADO]`: 99 MB de zeros são recusados em 24 ms, com pico de 67 MB (antes, 7,7 s e 157 MB).
- **A39** `[INSPECIONADO]`: a ajuda dos nascimentos e a do equilíbrio explicam por que ele não existe no SIRD, nos dois idiomas.
- **ZIP64 e índice deslocado** `[INSPECIONADO]`: a equipe tem razão, a correção anterior podia ser contornada, e eu não tinha visto. Os testes novos cobrem
  esses casos.
- **Textos** `[INSPECIONADO]`: o tutorial cita os 383 mortos; o roteiro 49 e a §6.7 trazem os avisos sugeridos.

### Tamanho final do SIRD

De d ln S = (β/α) d ln N, N∞/N₀ = 1 − f z e β/α = R₀/f sai z = 1 − (S₀/N₀)(1 − f z)^(R₀/f), para qualquer k_I `[DERIVADO]`. Comparei a
equação com uma EDO minha, fora do jogo, em cinco combinações com k_I de 1 a 5, por frequência e por densidade: iguais nas 5 casas decimais `[EXECUTADO]`.
No padrão, 0,87395, que é o que a tela mostra (87,4%).

### SIRD com nascimentos nos agentes

Nem a equipe nem eu tínhamos verificado. Com μ = 0,01 e I₀ = 50, no dia 200 `[EXECUTADO]`:

| | Agentes (60 réplicas) | Meu Gillespie (4000) | EDO |
|---|---|---|---|
| Mortos | 349,9 ± 5,8 | 358,8 ± 0,8 | 412,0 |
| Infecciosos | 8,5 ± 1,8 | 9,1 ± 0,2 | 33,7 |
| Casos | 1083 ± 19 | 1108 ± 3 | 1302 |
| Rodadas já sem infecção | 63% | 64% | não se aplica |

Os agentes estão corretos: a distância até a EDO vem do acaso. Depois da primeira onda restam poucos infecciosos, e em quase dois terços das rodadas a doença
se apaga. É um bom exemplo de aula: a EDO prevê uma segunda onda que a maioria das populações de 1000 não chega a ter.

## 3. Achado novo

### A40 — Baixa. Um nome com byte zero contorna a conferência do tamanho do ZIP

O jogo compara o nome inteiro de cada entrada. O leitor do Godot parece parar no primeiro byte zero, como é comum em C (explicação inferida do resultado; não
li o código dele). Montei um ZIP com duas entradas `[EXECUTADO]`:

1. `metadados.json\0x`, com 300 MB de espaços;
2. `metadados.json`, com `{}`.

A conferência aprova a segunda, e o leitor entrega a primeira: **4,3 s e pico de 1558 MB**. Depois o arquivo é recusado. Exige um arquivo feito de propósito, e o dano
se limita à memória.

**Recomendação:** recusar o ZIP se algum nome do índice tiver byte zero, e incluir o caso em `test_unusual_zip_indexes_are_refused`. Uma defesa mais geral é
abrir o leitor só quando *todas* as entradas tiverem tamanhos declarados plausíveis para uma exportação.

Outras formas que tentei e que **não** passam `[EXECUTADO]`: entradas repetidas, nas duas ordens; nome em maiúsculas; tamanho falso só no índice ou também no
cabeçalho local. O pico ficou em 67 MB em todas.

## 4. Testes e limites

Suíte completa: **330 testes passaram, nenhum falhou**, em 45 arquivos, cada um no seu processo `[EXECUTADO]`.

**Não verifiquei:**
- o tutorial e o × do mapa na tela, com mouse;
- os programas da versão 1.1.0 em `build/` (o programa gerado não aceitou rodar o meu script de conferência);
- o SIRD com viajantes, declarado como simplificação.

O A40 pode esperar a próxima versão: não justifica, sozinho, publicar outra (opinião).

## 5. Como repetir

```
N=15 SEED=0 godot --headless --path . -s docs/revisao/harness_sird_nascimentos.gd
CASO=zip ARQ=arquivo.zip godot --headless --path . -s docs/revisao/harness_letalidade.gd
python3 docs/revisao/oraculo_sird_nascimentos.py arquivos/   # Gillespie, tamanho final e ZIP do A40
```
