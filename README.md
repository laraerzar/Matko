# Matko

3D izobraževalna igra v Godotu za učence 4. in 5. razreda osnovne šole, v kateri Matko potuje po planetih in z mini igrami rešuje matematične naloge.

## Zagon

- **Godot 4.7** (Forward Plus, fizika Jolt). Odpri `project.godot` in pritisni F5.
- Glavna scena je `Scenes/numbers_planet/numbers_planet.tscn` (Planet števil).
- Posamezno sceno lahko testiraš s F6.

## Potek igre

Planeti si sledijo v tem vrstnem redu (`GameState.PLANET_ORDER`), med njimi je vesoljska postaja:

1. **Planet števil** (`stevila`): računalnik, igra z enotskimi kockami (enice, desetice, stotice)
2. **Vesoljska postaja**: uganka z uro, nato izbira ladje
3. **Planet merskih enot** (`merske_enote`): tržnica in tehtanje (lahko, srednje, težko)
4. **Vesoljska postaja** (drugi obisk): težja uganka z uro
5. **Planet ulomkov** (`ulomki`): pekarna in pice (lahko, srednje, težko)
6. **Konec** (`ending.tscn`): gumb "Igraj znova"

## Struktura

```
Scenes/
  numbers_planet/   Planet števil + number_blocks_game
  space_station/    postaja, time_puzzle (ura), route_map (izbira planeta)
  market/           market_scene (tok in vrata), easy/medium/hard_minigame, minigame_assets
  Bakery/           pekarna, pizza_puzzle, fraction_shape
  player.tscn       Matko (glavni lik), matko.tscn model
  ending.tscn       konec igre
  placeholder_planet.tscn   nadomestna scena, če ciljna scena ne obstaja
Scripts/game_state.gd       globalno stanje igre
Assets/                     Audio, Music, Sprites (modeli .glb, teksture, planeti)
```

## Ključni koncepti

**Autoloadi** (`project.godot`):

- `GameState` (`Scripts/game_state.gd`) hrani seznam planetov (`PLANETS`), `completed_planets`, `total_mistakes` in `current_planet`. Pomembne funkcije: `start_game()`, `go_to_planet(id)`, `finish_planet(id, mistakes)`. Vsak planet ob koncu pokliče `finish_planet`, ta pa odpelje na postajo ali na konec.
- `NumbersGameProgress`, `MarketGameProgress`, `FractionGameProgress`: napredek po planetih (opravljene težavnosti, ali je intro/outro že prikazan).

**Vzorec za nov planet**: dodaj vnos v `GameState.PLANETS` in `PLANET_ORDER`, naredi progress autoload z `reset()`, ob koncu pokliči `GameState.finish_planet("id", napake)`. Dokler scena ne obstaja, igra naloži `placeholder_planet.tscn`.

**Sporočila** (intro/outro) so seznami vrstic (`INTRO_LINES`, `OUTRO_LINES`) v skriptah posameznih scen. Prikažejo se samo enkrat in zamrznejo igralca (`set_frozen`).
- `.gitignore` izključuje `.godot/`. Končnice vrstic so LF (`.gitattributes`).
- Ob premikanju ali preimenovanju datotek to naredi v Godot urejevalniku, da se posodobijo `.uid` in reference.
- Komentarji v kodi so v slovenščini.
