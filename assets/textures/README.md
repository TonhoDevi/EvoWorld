# Texture provenance and validation evidence

The runtime terrain, water, vegetation and creatures are palette-driven procedural materials.
The active shaders in `src/shaders/` contain no texture sampler and no external texture is
shipped.

Visual evidence screenshots are stored in `docs/screenshots/` and are not used
by runtime materials.

Future texture additions should:

- prefer a small original palette or original low-resolution image;
- document source, author, revision and license;
- use nearest/nearest_mipmap_nearest filtering for intentional low-resolution PS1 styling;
- distinguish sRGB color maps from data maps;
- check dimensions, alpha, palette and in-game repetition before approval;
- be recorded in `docs/RENDERING.md`.
