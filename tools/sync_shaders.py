#!/usr/bin/env python3
"""Regenerate erosion_filter.gdshaderinc from the shared block in erosion_filter.glsl.

The compute shader (GLSL 450, used for baking into Terrain3D) and the Godot shading
language include (used for live previews and custom shaders) share the exact same
erosion functions. Edit the block between the BEGIN/END markers in
addons/terrain_erosion_filter/shaders/erosion_filter.glsl, then run:

    python3 tools/sync_shaders.py
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SHADERS = ROOT / "addons" / "terrain_erosion_filter" / "shaders"
SRC = SHADERS / "erosion_filter.glsl"
DST = SHADERS / "erosion_filter.gdshaderinc"

BEGIN = "// BEGIN SHARED ERODE CODE"
END = "// END SHARED ERODE CODE"

HEADER = """// =====================================================================================
// Advanced Terrain Erosion Filter - Godot shading language include
//
// GENERATED FILE - do not edit by hand. Edit the shared block in erosion_filter.glsl and
// run `python3 tools/sync_shaders.py`.
//
// This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
// If a copy of the MPL was not distributed with this file, You can obtain one at
// https://mozilla.org/MPL/2.0/.
//
// ErosionFilter + PhacelleNoise:
//   Advanced Terrain Erosion Filter, copyright (c) 2025 Rune Skovbo Johansen (MPL-2.0)
//   https://www.shadertoy.com/view/wXcfWn
//   Ported to Godot via Luke Mitchell's MPL-2.0 C# translation
//   (https://github.com/lpmitchell/AdvancedTerrainErosion).
// noised(): copyright (c) 2017 Inigo Quilez (MIT), https://www.shadertoy.com/view/XdXBRH
//
// Usage in your own shader:
//   #include "res://addons/terrain_erosion_filter/shaders/erosion_filter.gdshaderinc"
//   float ridge;
//   vec4 h = erosion_filter(p, height_and_slope, fade_target, ... , ridge);
// Define HASH_MODE before including to pick the hash (0 = stable, 1 = original Shadertoy).
// =====================================================================================

#ifndef HASH_MODE
#define HASH_MODE 0
#endif

"""


def main() -> None:
    text = SRC.read_text(encoding="utf-8")
    start = text.index(BEGIN)
    start = text.index("\n", start) + 1
    end = text.index(END)
    body = text[start:end].rstrip() + "\n"
    DST.write_text(HEADER + body, encoding="utf-8")
    print(f"Wrote {DST.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
