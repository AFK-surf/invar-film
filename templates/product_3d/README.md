# product_3d Template

Pure-Pion 3D product showcase starter using `film_3d` (Chisel-Pipe DSL -> glTF 2.0 `.glb` -> `threep` WebGLRenderer with AgX tone mapping, 4x MSAA on `HalfFloatType` composer targets when supported by the GPU backend, procedural softbox IBL, PCF soft shadows, and Bloom) fused with Invar 2D Frosted Glass callouts via `project_to_2d`.

## Verify First, Then Render

```sh
pionc run . -- verify --all-frames --json
pionc run . -- scout --out-dir out/scout --json
pionc run . -- proof --out out/proof.json --json
pionc run . -- render --at f0 --out out/hero.png
pionc run . -- render --at f0 --transparent --profile png --out out/hero_alpha.png
pionc run . -- render --profile high --out out/showcase.mp4
pionc run . -- qa out/showcase.mp4 --json
```

## Notes

- **Ownership**: Call `film_3d::dispose_scene(scene)` and `studio.dispose()` before shutdown (handled in `release_runtime()`). `Studio3D` automatically rebinds a fresh Invar `ShaderTarget` across separate `ui::Tester` captures.
- **Transparency**: When `--transparent` is passed, `params.is_transparent()` is `true`, hiding the opaque backdrop and floor while clearing to `(0, 0, 0, 0)`. `Studio3D` outputs premultiplied RGBA8 for `ShaderTarget` / `render_rgba` and straight RGBA8 for `render_straight_rgba`.
- **ThreeP types**: Public `film_3d` functions accept `threep` types directly (`Object3D`, `Vector3`, `RenderTarget`), so consumer packages declare `threep = { workspace = true }` alongside `film_3d`.
- **Linux deps**: Install Mesa EGL/GLES libraries (`libegl1 libgles2 libegl-mesa0 libgl1-mesa-dri`) alongside `libgtk-4-dev libepoxy-dev` when building or running GPU 3D renders.
