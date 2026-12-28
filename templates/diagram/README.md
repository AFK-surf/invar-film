# diagram Template

Vector architecture and mechanism diagram starter built with `film_stage` nodes, animated `connector_view` edges with midpoint labels, and numbered `callout_badge_view` annotations. Honors `--transparent` (`params.is_transparent()`) and exposes the full single-film Studio CLI via `film_verify::run_single_film_cli`.

## Verify First, Then Render

```sh
pionc run . -- verify --all-frames --json
pionc run . -- scout --out-dir out/scout --json
pionc run . -- proof --out out/proof.json --json
pionc run . -- render --profile high --out out/diagram.mp4
pionc run . -- render --at f45 --transparent --profile png --out out/diagram_alpha.png
pionc run . -- qa out/diagram.mp4 --json
```
