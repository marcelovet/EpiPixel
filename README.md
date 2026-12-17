# EpiPixel

Simulador didático, em pixel art, de modelos compartimentais de doenças
infecciosas (SIR e variações), feito em **Godot 4.8 / GDScript**. Público-alvo:
graduação e pós-graduação em medicina veterinária, medicina, saúde pública e
epidemiologia.

Especificação completa: [`instructions.md`](instructions.md).

## Estado atual

- **Fase 0 — Fundação**: estrutura do projeto, executor de testes headless, documentação inicial.
- **Fase 1 — MVP determinístico**: motor compartimental genérico definido por dados
  (JSON), solver RK4, modelos SIR, SIS, SIRS, SEIR, SIRV (vacina tudo-ou-nada e
  *leaky*), R₀ analítico e por matriz de próxima geração, Rₜ, pico, tamanho final,
  limiar de imunidade de rebanho, cobertura crítica, equilíbrio endêmico e
  probabilidade de extinção precoce; interface com parâmetros, gráfico, diagrama,
  equações e indicadores.

## Como executar

```bash
~/.godot_projects/Godot_v4.8-stable_linux.x86_64 --path .
```

Ou abra a pasta no editor do Godot 4.8 e pressione F5.

## Como testar (headless)

```bash
tests/run.sh
```

O script importa o projeto, roda `res://tests/run_tests.gd` e sai com código ≠ 0
se algum teste falhar ou se houver erro de script. Para outro binário do Godot,
defina `GODOT=/caminho/do/godot`. Para rodar só alguns testes: `tests/run.sh ode`.

## Estrutura

```
core/      núcleo de simulação, sem dependência de cenas (testável headless)
models/    definições de modelos em JSON (um arquivo por modelo)
ui/        componentes de interface
scenes/    cenas
i18n/      traduções (chaves → texto)
tests/     testes headless
docs/      EQUACOES.md, ARQUITETURA.md, CREDITS.md, GUIA_DIDATICO.md
```

Para adicionar um modelo, basta criar um novo JSON em `models/` (veja
[`docs/ARQUITETURA.md`](docs/ARQUITETURA.md)).

## Licença

Código sob [MIT](LICENSE); assets próprios sob [CC BY 4.0](LICENSE-ASSETS.md).
