# Advanced Terrain Erosion Filter for Godot + Terrain3D

A Godot 4 port of **[Rune Skovbo Johansen](https://runevision.com)'s [Advanced Terrain Erosion Filter](https://www.shadertoy.com/view/wXcfWn)** that bakes branching, realistic-looking erosion into [Terrain3D](https://github.com/TokisanGames/Terrain3D) heightmaps. No simulation needed: it takes seconds on the GPU.

![Live preview of the erosion filter in Godot](docs/images/preview.png)

> **This is a port, not an original technique.** The erosion filter and Phacelle noise are Rune Skovbo Johansen's work (MPL-2.0). It builds on earlier Shadertoys by Clay John and Felix Westin (Fewes), and our Godot version was checked against Luke Mitchell's C# port. Read Rune's write-up, [Fast and Gorgeous Erosion Filter](https://blog.runevision.com/2026/03/fast-and-gorgeous-erosion-filter.html), and watch [his video](https://www.youtube.com/watch?v=gsJHzBTPG0Y). The full list of everyone involved is in [CREDITS.md](CREDITS.md).

![Before and after](docs/images/before_after.png)

## Features

- **Generate** eroded terrain straight into Terrain3D regions. This works like the Shadertoy: fractal noise, then erosion.
- **Erode existing terrain**: run the filter over heights you sculpted or imported, seamlessly across regions.
- **GPU compute shader** for Forward+ and Mobile, with an automatic **CPU fallback** for Compatibility and headless runs. The two give the same results.
- **Ridge map output** (−1 on creases, +1 on ridges) saved as EXR or PNG, for drainage lines, texturing and scattering masks.
- **Live preview shader** that needs no Terrain3D and runs in every renderer, plus a reusable `.gdshaderinc` for your own shaders.
- **Undo Last Bake** button and savable **presets**, including one that reproduces the Shadertoy exactly.
- All of the original's parameters, with the original's defaults.

## Requirements

| | Version |
|---|---|
| Godot | **4.5** or newer (tested on 4.5.1) |
| Terrain3D | **1.1.0** or newer (tested on 1.1.0-stable). Only needed for baking; the preview works without it. |
| Renderer | Forward+ or Mobile for GPU baking. Compatibility works too, using the slower CPU path. |

## Quick start (about 2 minutes)

1. **Install Terrain3D** in your project: in Godot open **AssetLib**, search for *Terrain3D*, install it, then restart the editor and enable it under **Project → Project Settings → Plugins**. Terrain3D's [installation guide](https://terrain3d.readthedocs.io/en/stable/docs/installation.html) has more detail.
2. **Install this addon**: copy the `addons/terrain_erosion_filter` folder from this repo into your project's `addons/` folder. There's no plugin to enable; the node is ready to use.
3. In a scene with a **Terrain3D** node (set its *Data Directory* so the terrain can be saved), add a child node of type **`Terrain3DErosionBaker`**.
4. In the Inspector, drag your Terrain3D node into **Terrain**.
5. Click **Generate Eroded Terrain**. By default this fills regions (−1, −1) to (0, 0) around the origin.
6. **Save the scene** (Ctrl+S). That writes the Terrain3D region files.

Not happy with it? Click **Undo Last Bake**, tweak the **Settings**, and bake again.

> Want to see it first? Clone this repo, install Terrain3D into it (step 1), open it in Godot and run `demo/erosion_preview.tscn` (no Terrain3D needed) or open `demo/terrain3d_demo.tscn`.

## Eroding a terrain you already have

1. Add a `Terrain3DErosionBaker` next to your Terrain3D node and assign it.
2. Under **Settings → Mapping**, set **World Scale** to roughly the width in meters of your big mountain features (see [Choosing a world scale](#choosing-a-world-scale)).
3. Click **Erode Existing Terrain**. Every active region is processed, using neighboring regions for the edges, so there are no seams.

Valleys and peaks are found from the terrain's own height range. You can set them yourself with **Valley Altitude** and **Peak Altitude**. **Amount** blends between the original (0) and the full effect (1).

## Choosing a world scale

The Shadertoy works in a space about one unit across. **World Scale** sets how many meters one unit is:

- `1000` (default): hills a few hundred meters across, with gullies from ~150 m down to ~10 m wide.
- `4000`–`8000`: big mountain ranges.

The smallest gullies are about `world_scale × scale ÷ lacunarity^(octaves−1)` meters wide. Keep that at least **3–4× your Terrain3D vertex spacing**, or the finest detail will alias. The baker prints a warning when it's too small. Raise World Scale or lower Octaves to fix it.

## Presets

Presets are in `addons/terrain_erosion_filter/presets/`. Drag one onto the baker's **Settings** slot.

| Preset | What it is |
|---|---|
| `shadertoy_default.tres` | The Shadertoy's parameters with the stable hash. Recommended. |
| `shadertoy_exact_original_hash.tres` | The Shadertoy's parameters and its original hash with seed 0. Reproduces wXcfWn's terrain exactly near the origin. |
| `pointy_peaks.tres` | Rune's tip from the blog: halve the gully weight and double the strength for sharper peaks. |

Save your own with the Inspector's resource menu (**Save As…**).

## Stable vs. Original hash

The original Shadertoy picks its random gully layout with a float-based hash. On a GPU that hash depends on 32-bit rounding. It gives different terrain on different hardware, on the CPU, and far from the origin. That's fine for a Shadertoy, but a problem for terrain you bake and ship. So **Hash Mode** has two options:

- **Stable** (default): an integer hash ([pcg2d](https://jcgt.org/published/0009/03/02/)). Bit-for-bit the same everywhere, works at any distance, and supports **Random Seed**.
- **Original Shadertoy**: the exact hash from wXcfWn's Common tab. With seed 0 it matches the Shadertoy.

The erosion math is identical in both modes; only the random layout differs.

![Original vs stable hash](docs/images/hash_modes.png)

## Using the filter in your own shaders

The erosion functions are in a Godot shader include. You can use them in any spatial, canvas_item or other shader:

```glsl
#define HASH_MODE 0  // optional: 0 = stable (default), 1 = original Shadertoy hash
#include "res://addons/terrain_erosion_filter/shaders/erosion_filter.gdshaderinc"

// p: position in filter units. n: height (x) and slope (yz). fade: -1 valleys .. +1 peaks.
float ridge;
vec4 h = erosion_filter(p, n, fade,
		0.22, 0.5, 1.5, vec4(0.1, 0.0, 0.1, 2.0), vec4(1.25, 1.25, 2.8, 1.5), vec2(0.7, 1.0),
		0.15, 5, 2.0, 0.5, 0.7, 0.5, /*seed*/ 0.0, ridge);
float eroded_height = n.x + h.x;   // h.yz = slope change, h.w = magnitude
```

`addons/terrain_erosion_filter/shaders/erosion_preview.gdshader` is a complete example: it erodes a PlaneMesh in the vertex shader. Note that heights computed in a shader are only visual. Terrain3D's collision, navigation and `get_height()` read the baked heightmap, which is why baking is the main workflow.

## Scripting

```gdscript
var baker := Terrain3DErosionBaker.new()
baker.terrain = $Terrain3D
baker.settings = preload("res://addons/terrain_erosion_filter/presets/shadertoy_default.tres")
baker.region_from = Vector2i(-2, -2)
baker.region_to = Vector2i(1, 1)
add_child(baker)
baker.generate()        # or baker.erode_existing()
```

Lower level: `ErosionFilterGPU.new().run(params, size)` and `ErosionFilterCPU.new().run(params, size)` return raw height and ridge arrays. `params` comes from `ErosionFilterSettings.pack_params()`.

## Parameters

Every parameter has a tooltip in the Inspector. The full guide, with the Shadertoy names for each, is in **[docs/parameters.md](docs/parameters.md)**.

## How it works (short version)

For each point, the filter lays down stripes that run downhill (along the terrain's slope). Each cell of a randomized grid rotates the stripes around its own pivot, and neighboring cells are blended smoothly. Rune calls this *Phacelle noise*. Each octave adds smaller gullies that follow the slope of the previous ones, which gives the branching. Gullies fade out toward peaks and valleys so ridgelines stay sharp and valley floors stay flat. Because every point is computed on its own, it's fast, parallel and tileable. For the real explanation, read [Rune's blog post](https://blog.runevision.com/2026/03/fast-and-gorgeous-erosion-filter.html).

## How faithful is the port?

- `erosion_filter()` and `phacelle_noise()` are line-for-line translations of the Shadertoy's Buffer A.
- With the *original* hash and seed 0, our compute shader reproduces Buffer A's `Heightmap()` to within 6×10⁻⁸ (32-bit float precision) on a 128×128 test grid. The Shadertoy's decorative tree bumps aren't included.
- The GPU shader and the GDScript CPU fallback agree to within 0.1 mm in stable mode.
- Not ported: the Shadertoy's raymarched rendering (sky, water, trees, camera animation). Godot and Terrain3D handle rendering. The preview shader borrows its color palette and drainage lines.

## Troubleshooting

- **"Terrain3D is not installed"**: install and enable Terrain3D, then restart the editor.
- **Nothing visible after baking**: check where the camera is. Generated terrain is centered on height 0 and spans the chosen regions.
- **Changes lost after reopening**: set the Terrain3D *Data Directory*, then save the scene after baking.
- **Slow bake**: you're on the CPU path (the Output panel says so). Use the Forward+ or Mobile renderer, or bake fewer regions.
- **Stair-steps or noise in fine detail**: the smallest gullies are below the vertex spacing; see [Choosing a world scale](#choosing-a-world-scale).

## Contributing

Issues and PRs are welcome. The erosion code is shared by the compute shader and the shader include: edit the block between the `BEGIN/END SHARED ERODE CODE` markers in `shaders/erosion_filter.glsl`, run `python3 tools/sync_shaders.py`, and mirror any change in `erosion_filter_cpu.gd`. Tests are in `tests/` (see the header of each file for how to run them).

## License

[Mozilla Public License 2.0](LICENSE), the same license as Rune Skovbo Johansen's original. Inigo Quilez's gradient noise is MIT-licensed; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
