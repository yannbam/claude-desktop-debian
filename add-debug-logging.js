#!/usr/bin/env node
/**
 * Add debug logging to Claude Desktop's Electron app for Code window handling
 *
 * This script patches .vite/build/index.js to add console.error statements
 * that trace how Claude Code URLs are handled:
 * - yg() function: validates if URL is a Claude Code URL
 * - setWindowOpenHandler: intercepts window.open requests
 * - pae() function: checks for existing Code window
 * - Bg() function: fallback to open in external browser
 *
 * Usage: node add-debug-logging.js
 * Run from: build/electron-app/app.asar.contents/
 */

const fs = require('fs');
const path = require('path');

const INDEX_FILE = path.join(__dirname, 'build/electron-app/app.asar.contents/.vite/build/index.js');

console.log('Adding debug logging to:', INDEX_FILE);

let code = fs.readFileSync(INDEX_FILE, 'utf8');
let changesMade = 0;

// 1. Add debug to yg function (URL validator for Claude Code)
// Original: yg=t=>Fs(t.host)&&t.pathname.split("/")[1]===qa.Code
const originalYg = 'yg=t=>Fs(t.host)&&t.pathname.split("/")[1]===qa.Code';
const debugYg = `yg=t=>{
  const _h=Fs(t.host),_p=t.pathname.split("/")[1],_c=_p===qa.Code;
  console.error("[CLAUDE-CODE-DEBUG] yg check: host=",t.host,"hostOk=",_h,"pathPart=",_p,"qa.Code=",qa.Code,"isMatch=",_c);
  return _h&&_c
}`.replace(/\n\s*/g, ''); // Minify

if (code.includes(originalYg)) {
  code = code.replace(originalYg, debugYg);
  console.log('✓ [1/4] Added yg() debug logging');
  changesMade++;
} else if (code.includes('[CLAUDE-CODE-DEBUG] yg check')) {
  console.log('⊘ [1/4] yg() already patched');
} else {
  console.log('✗ [1/4] yg() pattern not found!');
}

// 2. Add debug to setWindowOpenHandler entry point
// Original: if(yg(u)&&!c){const l=pae()
const originalHandler = 'if(yg(u)&&!c){const l=pae()';
const debugHandler = `console.error("[CLAUDE-CODE-DEBUG] setWindowOpenHandler called, url:",s,"host:",u.host,"pathname:",u.pathname,"isCodeURL:",yg(u),"hasSpecialParam:",c);if(yg(u)&&!c){console.error("[CLAUDE-CODE-DEBUG] Code URL detected! Looking for existing window...");const l=pae();console.error("[CLAUDE-CODE-DEBUG] Existing Code window:",l?"FOUND":"NOT FOUND")`;

if (code.includes(originalHandler)) {
  code = code.replace(originalHandler, debugHandler);
  console.log('✓ [2/4] Added setWindowOpenHandler debug logging');
  changesMade++;
} else if (code.includes('[CLAUDE-CODE-DEBUG] setWindowOpenHandler called')) {
  console.log('⊘ [2/4] setWindowOpenHandler already patched');
} else {
  console.log('✗ [2/4] setWindowOpenHandler pattern not found!');
}

// 3. Add debug to fallback (external browser open via Bg)
// Original: return Bg(s),{action:"deny"}}
const originalFallback = 'return Bg(s),{action:"deny"}}';
const debugFallback = 'console.error("[CLAUDE-CODE-DEBUG] Falling through to external browser:",s);return Bg(s),{action:"deny"}}';

if (code.includes(originalFallback)) {
  code = code.replace(originalFallback, debugFallback);
  console.log('✓ [3/4] Added fallback debug logging');
  changesMade++;
} else if (code.includes('[CLAUDE-CODE-DEBUG] Falling through')) {
  console.log('⊘ [3/4] Fallback already patched');
} else {
  console.log('✗ [3/4] Fallback pattern not found!');
}

// 4. Verify and save
const debugCount = (code.match(/\[CLAUDE-CODE-DEBUG\]/g) || []).length;
console.log(`\n[4/4] Total debug statements in file: ${debugCount}`);

if (changesMade > 0) {
  fs.writeFileSync(INDEX_FILE, code);
  console.log(`\n✓ Saved ${changesMade} changes to index.js`);
  console.log('\nNext steps:');
  console.log('  1. Repack asar: cd build/electron-app && npx asar pack app.asar.contents app.asar');
  console.log('  2. Build deb:   ./build.sh --skip-download');
  console.log('  3. Run app and check console for [CLAUDE-CODE-DEBUG] messages');
} else {
  console.log('\nNo changes made (file may already be patched or patterns changed)');
}
