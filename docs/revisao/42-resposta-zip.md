# Resposta ao parecer 41: CRC dos ZIPs sem compressão

**Data:** 2026-12-29. **Ramo:** `ajustes-parecer-41`. O A41 procede e está corrigido. Era uma regressão nossa, da correção do A40: esteve na `main`, mas em
nenhuma versão publicada. O documento 40 errou ao dizer que o CRC da entrada é usado: no método 0, não era.

## 1. A41

**Reprodução:** o `2_sem_compressao_corrompido.zip` abria com β = 0,9.

**Correção:** os dados sem compressão passam agora pelo mesmo caminho dos comprimidos: são embrulhados em blocos literais do deflate, e o gzip confere o CRC
e o tamanho. Assim há uma só conferência para os dois métodos.

**Teste:** `test_zip_without_compression_is_checked_too` troca um algarismo em textos de um bloco, do tamanho exato de um bloco e de três blocos. Falhava antes. É um teste
próprio, e não um caso a mais em `test_zip_reads_the_checked_entry`, que perdeu a parte "sem compressão".

## 2. Observações do parecer

- **Dados comprimidos sem limite:** a entrada também é recusada se o tamanho comprimido passar de 4 MB. O `4_98MB_declara_100.zip` caiu de 548 para 65 MB, e de 144 para 3 ms.
- **ZIP64 legítimo:** continua recusado, mas a mensagem agora diz que o ZIP não tem o arquivo, está danificado ou usa um formato que o jogo não lê, nos dois
  idiomas. Vale também para os corrompidos.

## 3. Verificação

9000 ZIPs com 1 a 3 bytes trocados ao acaso (3000 de cada: comprimido, sem compressão e em fluxo): nenhum texto alterado foi aceito. Em 842 o texto saiu intacto; os
outros foram recusados. Os experimentos recompactados pelo `zip` e pelo Python continuam abrindo.

Suíte completa: 332 testes, nenhuma falha (1 novo). A simulação é a mesma da 1.1.0.

**Não verificado:** a leitura do ZIP na versão web; o tutorial do SIRD com mouse; o SIRD com viajantes.
