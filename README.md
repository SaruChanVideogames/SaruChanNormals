<p align="center">
  <img src="https://raw.githubusercontent.com/SaruChanVideogames/SaruChanNormals/main/media/saruchan_logo.png" width="128" alt="SaruChanVideogames logo">
</p>

<h1 align="center">SaruChanNormals</h1>

<p align="center">
  A Godot addon by <b>SaruChanVideogames</b><br><br>
  <a href="https://buymeacoffee.com/TeiBrito"><img src="https://img.shields.io/badge/Buy%20me%20a%20coffee-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black" alt="Buy Me a Coffee"></a>
</p>

Normal maps for pixel art, made inside Godot. Right-click a sprite sheet, tweak the bevel while a light follows your mouse, and get a pixel-exact normal map next to it. Then light your sprites with it in 2D or 3D.

**Requires Godot 4.4 or newer** (tested on 4.6).

## Install

1. Copy `addons/saruchan_normals` into your project's `addons` folder.
2. *Project › Project Settings › Plugins*: enable **SaruChanNormals**.

## Make a normal map

1. In the FileSystem dock, right-click a PNG › **Generate Normal Map...**
2. Set the grid (*Columns* / *Rows*). Horizontal strips of square frames are detected for you (e.g. 144×48 → 3 columns).
3. Shape it:
   - **Bevel width**: how far from the outline the edge rounds off, in pixels.
   - **Round / Linear**: pillow-like or straight bevel.
   - **Strength**: how steep the normals are.
   - **Brightness detail**: how much the pixel colours add relief.
   - **Edges**: *outline* for characters and props, *clamp* for single tiles, *wrap* for seamless tiles.
4. Move the mouse over the preview to move the light. Tick *Show normal map* to see the raw map.
5. **Generate**. Next to `hero.png` you get:
   - `hero_n.png`: the normal map, same size as the sheet, imported lossless (no mipmaps, never VRAM-compressed).
   - `hero_n.json`: your settings. Generating again starts from them.
   - `hero_canvas.tres`: only if *Also save CanvasTexture (2D)* is ticked.

Normal maps use the OpenGL convention (green up), like Godot. Tick *Invert Y* for DirectX-style maps.

## Use it in 2D

Use the `CanvasTexture` (colour + normal map) as the texture of a `Sprite2D` and add a `PointLight2D` or `DirectionalLight2D`.

## Use it in 3D

Add a **NormalMap3D** node as a child of a `Sprite3D` or `AnimatedSprite3D`, and turn on the sprite's `shaded`. That's it: for every texture the sprite draws (a sheet, the atlas of an `AtlasTexture`, or a single image) it finds `name_n.png` next to it. Textures without one are lit flat.

| Property | What it does |
|---|---|
| `relief` | How much the normals bend the light. 0 = flat, 1 = as generated, 2 = exaggerated. |
| `back_light` | A flat sprite ignores lights behind it. This mirrors them to the front, times this value, so the sprite behaves like a solid body. |
| `green_down` | For DirectX-style normal maps. |
| `alpha_cut` | Pixels below this alpha are cut. |
| `lit_in_editor` | Show the sprite lit in the editor even if `shaded` is only turned on at runtime. |

It follows the sprite's `flip_h`, `flip_v`, billboard mode, `modulate` and `shaded`. In the editor the material is applied straight to the renderer, so nothing is saved into your scene, and regenerated normal maps show up within a second.

**Limits:** alpha is always cut (the sprite's own alpha cut mode is ignored) and the sprite's `material_override` is replaced at runtime.

## Project settings

*Project Settings › Saruchan Normals* (turn on *Advanced Settings* if you don't see it):

| Setting | Default |
|---|---|
| `general/normal_map_suffix` | `_n` |
| `import/force_lossless` | on |
| `output/create_canvas_texture_by_default` | off |

## How the normals are made

The outline of each frame is turned into a height map: a bevel that rises from the transparent edge inwards (a distance transform), plus a little of each pixel's brightness. A Sobel filter turns those heights into normals. Each frame is processed on its own, so sprites touching a frame border still get a clean edge.

## Demo

The repository's `demo` folder (not part of the addon download) has a 2D scene and a 3D scene with procedural art. Open the repository as a Godot project and run it.

## Support

SaruChanNormals is free and MIT licensed. If it saves you time, you can buy me a coffee: https://buymeacoffee.com/TeiBrito ☕

## License

MIT, see `LICENSE`.

## Development

This repository is a Godot project: `addons/saruchan_normals` is the addon, `demo` the demo scenes and `test` some headless checks of the generator:

```bash
godot --headless --path . --script res://test/render_test.gd
godot --headless --path . --script res://test/tile_test.gd
```

They write lit previews to `test/out/`. Only `addons/` goes into release archives (see `.gitattributes`).
