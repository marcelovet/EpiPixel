# Fase 3b para revisão — EpiPixel 0.1.0

**Continua:** [07-resposta.md](07-resposta.md). **Branch:** `fase-3b-animais`. **Data:** 2026-12-23.
Descrição e equações: EQUACOES §9. Design: `docs/superpowers/specs/2026-12-22-fase-3b-lugares-design.md`.

## 1. O que foi feito

Mapas com lugares, rotina diária, confinamento, rebanho, território e fauna noturna; três regras de
calibração; infecções por lugar; CV² dos contatos; aviso de saturação em 0,2. Sem mapa, 24
configurações dão resultados idênticos, bit a bit, aos da versão que você revisou [EXECUTADO].

**A calibração é mais simples do que o design previa.** Como β·C/c̄(ref) = β_eq·C/c̄(mapa), basta
compilar o modelo com β_eq = β·c̄(mapa)/c̄(ref). EDO, R₀, equilíbrio, casos esperados e referência usam
esse modelo sem código próprio.

## 2. Seus critérios de aceite

| Critério da tréplica (§5) | Resultado [EXECUTADO] |
|---|---|
| 1. Tamanho final exato em baias | 819 baias de 5, R₀ = 3: χ² = 0,9 (crítico 18,5) |
| 2. β equivalente prediz a incidência inicial | 1º dia na vila: 8,3 ± 0,2 (EDO 8,10) e 2,25 ± 0,11 (EDO 2,12). Misto, fauna e bovinos: 2,38 ± 0,09 (2,49) e 2,04 ± 0,09 (2,24) |
| 3. Contatos previstos pelos horários | Erro < 1% |
| 4. Onde e quando | Em casa 0,752 (esperado 0,746); nenhum transbordamento de dia |
| 5. Ocupação estável com demografia | Idêntica após 10 vidas médias |
| 6. Metade do Δt | Picos 177,4 e 177,9 (EP 1,7); em casa 0,209 e 0,207 (EP 0,002) |

Os dois valores do modo misto estão abaixo do esperado, um deles a 2,2 EP. O c̄ desse par é medido com
ruído de 7%, que entra no valor esperado, então não vemos evidência de viés; mas o teste tem pouco
poder nesse par.

## 3. Escolhas que pedem a sua opinião

1. **Limite da coesão.** Os *boids* clássicos se fundiam sem parar, e c̄ não estabilizava. A coesão cessa
   com 14 vizinhos. É uma escolha nossa, sem referência.
2. **c̄(ref) usa o raio padrão (r = 2)**, e não o do mapa. Assim, aumentar o raio aumenta a transmissão nos
   pares em campo aberto. A alternativa, usar o raio do mapa, compensaria a mudança.
3. **Rotina com passo de 2,4 h.** Com ruído de horário ≥ 1 h, o erro na fração de tempo fica < 2%. Com ruído
   zero, vale a fração da grade (0,40 em vez de 0,375).
4. **Paredes não bloqueiam contato.** Só a distância conta. Casas e baias se isolam pelo espaçamento.
5. **Reposição por morte** mantém a mesma casa: a ocupação é exata por construção, e o seu critério 5 não a
   põe à prova.

## 4. Limitações

- Ruído de c̄: 0,1 a 0,9% em geral, 7% no par fauna–bovinos. No ABM ele não entra nos pares em campo aberto.
- A meta de ruído do design (0,4%) não é cumprida com rebanho (0,8%).
- A calibração num mapa trava a interface por 0,2 a 0,7 s a cada mudança de N, raio ou comportamento.
- CV²: a página 66 de Keeling & Rohani continua conferida só por você. O fator é exibido como limite.
- Defeito antigo nosso, corrigido: com k > 1, a explicação do período Erlang não aparecia nas equações.

## 5. Roteiros do guia

Executados na interface, por script, na janela real: 14 a 28 [EXECUTADO]. Todos dão o efeito descrito. Os
de 1 a 13 não foram repetidos nesta entrega.

## 6. Como reproduzir

```bash
tests/run.sh abm_places        # confinamento, rotina, baias
tests/run.sh contact_basis     # regras de calibração
tests/run.sh infection_places  # lugares e passo de tempo
tests/run.sh abm_animals       # rebanho, território, fauna
```
