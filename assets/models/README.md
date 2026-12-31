# Low-poly model provenance

No downloaded, paid, scanned or third-party 3D model is used.

`src/3d/world_3d.gd` builds all runtime geometry procedurally:

- a continuous faceted terrain `ArrayMesh` with a surrounding ocean;
- a compact faceted quadruped creature mesh with ears, muzzle, eyes, legs and tail;
- a pooled close-up mammal, reptile or bird rig with articulated limbs and head;
- ten habitat meshes including pine, acacia, reeds, rock and cactus;
- a low-polygon selection ring.

Creature LODs and habitat meshes are reused through `MultiMeshInstance3D`; there is no model
duplication per entity. The geometry, proportions, palette and transformations are original
EvoWorld project data.

If a binary model is added later, record the exact source and revision, author, license, notice,
edits, scale, pivot and runtime format here and in `docs/RENDERING.md`.
