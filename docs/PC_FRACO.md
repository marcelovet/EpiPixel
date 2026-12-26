# O jogo num computador mais fraco (simulação)

`tools/pc_fraco.py` mede o jogo como se este computador fosse mais fraco. Só funciona no Linux e não pede senha de administrador.

```bash
tools/pc_fraco.py
```

```bash
tools/pc_fraco.py --perfil fraco -- build/linux/EpiPixel.x86_64
```

O primeiro mede todos os perfis, no programa de Linux e no Chrome (cerca de uma hora). O segundo abre o jogo no perfil fraco, para experimentar com o
mouse. A ajuda (`--help`) explica como a imitação funciona.

## Resultados (versão 1.0.0, 26/12/2026)

A velocidade de cada núcleo é relativa ao mais rápido desta máquina (Intel i9-12900K). Houve uma medição por perfil, e a velocidade obtida variou
de 48% a 55% no médio e de 23% a 31% no fraco. "Vila" é o mapa *Vila* com 2000 indivíduos, e "Laboratório", o campo aberto com 1000. Os fps são com
a rodada andando e as réplicas já prontas.

| | Este computador | Médio: 4 núcleos a 50% | Fraco: 2 núcleos a 25% | Fraco, sem placa de vídeo |
|---|---|---|---|---|
| **Linux:** Laboratório | 60 fps | 60 fps | 47 fps | 5 fps |
| Vila | 60 fps | 49 fps | 15 fps | 4 fps |
| Vila: tela parada ao mudar um parâmetro | 0,5 s | 2,7 s | 13 s | 12 s |
| Avaliar *Todos cansados* | 5 s | 43 s | 248 s | 212 s |
| **Chrome:** Laboratório | 60 fps | 59 fps | 20 fps | 1 fps |
| Vila | 52 fps | 18 fps | 11 fps | 1 fps |
| Vila: tela parada ao mudar um parâmetro | 2,2 s | 5,8 s | 13 s | 11 s |
| Avaliar *Todos cansados* | 33 s | 71 s | 198 s | 155 s |
| Memória no pico, Linux / Chrome | não medida | 106 / 647 MB | 105 / 735 MB | 285 / 781 MB |

## O que isso diz

- **Médio:** o jogo é fluido com até 1000 indivíduos. As esperas maiores ficam abaixo de um minuto no programa de Linux.
- **Fraco:** dá para usar o campo aberto com 1000 indivíduos no programa de Linux. A *Vila* com 2000, não.
- **Sem placa de vídeo:** não dá para usar. É o pior caso, porque o processador também faz o desenho.
- **Memória:** não é problema em nenhum perfil.
- **Em sala com computadores fracos:** prefira o programa ao navegador, e no máximo 1000 indivíduos.

## O ajuste que encurtou a espera

O Godot dá às contas de fundo 30% das threads. Com 4 núcleos, isso é **uma**. Desde esta medição, `project.godot` dá 75% em todos os sistemas (antes, só
no navegador). No programa de Linux:

| | Médio, antes | Médio, depois | Este computador, antes | Depois |
|---|---|---|---|---|
| Vila: tela parada ao mudar um parâmetro | 6,6 s | 2,7 s | 0,8 s | 0,5 s |
| Avaliar *Todos cansados* | 120 s | 43 s | 8,5 s | 4,8 s |
| 20 réplicas da Vila | 78 s | 27 s | 5,8 s | 4,8 s |
| fps na Vila, com réplicas rodando | 52 | 46 | 60 | 54 |

O preço é um pouco menos de fluidez na Vila enquanto as réplicas rodam. No perfil fraco não muda nada: com 2 núcleos, uma thread é o máximo nos dois
casos. Por isso as colunas "Fraco" da primeira tabela, medidas antes do ajuste, continuam valendo.

Em computadores com muitos núcleos, o ganho satura: neste, avaliar a missão levou 8,5 s com 7 threads, 5,0 s com 9 e 4,8 s com 18. As threads
disputam recursos do interpretador, mas o excesso não piora o tempo total.

## Limites

- Não imita cache, memória e disco mais lentos, nem o aquecimento de um notebook. Um computador real pode ser pior.
- Não imita uma placa de vídeo integrada, que fica entre os dois extremos medidos.
- Os núcleos lentos param por alguns milésimos de segundo enquanto o ocupante roda, o que piora um pouco os engasgos.
- A avaliação foi medida sem a tela da missão aberta. Windows e Firefox não foram medidos.
