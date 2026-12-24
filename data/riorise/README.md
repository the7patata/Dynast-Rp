# RioRise water geometry — isolated integration staging

This folder is intentionally separate from the active game scene.

## Source data
Copy `RioRise_analise_derivada/water_surfaces.geojson` from the audit package into this folder as `water_surfaces.geojson`.

The file contains 59 four-vertex water polygons derived from the readable `FTUE_water.dat` source. The coordinates are GTA SA world coordinates. No protected RSEC/VER2 container was decoded.

## Runtime use
After the matching world/map has been imported and its coordinate origin verified, call:

```gdscript
var result := RioRiseWaterImporter.import_surfaces(self)
print(result)
```

The importer creates transparent water mesh surfaces only. It does not create terrain, buildings, collisions, or a playable map. Do not enable it in the current small prototype scene until the GTA-world coordinate alignment is established; source bounds extend roughly from -3004 to 3000 on X and -3000 to 3000 on Y.

## Status
- Source data recovered: 59 water quads.
- Godot importer script added on the isolated branch.
- Imported in a live Godot runtime: not yet verified (no Godot runtime available in this audit environment).
- Connected to the main scene: not done.
