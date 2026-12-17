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
