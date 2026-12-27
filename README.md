# invar-film

A deterministic, pure-Pion motion graphics, architecture diagram, and interactive UI capture studio built on [Invar](https://github.com/AFK-surf/invar) and LGPL FFmpeg (`pion-native/ffmpeg`).

- **Zero Python**, **zero system FFmpeg**, **MIT-clean** (default LGPL FFmpeg 9.0.3 prebuilt only — no GPL encoders).
- **Same-clock audio & video**: one `Int64` nanosecond `BeatGrid` drives both GPU-rendered scenes and 48 kHz procedural DSP mastered to BS.1770-4 (`-16 LUFS`, `-1.5 dBTP` ceiling).
- **Zero-rebuild live parameters**: typed `FilmParams` schema (`--params --json`), `--set k=v` overrides (including relative time offsets like `+350ms`), and `--params-json` with strict bounds validation.
- **Studio-grade rendering**: streaming premultiplied 180° shutter linear-light Hann-weighted motion blur (skipped across declared cut/hold windows), hold-interval GPU render skip, unified high-FPS slow motion (`--speed` with `--no-audio` guard), and distributed chunk rendering (`--chunk k/N`) joined losslessly via `ffmpeg::Remuxer`.

## Architecture

```
film_core  →  film_audio  →  film_encode  →  film_host  →  invar_film_cli
(pure math)   (48kHz DSP)    (LGPL FFmpeg)   (Metal/GLES3) (native CLI)
```

| Package | Role |
| --- | --- |
| `packages/film_core` | `Int64` ns clock, `BeatGrid`, `Seq`/cut/hold windows, easing & analytical springs, linear-light color, `FilmParams`. |
| `packages/film_audio` | 48 kHz stereo `AudioBuffer`, 6 zero-DC procedural synths, sidechain ducking, WAV I/O, BS.1770-4 loudness & true-peak mastering. |
| `packages/film_encode` | LGPL FFmpeg encoder probing & fallback chains, H.264/ProRes 4444/VP9 alpha/GIF profiles, pure-Pion PNG/WebP stills, lossless `Remuxer` join. |
| `packages/film_host` | Offscreen GPU backend (`FilmSpec` stateless + `AppSpec` interactive), 180° shutter blur, frame dedup, slow-mo sampling, contact strips. |
| `packages/invar_film_cli` | `invar-film` binary: `doctor`, `calib`, `init`, `params`, `render`, `join`. |

## Quick Start

Requires the Pion toolchain pinned in `PION_SHA`.

```sh
# Run fast unit test suites
pionc test --json packages/film_core
pionc test --json packages/film_audio
pionc test --json packages/film_encode
pionc test --json packages/film_host

# Build the CLI
pionc build --release -o out/invar-film packages/invar_film_cli

# Inspect GPU backend and LGPL FFmpeg encoders
./out/invar-film doctor --json

# Verify HD BT.709 color calibration (white=255, black=0)
./out/invar-film calib
```

## Flagship Examples

### `relay_pulse` (6s · 60fps · 1920×1080 · synced audio)

```sh
./out/invar-film params relay_pulse --json
./out/invar-film render relay_pulse --profile high --out out/relay_pulse.mp4
./out/invar-film render relay_pulse --set accent=#2563EB --set zoom=1.18 --at f90 --out out/relay_pulse_blue.png
./out/invar-film render relay_pulse --beats --out out/relay_pulse_beat.png
./out/invar-film render relay_pulse --strip --out out/relay_pulse_strip.png

# Distributed chunk rendering + lossless Remuxer join with single-pass audio mux
./out/invar-film render relay_pulse --chunk 1/2 --out out/chunk1.mp4 --audio-wav out/mix.wav
./out/invar-film render relay_pulse --chunk 2/2 --out out/chunk2.mp4
./out/invar-film join --inputs out/chunk1.mp4,out/chunk2.mp4 --audio out/mix.wav --out out/relay_pulse_joined.mp4
```

### `architecture_blueprint` (3× native · 2400×1350)

```sh
./out/invar-film render architecture_blueprint --profile png --out out/architecture_blueprint.png
./out/invar-film render architecture_blueprint --profile webp --out out/architecture_blueprint.webp
./out/invar-film render architecture_blueprint --set theme=dark --profile png --out out/architecture_blueprint_dark.png
```

## License

MIT — see `LICENSE`. Embedded FFmpeg uses the default LGPL prebuilt from `AFK-surf/pion-native` (`ffmpeg-v0.39.0`).
