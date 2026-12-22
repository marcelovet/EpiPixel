# Fase 3b — Lugares, rotinas e animais (design)

**Situação: aprovado pelo usuário em 2026-12-22.** Implementação em duas entregas (seção 7);
decisões de detalhe da primeira em `docs/superpowers/plans/2026-12-22-fase-3b-1-lugares.md`. As
seções 3, 4 e 6 incorporam a consulta ao revisor independente (`docs/revisao/06-treplica.md`, §4 e §5).

## Intenção

Até aqui, os agentes andam num campo aberto. O estudante deve ver o que muda quando os
contatos têm **estrutura**: gente que dorme na mesma casa e trabalha no mesmo lugar, um
rebanho que anda junto num pasto, cães com território, animais confinados e fauna que só
circula à noite. As perguntas didáticas são três:

1. Com o mesmo número médio de contatos, por que a epidemia muda quando eles se repetem
   com as mesmas pessoas?
2. Quando duas espécies quase não se encontram, o que uma WAIFW significa?
3. Onde e a que horas ocorre a transmissão?

**Fora do escopo.** Ficam para a 3c: intervenções, adesão e fadiga, percepção de risco,
autoisolamento, aglomerações, viajantes e trânsito de animais. A arte definitiva é da Fase 4.

## 1. Lugares

`data/mapas/*.json`: uma lista de zonas retangulares em tiles, cada uma com tipo (`home`,
`work`, `school`, `market`, `pasture`, `pen`, `refuge`), capacidade e espécies que a
usam. A população aponta para um mapa. **Sem mapa, tudo continua como hoje**, com
resultados idênticos bit a bit.

Um mapa inválido (zona fora do mundo, sem capacidade, espécie sem lugar) dá erro legível,
como os modelos e as populações.

## 2. Comportamentos

São novas subclasses de `MovementBehavior`, atribuídas por espécie, com liga/desliga e
intensidade no painel:

| Comportamento | Para quem | Como funciona | Parâmetros |
|---|---|---|---|
| Rotina | humanos | casa → trabalho ou escola → (mercado) → casa; dentro da zona, passeio aleatório | horários, ruído do horário, probabilidade de desvio |
| Rebanho | bovinos, ovinos | *boids* (Reynolds, 1987): coesão, alinhamento e separação, dentro do pasto | três pesos, raio de percepção |
| Território | cães | passeio atraído pelo centro do território, com saídas exploratórias | raio da área de vida, taxa e duração das saídas |
| Noturno | fauna silvestre | no refúgio de dia, circula à noite | horários, alcance |
| Confinado | baias, galpões | passeio aleatório restrito à baia | velocidade |

**Hora do dia.** É a parte fracionária de t. Com Δt = 0,1 dia, o passo dura 2,4 h: basta
para "em casa", "no trabalho" e "à noite", mas não para um trajeto. O ruído individual do
horário faz a fração média do dia em cada lugar ficar certa, mesmo com passo grosso.
Deslocamentos entre zonas são rápidos (cabem em um passo). O Δt não muda.

## 3. Calibração com lugares (a decisão mais importante)

Hoje, b_gh = r_gh·C_h/c̄_gh: a taxa por contato é ajustada para que o ABM tenha, em média,
a força de infecção da EDO. Com lugares, isso traz dois problemas:

- **Espécies que quase não se encontram.** Se c̄_gh → 0, b_gh → ∞: a calibração "compensa" a
  separação e faz de um único encontro uma infecção quase certa. O efeito que o estudante
  deveria ver, a separação como proteção, some.
- **Contatos que variam com a hora.** c̄ precisa ser a média de dias inteiros, não de 30
  passos quaisquer.

### 3.1 Três modos

| Modo | b_gg (dentro da espécie) | b_gh (entre espécies) | Pergunta que responde |
|---|---|---|---|
| **Misto** (padrão com várias espécies) | contatos do mapa | campo aberto | O que a separação entre espécies evita, com a epidemia de cada uma no R₀ digitado? |
| **Mesmos contatos médios** (o atual; padrão com uma espécie) | contatos do mapa | contatos do mapa | O que muda só pela *estrutura* dos contatos? |
| **Mesma transmissão por contato** | campo aberto | campo aberto | O que muda quando os lugares *alteram a quantidade* de contatos? |

"Contatos do mapa": b = r·C/c̄(mapa). "Campo aberto": b = r·C/c̄(ref), com c̄(ref) calculado
pela fórmula do retângulo (EQUACOES §6.2) no mundo padrão de 32×18 tiles, e **não** no mapa em
uso. Assim, aumentar o mapa não muda a transmissão por contato.

### 3.2 O que a tela precisa dizer

1. **A EDO de comparação usa os β equivalentes**, β_gh·c̄_gh(mapa)/c̄_gh(ref), nos pares em
   modo de campo aberto. O mesmo vale para o R₀ do painel (recalculado pela matriz de próxima
   geração), o equilíbrio e a referência estocástica. Senão, o estudante atribui à estrutura uma
   diferença que vem só de outro β.
2. **O rótulo do parâmetro muda:** nos pares em campo aberto, o β digitado é "β se as espécies
   se misturassem livremente", e o β equivalente aparece ao lado.
3. **Dependência de escala declarada:** em campo aberto, a área das zonas, a capacidade e o raio
   mudam o R₀, mesmo num modelo por frequência.
4. **Contatos médios iguais não significam R₀ igual.** Quando uns têm mais contatos que outros,
   R₀ cresce por um fator de até 1 + CV² (CV: coeficiente de variação dos contatos por agente;
   Anderson & May, 1991; Keeling & Rohani, 2008, p. 66, citada pelo revisor). A repetição dos
   mesmos contatos atua no sentido contrário. O quadro "Por que diferem?" mostra as duas causas
   em linhas separadas, com o CV² medido em dias inteiros.
