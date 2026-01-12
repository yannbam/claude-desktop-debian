# Claude Desktop for Debian

Repackages Claude Desktop (macOS) for Debian/Ubuntu Linux.

## Onboarding - MUST READ

1. **DEV_DOCS.md** - Architecture, file structure, patches, build defaults
2. **patch-claude-code-linux.js** - The Claude Code CLI patch (understand what it does)

## Working Notes

Use **DEV_SCRATCHPAD.md** for jotting down insights, discoveries, and work-in-progress notes during sessions. Transfer stable knowledge to DEV_DOCS.md before session end.

## Build

```bash
# Default: DMG source, prettier enabled, Claude Code patch enabled
./build.sh

# Skip extraction, just repack
./build.sh --repack-only

# Use Windows source instead
./build.sh --use-exe
```

## Key Files

- `build.sh` - Main build script
- `patch-claude-code-linux.js` - Claude Code CLI patch for Linux
- `DEV_DOCS.md` - Developer documentation
- `DEV_SCRATCHPAD.md` - Working notes (ephemeral)
