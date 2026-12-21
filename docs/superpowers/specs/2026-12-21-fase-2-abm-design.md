# Fase 2 — ABM básico: design

Aprovado pelo usuário em 2026-12-21. Base: `instructions.md` §6.1, §6.2, §7, §12 (testes 6–8), §13 (Fase 2).

## Intenção

Colocar, ao lado da solução da EDO, uma simulação baseada em agentes (ABM) do mesmo
modelo compartimental, para o estudante ver quando e por que as duas concordam
(mistura homogênea, modo calibrado) e quando divergem (mobilidade baixa,
estocasticidade, extinção precoce). Clareza e corretude antes de efeitos visuais.

**Aceite:** testes 6–8 passando em headless; 2000 agentes a 60 fps na velocidade 1×.

**Valores confirmados:** erro relativo < 10% (teste 6); raio de contato r = 2 tiles.

## Abordagens consideradas

- **Agentes como `Node`**: simples, mas inviável para 2000 agentes (proibido pela §6.1).
- **Estrutura de arrays + hash espacial em GDScript (escolhida)**: medida descartável deu
  1,8 ms/passo com 1000 agentes e 5,8 ms/passo com 2000 (1/3 infecciosos), suficiente para
  1× = 50 passos/s a 60 fps.
- **GDExtension/C#**: só se a medição mostrar gargalo real (§10); não é o caso.

## Decisões

1. **Mapa** 32×18 tiles de 16 px (512×288, escala 1×), acima do gráfico na coluna central;
   bordas refletoras; tiles e marcadores gerados por código (`TODO` Fase 4).
2. **Movimento**: passeio aleatório correlacionado com velocidade v (tiles/dia) e ruído de
   direção; modo **mistura homogênea** = posição sorteada a cada passo (limite da EDO; usado
   nos testes 6 e 7).
3. **Transmissão**: para cada agente num compartimento com saídas por contato,
   λᵢ = Σ_t b_t · Σⱼ κⱼ · w(dᵢⱼ), P = 1 − e^(−λᵢΔt); w = degrau ou triangular (1 − d/r).
   - **Calibrado**: aquecimento sem transmissão mede c̄ = média de Σⱼ w(dᵢⱼ) por agente;
     b_t = r_t · C / c̄ (C = 1 frequência, N densidade). Vale para a vacina leaky.
   - **Livre**: o usuário dá p = probabilidade de transmissão por dia de contato com um
     infeccioso; β_c = −ln(1 − p); b_t = r_t(β = 1) · β_c. O jogo mostra β implícito = β_c·c̄/C,
     o R₀ implícito e o R₀ emergente (média de casos secundários dos casos iniciais).
4. **Saídas não-contato** (recuperação, perda de imunidade, vacinação, morte): relógio sorteado
   na entrada (exponencial ou Erlang k); vence o menor (riscos competitivos) — equivalente à
   cadeia linear da EDO. A infecção é atribuída a um infeccioso vizinho com probabilidade
   proporcional à sua contribuição (árvore de transmissão).
5. **Dinâmica vital**: morte recicla o agente como novo indivíduo (novo id) no compartimento de
   nascimento, em posição aleatória; N exato. ABM até 5000 agentes; acima, desligado com aviso.
6. **Tempo**: ABM ao vivo, passo fixo Δt desacoplado do quadro, posições interpoladas.
   Play/pausa/passo/velocidade/reiniciar (mesma seed)/nova seed. Mudar parâmetro reinicia EDO e
   ABM com a mesma seed. Sem arrastar a linha do tempo para trás no ABM. Acima do orçamento de
   tempo por quadro, a simulação atrasa e a interface mostra a velocidade efetiva.
7. **Gráficos**: EDO contínua; rodada visível do ABM em linha fina; média das réplicas tracejada
   com faixa pontual de 95% (percentis 2,5–97,5). Compartimentos e incidência; no Rₜ, o ABM usa
   o Rₜ de coorte da árvore de transmissão (definição diferente, sinalizada).
   Réplicas (padrão 20) em segundo plano, em paralelo (`WorkerThreadPool`), com progresso.
8. **"Por que diferem?"**: erro relativo do pico e causas prováveis para a configuração atual.
   Cada comportamento sem correspondência na EDO é registrado em `docs/EQUACOES.md`.
9. **Testes**: 6 (100 réplicas, calibrado, mistura homogênea, altura e tempo do pico da curva
   média de infecciosos a < 10% da EDO); 7 (I₀ = 1 e 2, extinção = infecção some antes de 5% de N,
   comparada a (1/R₀)^I₀ com 3 erros-padrão); 8 (mesma seed → séries idênticas; paralelo =
   sequencial). Desempenho: teste headless do tempo por passo com 2000 agentes e medição de FPS
   em janela real.

## Deixado ao implementador

Valores padrão de v (≈ 5 tiles/dia) e do ruído de direção; número de passos e de agentes focais
do aquecimento; formato exato do quadro "Por que diferem?"; ordem das linhas novas nos indicadores.
