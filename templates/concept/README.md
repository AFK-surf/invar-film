# concept Template

Concept explainer starter built with `film_stage` syntax-highlighted `code_card_view`, `tex_view` math layout, `spotlight_mask_view`, and `loupe_lens_view`. Honors `--transparent` (`params.is_transparent()`) and exposes the full single-film Studio CLI via `film_verify::run_single_film_cli`.

## Verify First, Then Render

```sh
pionc run . -- verify --all-frames --json
pionc run . -- scout --out-dir out/scout --json
pionc run . -- proof --out out/proof.json --json
pionc run . -- render --profile high --out out/concept.mp4
pionc run . -- render --at f45 --transparent --profile png --out out/concept_alpha.png
pionc run . -- qa out/concept.mp4 --json
```
