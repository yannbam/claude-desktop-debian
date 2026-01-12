  Main Process (Electron backend)

  | File                                | Size | Purpose                                                              |
  |-------------------------------------|------|----------------------------------------------------------------------|
  | .vite/build/index.js                | 2.3M | 🔑 Main entry - all core logic (BrowserWindow, Tray, IPC, auth, MCP) |
  | .vite/build/index.pre.js            | 575K | Pre-initialization / bootstrapping                                   |
  | .vite/build/mainWindow.js           | 95K  | Main window preload script                                           |
  | .vite/build/quickWindow.js          | 84K  | Quick entry window (Cmd+Space popup)                                 |
  | .vite/build/aboutWindow.js          | 84K  | About window preload                                                 |
  | .vite/build/mainView.js             | 76K  | Main webview preload                                                 |
  | .vite/build/mcp-runtime/nodeHost.js | 3.6K | MCP server host runtime                                              |

  Renderer Process (UI)

  | File                                            | Size     | Purpose                                      |
  |-------------------------------------------------|----------|----------------------------------------------|
  | renderer/quick_window/assets/main-*.js          | 334K     | Quick entry UI                               |
  | renderer/main_window/assets/main-*.js           | 283K     | Main window shared code                      |
  | renderer/main_window/assets/MainWindowPage-*.js | 17K      | Main window page component (titlebar logic!) |
  | renderer/find_in_page/assets/*.js               | 286K+28K | Find in page feature                         |

  Key Patches Applied

  1. index.js: Tray mutex + DBus delay, frame:true patches
  2. MainWindowPage-*.js: if(!isWindows && isMainWindow) → if(isWindows && isMainWindow) (enables Linux titlebar)