# AGENTS.md

Rules and engineering conventions for `AFK-surf/invar-film`.

## Architecture & Dependency DAG

Eight strictly layered pure-Pion core packages (lower layers must never import upper layers):

1. `packages/film_core` — deterministic `Int64` nanosecond clock, `BeatGrid`, `Seq`/`CutWindow`/`HoldWindow`, easing & analytical springs, linear-light color math, and typed `FilmParams` schema/validation. Zero GPU, host, or FFmpeg dependencies.
2. `packages/film_enhance` — pure-Pion out-of-process AI quality & frame-rate enhancement protocol layer (NDJSON v1 + 64-byte-aligned preallocated `SharedMap` frame ring, cut-clamped preroll warmup & lookahead `HaloPlan`, fail-closed caps/shutter/transparent gates, `EmitOrderTracker`, `EnhancerSession`, and built-in reference worker `run_reference_worker_stdio`). Depends only on `film_core` + stdlib (`fs`, `ioerr`, `json`, `os`, `proc`, `rand`).
3. `packages/film_audio` — 48 kHz stereo `Float64` `AudioBuffer` (strict-zero silence), zero-DC procedural synths, sidechain ducking, RIFF WAV I/O, and BS.1770-4 loudness measurement & true-peak mastering. Zero GPU or FFmpeg dependencies.
4. `packages/film_encode` — LGPL FFmpeg 9.0.3 (`ffmpeg-v0.40.5`) encoder probing, fallback chains, `VideoWriter`, lossless `Remuxer` clip joining with single-pass audio muxing, pure-Pion PNG/WebP still export, and color/alpha roundtrip verification. Zero GPU/host dependencies (runs cleanly on headless Linux).
5. `packages/film_host` — GPU offscreen capture engine (`film::render_scene_rgba_into` straight-alpha readback over Invar Metal / EGL-GLES3, `--transparent` guarded to alpha-capable profiles), stateless `FilmSpec` (streaming premultiplied 180° shutter linear-light motion blur, interval cut/hold gating, hold-interval GPU render skip, unified `--speed`, optional `--enhancer` / `--enhance-target full|3d-only` via explicit host-driven `Track3DDriver` without modifying `FilmSpec`), stateful `AppSpec` (`ui::Tester::tree` + `t.film` encoded via `film_encode::VideoWriter`, zero system `ffmpeg`), and shared `run_film_cli` / `run_app_cli` entrypoints reused by `invar_film_cli` and `init`-generated projects.
6. `packages/film_stage` — reusable CPU/GPU motion-graphics stage primitives (`VideoPlate`, `PostPass`, `Scene3DSlot`, layouts, and declarative assets).
7. `packages/film_verify` — CPU layout verification (`verify`, `inspect`, `state-diff`), 0.5× beat `scout`, frame extraction (`frames`), contact sheets with audio peak waveform (`sheet`), lossless image/video `diff` (+ compressed packet SHA-256), side-by-side A/B `lab` MP4, WCAG 2.3.1 flicker & audio `qa` gate, cold double-run determinism & `--perceptual` PSNR/SSIM `proof`, standalone `enhance` video enhancement preserving original audio, discoverable `catalog`, and multi-clip linear-light crossfade JSON `project` NLE.
8. `packages/invar_film_cli` — native `invar-film` binary (`doctor`, `calib`, `init`, `params`, `render`, `join`, `verify`, `inspect`, `state-diff`, `scout`, `frames`, `sheet`, `diff`, `lab`, `qa`, `proof`, `enhance`, `worker-ref`, `catalog`, `project`). Strictly zero `threep`, `chisel`, or `film_3d` dependencies or linked symbols (`init --template product_3d` emits pure-text scaffolding only).

Optional 9th 3D layer (isolated from the 8 core packages above):

