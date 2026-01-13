# Claude Desktop for Debian - Developer Documentation

## Main Process (Electron backend)

| File                                | Size | Purpose                                                              |
|-------------------------------------|------|----------------------------------------------------------------------|
| .vite/build/index.js                | 2.3M | 🔑 Main entry - all core logic (BrowserWindow, Tray, IPC, auth, MCP) |
| .vite/build/index.pre.js            | 575K | Pre-initialization / bootstrapping                                   |
| .vite/build/mainWindow.js           | 95K  | Main window preload script                                           |
| .vite/build/quickWindow.js          | 84K  | Quick entry window (Cmd+Space popup)                                 |
| .vite/build/aboutWindow.js          | 84K  | About window preload                                                 |
| .vite/build/mainView.js             | 76K  | Main webview preload                                                 |
| .vite/build/mcp-runtime/nodeHost.js | 3.6K | MCP server host runtime                                              |

## Renderer Process (UI)

| File                                            | Size     | Purpose                                      |
|-------------------------------------------------|----------|----------------------------------------------|
| renderer/quick_window/assets/main-*.js          | 334K     | Quick entry UI                               |
| renderer/main_window/assets/main-*.js           | 283K     | Main window shared code                      |
| renderer/main_window/assets/MainWindowPage-*.js | 17K      | Main window page component (titlebar logic!) |
| renderer/find_in_page/assets/*.js               | 286K+28K | Find in page feature                         |

## Key Patches Applied

1. **index.js**: Tray mutex + DBus delay, frame:true patches
2. **MainWindowPage-*.js**: `if(!isWindows && isMainWindow)` → `if(isWindows && isMainWindow)` (enables Linux titlebar)
3. **Claude Code CLI patch** (`patch-claude-code-linux.js`): Uses system CLI instead of downloading binary

## Build Defaults

| Setting | Default | Override Flag |
|---------|---------|---------------|
| Source | macOS DMG (auto-downloads) | `--use-exe` |
| Prettier | enabled | `--no-prettier` |
| Claude Code patch | enabled | `--no-claude-code-patch` |

## Directory Structure

```
downloads/          # Persistent - downloaded installers (DMG/EXE)
build/              # Ephemeral - cleaned each build (except --repack-only)
├── claude-extract/ # Extracted installer contents
├── electron-app/   # Staged Electron app
└── node_modules/   # Local Electron/asar installation
```

## Source Downloads

The build script automatically downloads installers if not present:
- **DMG**: `downloads/Claude.dmg` from `https://claude.ai/api/desktop/darwin/universal/dmg/latest/redirect`
- **EXE**: `downloads/Claude-Setup-*.exe` (architecture-specific)
- Use `--skip-download` to skip downloading even if file exists

## Claude Code CLI Patch

File: `patch-claude-code-linux.js`

Makes Claude Desktop use the system-installed Claude Code CLI instead of trying to download a native binary (which doesn't exist for Linux).

**Patches applied to index.js:**
1. `getStatus()` - Returns Ready immediately on Linux (bypasses binary download)
2. `getBinaryPathIfReady()` - Returns system CLI path instead of null
3. CLI spawn - Adds `--verbose` flag for debugging

**Environment variable:**
- `CLAUDE_CODE_CLI_PATH` - Override the default CLI path

**Key locations in index.js** (after prettier, line numbers approximate):
- `getStatus()`: ~106944
- `getBinaryPathIfReady()`: ~106972
- CLI spawn / args: ~114157

## Cowork Feature

Status: **Not found** in current build (v1.0.1217)

Searched for but not present - may be a future/server-side feature.
