# Low-poly model provenance

No downloaded, paid, scanned or third-party 3D model is used.

`src/3d/world_3d.gd` builds all runtime geometry procedurally:

- a continuous jittered, rolling terrain `ArrayMesh` with smooth shared corner normals;
- a short terrain skirt;
- a compact faceted quadruped creature mesh with ears, muzzle, eyes, legs and tail;
- a reusable grass/bush/tree/food habitat mesh with layered organic canopy lobes;
- a low-polygon selection ring;
- opaque contact-shadow geometry embedded in the creature and habitat meshes.

One creature and one habitat mesh are reused through `MultiMeshInstance3D`; there is no model
duplication per entity. The geometry, proportions, palette and transformations are original
EvoWorld project data.

If a binary model is added later, record the exact source and revision, author, license, notice,
edits, scale, pivot and runtime format here and in `docs/RENDERING.md`.
