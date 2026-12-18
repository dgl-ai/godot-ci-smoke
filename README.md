# Godot CI Smoke — GitHub Actions template for Godot 4.8

Reference project for the lightweight CI used by DGLabs Godot 4.8 game repositories
(`dgl-ai/<slug>`). It contains a minimal playable project, a headless test runner, a Web
export preset and a ready-to-copy GitHub Actions workflow.

Use this repository as the source to bootstrap CI in a new project: copy the files listed
in [Enable CI in a new project](#enable-ci-in-a-new-project).

## Repository layout

```
.github/workflows/godot-ci.yml   CI workflow (copy to every Godot 4.8 project)
project.godot                    Godot 4.8 project, GL Compatibility renderer
export_presets.cfg               "Web" export preset (single-threaded, no GDExtensions)
scenes/main.tscn                 Minimal main scene
scripts/main.gd                  Script covered by the example tests
tests/run_tests.gd               Headless test runner + example tests
icon.png                         Project icon
```

## CI

Workflow: `.github/workflows/godot-ci.yml`.

### When it runs

- `push` and `pull_request` targeting `main` or `develop`.

### Jobs

| Job | What it does |
|---|---|
| `build` | Installs Godot 4.8-stable + 4.8 export templates, imports the project, runs the test suite, exports the Web build and uploads it as an artifact. |
| `lint` | Installs `gdtoolkit` and runs `gdlint` over `scripts/` and `tests/`. Also catches GDScript syntax errors in files that no test loads. |

`build` steps, in order:

1. **Cache Godot binary and export templates** (`actions/cache`). On a cache hit the
   ~67 MB editor binary and the ~1.35 GB `.tpz` templates are not downloaded again; the
   job drops from ~4–5 min to roughly 2 min.
2. **Download Godot 4.8-stable and export templates** on a cache miss, from
   `godotengine/godot-builds` release `4.8-stable`:
   - `Godot_v4.8-stable_linux.x86_64.zip` → `~/.local/bin/Godot_v4.8-stable_linux.x86_64`
   - `Godot_v4.8-stable_export_templates.tpz` → `~/.local/share/godot/export_templates/4.8.stable/`
3. **Import project assets**: `godot --headless --path . --import`.
   Godot exits 0 even when an asset fails to import, so the step fails the job on any
   `ERROR:` / `SCRIPT ERROR:` / `Parse Error` / `Failed to load` line in the import log.
4. **Run tests** (see [Tests](#tests)).
5. **Export Web build**: `godot --headless --path . --export-release "Web" build/web/index.html`,
   then verifies that `index.html`, `index.js`, `index.pck` and `index.wasm` exist and are
   non-empty.
6. **Upload artifact**: `web-build` (`actions/upload-artifact`, 14 days retention) with the
   contents of `build/web/`.

`lint` job:

```bash
pip install "gdtoolkit==4.*"
gdlint scripts tests
```

Remove the `lint` job if a project needs to bypass it, but keep it where possible: it is
the only gate that parses every GDScript file, including scripts no test loads.

### Enable CI in a new project

1. Copy the workflow into the project:

   ```bash
   mkdir -p .github/workflows
   cp path/to/godot-ci-smoke/.github/workflows/godot-ci.yml .github/workflows/godot-ci.yml
   ```

2. Copy the test runner (and adapt the example tests):

   ```bash
   cp -r path/to/godot-ci-smoke/tests .
   ```

3. Make sure the project has a **Web** export preset committed in `export_presets.cfg`
   named exactly `Web` (see [`export_presets.cfg`](export_presets.cfg) in this repo). Its
   `exclude_filter` should skip tests and docs, e.g. `tests/*, tools/*, .github/*, *.md`.
   Export the build with:

   ```bash
   godot --headless --path . --export-release "Web" build/web/index.html
   ```

4. Add `build/` and `.godot/` to `.gitignore`.

5. Push to `main` or open a PR against `main`/`develop`. The run appears under
   **Actions → Godot CI**.

The workflow reads `GODOT_VERSION` from its `env:` block; bump it there (and the cache
key, e.g. `linux-templates-v2`) when moving to a new Godot patch release.

### Tests

The workflow picks the first test mechanism it finds, in this order:

1. **GUT** — if `addons/gut/gut_cmdln.gd` exists:
   `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://test -ginclude_subdirs -gexit`
2. **Project runner** — if `tests/run_tests.gd` exists:
   `godot --headless --path . --script tests/run_tests.gd`
3. **Built-in smoke test** — otherwise the workflow writes a temporary `ci-smoke.gd` that
   loads and instantiates `application/run/main_scene`, pumps two frames and exits non-zero
   if the scene is missing, unloadable or uninstantiable.

In all cases the step also fails when the test log contains `SCRIPT ERROR:` or
`Parse Error`, even if the runner itself exits 0.

#### Adding tests to the project runner

`tests/run_tests.gd` extends `SceneTree`. Every method named `test_*` is discovered and
run; tests may `await`. Exit code is 0 only when at least one test ran and none failed.

```gdscript
extends SceneTree
## Usage: godot --headless --path . --script tests/run_tests.gd

const MAIN_SCENE: String = "res://scenes/main.tscn"

# ... runner boilerplate (see tests/run_tests.gd) ...

# --- Your tests ---

func test_greeting_is_not_empty() -> void:
	var main: Node = load(MAIN_SCENE).instantiate()
	check_true(main.greeting().length() > 0, "greeting is not empty")
	main.free()


func test_async_flow() -> void:
	await process_frame
	check_eq(2 + 2, 4, "math still works")
```

Available assertions (add your own next to them in `run_tests.gd`):

| Helper | Fails when |
|---|---|
| `check_true(condition, message)` | `condition` is false |
| `check_eq(actual, expected, message)` | `actual != expected` |
| `check_not_null(value, message)` | `value == null` |

Run the suite locally exactly as CI does:

```bash
godot --headless --path . --script tests/run_tests.gd
```

### Reproduce the pipeline locally

```bash
# Import assets and surface import errors
godot --headless --path . --import 2>&1 | tee /tmp/import.log
grep -E "^(ERROR|SCRIPT ERROR):|^Parse Error|Failed to load" /tmp/import.log && echo "import errors" || echo "import clean"

# Tests
godot --headless --path . --script tests/run_tests.gd

# Lint (optional)
gdlint scripts tests

# Web export
mkdir -p build/web
godot --headless --path . --export-release "Web" build/web/index.html
ls -lh build/web   # index.html, index.js, index.pck, index.wasm
```

Requirements locally: Godot `4.8.stable` on `PATH` and its export templates installed in
`~/.local/share/godot/export_templates/4.8.stable/` (the official installer or the `.tpz`
from `godotengine/godot-builds`).

## Tests

The example suite covers the main scene instantiation and the `greeting()` script
function; replace it with real project tests.

```bash
godot --headless --path . --script tests/run_tests.gd
# == tests (2) ==
# [PASS] test_greeting_is_not_empty
# [PASS] test_main_scene_instantiates
# == 2 passed, 0 failed ==
```

## License

Internal DGLabs template — no third-party assets.
