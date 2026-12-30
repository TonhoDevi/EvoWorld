# EvoWorld 3D rendering

## Visual direction

The runtime presentation is an original PS2-era, low-poly isometric world. It prioritizes
readable silhouettes and a restrained natural palette over photorealism. The active target
remains Godot Compatibility (`gl_compatibility` / OpenGL3); no rendering feature depends on
Forward+, Mobile-only effects, external models, or third-party textures.

The principal palette is:

| Role | Approximate RGB |
|---|---|
| Deep ocean | `#091E3A` |
| Fresh water | `#2B8EA9` |
| Beach | `#CCB274` |
| Grass | `#6CA44F` |
| Forest | `#386E3D` |
| Dryland | `#A1844F` |
| Food fruit | `#EF6E1E` |
| Creature accent | genome/sex tint with a warm or cool fixed palette |

Faceting, ordered dither, matte roughness, compact silhouettes and distance fog carry the
visual style. Fine texture detail and post-processing are intentionally absent.

## Ownership and integration

`src/3d/world_3d.gd` only observes `WorldGrid` and `CreatureSystem`; it never applies biological
rules. `main.gd` remains the owner of simulation and interaction.

The renderer keeps three baseline world draw surfaces:

1. `ContinuousEcologicalGrid`: one merged terrain `ArrayMesh`;
2. `RenewableFoodInstances`: one habitat/food `MultiMesh`;
3. `CreatureInstances`: one creature `MultiMesh`.

`SelectedCreatureMarker` is hidden unless a creature is selected. Environment, fog and light
configuration do not create per-cell or per-creature Nodes. This structure intentionally adds
no new baseline draw surface relative to the previous 3D world.

`src/rendering/isometric_preview.tscn` remains a separate preview for the rendering subsystem;
the playable integration is `main.tscn`.

## Terrain and water

The terrain is generated as one continuous faceted surface. Grid corners receive:

- a deterministic horizontal offset of up to `0.18` grid units;
- bilinearly sampled `WorldGrid.height_field` with one global vertical scale;
- shared smooth corner normals instead of one flat normal per grid triangle;
- a color mixed from the terrain cells around the corner;
- a vertex-alpha water mask.

Shared corner data and smooth normals remove the checkerboard edges visible in the original
build. The terrain generator now creates the authoritative macro relief before biome
classification, so forest, grass and dryland retain rolling relief without a second
visual-only height source or per-cell Nodes. Land-water color transitions
are interpolated over the low-poly facets instead of changing abruptly per cell. A short mesh
skirt adds thickness to the island without another draw node.

`src/shaders/water.gdshader` is applied to the complete terrain surface. It reads the water mask,
animates a subtle two-wave height field, mixes deep/shallow water, adds a restrained shoreline
band and quantizes color with a static 4x4 ordered dither. Dry terrain remains opaque and matte.
The shader has no texture, screen, depth or transparency dependency.

## Creatures

The creature mesh is original procedural geometry and is deliberately small:

- faceted elongated body;
- raised head and muzzle;
- two pointed ears;
- four short legs;
- one tail;
- dark eyes and nose;
- an opaque, flattened contact-shadow facet.

All parts are baked into one compact `ArrayMesh` and instanced for up to 1000 creatures.
`CreatureInstances` still uses `MultiMesh` with one transform and one tint per living creature.
Forward orientation follows `last_movement`; the model no longer represents a creature as a
cube.

`src/shaders/creature.gdshader` uses `UV2.y` as a compact part tag for fur, head, muzzle,
features, legs and shadow. Genome/sex tint, size variation, movement and facing remain
deterministic for a fixed seed. The logical position remains fixed-step; renderer-owned
state interpolates it, turns by the shortest yaw path and adds LOD-scaled bob/stride.

## Habitat and food

The habitat/food layer uses one reusable organic plant mesh. Layered crown lobes, a tapered trunk,
grass blades and a shadow are baked into the same low-poly `ArrayMesh`; transform and
per-instance color select the visible role:

- low grass tufts;
- compact bushes;
- taller forest trees;
- orange-fruited renewable food;
- sparse dryland scrub.

The habitat cap is 560 instances and is sampled deterministically, so visual variation does not
grow with a Node per cell. Forest cells favor distinct organic trees; grass and dryland use
fewer, smaller plant forms. Resource amount still controls which cells are shown as food, while
terrain type controls the plant role and scale.

`src/shaders/vegetation.gdshader` reads the instance alpha as a role value and `UV2.y` as a
material-part tag. It applies trunk/fruit/scrub colors, small world-phase sway and ordered
dither. Contact shadows are geometry inside the same surface, avoiding a shadow-map pass.

## Lighting, shadows and atmosphere

The Compatibility renderer uses:

- a warm directional sun;
- cool ambient fill;
- Filmic tonemapping;
- depth fog beginning beyond the central camera view;
- no bloom, SSAO, SSR, volumetric fog or post-process pass;
- no real-time shadow map.

