# Resposta ao parecer sobre as missões

**Parecer avaliado:** [27-parecer-missoes.md](27-parecer-missoes.md). **Branch:** `ajustes-parecer-27`. **Data:** 2026-12-25.

## 1. Achados

| Achado | O que reproduzimos | O que mudou |
|---|---|---|
| A31 | Com sucesso real de 93,9% e 92,9%, a terceira estrela a 95% sairia em 42% e 28% dos sorteios; a 90%, em 96% e 90% | Corte da terceira estrela em **90%**. As seeds não mudaram |
| A32 | "62 para 0, e os casos, de 193 para 4", com 0,1 pessoa | Com meta de pessoas infectadas, a frase fala só delas: "iriam de 4 para 0,1", e diz que é uma média, que quase nunca dá zero. A legenda das curvas da EDO diz "(total)", porque soma as espécies |

Com o A32 vimos outra diferença nossa: nas missões que começam com infectados, os casos da EDO não contavam os iniciais, e a contagem do mapa ao
lado, sim. Agora as duas contam.

## 2. Textos

- **Escola aberta:** "Fechar no primeiro dia, aqui, só adia", e "com uma vacina a caminho, adiar pode ser o objetivo".
- **O surto não chega à vila:** a vacina sozinha "falha em cerca de 1 de cada 8 epidemias"; na barreira, um infectado "pode bastar".
- **Doses contadas:** entrou a frase sobre o ritmo. Nas suas epidemias, com 100 réplicas, achamos 58% para 300 doses a 10 por dia, contra 97% para 200 a 40.
- **Gatilho:** `EQUACOES.md` §10.10 declara que a regra só enxerga casos, com o seu exemplo dos dez dias.
- **Seeds fixas:** o guia avisa que se pode ajustar demais um plano às mesmas 100 epidemias.

## 3. Não feito

- **"Conferir em outras 100":** concordamos que ensina bem, mas é função nova. Levamos a decisão ao responsável pelo projeto.
- Continuam em aberto os itens da sua seção 6. O fps durante uma missão também não foi medido.

## 4. Testes

Suíte completa: 279 aprovados, 0 reprovados (1 novo). Depois dela só encurtamos um rótulo da legenda, e os testes da tela das missões passaram de novo.