5. **O R₀ emergente não capta o efeito do CV²:** os casos iniciais são sorteados ao acaso, e o
   efeito aparece nas gerações seguintes. A ajuda diz isso.

### 3.3 Aviso de saturação

O aviso não usa um limite de c̄, e sim a probabilidade de infecção por **um** contato em meio
subpasso, P = 1 − exp(−b_gh·h/2). Aviso a partir de **P > 0,2**, em qualquer modo e também com uma
espécie. Com P = 0,2, o ABM já entrega 10% menos força de infecção do que a pedida; com P = 0,5, o
limite sugerido pelo revisor, entrega 28% menos.

### 3.4 Medida de c̄

Dias completos e mais amostras. O ruído atual, de 0,8% no passeio aleatório, precisa cair para
0,4%, e a tolerância dos testes fora da mistura homogênea é definida a partir do ruído medido.

## 4. Interface

- Seletor de mapa; zonas desenhadas sob os agentes, com cor e letra (não só cor).
- Relógio com a hora do dia e escurecimento à noite.
- Painel do ABM: comportamento e parâmetros por espécie.
- Quadro "Por que diferem?": linhas para contatos desiguais (aumentam o R₀), contatos repetidos
  (esgotam os vizinhos), separação entre espécies e confinamento.
- Painel do ABM: modo de calibração, com os três nomes da seção 3.1 e o que cada um mantém fixo.
- Indicador novo: fração das infecções por tipo de lugar. As infecções já guardam a posição.

## 5. Exemplos

1. **Vila:** uma espécie, com casas, trabalho, escola e mercado.
2. **Cães e humanos na vila:** territórios que cruzam as ruas.
3. **Fazenda:** bovinos em rebanho e tratadores com rotina.
4. **Granja confinada:** transmissão por densidade em baias.
5. **Fauna e rebanho:** transbordamento noturno para bovinos.

Cada um ganha um roteiro no guia. Os roteiros serão **executados na interface** antes da
entrega, o que não foi feito com os de número 14 a 21.

## 6. Critério de aceite (testes headless)

**Base**

1. Sem mapa: resultados idênticos aos atuais, bit a bit.
2. Uma só zona do tamanho do mundo padrão, com mistura homogênea: igual à referência
   estocástica, e os três modos dão o mesmo resultado.

**Transmissão**

3. Nos pares em "contatos do mapa", com casos iniciais ao acaso, a incidência em t = 0 é a da
   EDO, com qualquer mapa. Só em t = 0: depois, a correlação entre infectados e suscetíveis
   afasta as duas, e é esse o efeito a mostrar.
4. Nos pares em campo aberto, a incidência em t = 0 é Σ_h b_gh·c̄_gh(mapa)·I_h·S_g/N_h.
5. **Baias isoladas:** o número de infectados por baia segue a distribuição exata do SIR
   estocástico (qui-quadrado). O teste já existe para um grupo só (`test_abm_substeps.gd`);
   falta aplicá-lo a muitas baias no mesmo mapa.
6. **Matriz de contatos:** com duas zonas, horários conhecidos e mistura homogênea em cada uma,
   c̄_gh por hora do dia é a soma, sobre as zonas, de fração do tempo juntos × densidade × área do
   núcleo.
7. **Onde e quando:** no início da epidemia, com S quase constante, a fração das infecções por
   tipo de lugar é proporcional a pessoas × tempo × densidade. Com fauna noturna, infecções entre
   espécies só à noite.
8. Zonas sem interseção dentro do raio de contato: nenhuma infecção entre elas.
9. Metade do Δt muda menos de 1% a média dos picos **e** a fração das infecções por tipo de
   lugar, além do erro-padrão.

**Movimento e ocupação**

10. Rotina: a fração do tempo em cada lugar bate com os horários (erro < 2%); com ruído zero,
    todos trocam no mesmo passo.
11. Território: a distância ao centro segue a distribuição estacionária teórica do modelo de
    movimento escolhido.
12. Rebanho: a distância ao vizinho mais próximo é menor que a de pontos ao acaso, e ninguém sai
    do pasto.
13. Noturno: nenhum animal fora do refúgio de dia.
14. **Demografia:** com μ > 0, quem é reposto recebe casa, baia ou território, e a ocupação média
    por zona fica estável por 10 períodos médios de vida.

**Desempenho**

15. 2000 agentes com rotina e rebanho: passo < 10 ms, 60 fps na janela **com as réplicas
    rodando** e movimento que escala com as threads.

## 7. Riscos

- **Desempenho dos *boids*.** Precisam de vizinhos a cada passo, como a transmissão.
  Reaproveitar o hash espacial, com limite de vizinhos.
- **Fração de tempo com Δt = 2,4 h.** Se o critério 9 falhar, a saída é usar os subpassos do ABM,
  que já existem (EQUACOES §6.1), também quando há rotina.
- **Três modos podem confundir.** Só o padrão aparece à primeira vista; os outros ficam numa opção
  avançada, com o texto do que cada um mantém fixo.
- **Tamanho.** Implementar em duas entregas, cada uma com testes: (i) lugares, calibração,
  rotina e confinamento; (ii) rebanho, território e fauna noturna.

## Referências

- Anderson, R. M., & May, R. M. (1991). *Infectious Diseases of Humans: Dynamics and Control*.
  Oxford University Press.
- Keeling, M. J., & Rohani, P. (2008). *Modeling Infectious Diseases in Humans and Animals*.
  Princeton University Press.
- Reynolds, C. W. (1987). Flocks, herds and schools: A distributed behavioral model. *ACM
  SIGGRAPH Computer Graphics*, 21(4), 25–34. https://doi.org/10.1145/37402.37406
