# EpiPixel

*[Versão em português](README.md)*

**A pixel-art teaching game about epidemiology.** Release a disease in a village, a barn or a farm, follow who infects whom, and try to
control it with limited resources. Beside the map, the equations of the compartmental models (SIR and its variants) tell the same story in
another way.

![Rural village with houses, river, pasture and woods; on the right, an infected person's record and the epidemic chart](docs/imagens/vila-rural.png)
*The rural village: people, cattle, dogs and wildlife. The record shows where the person circled in white was infected, and by whom. The
pictures show the Portuguese version; the language is chosen in the menu.*

**[Download the game](https://github.com/marcelovet/EpiPixel/releases/latest)** (Linux and browser)

## The idea

Every epidemic appears twice, with the same parameters:

- **From the equations (ODE):** a homogeneous population, no chance, smooth curves. The textbook model.
- **From individuals (ABM):** each person or animal moves, meets others, falls ill and recovers. There are places, routines, behaviour and
  chance, and the same disease may take off or die out on its own.

When the two agree, students see where the equations come from. When they do not, "why do they differ?" becomes the lesson.

The game is meant for undergraduate and graduate courses in veterinary medicine, medicine, public health and epidemiology.

## What you can do

- **Tutorials:** SIR, SIS, SIRS, SEIR and SIRV, each with a prediction, an experiment, an explanation and three questions.
- **Missions:** five problems with a goal and limited resources, such as scarce vaccine doses, a school to keep open or a barn to save. You
  decide during the epidemic, and your plan is then repeated in **100 epidemics**: the stars grade the plan, not your luck.
- **Comparator:** two scenarios side by side that differ in a single factor, with 95% intervals.
- **Laboratory:** every parameter, four species, six maps, several kinds of movement, control measures, behaviour and events.
- **Data export:** time series, line list and who infected whom, with examples in R and Python.
- **Accessibility:** larger text, colour-blind palette, reduced motion, full keyboard control and a text summary of the chart.

![End of a mission: the plan works in only 14 of 100 epidemics](docs/imagens/missao.png)
*In this run the limit was not exceeded, but that was luck: the same plan works in only 14 of 100 epidemics.*

## How to play

Get it from the [releases page](https://github.com/marcelovet/EpiPixel/releases/latest):

- **Linux (64-bit):** extract the ZIP and run `EpiPixel.x86_64`.
- **Browser:** this version is for hosting. Put the `web` folder on an HTTPS site; opening `index.html` from disk does not work. To try it on your own
  computer, run `python3 -m http.server` inside the folder and open `http://localhost:8000`.
- **Windows:** not published yet, because it has not been tested on Windows.

On weak computers, prefer the program to the browser and use up to 1000 individuals. Without a graphics card the game is too slow.

## Limits

This is teaching material. The diseases are hypothetical and the values illustrative: it is not meant to predict real epidemics or to guide health
decisions. No model includes death from the disease. It has not been tried with students yet, and the English text has not been reviewed by a native speaker. The teaching guide and the
technical documents are in Portuguese only.

## For developers

Made with [Godot 4.8](https://godotengine.org) and GDScript.

```bash
godot --path .                          # run from source
GODOT=/path/to/godot tests/run.sh       # 315 tests, about 25 minutes
GODOT=/path/to/godot tools/exportar.sh  # build the programs (export templates required)
```

## License

Code under [MIT](LICENSE); original art under [CC BY 4.0](LICENSE-ASSETS.md). Authorship of the art and third-party material are listed in
[CREDITS.md](docs/CREDITS.md).
