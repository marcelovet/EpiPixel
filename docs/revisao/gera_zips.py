"""ZIPs do parecer 41. Uso: python3 -I gera_zips.py metadados.json pasta_de_saida
O primeiro argumento é um metadados.json exportado pelo jogo, com beta = 0.xxx."""
import os, re, struct, sys, zipfile

NAME = "metadados.json"
text = open(sys.argv[1], "rb").read()
out = sys.argv[2]


def make(name, data, method):
    path = os.path.join(out, name)
    with zipfile.ZipFile(path, "w", method) as z:
        z.writestr(NAME, data)
    return path, bytearray(open(path, "rb").read())


# A41: um algarismo trocado, sem corrigir o CRC.
make("1_sem_compressao_original.zip", text, zipfile.ZIP_STORED)
path, d = make("2_sem_compressao_corrompido.zip", text, zipfile.ZIP_STORED)
d[re.search(rb'"beta"\s*:\s*0\.', d).end()] = ord("9")
open(path, "wb").write(d)
path, d = make("3_comprimido_corrompido.zip", text, zipfile.ZIP_DEFLATED)
d[len(d) // 3] ^= 1
open(path, "wb").write(d)
# 98 MB comprimidos que declaram 100 bytes.
path, d = make("4_98MB_declara_100.zip", os.urandom(98_000_000), zipfile.ZIP_DEFLATED)
struct.pack_into("<I", d, d.rfind(b"PK\1\2") + 24, 100)
open(path, "wb").write(d)
