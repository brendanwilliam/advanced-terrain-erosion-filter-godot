# Credits

This repository **ports** someone else's technique to Godot and Terrain3D. All of the creative and technical credit for the erosion filter belongs to the people below. If we've missed someone or got something wrong, please open an issue or PR.

## The technique

### Rune Skovbo Johansen ([runevision](https://runevision.com)): author of the Advanced Terrain Erosion Filter

Rune designed the filter ported here: Phacelle noise, stacked faded gullies, separate ridge and crease rounding, the ridge map, and the parameter set. He published it under the Mozilla Public License 2.0.

- Shadertoy: [Advanced Terrain Erosion Filter](https://www.shadertoy.com/view/wXcfWn). **This is the shader this repo ports.**
- Blog post: [Fast and Gorgeous Erosion Filter](https://blog.runevision.com/2026/03/fast-and-gorgeous-erosion-filter.html)
- Video: [youtube.com/watch?v=gsJHzBTPG0Y](https://www.youtube.com/watch?v=gsJHzBTPG0Y)
- Earlier versions: [Clean Terrain Erosion Filter](https://www.shadertoy.com/view/33cXW8)
- Variations: [Mouse-Paint Eroded Mountains](https://www.shadertoy.com/view/sf23W1), [Phacelle Noise Animation](https://www.shadertoy.com/view/t3dyWl)

### Earlier work the technique grew from

Rune credits these Shadertoys as the starting point of the technique. They aren't ported directly here.

- **Clay John**: [Eroded Terrain Noise](https://www.shadertoy.com/view/MtGcWh), the original erosion-noise Shadertoy.
- **Felix Westin (Fewes)**: [Terrain Erosion Noise](https://www.shadertoy.com/view/7ljcRW), which refined Clay John's version. Rune's raymarched rendering is based on it too. Our preview shader's colors come from that rendering, as adapted in wXcfWn's Image tab. The drainage lines are Rune's addition.
- **Inigo Quilez**: [gradient noise with analytic derivatives](https://www.shadertoy.com/view/XdXBRH) (MIT) and the 2D float hash. Both are used by the Shadertoy and by this port's base terrain.
- **Steven Worley**: cellular (Worley) noise, which Phacelle noise's randomized cell layout follows.

## Implementations we used to build and verify this port

- **Luke Mitchell**: [AdvancedTerrainErosion](https://github.com/lpmitchell/AdvancedTerrainErosion), a Burst-compatible C# port (MPL-2.0 / MIT). Before we had the original source, its translation of wXcfWn was our reference. Our GDScript CPU fallback follows it closely. The optional seed offset in the original-hash mode comes from it.
- **bevy_erosion_filter authors**: [bevy_erosion_filter](https://docs.rs/crate/bevy_erosion_filter/latest), a WGSL/Rust port for Bevy. We used it as an independent check of the default parameters.
- **Henry**: an earlier [Godot forum implementation](https://forum.godotengine.org/t/fast-and-gorgeous-erosion-filter/136436) of the basic technique. Thanks for showing it works in Godot.

## Other ports worth knowing about

Rune's blog lists many more implementations (Unity, Unreal, Blender, Houdini, Minecraft, Hytale, Leveller and others) and the people behind them. See the [blog post](https://blog.runevision.com/2026/03/fast-and-gorgeous-erosion-filter.html) for the full, up-to-date list. A few with public links:

- Jens Maier: [Unity Shader Graph version](https://github.com/Jens-Maier/erosionFilter)
- Verday: [Hytale worldgen additions](https://github.com/ItsVerday/Hytale_Worldgen_Additions)
- oovaa8: [Minecraft mod "catto"](https://github.com/oovaa8/catto)
- Jérémy Derlande / Kollapse3D: [Quick Erosion Filter for Blender](https://kollapse3d.gumroad.com/l/nhrvg)
- eetu: [Houdini write-up](https://dailyhip.wordpress.com/2025/07/23/erosion-filter/)
- Ray Gardener: [Leveller 4.4](https://www.daylongraphics.com/support/lev44_upgrade.php)

## Tools this builds on

- **[Terrain3D](https://github.com/TokisanGames/Terrain3D)** by Cory Petkovsek, Roope Palmroos and [contributors](https://github.com/TokisanGames/Terrain3D/graphs/contributors) (MIT).
- **[Godot Engine](https://godotengine.org)** and its contributors (MIT).
- **Mark Jarzynski and Marc Olano**: [Hash Functions for GPU Rendering](https://jcgt.org/published/0009/03/02/) (JCGT 2020). The `pcg2d` hash behind the Stable hash mode comes from this paper.

## This port

- [brendanwilliam](https://github.com/brendanwilliam): maintainer.
- The initial port was written with the help of Claude (Anthropic).

Contributions are welcome. Add yourself here when you send a PR.
