# motion Template

Stateless beat-synced motion graphics starter built with `film_stage`, `BeatGrid`, `window`/`stagger`, and analytical springs. Honors `--transparent` (`params.is_transparent()`) and exposes the full single-film Studio CLI via `film_verify::run_single_film_cli`.

## Verify First, Then Render

```sh
pionc run . -- verify --all-frames --json
pionc run . -- scout --out-dir out/scout --json
pionc run . -- proof --out out/proof.json --json
pionc run . -- render --profile high --out out/motion.mp4
pionc run . -- render --at f0 --transparent --profile png --out out/motion_alpha.png
pionc run . -- qa out/motion.mp4 --json
```
