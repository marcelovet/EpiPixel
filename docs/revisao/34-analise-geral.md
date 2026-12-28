# Análise geral do projeto

**Objeto:** EpiPixel 1.0.0, commit `db01cf0`, e a versão publicada no GitHub (`v1.0.0`, de `c126600`). **Data:** 2026-12-28.
**Escopo:** o projeto inteiro, e não só uma entrega: ciência, código, segurança, distribuição, ensino e continuidade.
Rótulos: `[EXECUTADO]`, `[INSPECIONADO]`, `[DERIVADO]`, `[NÃO VERIFICADO]`. "Opinião" marca juízo, não medida.

## 1. Conclusão

O núcleo científico é sólido, e o A33 e o A34 estão resolvidos também no programa publicado. Os maiores riscos hoje não estão nas equações:

1. **ninguém de fora validou o jogo**: nem estudantes, nem um epidemiologista humano. O revisor destes pareceres é uma IA, e isso não está escrito;
2. **falta a morte pela doença**, o que torna enganoso o exemplo "do tipo raiva" (A37);
3. **um arquivo adulterado escapa da validação** (A35) ou esgota a memória (A36). O dano possível é pequeno.

A maior oportunidade é barata: o motor já roda SIRD, SEIRS e SEIAR só com dados (seção 4).

## 2. O que foi conferido

| Verificação | Resultado |
|---|---|
| Suíte completa, 44 arquivos em paralelo | 312 passaram, **2 falharam** com a máquina sobrecarregada por outros testes meus. Isolados, os dois passam (seção 3.2) `[EXECUTADO]` |
| A33 nos programas de Linux e navegador em `build/` | R₀ emergente do SIS 2,34, e coluna `rt_cohort` `[EXECUTADO]`. Os ZIP publicados têm o mesmo tamanho em bytes; não comparei o conteúdo |
| 3816 mutações de arquivos de experimento (campos trocados, apagados ou extremos) | Um só defeito, no campo `site` (A35). Das mutações aceitas, 140 foram também simuladas, sem outro erro `[EXECUTADO]` |
| Traduções | 829 chaves nos dois idiomas, com os mesmos marcadores `[EXECUTADO]` |
| Rede, telemetria, senhas no código | Nada encontrado `[INSPECIONADO]` |
| Motor com SIRD, SEIRS e SEIAR | R₀ pela NGM de 2,0, 3,0 e 2,4, iguais ao esperado; EDO e ABM rodam `[EXECUTADO]` |

## 3. Vulnerabilidades

### 3.1 Achados novos

**A35 (baixa). Um tipo errado em `site` desliga a validação das medidas.** Em `core/data_io/experiment_file.gd:174`, `a.get("site") == ""` dá erro
de script quando `site` não é texto. A função para e devolve "", que quer dizer "sem problema". As faixas daquela medida e das seguintes não são
conferidas. Com `site: 0`, uma eficácia de 50 é aceita; com `site: ""`, é recusada `[EXECUTADO]`. Não há execução de código: o efeito são resultados
absurdos num arquivo que alguém passou adiante. *Correção:* exigir texto antes de comparar, e incluir o caso em `test_bad_files_are_refused`.
Vale também fazer a validação falhar fechada, devolvendo erro por padrão.

**A36 (baixa). O limite de tamanho só é conferido depois de descomprimir.** Um ZIP de 292 kB com 300 MB de espaços levou a memória a 1,56 GB e parou o
jogo por 3,8 s antes de ser recusado `[EXECUTADO]`. Um arquivo maior pode derrubar a aba do navegador ou um computador fraco. *Correção:* recusar pelo
tamanho declarado no índice do ZIP antes de ler. O `ZIPReader` talvez não o informe `[NÃO VERIFICADO]`; o índice pode ser lido à parte. O tamanho
declarado também pode mentir, então isso reduz o risco, mas não o elimina.

**A37 (média). A doença "do tipo raiva" tem recuperados.** *Cães e humanos* e *Cães da vila* são descritas assim, mas nenhum modelo do jogo tem
morte pela doença: os cães infectados vão para R, "recuperados". A raiva clínica é quase sempre fatal, e o público é de medicina veterinária.
Além do rótulo, a dinâmica muda: mortos saem da população, e a densidade de cães cai. *Correção imediata:* trocar "do tipo raiva" por
"doença com reservatório em cães". *Correção de fundo:* um modelo com letalidade (seção 4).

### 3.2 Riscos de processo e de confiança

| Risco | Evidência | Recomendação |
|---|---|---|
| **A revisão "independente" é de uma IA, sem aviso.** Quem lê o `README` pode entender revisão por pares humana | Nenhum documento fora de `CREDITS.md` (só a arte) cita IA `[INSPECIONADO]` | Declarar no `README` e em `revisao/` como o jogo foi feito e revisado. É também uma exigência comum em revistas (referência a confirmar) |
| **Pontos cegos da revisão.** O A33 passou da Fase 2 à Fase 5 por mim e pela equipe | Parecer 32 | Um epidemiologista humano rever `EQUACOES.md` e dois ou três roteiros |
| **Sem validação com estudantes.** A eficácia didática é hipótese | `README`, "Limites" | Piloto (seção 5) |
| **Testes que dependem do relógio.** `test_options_toggle` exige chegar ao dia 50 em 1,5 s reais, e `test_rt_fast_and_accurate_when_small`, 150 ms | Os dois falharam sob carga | Separar desempenho de correção. Uma falha falsa ensina a ignorar a suíte |
| **Sem integração contínua.** Só a disciplina garante que a suíte rodou | Não há `.github/` | GitHub Actions com os testes rápidos a cada envio e a suíte completa antes de cada versão |
| **Ramo padrão chamado `fases-0-1`**, sem descrição, tópicos nem site | GitHub `[EXECUTADO]` | Renomear para `main`; preencher descrição e tópicos |
| **E-mail institucional público** nos 116 commits | `git log` | Se não for intencional, usar daqui em diante o e-mail *noreply* do GitHub. Reescrever o histórico não compensa (opinião) |
| **Um só mantenedor** | Um autor no histórico | `CONTRIBUTING.md` e `CHANGELOG.md` curtos |

