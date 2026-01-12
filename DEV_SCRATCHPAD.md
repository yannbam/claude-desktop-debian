# DEV_SCRATCHPAD.md

Working notes for Claude Desktop Debian development.

## Session 97581287 (2025-01-12)

### Patch Investigation - New Version

Ran `patch-claude-code-linux.js` on new build:
- ✓ Patch 1 (getStatus): Applied successfully
- ✗ Patch 2 (getBinaryPathIfReady): Pattern not found
- ✗ Patch 3 (--verbose): Pattern not found

**Root cause**: Code is more minified/different structure in new version.

#### New Pattern for getBinaryPathIfReady (line 86504-86506)

Old pattern expected multi-line with whitespace:
```javascript
async getBinaryPathIfReady() {
    return (await this.binaryExists(this.requiredVersion))
      ? this.getBinaryPath(this.requiredVersion)
      : null;
  }
```

New pattern is single line (after beautify):
```javascript
async getBinaryPathIfReady() {
    return await this.binaryExists(this.requiredVersion) ? this.getBinaryPath(this.requiredVersion) : null
}
```

Key differences:
- No parentheses around `await this.binaryExists(...)`
- Single line ternary
- No semicolon at end

#### New Pattern for CLI args (line 90297-90298)

Old pattern:
```javascript
z = B ? [...s, ...L] : [...s, o, ...L];
      this.logForDebugging(
```

New pattern (beautified):
```javascript
z = B ? [...s, ...L] : [...s, o, ...L];
this.logForDebugging(B ? `Spawning Claude Code native binary...
```

Key differences:
- No extra indentation
- `this.logForDebugging(` immediately followed by condition, not newline

### Cowork Feature Investigation

**Status**: NOT FOUND in this build (version from 2025-01-12)

Searched in:
- `.vite/build/index.js` (main process) - No results
- `.vite/renderer/main_window/assets/*.js` - No results
- All `.js` files in extracted app.asar - No results

Search terms tried:
- `cowork`, `Cowork`, `COWORK`
- `co-work`, `co_work`
- `pair`, `collaborate`, `together`
- `screenshare`, `broadcast`, `spectate`

**Hypothesis**: Cowork might be:
1. A future feature not yet shipped in desktop app
2. Server-side/backend feature only
3. Called something different internally (e.g., "session sharing"?)
4. macOS-specific feature not in this version

**TODO**: Ask janbam where they heard about Cowork to get more context.

### Key File Locations

After beautify, important line numbers in `index.js`:
- `getStatus()`: ~86488-86495
- `getBinaryPathIfReady()`: ~86504-86506
- `prepare()`: ~86507-86572
- CLI spawn logic: ~90285-90322
- `logForDebugging()`: ~90328

### Patch Fix - COMPLETED

Updated `patch-claude-code-linux.js` to handle new version patterns:

**Patch 2 fix**: Made regex handle optional parentheses around the await:
```javascript
// Old: \(await this\.binaryExists...\)
// New: \(?await this\.binaryExists...\)?
```

**Patch 3 fix**: Made whitespace matching more flexible:
```javascript
// Old: \s*\n(\s*this\.logForDebugging
// New: \s*(this\.logForDebugging
```

**Test results (on beautified index.js)**:
```
✓ Patch 1: getStatus() - added Linux early return
✓ Patch 2: getBinaryPathIfReady() - added Linux CLI path
✓ Patch 3: Added --verbose flag for Linux
Patches applied: 3/3
```

### Build.sh Changes

**DMG is now the default source** (previously Windows EXE):
- Changed `USE_DMG=false` → `USE_DMG=true` in defaults
- Added `--use-exe, -e` flag to opt back into Windows source

**Prettier is now enabled by default**:
- Changed `RUN_PRETTIER=false` → `RUN_PRETTIER=true` in defaults
- Added `--no-prettier` flag to disable

**Reasoning**: macOS DMG is cleaner source. Prettier makes JS readable for debugging/patching.

### Prettier vs js-beautify

Both formatters work with the patch:
- **js-beautify**: 99K lines
- **prettier**: 124K lines (more verbose formatting)

Build.sh already has `--prettier` flag that runs `prettier --write --parser babel` on JS files.

### Next Steps

1. ~~Update patch regexes to match new patterns~~ ✓ DONE
2. ~~Test updated patches on beautified file~~ ✓ DONE
3. ~~Test with prettier instead of js-beautify~~ ✓ DONE (3/3 patches work)
4. ~~Make DMG the default in build.sh~~ ✓ DONE
5. ~~Integrate Claude Code patch into build.sh~~ ✓ DONE
   - Calls `patch-claude-code-linux.js` (kept as separate file)
   - `PATCH_CLAUDE_CODE=true` by default
   - `--no-claude-code-patch` flag to disable
6. Test full build end-to-end
7. Continue investigating Cowork when more info available
