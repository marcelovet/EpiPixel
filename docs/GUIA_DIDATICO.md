# Guia didático

Roteiros de uso em aula, objetivos de aprendizagem e experimentos guiados.

- TODO (Fase 4): tutoriais SIR → SIS → SIRS → SEIR → SIRV, com experimento
  guiado e quiz por modelo.

## Experimentos sugeridos com o MVP determinístico (Fase 1)

1. **SIR — o papel de γ.** Com β = 0,3, dobre γ de 0,1 para 0,2. O que acontece
   com R₀, com o pico e com o tamanho final? Por que o pico fica mais tardio e menor?
2. **SIR — limiar.** Reduza β até R₀ < 1. O tamanho final teórico vai a zero, e a
   curva de infecciosos só decai.
3. **SIS — equilíbrio endêmico.** Compare I* = N(1 − 1/R₀) com a curva.
4. **SIRS — ondas amortecidas.** Aumente ω e observe oscilações em torno do equilíbrio.
5. **SEIR — latência.** Varie σ mantendo β e γ. R₀ não muda (sem dinâmica vital),
   mas a epidemia fica mais lenta.
6. **SIRV — cobertura crítica.** Ajuste p₀ acima e abaixo de (1 − 1/R₀)/ε e veja R_v
   cruzar 1.
7. **Erlang.** Mude k do período infeccioso de 1 para 5: a média continua 1/γ, mas o
   pico fica mais alto e mais cedo.


## Experimentos sugeridos com agentes (Fase 2)

8. **Quando o ABM reproduz a EDO.** Com o SIR padrão, escolha *Mistura homogênea*
   e modo calibrado. A média das réplicas (tracejada) fica próxima da EDO. Por que
   o pico da curva média é um pouco menor que a média dos picos?
9. **Mobilidade e agrupamento.** Volte ao passeio aleatório e reduza a velocidade
   v de 5 para 1 e depois para 0. Observe no mapa as "ondas" locais de infecção, o
   R₀ emergente e o pico em relação à EDO. O que o quadro "Por que diferem?" aponta?
10. **Extinção precoce.** Use I₀ = 1, β = 0,2, γ = 0,1 (R₀ = 2) e 100 réplicas.
    Compare a fração de extinções observada com (1/R₀)^I₀ = 50%. Repita com I₀ = 2.
11. **Modo livre.** Mude para *Livre* e aumente o raio de contato r: c̄ cresce, o
    β equivalente cresce e o R₀ emergente também. A EDO "não sabe" quantos contatos
    cada agente tem: no modo calibrado, essa informação está embutida em β.
12. **Seed.** Reinicie com a mesma seed (a rodada se repete exatamente) e depois
    sorteie uma nova seed. O que muda e o que se mantém?
13. **Densidade × frequência.** Com transmissão por densidade, dobre N: o R₀ da EDO
    dobra e o ABM acompanha, porque o mapa fica mais cheio.