### 3.3 Riscos de uso em aula

- **Windows sem programa testado.** É a plataforma mais provável nos laboratórios das faculdades (opinião), e a única sem versão publicada.
- **Navegador exige hospedagem própria.** Sem um endereço pronto, o professor precisa montar um site. É o maior obstáculo à adoção (opinião).
- **Computador fraco:** a tela para 13 s ao mudar um parâmetro na *Vila*, segundo `PC_FRACO.md`. Não repeti a medida.
- **Guia só em português**, embora o jogo esteja em inglês.

## 4. Oportunidades científicas

**O motor está à frente do que o jogo oferece.** Montei três modelos previstos em `instructions.md` §4 sem tocar no código
(`harness_modelos_extensao.gd`). Na interface ainda faltam textos, traduções, tutoriais e testes.

| Oportunidade | Por que importa | Esforço (opinião) |
|---|---|---|
| **SIRD ou SEID (letalidade)** | Resolve o A37 e permite ensinar letalidade × mortalidade e por que matar o hospedeiro pode reduzir R₀ | Baixo |
| **SEIRS** | Endemia com latência | Baixo |
| **SEIAR (assintomáticos)** | Mostra por que isolar só os doentes falha | Baixo a médio |
| **Casos notificados × reais** | O jogador vê todos os infecciosos. Subnotificação e atraso mudariam as missões e aproximariam o jogo da vigilância real | Médio |
| **Testes diagnósticos** (sensibilidade e especificidade) | Prevalência aparente × real, valor preditivo, testar e abater. "Testagem" está em `instructions.md` §6.4 e não foi feita. É a lacuna mais relevante para a veterinária (opinião) | Médio |
| **Ajuste a dados** | Hoje os dados só saem do jogo. Estimar β e γ de uma curva com ruído fecharia o ciclo | Médio |
| **Análise de sensibilidade** | O Comparador muda um fator de cada vez. Um mapa R₀ × cobertura mostraria limiares e incerteza | Médio |
| **Rastreamento de contatos** | A cadeia de transmissão já é registrada; falta usá-la como medida | Médio |
| **Transmissão ambiental e vetores** | Leptospirose, dengue, leishmaniose. Exigem estruturas novas | Alto |

Limite do teste: três seeds por modelo, só em mistura homogênea. Mostra que rodam, não que estejam validados no mapa.

## 5. Oportunidades de ensino e alcance

1. **Piloto com 10 a 20 estudantes:** pré e pós-teste curto, tempo por tutorial e onde travam. É o passo de maior valor: pode mudar todas as outras
   prioridades. Confirme antes se precisa de comitê de ética.
2. **Versão no navegador com endereço fixo**, num serviço que permita enviar os cabeçalhos COOP e COEP.
3. **Cenário por link ou código curto,** para o professor distribuir a mesma situação à turma. O formato em JSON já existe.
4. **Relatório do estudante:** previsões, decisões e respostas do quiz num arquivo. Hoje o progresso guarda só tutoriais concluídos e estrelas.
5. **"Conferir em outras 100 epidemias"** nas missões: mostra o ajuste excessivo às mesmas seeds. Já sugerido no parecer 27 e ainda sem decisão.
6. **Guia em inglês** e revisão por falante nativo, se o público internacional for objetivo.
7. **Citação:** `CITATION.cff` e DOI (Zenodo). Depois do piloto, um artigo sobre o jogo.

## 6. Melhorias de código

- **`scenes/main.gd` tem 1117 linhas**, com uma função de 215 só para montar a interface. Dividir por painel quando for mexer nela, não antes.
- **O gráfico (`_draw`, 155 linhas) e `Summary.compute` (93)** são os próximos candidatos.
- **Calibração fora do quadro da tela:** a espera de 13 s no computador fraco pede cálculo em segundo plano com aviso de progresso. Confirmar com o
  perfilador que a calibração é a causa `[NÃO VERIFICADO]`.
- **Somas de verificação** (SHA-256) dos ZIP nas notas da versão.

## 7. Ordem sugerida

| Quando | O quê |
|---|---|
| **Agora, versão 1.0.1** | A35, texto do A37, A36, aviso sobre o uso de IA, ramo `main` |
| **Antes da primeira turma** | Teste num Windows real, endereço no navegador, piloto, revisor humano |
| **Versão 1.1** | Modelo com letalidade, SEIRS, integração contínua, testes sem relógio |
| **Versão 1.2** | Casos notificados e testes diagnósticos, com uma missão que dependa deles |
| **Depois, conforme o piloto** | Ajuste a dados, sensibilidade, link de cenário, vetores e ambiente |

Se só uma coisa for feita, que seja o piloto.

## 8. Não verificado

- Windows, Firefox, leitor de tela, aparência e uso com mouse nesta versão.
- Desempenho: usei os números de `PC_FRACO.md`.
- Varredura de segurança do Godot e das bibliotecas que ele embute.
- Pendências anteriores: diferença em pessoas e cães na *Vila rural*, barreira no território, medo sem atraso e leitura dos três artigos.

## 9. Reprodução

```bash
godot --headless --path . -s docs/revisao/harness_arquivo_adulterado.gd
```

```bash
godot --headless --path . -s docs/revisao/harness_modelos_extensao.gd
```
