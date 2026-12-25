# EpiPixel

A pixel-art teaching game about compartmental models of infectious diseases (SIR, SIS, SIRS, SEIR, SIRV). Each epidemic is shown twice: as the
solution of the differential equations and as a simulation of individuals, so that students can see when and why the two differ. It is meant for
undergraduate and graduate courses in veterinary medicine, medicine, public health and epidemiology.

- **Tutorials:** five models, with a prediction, an experiment and a short quiz.
- **Missions:** limited resources, decisions during the epidemic, and a plan tested in 100 epidemics.
- **Comparator:** two scenarios that differ in a single factor.
- **Laboratory:** every parameter, several species, maps with places, control measures and data export for R and Python.

The game is in Portuguese and English (choose in the menu). The teaching guide and the technical documents are in Portuguese only.
The diseases in it are hypothetical, and the values are not meant for real decisions.

## Programs

`tools/exportar.sh` builds Linux, Windows and browser versions into `build/` (Godot 4.8 export templates required). The browser version must be
served over HTTPS, or from `localhost`. The Windows version has not been tested on Windows yet.

## Run from source

With [Godot 4.8](https://godotengine.org):

```bash
godot --path .
```

## Test

```bash
GODOT=/path/to/godot tests/run.sh
```

The full suite takes about 25 minutes.

## License

Code under [MIT](LICENSE); original assets under [CC BY 4.0](LICENSE-ASSETS.md). Third-party assets are listed in
[`docs/CREDITS.md`](docs/CREDITS.md).
