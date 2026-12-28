# Modelo com morte pela doença (SIRD): design

**Origem:** parecer 34, A37 e seção 4. **Aprovado em 28/12/2026** (item 3 da lista de recomendações, para a versão 1.1).

## Para quê
Ensinar letalidade × mortalidade, e por que uma doença que mata depressa transmite menos. Dar um modelo honesto a doenças como a raiva.

## Decisões
| Decisão | Escolha | Alternativa recusada |
|---|---|---|
| Parâmetro | Taxa α de morte pela doença, com R₀ = β/(γ + α) e letalidade α/(γ + α) | Probabilidade de morrer: R₀ não dependeria dela, e a lição se perderia |
| Mortos | Compartimento D, fora da população viva (`"alive": false`) | Repor por nascimento: esconderia as mortes |
| Força de infecção | Por frequência, divide pelos vivos, na EDO, nos agentes e na referência | Pela população inicial, como o motor dos agentes fazia |
| No mapa | Marcador × parado onde morreu | Sumir, como os abatidos |
| Populações com cães | Sem mudança; o roteiro do guia escolhe α | Criar uma população "raiva" |

## O que muda no motor
O parecer mediu que o SIRD roda só com dados. Roda, mas nos agentes os mortos andam, contam na densidade e aparecem como recuperados.
A correção só age em modelos com compartimento sem vivos: os outros dão resultados idênticos.

## Fora do escopo
SEIRS, SEIAR, missão com letalidade, letalidade que depende da idade ou da lotação do hospital.

## Pronto quando
A EDO bate com a solução exata; agentes e referência batem com a EDO; tutorial, comparador, exportação e guia nas duas línguas (guia só em
português); suíte completa sem falhas.
