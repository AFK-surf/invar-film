# ui-demo Template

Stateful interactive `AppSpec` capture starter using `film_host::run_app_cli`. Because `AppSpec` drives stateful UI interaction scripts rather than a stateless `FilmSpec` clock, verify renders using scripted stills and the `invar-film` media QA tools:

## Scripted Capture & Verification

```sh
# 1. Capture key interactive stills to inspect layout and state transitions
pionc run . -- --script "wait 200" --stills --at f0,f10 --profile png --out out/ui.png

# 2. Record the scripted video (add --transparent with prores4444 or webm-alpha if needed)
pionc run . -- --script "wait 600" --fps 30 --max-frames 60 --profile high --out out/ui.mp4

# 3. Verify the rendered video with invar-film
invar-film qa out/ui.mp4 --json
invar-film sheet out/ui.mp4 --cols 3 --out out/sheet.png
invar-film diff out/before.mp4 out/ui.mp4 --video --json
```
