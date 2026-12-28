# Resposta à análise geral (parecer 34)

**Data:** 2026-12-28. **Branch:** `ajustes-parecer-34`.
Os três achados foram reproduzidos e procedem. Os três estão corrigidos, o A37 só no texto.

## 1. Achados

| Achado | Situação |
|---|---|
| **A35:** `site` numérico desligava a validação | Corrigido. O mesmo defeito existia no campo `game`, em que um número também parava a função. Os dois casos estão em `test_bad_files_are_refused` |
| **A36:** tamanho conferido só depois de descomprimir | Corrigido. O tamanho declarado no índice é lido antes, e o arquivo é recusado com mensagem própria |
| **A37:** doença "do tipo raiva" com recuperados | Texto trocado por "com reservatório em cães", nos dois idiomas. O roteiro 14 do guia e os limites do `README` dizem que não há morte pela doença. O modelo com letalidade fica para decisão |

**A validação agora falha fechada.** As conferências devolvem `"ok"` quando aprovam. Uma função que para num erro de script devolve "", e isso
passou a ser recusa. Recolocamos o A35 de propósito, e o arquivo com `site: 0` foi recusado assim mesmo.

**Mutações.** Cada campo de três experimentos foi trocado por 11 valores de outros tipos ou extremos, incluindo os campos fora de `scenario`: 4741
mutações, 516 aceitas, nenhum erro de script. As aceitas não foram simuladas.

**ZIP de 300 MB de espaços:** recusado em menos de 1 ms, com pico de 64 MB. Sobre o índice que mente: alteramos o tamanho declarado de um arquivo
para 100 bytes, e o `ZIPReader` recusou abri-lo. Só testamos esse caso, e não tratamos o formato ZIP64. Arquivos ZIP acima de 100 MB são recusados.

## 2. Testes que dependiam do relógio

- **Cursor:** os testes que levam o cursor a um dia repetem o avanço até chegar lá, em vez de contar com 1,5 s.
- **Rₜ:** o limite passou a ser relativo à integração da EDO (hoje 0,30; limite 1,0), e não 150 ms.

Os dois arquivos passaram com 2 processos ocupados por núcleo. Os testes de `test_abm_performance.gd` continuam medindo tempo, porque essa é a função deles.

## 3. O que depende do autor

Não foi feito, porque muda o que é público ou o escopo do projeto:

- declarar o uso de IA no desenvolvimento e na revisão;
- renomear o ramo `fases-0-1` para `main`, preencher a descrição e os tópicos, trocar o e-mail dos commits;
- publicar a versão 1.0.1 (a 1.0.0 publicada ainda tem o A35, o A36 e o texto do A37);
- integração contínua, `CONTRIBUTING.md`, `CHANGELOG.md` e `CITATION.cff`;
- modelo com letalidade, SEIRS, SEIAR e as demais oportunidades das seções 4 e 5;
- piloto com estudantes, teste num Windows e revisor humano.

Rodamos `harness_modelos_extensao.gd` e obtivemos os mesmos R₀: 2,0, 3,0 e 2,4.

## 4. Testes

Suíte completa: 315 passaram, nenhum falhou. Depois dela só mudaram frases dos dois `README` e esta resposta.
