# AGENTS.md

Rules and engineering conventions for `AFK-surf/invar-film`.

## Architecture & Dependency DAG

Six strictly layered pure-Pion packages (lower layers must never import upper layers):

1. `packages/film_core` — deterministic `Int64` nanosecond clock, `BeatGrid`, `Seq`/`CutWindow`/`HoldWindow`, easing & analytical springs, linear-light color math, and typed `FilmParams` schema/validation. Zero GPU, host, or FFmpeg dependencies.
2. `packages/film_audio` — 48 kHz stereo `Float64` `AudioBuffer` (strict-zero silence), zero-DC procedural synths, sidechain ducking, RIFF WAV I/O, and BS.1770-4 loudness measurement & true-peak mastering. Zero GPU or FFmpeg dependencies.
3. `packages/film_encode` — LGPL FFmpeg 9.0.3 (`ffmpeg-v0.39.0`) encoder probing, fallback chains, `VideoWriter`, lossless `Remuxer` clip joining with single-pass audio muxing, pure-Pion PNG/WebP still export, and color/alpha roundtrip verification. Zero GPU/host dependencies (runs cleanly on headless Linux).
4. `packages/film_host` — GPU offscreen capture engine (`film::render_scene_rgba_into` straight-alpha readback over Invar Metal / EGL-GLES3, `--transparent` guarded to alpha-capable profiles), stateless `FilmSpec` (streaming premultiplied 180° shutter linear-light motion blur, interval cut/hold gating, hold-interval GPU render skip, unified `--speed`), stateful `AppSpec` (`ui::Tester::tree` + `t.film` encoded via `film_encode::VideoWriter`, zero system `ffmpeg`), and shared `run_film_cli` / `run_app_cli` entrypoints reused by `invar_film_cli` and `init`-generated projects.
5. `packages/film_verify` — CPU layout verification (`verify`, `inspect`, `state-diff`), 0.5× beat `scout`, frame extraction (`frames`), contact sheets with audio peak waveform (`sheet`), lossless image/video `diff` (+ compressed packet SHA-256), side-by-side A/B `lab` MP4, WCAG 2.3.1 flicker & audio `qa` gate, cold double-run determinism `proof`, discoverable `catalog`, and multi-clip linear-light crossfade JSON `project` NLE.
6. `packages/invar_film_cli` — native `invar-film` binary (`doctor`, `calib`, `init`, `params`, `render`, `join`, `verify`, `inspect`, `state-diff`, `scout`, `frames`, `sheet`, `diff`, `lab`, `qa`, `proof`, `catalog`, `project`).

## Non-Negotiable Rules

- **Pure Pion**: zero Python and zero shell scripts implementing core rendering, audio, encoding, or scaffolding logic.
- **Zero system FFmpeg**: always link `AFK-surf/pion-native` `packages/ffmpeg` (`tag = "ffmpeg-v0.39.0"`) with its **default LGPL prebuilt**.
- **MIT license hygiene**: strictly forbid `prebuilt = "gpl"`, hardcoding GPL-only video encoders, or passing `allow_sw=1` to VideoToolbox. Keep H.264 selection on the LGPL fallback chain (`h264_videotoolbox` → `libopenh264` → `h264_mf` → `h264_nvenc` → `h264_vaapi` → `mpeg4`). Keep `Lossless` strictly true-lossless (`ffv1`/`png`) and `Prores4444` strictly alpha-capable (`prores_ks`).
- **Public repository hygiene**: no internal host names, internal product names, real email addresses, tokens, or local absolute paths in code, docs, tests, or fixtures.
- **Single-pass audio muxing & loudness**: video chunks render silently and join losslessly via `ffmpeg::Remuxer` with mastered audio (`-16 LUFS`, `-1.5 dBTP` ceiling) muxed once.
- **Font & SVG safety**: always register `ui_svg::enable()` and declarative fonts inside `Tester::tree`'s `begun` hook so `faces_reset()` never drops them.

## Fast Verification Commands

Use single-package loops while iterating:

```sh
pionc test --json packages/film_core      # < 1s
pionc test --json packages/film_audio     # < 2s
pionc test --json packages/film_encode    # headless FFmpeg + white=255 + Remuxer
pionc test --json packages/film_host      # Metal / GLES3 offscreen capture
pionc test --json packages/film_verify    # CPU layout, diff, lab, QA, sheet, proof, project
pionc test --json packages/invar_film_cli # init sentinel, template & CLI helper checks
pionc build --release -o out/invar-film packages/invar_film_cli
```

## CI Policy

- Every job in `.github/workflows/ci.yml` has `timeout-minutes: 3`.
- Emit GitHub warning annotations for any step exceeding 60 seconds.
- Split cache actions: restore on every run, save on `main` pushes only.
- Commit with the pinned toolchain in `PION_SHA`.
