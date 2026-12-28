# invar-film

A deterministic, pure-Pion motion graphics, architecture diagram, and interactive UI capture studio built on [Invar](https://github.com/AFK-surf/invar) and LGPL FFmpeg (`pion-native/ffmpeg`).

- **Zero Python**, **zero system FFmpeg**, **MIT-clean** (default LGPL FFmpeg 9.0.3 prebuilt only — no GPL encoders).
- **Same-clock audio & video**: one `Int64` nanosecond `BeatGrid` drives both GPU-rendered scenes and 48 kHz procedural DSP mastered to BS.1770-4 (`-16 LUFS`, `-1.5 dBTP` ceiling).
- **Zero-rebuild live parameters**: typed `FilmParams` schema (`--params --json`), `--set k=v` overrides (including relative time offsets like `+350ms`), and `--params-json` with strict bounds validation.
- **Studio-grade rendering**: streaming premultiplied 180° shutter linear-light Hann-weighted motion blur (skipped across declared cut/hold windows), hold-interval GPU render skip, unified high-FPS slow motion (`--speed` with `--no-audio` guard), and distributed chunk rendering (`--chunk k/N`) joined losslessly via `ffmpeg::Remuxer`.

## Architecture

```
film_core  →  film_audio  →  film_encode  →  film_host  →  film_stage  →  film_verify  →  invar_film_cli
     └──────→  film_enhance  ──────────────────↗                              ↗
```

| Package | Role |
| --- | --- |
| `packages/film_core` | `Int64` ns clock, `BeatGrid`, `Seq`/cut/hold windows, easing & analytical springs, linear-light color, `FilmParams`. |
| `packages/film_enhance` | Pure-Pion out-of-process NDJSON v1 + `SharedMap` AI enhancement protocol (`EnhancerSession`, cut-clamped `HaloPlan`, `ShmRing`, built-in `worker-ref` reference modes). |
| `packages/film_audio` | 48 kHz stereo `AudioBuffer`, 6 zero-DC procedural synths, sidechain ducking, WAV I/O, BS.1770-4 loudness & true-peak mastering. |
| `packages/film_encode` | LGPL FFmpeg encoder probing & fallback chains, H.264/ProRes 4444/VP9 alpha/GIF profiles, pure-Pion PNG/WebP stills, lossless `Remuxer` join. |
| `packages/film_host` | Offscreen GPU backend (`FilmSpec` stateless + `AppSpec` interactive), 180° shutter blur, frame dedup, slow-mo sampling, contact strips, `canonical_hold_time_ns`. |
| `packages/film_stage` | Stage presets, `studio_backdrop`, macOS/iPhone/Android device frames, `connector_view`, `callout_badge_view`, `spotlight_mask_view`, `loupe_lens_view`, cursor/touch/keystroke HUD, `code_card_view`, `tex_view`, `mermaid_view`, `qr_view`, `CameraRig`, `VideoPlate`, `PostPass`. |
| `packages/film_verify` | Zero-GPU CPU layout verifier (`--all-frames`, `max_frame_step_px`, `--bleed`, canonical hold-time alignment), `inspect`/`state-diff`, smart 0.5× `scout`, `frames`/`sheet`, pixel/video `diff`, A/B `lab`, WCAG 2.3.1 & embedded audio `qa` (`luma_range`, `--expect-white-255`, `--require-audio`, `--target-lufs`, mid-clip onset skew), `proof`, `catalog`, JSON `project` NLE, and shared `run_single_film_cli`. |
| `packages/invar_film_cli` | `invar-film` binary (zero 3D dependencies): `doctor`, `calib`, `init`, `params`, `render`, `join`, `verify`, `inspect`, `state-diff`, `scout`, `frames`, `sheet`, `diff`, `lab`, `qa`, `proof`, `enhance`, `worker-ref`, `catalog`, `project`. |
| `packages/film_3d` *(optional)* | Pure-Pion 3D studio layer over `AFK-surf/pion-packages` (`threep-v0.1.1`, `chisel-v0.1.0`) and `AFK-surf/pion-native` (`threep_gpu-v0.1.3`): `Studio3D`, `mount_3d_viewport`, `Studio3D::as_slot`, `StudioPost`, `CameraPose3D`/`CameraRig3D`, `seek_clip_at`, `project_to_2d`, `StudioLights`/`add_studio_lights`/`add_shadow_floor`, `studio_ibl_texture`/`install_studio_ibl`, `load_glb_bytes`/`load_obj_bytes`/`load_stl_bytes`, `chisel_to_glb`/`chisel_to_scene`, `dispose_object3d`/`dispose_scene`. |

The 8 core/2D packages (`film_core`, `film_enhance`, `film_audio`, `film_encode`, `film_host`, `film_stage`, `film_verify`, `invar_film_cli`) have zero `threep`, `chisel`, or `film_3d` dependencies or linked symbols; `invar-film init --template product_3d` emits a pure-text scaffold only.

## Templates (`invar-film init <dir> --template <name>`)

Static mirrors live under `templates/<name>/` and match the CLI's embedded scaffolds byte-for-byte. All five `FilmSpec` templates share `film_verify::run_single_film_cli` (`verify`, `inspect`, `state-diff`, `scout`, `sheet`, `proof`, `qa`, `diff`, `params`, `render`) and honor `--transparent`:

| Template | Mode | Built With |
| --- | --- | --- |
| `motion` | `FilmSpec` | `film_stage` + `BeatGrid`/`window`/`stagger`/spring kinetic title & beat cards |
| `diagram` | `FilmSpec` | `film_stage` nodes, `connector_view` animated arrows, and `callout_badge_view` |
| `concept` | `FilmSpec` | `film_stage` `spotlight_mask_view`, `loupe_lens_view`, `code_card_view`, and `tex_view` |
| `promo` | `FilmSpec` | `film_stage` macOS/iPhone device frames, cursor/touch ripples, keystroke HUD, and `CameraRig` dolly |
| `product_3d` | `FilmSpec` | `film_3d` Chisel-Pipe CAD + ThreeP AgX/IBL/Bloom + Frosted Glass `project_to_2d` callout |
| `ui-demo` | `AppSpec` | `film_host::run_app_cli` scripted interactive UI capture (`--script`, `--stills --at`, verify via `invar-film qa`/`sheet`/`diff`) |

## 3D Studio Semantics (`packages/film_3d`)

- **Ownership**: `Studio3D` owns its `WebGLRenderer`, `ShaderTarget`, optional `StudioPost`, and PMREM IBL target. Callers own any `threep::Object3D` scene/camera graphs and must call `film_3d::dispose_scene(scene)` (or `dispose_object3d`) to recursively break `Object3D` parent/child strong-reference cycles. `Studio3D::dispose()` never disposes caller-owned scenes.
- **Cross-`Tester` recovery**: `Studio3D` detects retired Invar `ShaderTarget` instances via `is_alive()` and rebinds a fresh target automatically across sequential `proof` / `scout` / `render_still_rgba` captures.
- **Alpha & color**: `threep::WebGLRenderer::read_pixels_rgba_into` returns premultiplied RGBA8. `Studio3D::render_rgba` and `render_to_target` pass premultiplied RGBA8 directly (no double-premultiply); `render_straight_rgba` unpremultiplies. `StudioPost` encapsulates `EffectComposer` behind a narrow API (`set_bloom_enabled`, `bloom_enabled`, `set_bloom`, `set_size`, `render`, `dispose`, `is_disposed`) using an internal `StudioRenderPass` that binds the frame's active target before computing the clear color, and keeps its premultiplied-alpha-safe `OutputPass` always enabled (running tone mapping and `sRGBTransferOETF` on straight linear RGB clamped to `[0, 1]` before re-multiplying by `a`, keeping semi-transparent pixels and low-threshold bloom strictly premultiplied `RGB <= A`). To bypass post-processing entirely, call `studio.set_post(None)`. `StudioPost` requests `samples = 4` on `HalfFloatType` targets (requires backend `float_msaa`).
- **Transparency flag**: `--transparent` propagates via `params.is_transparent()` (stored as a reserved hidden entry on `ParamValues` so `ParamValues::{ entries: [] }` remains source-compatible, and shared identically by both `build` and `audio` callbacks), so 3D scenes hide opaque floors/backdrops/fog and clear to `(0, 0, 0, 0)`.
- **ThreeP types**: Public `film_3d` signatures expose `threep` types directly (`Object3D`, `Vector3`, `RenderTarget`), so consumer packages declare `threep = { workspace = true }`. There are no `Stage3D`/`ExplodeRig`/`PbrPreset` aliases.

## Quick Start

Requires the Pion toolchain pinned in `PION_SHA`.

```sh
# Run fast unit test suites
pionc test --json packages/film_core
pionc test --json packages/film_audio
pionc test --json packages/film_encode
pionc test --json packages/film_host
pionc test --json packages/film_verify
pionc test --json packages/invar_film_cli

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

### `hardware_showcase_3d` (standalone 3D runner · 2× native · 2560×1440)

```sh
pionc build --release -o out/hardware_showcase_3d examples/hardware_showcase_3d
./out/hardware_showcase_3d verify --json
./out/hardware_showcase_3d proof --out out/hw_proof.json --json
./out/hardware_showcase_3d scout --out-dir out/hw_scout --json
./out/hardware_showcase_3d render --at f0,f90 --profile png --out out/hero.png
./out/hardware_showcase_3d render --at f0 --transparent --profile png --out out/hero_alpha.png
./out/hardware_showcase_3d render --profile high --out out/hardware_showcase_3d.mp4
./out/hardware_showcase_3d qa out/hardware_showcase_3d.mp4 --json
```

### Studio Verification, Diff, Lab, QA, Proof, Catalog & Project CLI

```sh
# Zero-GPU CPU preflight (aligned with GPU canonical hold time) & layout inspection
./out/invar-film verify relay_pulse --all-frames --json
./out/invar-film verify relay_pulse --all-frames --max-frame-step-px 120 --bleed 0 --json
./out/invar-film inspect relay_pulse --frame f359 --json
./out/invar-film state-diff relay_pulse --from f0 --to f90 --json

# Fast 0.5x smart beat scout (cues, cuts, peak motion, tightest clearance), frame extraction & sheet
./out/invar-film scout relay_pulse --out-dir out/scout --json
./out/invar-film frames out/relay_pulse.mp4 --at f0,f90,f180 --out-dir out/frames
./out/invar-film sheet out/relay_pulse.mp4 --cols 3 --audio-wav out/mix.wav --out out/sheet.png

# Pixel/video diff, A/B side-by-side lab MP4, and automated WCAG 2.3.1 / embedded audio QA
./out/invar-film diff before.png after.png --heatmap out/heat.png --json
./out/invar-film diff before.mp4 after.mp4 --video --json
./out/invar-film lab before.mp4 after.mp4 --out out/ab_lab.mp4
# relay_pulse masters at -18.90 LUFS after its -1.5 dBTP true-peak ceiling (targets of -16 LUFS fail -16 +-1.5)
./out/invar-film qa out/relay_pulse.mp4 --require-audio --target-lufs -18.9 --lufs-tol 1.5 --json
./out/invar-film qa out/relay_pulse.mp4 --audio-wav out/mix.wav --require-audio --expect-white-255 --json

# Determinism proof receipt, perceptual proof for non-deterministic enhancers, standalone enhance, catalog & NLE
./out/invar-film proof relay_pulse --out out/proof.json
./out/invar-film proof architecture_blueprint --enhancer ./out/invar-film --enhancer-arg worker-ref --enhancer-arg --mode --enhancer-arg non_det --perceptual --out out/enh_proof.json
./out/invar-film render architecture_blueprint --enhancer ./out/invar-film --enhancer-arg worker-ref --enhancer-arg --mode --enhancer-arg temporal_ema --chunk 1/2 --out out/enh_c1.mkv --no-audio
./out/invar-film enhance out/relay_pulse.mp4 --enhancer ./out/invar-film --enhancer-arg worker-ref --enhancer-arg --mode --enhancer-arg upscale2x --out out/relay_pulse_2x.mp4
./out/hardware_showcase_3d render --enhancer ./out/invar-film --enhancer-arg worker-ref --enhancer-arg --mode --enhancer-arg upscale2x --enhance-target 3d-only --at f90 --profile png --out out/hw_3d_enh.png
./out/invar-film catalog qa --json
./out/invar-film project timeline.json --out out/final.mp4
```

## License

MIT — see `LICENSE`. Embedded FFmpeg uses the default LGPL prebuilt from `AFK-surf/pion-native` (`ffmpeg-v0.40.5`).
