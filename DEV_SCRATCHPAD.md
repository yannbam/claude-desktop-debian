# DEV_SCRATCHPAD.md

Working notes for active development. Jot down insights, discoveries, and observations here during sessions. Transfer stable knowledge to DEV_DOCS.md before session end.

---

## Session 97581287 (2025-01-12)

- Investigated Claude Code patch failures on new version
- Fixed regex patterns for prettier-formatted code
- Integrated patch into build.sh
- Updated build defaults (DMG, prettier, Claude Code patch all enabled)
- Searched for Cowork feature - not found in v1.0.1217

All important info transferred to DEV_DOCS.md.

---

## Session 4627b7b8 (2026-01-13) - Cowork/Echo Investigation

### Version Update
- New DMG available: `Claude (1).dmg` (214MB, Jan 12)
- New version: **1.0.3218** (vs old 1.0.1217)
- Extracted to `/tmp/claude-new/app-contents/`

### Cowork Feature Discovery

**Internal codenames:**
- **"Echo"** = UI layer (tray bubble, dashboard, notifications)
- **"chillingSloth"** = Backend feature (git worktrees, sessions)

**Echo components found:**
- `echoWindows.js` - Preload script with full `echoApi`:
  - Dashboard, Bubble, Activity tracking, Knowledge
  - Proactive notifications, Settings, Auth
  - Menubar/bubble enable/disable
- `EchoTray*.png` - Tray icons (Active, Template variants)

**chillingSloth components:**
- Git worktree management in `~/.claude-worktrees`
- Session-based worktree creation
- chillingSlothLocation setting (default or customPath)

### Darwin-only Checks (index.js after prettier)

| Function | Line | Feature Name | Check |
|----------|------|--------------|-------|
| `qWe()` | 147947 | chillingSlothFeat | `process.platform !== "darwin"` → unavailable |
| `zWe()` | 147981 | quietPenguin | `process.platform !== "darwin"` → unavailable |
| `FWe()` | 147896 | nativeQuickEntry | darwin + macOS 13+ |
| `BWe()` | 147911 | quickEntryDictation | darwin + macOS 14+ |
| `Ege()` | 147960 | yukonSilver | darwin arm64 + macOS 14+ |

### Feature Support Function: `z1()`

Located at line 147986, returns feature availability status:
```javascript
function z1() {
  return {
    nativeQuickEntry: FWe(),
    quickEntryDictation: BWe(),
    customQuickEntryDictationShortcut: hne,
    plushRaccoon: pne(() => hne),
    quietPenguin: pne(zWe),
    chillingSlothFeat: qWe(),  // ← Darwin-only, needs patching
    chillingSlothLocal: UWe(),
    yukonSilver: Ege(),
  };
}
```

### Key Insight

The sidebar tabs (Chat/Code/Cowork) are rendered by the **web UI from Claude's servers**, not the Electron app. The Electron app just reports feature availability. To enable Cowork on Linux:

1. Patch `qWe()` to return `{ status: "supported" }` for Linux
2. Possibly patch `zWe()` (quietPenguin) as well
3. The Echo tray/bubble features may need additional work

### Next Steps

- [x] Create `patch-cowork-linux.js` (draft)
- [ ] Test the patch with new DMG build
- [ ] Verify Cowork tab appears in web UI
- [ ] Investigate Echo window integration if needed
- [ ] Integrate into build.sh when stable

### Session End Notes

**Patch tested successfully:**
```
✓ Patch 1: qWe() (chillingSlothFeat) - enabled for Linux
✓ Patch 2: zWe() (quietPenguin) - enabled for Linux
Patches applied: 2/2
```

**DMG files:**
- `build/Claude.dmg` - v1.0.3218 (new, Jan 12)
- `build/Claude-old-1.0.1217.dmg` - old version backup

**To continue:**
1. Run `./build.sh` with new DMG
2. Manually run `node patch-cowork-linux.js` on the extracted index.js (after prettier)
3. Test if Cowork tab appears in the web UI
4. If successful, integrate patch into build.sh