9. `packages/film_3d` — pure-Pion 3D studio rendering & Chisel-Pipe CAD bridge (`threep-v0.1.1`, `chisel-v0.1.0` from `AFK-surf/pion-packages`; `threep_gpu-v0.1.3` from `AFK-surf/pion-native`). Public entries: `Studio3D` (with automatic `is_alive()` `ShaderTarget` recovery and idempotent `set_post`), `mount_3d_viewport`, `Studio3D::as_slot`, `StudioPost` (encapsulated `StudioRenderPass` binding the active frame target before clear-color conversion, always-enabled premultiplied-alpha-safe `OutputPass`, `samples = 4` `HalfFloatType` RT, narrow `set_bloom_enabled`/`bloom_enabled`/`set_bloom`/`is_disposed` API; bypass via `studio.set_post(None)`), `CameraPose3D`, `CameraRig3D`, `apply_camera_pose`, `seek_clip_at`, `project_to_2d`, `StudioLights`, `add_studio_lights`, `add_shadow_floor`, `studio_ibl_texture`, `install_studio_ibl`, `load_hdr_env_file`, `install_hdr_env_file`, `load_glb_bytes`/`load_glb_file`, `load_obj_bytes`, `load_stl_bytes`, `chisel_to_glb`, `chisel_to_scene`, `chisel_inspect_and_glb`, `premultiply_rgba`/`unpremultiply_rgba`, `dispose_object3d`, `dispose_scene`.
   - Ownership: `Studio3D::dispose()` frees only `Studio3D`-owned GPU resources (`renderer`, `target`, `post`, `ibl_target`); callers break `Object3D` parent/child strong-reference cycles with `dispose_scene(scene)` / `dispose_object3d(obj)`.
   - Alpha: ThreeP readback is premultiplied RGBA8; never premultiply twice. Use `render_rgba` / `render_to_target` for premultiplied RGBA8 and `render_straight_rgba` for straight RGBA8.
   - Standalone 3D showcase runner: `examples/hardware_showcase_3d` (`verify`, `proof`, `scout`, `qa`, `params`, `render`, `--transparent`).

## Non-Negotiable Rules

- **Pure Pion**: zero Python and zero shell scripts implementing core rendering, audio, encoding, or scaffolding logic.
- **Zero system FFmpeg**: always link `AFK-surf/pion-native` `packages/ffmpeg` (`tag = "ffmpeg-v0.40.5"`) with its **default LGPL prebuilt**.
- **MIT license hygiene**: strictly forbid `prebuilt = "gpl"`, hardcoding GPL-only video encoders, or passing `allow_sw=1` to VideoToolbox. Keep H.264 selection on the LGPL fallback chain (`h264_videotoolbox` → `libopenh264` → `h264_mf` → `h264_nvenc` → `h264_vaapi` → `mpeg4`). Keep `Lossless` strictly true-lossless (`ffv1`/`png`) and `Prores4444` strictly alpha-capable (`prores_ks`).
- **Public repository hygiene**: no internal host names, internal product names, real email addresses, tokens, or local absolute paths in code, docs, tests, or fixtures.
- **Single-pass audio muxing & loudness**: video chunks render silently and join losslessly via `ffmpeg::Remuxer` with mastered audio (`-16 LUFS`, `-1.5 dBTP` ceiling) muxed once.
- **Font & SVG safety**: always register `ui_svg::enable()` and declarative fonts inside `Tester::tree`'s `begun` hook so `faces_reset()` never drops them.

## Fast Verification Commands

Use single-package loops while iterating:

```sh
pionc test --json packages/film_core      # < 1s
pionc test --json packages/film_enhance   # guide, HaloPlan, ShmRing, NDJSON worker protocol
pionc test --json packages/film_audio     # < 2s
pionc test --json packages/film_encode    # headless FFmpeg + white=255 + Remuxer
pionc test --json packages/film_host      # Metal / GLES3 offscreen capture
pionc test --json packages/film_verify    # CPU layout, diff, lab, QA, sheet, proof, project
pionc test --json packages/invar_film_cli # init sentinel, template & CLI helper checks
pionc test --json packages/film_3d        # ThreeP Metal/GLES3, alpha, IBL, Bloom, Chisel-Pipe
pionc test --json examples/hardware_showcase_3d # verify, consecutive stills, --transparent
pionc build --release -o out/invar-film packages/invar_film_cli
pionc build --release -o out/hardware_showcase_3d examples/hardware_showcase_3d
```

## CI Policy

- Every job in `.github/workflows/ci.yml` has `timeout-minutes: 3`.
- Emit GitHub warning annotations for any step exceeding 60 seconds.
- Split cache actions: restore on every run, save on `main` pushes only.
- Commit with the pinned toolchain in `PION_SHA`.
