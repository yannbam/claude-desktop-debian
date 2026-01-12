#!/usr/bin/env node
/**
 * patch-claude-code-linux.js
 *
 * Patches Claude Desktop's index.js to use the system Claude Code CLI
 * instead of trying to download a native binary (which doesn't exist for Linux).
 *
 * Called by build.sh during the build process (PATCH_CLAUDE_CODE=true by default).
 *
 * What it does:
 * 1. getStatus() - Returns Ready immediately on Linux (bypasses binary download check)
 * 2. getBinaryPathIfReady() - Returns system CLI path on Linux
 * 3. CLI spawn - Adds --verbose flag for debugging
 *
 * Usage:
 *   node patch-claude-code-linux.js <path-to-index.js>
 *
 * Environment:
 *   CLAUDE_CODE_CLI_PATH - Override the default CLI path (optional)
 */

const fs = require('fs');
const path = require('path');

// Path to system Claude Code CLI (can be overridden via environment variable)
const CLAUDE_CODE_CLI_PATH = process.env.CLAUDE_CODE_CLI_PATH ||
  '/home/jan/.claude/local/node_modules/@anthropic-ai/claude-code/cli.js';

// Get input file from args
const inputFile = process.argv[2];
if (!inputFile) {
  console.error('Usage: node patch-claude-code-linux.js <path-to-index.js>');
  process.exit(1);
}

console.log(`Reading ${inputFile}...`);
let content = fs.readFileSync(inputFile, 'utf8');
const originalLength = content.length;

// Track patches applied
let patchCount = 0;

// =============================================================================
// PATCH 1: getStatus() - Return Ready on Linux
// =============================================================================
// Original:
//   async getStatus() {
//     if (await this.binaryExists(this.requiredVersion))
//       return (
//         ee.info(`[CCD] Status: ready (version: ${this.requiredVersion})`),
//         Rv.Ready
//       );
//
// We want to add a Linux check at the start that returns Ready immediately

const getStatusPattern = /async getStatus\(\)\s*\{\s*if\s*\(await this\.binaryExists\(this\.requiredVersion\)\)/;
const getStatusReplacement = `async getStatus() {
    // LINUX PATCH: Return Ready immediately on Linux (use system CLI)
    if (process.platform === "linux") {
      ee.info("[CCD] Status: ready (Linux - using system CLI)");
      return Rv.Ready;
    }
    if (await this.binaryExists(this.requiredVersion))`;

if (getStatusPattern.test(content)) {
  content = content.replace(getStatusPattern, getStatusReplacement);
  console.log('✓ Patch 1: getStatus() - added Linux early return');
  patchCount++;
} else {
  console.error('✗ Patch 1: getStatus() pattern not found!');
}

// =============================================================================
// PATCH 2: getBinaryPathIfReady() - Return system CLI path on Linux
// =============================================================================
// Original (new minified format):
//   async getBinaryPathIfReady() {
//     return await this.binaryExists(this.requiredVersion) ? this.getBinaryPath(this.requiredVersion) : null
//   }
//
// We want to return the system CLI path on Linux instead of null

// Pattern handles both old (with parens) and new (without parens) formats
const getBinaryPathPattern = /async getBinaryPathIfReady\(\)\s*\{\s*return\s*\(?await this\.binaryExists\(this\.requiredVersion\)\)?\s*\?\s*this\.getBinaryPath\(this\.requiredVersion\)\s*:\s*null;?\s*\}/;
const getBinaryPathReplacement = `async getBinaryPathIfReady() {
    // LINUX PATCH: Return system CLI path on Linux
    if (process.platform === "linux") {
      const linuxCliPath = "${CLAUDE_CODE_CLI_PATH}";
      ee.info(\`[CCD] Using system CLI on Linux: \${linuxCliPath}\`);
      return linuxCliPath;
    }
    return await this.binaryExists(this.requiredVersion) ? this.getBinaryPath(this.requiredVersion) : null
  }`;

if (getBinaryPathPattern.test(content)) {
  content = content.replace(getBinaryPathPattern, getBinaryPathReplacement);
  console.log('✓ Patch 2: getBinaryPathIfReady() - added Linux CLI path');
  patchCount++;
} else {
  console.error('✗ Patch 2: getBinaryPathIfReady() pattern not found!');
}

// =============================================================================
// PATCH 3: Add --verbose to CLI args on Linux
// =============================================================================
// Original:
//   z = B ? [...s, ...L] : [...s, o, ...L];
//   this.logForDebugging(B ? ...
//
// We want to add --verbose to the args array on Linux
// Pattern is more flexible to handle various whitespace/newline arrangements

const verbosePattern = /(z = B \? \[\.\.\.s, \.\.\.L\] : \[\.\.\.s, o, \.\.\.L\];)\s*(this\.logForDebugging\()/;
const verboseReplacement = `$1
            // LINUX PATCH: Add --verbose flag for debugging
            if (process.platform === "linux") z.push("--verbose");
            $2`;

if (verbosePattern.test(content)) {
  content = content.replace(verbosePattern, verboseReplacement);
  console.log('✓ Patch 3: Added --verbose flag for Linux');
  patchCount++;
} else {
  console.error('✗ Patch 3: --verbose pattern not found!');
}

// =============================================================================
// Write output
// =============================================================================
if (patchCount > 0) {
  // Backup original
  const backupPath = inputFile + '.backup';
  if (!fs.existsSync(backupPath)) {
    fs.copyFileSync(inputFile, backupPath);
    console.log(`Created backup: ${backupPath}`);
  }

  fs.writeFileSync(inputFile, content);
  console.log(`\nPatched ${inputFile}`);
  console.log(`  Original size: ${originalLength} bytes`);
  console.log(`  New size: ${content.length} bytes`);
  console.log(`  Patches applied: ${patchCount}/3`);
} else {
  console.error('\nNo patches applied! Check the patterns.');
  process.exit(1);
}
