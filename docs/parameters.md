# Parameter guide

Every setting lives on an `ErosionFilterSettings` resource (the baker's **Settings** slot). The defaults match the Shadertoy's `Heightmap()` function. The right-hand column gives the Shadertoy name for each, in case you're comparing with [wXcfWn](https://www.shadertoy.com/view/wXcfWn) or [Rune's blog post](https://blog.runevision.com/2026/03/fast-and-gorgeous-erosion-filter.html).

"Filter units" are the Shadertoy's own coordinate space. **World Scale** turns them into meters.

## Mapping (Godot / Terrain3D only)

| Setting | Default | What it does |
|---|---|---|
| World Scale | `1000` m | Meters per filter unit. Scales the whole effect, horizontally and vertically, so slopes stay the same. |
| Vertical Scale | `1.0` | Exaggerates heights after erosion (Generate mode). 1.0 keeps the slopes the filter was tuned for. |
| Height Offset | `0` m | Added to generated heights. Generated terrain is centered on 0. |
| Random Seed | `0` | Picks a different terrain and gully layout. 0 matches the Shadertoy. |
| Hash Mode | Stable | *Stable* is identical on every machine and at any distance. *Original Shadertoy* is the exact original hash; see the README. |

## Base terrain (Generate mode)

This is the pre-erosion terrain: fractal gradient noise, as in the Shadertoy.

| Setting | Default | Shadertoy name | What it does |
|---|---|---|---|
| Terrain Frequency | `3.0` | `HEIGHT_FREQUENCY` | Inverse horizontal size of the hills. |
| Terrain Amplitude | `0.125` | `HEIGHT_AMP` | Height of the hills, in filter units. |
| Terrain Octaves | `3` | `HEIGHT_OCTAVES` | Layers of smaller bumps. |
| Terrain Lacunarity | `2.0` | `HEIGHT_LACUNARITY` | Frequency multiplier per octave. |
| Terrain Gain | `0.1` | `HEIGHT_GAIN` | Amplitude multiplier per octave. The low value keeps the input smooth, which the erosion likes. |
| Terrain Height Offset | `(-0.65, 0)` | `TERRAIN_HEIGHT_OFFSET` | **x**: whether erosion lowers (−1) or raises (+1) the terrain overall, in proportion to erosion strength. **y**: blends toward raising valleys and lowering peaks only, which keeps the terrain's minimum and maximum roughly where they were. |

## Erosion

| Setting | Default | Shadertoy name | What it does |
|---|---|---|---|
| Scale | `0.15` | `EROSION_SCALE` | Size of the largest gullies, both horizontal and vertical. |
| Strength | `0.22` | `EROSION_STRENGTH` | Depth of all octaves. Because gullies steer later gullies, it also changes their directions. |
| Gully Weight | `0.5` | `EROSION_GULLY_WEIGHT` | 0 sharpens peaks and valleys with almost no gullies; 1 gives full gullies but rounder peaks. For pointy peaks, lower this and raise Strength by the inverse amount (e.g. 0.25 and 0.44). |
| Detail | `1.5` | `EROSION_DETAIL` | Lower values keep small gullies on steep slopes only; higher values spread them everywhere. |
| Rounding | `(0.1, 0, 0.1, 2)` | `EROSION_ROUNDING` | **x**: ridge rounding. **y**: crease (valley-line) rounding. **z**: multiplier for the input terrain. Lower it if your input terrain is much larger-scale than the gullies. **w**: per-octave multiplier. Set it equal to Lacunarity for even rounding across octaves. |
| Onset | `(1.25, 1.25, 2.8, 1.5)` | `EROSION_ONSET` | How quickly gullies kick in as the slope increases away from ridges and creases. **x**: input terrain. **y**: each gully octave. **z** and **w**: the same, for the ridge map only. |
| Assumed Slope | `(0.7, 1)` | `EROSION_ASSUMED_SLOPE` | **x**: a pretend slope steepness. **y**: how much it replaces the real slope (0 to 1). Assuming a slope often works better than the real one, because the final terrain can look very different from the input. |
| Cell Scale | `0.7` | `EROSION_CELL_SCALE` | Size of the random cells relative to the stripes. Smaller gives grainier gullies; larger gives longer gullies, but too large curls them off the slope. Values near 1 work well. Small changes can shift the layout abruptly, so avoid animating it. |
| Normalization | `0.5` | `EROSION_NORMALIZATION` | How strongly the stripe pattern is normalized. Higher values give crisper gullies but can create loops where ridges and creases meet at a point. |
| Octaves | `5` | `EROSION_OCTAVES` | Levels of branching, each one smaller. |
| Lacunarity | `2.0` | `EROSION_LACUNARITY` | Size ratio between octaves. |
| Gain | `0.5` | `EROSION_GAIN` | Depth ratio between octaves. |

## Filter existing terrain

| Setting | Default | What it does |
|---|---|---|
| Valley Altitude | `0` | Heights at or below this are treated as valleys: gullies fade into flat floors. |
| Peak Altitude | `0` | Heights at or above this are treated as peaks: gullies fade into sharp ridges. Leave both at 0 to use the terrain's own lowest and highest points. |
| Amount | `1.0` | 0 keeps the original terrain, 1 applies the full erosion, and values above 1 exaggerate it. |

## Baker node (`Terrain3DErosionBaker`)

| Property | What it does |
|---|---|
| Terrain | The Terrain3D node to write into. |
| Settings | An `ErosionFilterSettings` resource. Try the presets in `addons/terrain_erosion_filter/presets/`. |
| Region From / To | Region grid locations (inclusive) for **Generate**. One region covers `region_size × vertex_spacing` meters. |
| Use GPU | Use the compute shader when the renderer supports it. Otherwise it falls back to the CPU automatically. |
| Ridge Map Path | Save the ridge map of each bake (`.exr` keeps full precision, `.png` is an 8-bit preview). Pixel (0, 0) is the corner of the lowest region location. |
| Preview Material | A `ShaderMaterial` using `erosion_preview.gdshader`. It follows the settings live in the editor. |

## Useful relationships

- **Smallest gully width** ≈ `world_scale × scale ÷ lacunarity^(octaves − 1)` meters. Keep it at least 3–4× the Terrain3D vertex spacing.
- **Largest gully width** ≈ `world_scale × scale` meters.
- **Hill size** ≈ `world_scale ÷ terrain_frequency` meters. **Relief** ≈ `world_scale × terrain_amplitude × vertical_scale` meters.
