# Seamline architecture map

The local Floorplan map covers display discovery, physical alignment, pointer handling, calibration guides, local profiles, packaging and tests. The [main README](../../README.md) covers installation, permissions, calibration and removal.

With the Floorplan skill installed, open the repository root in Codex and ask `$floorplan` to generate and open the map. After editing, ask `$floorplan --refresh` to update it. To reopen a generated map, open `floorplan/index.html` from the repository root or run `node floorplan/serve.mjs` and visit the printed local URL for interactive questions.

Keep the generated `floorplan/` directory, descriptions, notes and worksheets local. Only this guide belongs in Git.
