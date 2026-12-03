# Audio

The music and sound effects come from Ovani Sound packs, bought by the
project owner. Their license allows shipping the sounds inside the game
(Godot packs them into the build), but not sharing the raw files, so
everything in this folder except this README is ignored by git.

To rebuild it from the pack zips:

```sh
godot --headless --path godot -s res://tools/import_audio.gd -- --from "<folder with the zips>"
godot --headless --path godot --import
```

Then export as usual. The packs it reads, and which file plays where, are
listed at the top of `godot/tools/import_audio.gd`:

- Fantasy UI Sound FX Pack Vol. 1, Weaponry Melee and Ranged Sound FX
  Pack Vol. 1, Medieval Fantasy Sound FX Pack, Foley Footsteps Vol. 1
- Battlefield ambience: Environmental Ambience Sound FX Pack Vol. 3,
  Medieval Fantasy Sound FX Pack Vol. 3
- Fantasy Music Pack, Dark Fantasy Music Pack Vol. 1

Without this folder the game still runs: sound effects fall back to the
ones synthesized in `ui/sfx.gd`, and there is no music or ambience.

Credit is not required by the license, but appreciated: music and sound
effects by Ovani Sound (ovanisound.com).
