# Fase 3c, 1ª entrega, para revisão — EpiPixel 0.1.0

**Branch:** `fase-3c-medidas`. **Data:** 2026-12-23. Equações: EQUACOES §10.

## Verificação [EXECUTADO]

- Sem medidas, 24 configurações idênticas, bit a bit, às anteriores. Com medidas, as réplicas pareadas são
  idênticas até a primeira.
- Referência estocástica contra a EDO com três medidas e N = 5000, 400 rodadas: diferença < 0,6% em cinco dias.
- ABM contra a referência, média dos picos: máscara 229,3 contra 226,6 (EP 3,2); isolamento 252,4 contra 249,1
  (2,5); vacinação 185,5 contra 182,6 (2,5). As três ficam acima, cerca de 1 EP cada, e usam a mesma seed. Não
  descartamos um viés pequeno: a medida só entra na pressão medida no subpasso seguinte (até 0,1 dia de atraso).
- Isolamento perfeito: nenhuma infecção depois. Lugar fechado: nenhuma infecção nele. Doses = estoque.

## Pontos que pedem a sua opinião

1. **Abate na EDO.** Retirar δ·(m − 1)·X·I/N de cada estado é uma aproximação sem referência. É melhor mostrá-la
   com aviso, como está, ou não mostrar EDO nesse caso?
2. **Doses só para suscetíveis.** Na prática, vacina-se também quem já foi infectado. Aqui o programa é mais
   eficiente do que seria.
3. **Máscara com adesão parcial.** O fator (1 − e·a)² ignora que quem não adere se esgota antes.
4. **Pressão dividida pelo N inicial** depois do abate.

## Limitações

- Com medidas, 2000 agentes e réplicas rodando: 57 quadros por segundo, e não 60. Sem réplicas, 60.
- Não há arraste das medidas no gráfico, previsto no design; ajustam-se os dias no painel.
- Vacinação por tipo de lugar não foi implementada, só por espécie.
- O critério 8 do design em diante pertence à 2ª entrega.
