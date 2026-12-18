# Changelog

## 1.0.0 - 2026-12-18

First release: a port of Rune Skovbo Johansen's [Advanced Terrain Erosion Filter](https://www.shadertoy.com/view/wXcfWn) to Godot 4.5+ and Terrain3D 1.1+.

- `Terrain3DErosionBaker` node with Generate, Erode Existing and Undo buttons.
- GPU compute shader plus a matching GDScript CPU fallback.
- `ErosionFilterSettings` resource with all the original parameters, plus three presets.
- `erosion_filter.gdshaderinc` for custom shaders, and `erosion_preview.gdshader` for a live preview.
- Ridge map export (EXR/PNG).
- Stable (cross-platform deterministic) and Original Shadertoy hash modes.
