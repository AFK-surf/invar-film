# promo Template

Product promo starter built with `film_stage` macOS and iPhone device shells, desktop cursor click ripple, mobile touch ripple, shortcut keystroke HUD, and causal spring `CameraRig` dolly push. Honors `--transparent` (`params.is_transparent()`) and exposes the full single-film Studio CLI via `film_verify::run_single_film_cli`.

## Verify First, Then Render

```sh
pionc run . -- verify --all-frames --json
pionc run . -- scout --out-dir out/scout --json
pionc run . -- proof --out out/proof.json --json
pionc run . -- render --profile high --out out/promo.mp4
pionc run . -- render --at f30 --transparent --profile png --out out/promo_alpha.png
pionc run . -- qa out/promo.mp4 --json
```
