# Third-party notices

The repository as a whole is distributed under the **Mozilla Public License 2.0** (see [LICENSE](LICENSE)). It contains, or is derived from, the components listed below.

## Advanced Terrain Erosion Filter and Phacelle Noise (MPL-2.0)

- Copyright (c) 2025 Rune Skovbo Johansen
- Source: https://www.shadertoy.com/view/wXcfWn
- License: Mozilla Public License, v. 2.0, https://mozilla.org/MPL/2.0/
- Used in: `erosion_filter()` and `phacelle_noise()` in `addons/terrain_erosion_filter/shaders/erosion_filter.glsl`, the generated `erosion_filter.gdshaderinc`, and `addons/terrain_erosion_filter/erosion_filter_cpu.gd`. Also the demonstration logic (base terrain, fade target and height offset) in the same files and in `erosion_preview.gdshader`.

The C# translation in [lpmitchell/AdvancedTerrainErosion](https://github.com/lpmitchell/AdvancedTerrainErosion) (copyright (c) 2026 Luke Mitchell; MPL-2.0 for the derived erosion code, MIT for the rest) was used as a reference while porting.

## Gradient noise with derivatives (MIT)

- Copyright (c) 2017 Inigo Quilez
- Source: https://www.shadertoy.com/view/XdXBRH
- Used in: `noised()` in the files above. The "Original Shadertoy" hash mode also uses the float `hash()` from wXcfWn's Common tab, which follows Inigo Quilez's hash.

```
The MIT License
Copyright © 2017 Inigo Quilez
Permission is hereby granted, free of charge, to any person obtaining a copy of this software
and associated documentation files (the "Software"), to deal in the Software without
restriction, including without limitation the rights to use, copy, modify, merge, publish,
distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the
Software is furnished to do so, subject to the following conditions: The above copyright
notice and this permission notice shall be included in all copies or substantial portions of
the Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A
PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE
LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
DEALINGS IN THE SOFTWARE.
```

## pcg2d hash

The Stable hash mode uses the `pcg2d` function from Mark Jarzynski and Marc Olano, *Hash Functions for GPU Rendering*, Journal of Computer Graphics Techniques 9(3), 2020, https://jcgt.org/published/0009/03/02/. Here it's extended with a seed offset and mapped to [-1, 1].

## Not included

Terrain3D (MIT, https://github.com/TokisanGames/Terrain3D) is a separate dependency that you install yourself. It isn't redistributed in this repository.
