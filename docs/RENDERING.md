# EvoWorld 3D rendering

## Visual direction

The runtime presentation is an original low-poly island diorama. It prioritizes
readable silhouettes and a restrained natural palette over photorealism. The active target
remains Godot Compatibility (`gl_compatibility` / OpenGL3); no rendering feature depends on
Forward+, Mobile-only effects, external models, or third-party textures.

The palette follows the ecological classification: warm acacias and dry scrub,
green forest canopies, reeds along wet margins and pale alpine rock. The camera
can move from an overview to an orthographic size of 12 to inspect individuals.

## Ownership and integration

`src/3d/world_3d.gd` only observes `WorldGrid` and `CreatureSystem`; it never applies biological
rules. `main.gd` remains the owner of simulation and interaction.

The renderer separates four layers:

1. `ContinuousEcologicalGrid`: one merged terrain `ArrayMesh`;
2. ten habitat `MultiMesh` groups, including `RenewableFoodInstances`;
3. three creature `MultiMesh` groups, one per level of detail.
4. a pool of up to eight articulated close-up rigs.

`SelectedCreatureMarker` is hidden unless a creature is selected. Environment, fog and light
configuration do not create per-cell or per-creature Nodes.

`src/rendering/isometric_preview.tscn` remains a separate preview for the rendering subsystem;
the playable integration is `main.tscn`.

## Terrain and water

Each ecological cell spans two world units. Sampling `WorldGrid.height_field`
every half cell gives eight triangles per cell. Height is multiplied by 14.
Shared normals blended with face normals keep ridges visible. Creature placement
and camera focus interpolate the same triangle diagonal as the mesh. Picking
refines the first surface crossing so a nearer ridge hides the valley behind it.

At the coast, the mesh covers the seabed at −0.35 and extends out to sea beyond
the editable grid. Vertex alpha carries the water fraction. `UV.x` retains
the original unscaled height even where the mesh covers the seabed. The shader
uses these signals for turquoise shallows, deep blue water, lakes and foam.
Wave displacement is cosmetic and is not part of picking or navigation.

## Creatures

The creature mesh is original procedural geometry and is deliberately small:

- faceted elongated body;
- raised head and muzzle;
- two pointed ears;
- four short legs;
- one tail;
- dark eyes and nose.

Each LOD is a shared `ArrayMesh`, with up to 1000 creatures across the groups.
Forward orientation follows `last_movement`; the model no longer represents a creature as a
cube.

`src/shaders/creature.gdshader` uses `UV2.y` as a compact part tag for fur, head, muzzle,
features, legs and shadow. Genome/sex tint, size variation, movement and facing remain
deterministic for a fixed seed. The logical position remains fixed-step; renderer-owned
state interpolates it, turns by the shortest yaw path and adds LOD-scaled bob/stride.

`DetailedCreatureRig` is promoted for the selected creature and nearby LOD0
creatures below camera size 38. It uses one body, articulated neck, tail and
two or four leg pivots. Mammal, reptile and bird share the same decision-to-pose
contract. `CreaturePresentation` is read-only and maps a real action to breathing,
head direction, body height and stride. The selected rig removes its matching
MultiMesh submission to avoid doubling the body.

The rig never chooses a goal. Mutual attention sets only a transient head pose;
the Utility AI and action state continue owning decisions and movement.

## Habitat and food

Grass, bushes, broadleaf trees, fruit bushes, scrub, pines, acacias, reeds,
rocks and cacti have distinct geometry. Seeded visual hashes choose placement,
rotation, tint and scale independently of simulation RNG. The combined limit
is 560 instances, not a limit on food-bearing cells. Fruit bushes show fruit
above 16% of the local food reserve capacity and revert to ordinary bushes
below that threshold. `UV2.y` identifies the material part for coloring and sway.
The same layout marks tree, pine, acacia and rock cells as blocked for
navigation. Grass, reeds, flowers and low bushes do not form invisible walls.

## Lighting, shadows and atmosphere

The Compatibility renderer uses:

- a directional sun with real-time shadows and time-dependent color;
- cool ambient fill;
- linear tonemapping;
- depth fog beginning beyond the central camera view;
- no bloom, SSAO, SSR or volumetric fog.

Rain cools the light, increases plant motion and adds ripples to water.
Reduced motion stops the wind and animated water effects.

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

The 60 FPS budget is 16.67 ms. Performance must be judged with the same population, seed,
OpenGL3 driver, viewport, controls and machine. Movie Maker PNG/encoding time must not be used
as a frame-time result.

At 500+ living creatures, the redundant bottom metrics panel is hidden and the
essential population/run state remains in the top bar. Inspector and Neural Lab
panels appear only when a creature is selected. The Neural Lab subtree itself is
instantiated on demand, rather than retaining a hidden full UI tree in normal play.

## Visual evidence

OpenGL3, 1280×720, temperate 48×48, seed 4242, 45 initial creatures:
[overview](screenshots/island-4242.png), [orbit](screenshots/island-4242-orbit.png)
and [rain](screenshots/island-4242-rain.png). The [earlier map](screenshots/evoworld-visual-after.png)
uses the previous generator and 1000 creatures. These are not performance comparisons.

The eight-creature close-up uses the same seed, camera, weather and four-pair
arrangement for [mammal](screenshots/creatures-eight-mammal.png),
[reptile](screenshots/creatures-eight-reptile.png) and
[bird](screenshots/creatures-eight-bird.png). Those captures verify plan form
and mutual attention, not animation smoothness from still images.

## Shaders

All shaders are original and spatial:

- `water.gdshader`: terrain/water blending, vertex waves, shore foam and rain rings;
- `vegetation.gdshader`: habitat part colors and sway;
- `creature.gdshader`: model-part colors and subtle visual bob.

They use no texture sampler. The creature shader discards the legacy shadow facet.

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

All runtime meshes, shaders and palette values are original EvoWorld
procedural work. No external model or texture is shipped.

`assets/models/README.md` documents the mesh families. `assets/textures/README.md` records that
the directory contains no runtime third-party or generated texture.

For any future external model or texture, record source, revision, author, license, required
notice, edits, runtime format and filtering before use.