Light shadows are represented as compact opaque geometry embedded in the creature and habitat
meshes. They provide grounding at low resolution without multiplying draw calls, increasing
shadow passes or disabling MultiMesh instancing.

## Instancing and performance budget

The rendering update cadence remains:

- creature target observation: 10 Hz;
- LOD0 visual movement: 60 Hz near the camera; 45 Hz when 500+ creatures are
  simulated;
- LOD1: 24 Hz at medium distance and 18 Hz in global orthographic view;
- LOD2: 18 Hz at global distance;
- resources/habitat: 1 Hz;
- terrain: rebuild only after terrain edits;
- simulation: independent fixed-step clock.

Maximums are exported from `world_3d.gd`:

- `max_creature_instances = 1000`;
- `max_habitat_instances = 560`.

The 3D scene still exposes exactly three baseline render nodes for terrain, habitat/food and
creatures. MultiMesh is retained for the two entity-heavy groups. No per-cell, per-plant or
per-creature Nodes are created.

The 60 FPS budget is 16.67 ms. Performance must be judged with the same population, seed,
OpenGL3 driver, viewport, controls and machine. Movie Maker PNG/encoding time must not be used
as a frame-time result.

At 500+ living creatures, the redundant bottom metrics panel is hidden and the
essential population/run state remains in the top bar. Inspector and Neural Lab
panels appear only when a creature is selected. The Neural Lab subtree itself is
instantiated on demand, rather than retaining a hidden full UI tree in normal play.

## Visual evidence

- Before: `evoworld-3d00000002.png` supplied in the session evidence. It shows the cube
  creatures, flat lakes, hard grid terrain and sparse/dark lighting.
- After: `docs/screenshots/evoworld-visual-after.png`. Captured from the real Godot OpenGL3
  Compatibility renderer at 1280x720 with seed `4242`, a 48x48 temperate world and 1000
  creatures. The setup overlay is closed for the final frame so the world remains inspectable.

The after image is validation evidence, not a runtime texture.

## Shaders

All shaders are original and spatial:

- `water.gdshader`: terrain/water blending, vertex waves, shore foam and dither;
- `vegetation.gdshader`: habitat role colors, sway and dither;
- `creature.gdshader`: model-part colors and subtle visual bob.

They use no sampler, alpha pipeline, screen texture, depth texture, discard or external asset.

## Creature LOD and visibility

Creature rendering uses three instanced surfaces:

- LOD0: 139 triangles, for the selected creature and close camera;
- LOD1: 53 triangles, for medium-distance readable silhouettes;
- LOD2: 19 triangles, for global view and distant groups.

All three levels share the phenotype material and per-instance custom data.
The close-up keeps volume, ears, horns, four legs, tail and eyes; the far mesh
keeps body, head, legs and tail so the animal remains identifiable. The
renderer's membership pass projects each creature against the active camera
and keeps a 16 px culling margin to reduce edge popping. Selection always forces
LOD0 and bypasses visibility culling without changing simulation state.

`World3D.get_render_profile()` reports total, visible, culled, submitted,
LOD0/1/2, estimated triangles, camera zoom and viewport. The simulation still
steps every living creature; only visual submission is view-limited.

## Validation

With the installed portable Godot binary:

```powershell
$Godot = "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64_console.exe"

& $Godot --headless --path . --import
& $Godot --headless --path . --script res://src/rendering/compile_rendering_shaders.gd --quit
& $Godot --headless --path . --script res://tests/test_3d_foundation.gd --quit
& $Godot --headless --path . --quit-after 30 res://main.tscn
& $Godot --path . --rendering-driver opengl3 --disable-vsync --max-fps 0 --fixed-fps 60 `
  --script res://tools/run_frame_profile.gd -- `
  --population 1000 --warmup 120 --frames 300 --budget-ms 16.67
```

For the compile and smoke commands, scan the output for `SHADER ERROR`,
`Shader compilation failed`, `SCRIPT ERROR`, `Parse Error` and `ERROR:`. A zero exit code
alone is insufficient because some Godot resource and runtime errors do not set the process
code.

Real screenshot capture:

```powershell
& $Godot --path . --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 `
  --write-movie docs\screenshots\evoworld-visual-after.png `
  --script res://tools/run_frame_profile.gd -- `
  --population 1000 --warmup 0 --frames 10 --budget-ms 16.67
```

## Provenance and licensing

All runtime meshes, shaders, palette values and contact-shadow geometry are original EvoWorld
procedural work. No external model or texture is shipped.

`assets/models/README.md` documents the mesh families. `assets/textures/README.md` records that
the directory contains no runtime third-party or generated texture; the only PNG is a captured
validation image.

For any future external model or texture, record source, revision, author, license, required
notice, edits, runtime format and filtering before use.
