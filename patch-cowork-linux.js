#!/usr/bin/env node
/**
 * patch-cowork-linux.js
 *
 * Patches Claude Desktop's index.js to enable the Cowork feature on Linux.
 * The Cowork feature (internal codename: "chillingSloth") is darwin-only by default.
 *
 * STATUS: WORK IN PROGRESS - Not integrated into build.sh yet
 *
 * What it does:
 * 1. Patches qWe() (chillingSlothFeat) - Returns "supported" on Linux
 * 2. Patches zWe() (quietPenguin) - Returns "supported" on Linux (optional)
 *
 * Usage:
 *   node patch-cowork-linux.js <path-to-index.js>
 *
 * Note: Run AFTER prettier formatting for reliable pattern matching.
 *
 * Background:
 * - "Echo" = UI layer (tray bubble, dashboard, notifications)
 * - "chillingSloth" = Backend feature (git worktrees, sessions)
 * - The sidebar tabs (Chat/Code/Cowork) are rendered by Claude's web UI
 * - The Electron app reports feature availability via z1() function
 * - chillingSlothFeat determines if Cowork is available
 */

const fs = require('fs');
const path = require('path');

// Get input file from args
const inputFile = process.argv[2];
if (!inputFile) {
  console.error('Usage: node patch-cowork-linux.js <path-to-index.js>');
  process.exit(1);
}

console.log(`Reading ${inputFile}...`);
let content = fs.readFileSync(inputFile, 'utf8');
const originalLength = content.length;

// Track patches applied
let patchCount = 0;

// =============================================================================
// PATCH 1: qWe() - chillingSlothFeat - Enable on Linux
// =============================================================================
// Original (after prettier):
//   function qWe() {
//     return process.platform !== "darwin"
//       ? { status: "unavailable" }
//       : { status: "supported" };
//   }
//
// We want to return "supported" for Linux as well

const qWePattern = /function qWe\(\)\s*\{\s*return process\.platform\s*!==\s*"darwin"\s*\?\s*\{\s*status:\s*"unavailable"\s*\}\s*:\s*\{\s*status:\s*"supported"\s*\};\s*\}/;

const qWeReplacement = `function qWe() {
  // LINUX PATCH: Enable chillingSlothFeat (Cowork) on Linux
  if (process.platform === "linux") {
    return { status: "supported" };
  }
  return process.platform !== "darwin"
    ? { status: "unavailable" }
    : { status: "supported" };
}`;

if (qWePattern.test(content)) {
  content = content.replace(qWePattern, qWeReplacement);
  console.log('✓ Patch 1: qWe() (chillingSlothFeat) - enabled for Linux');
  patchCount++;
} else {
  console.error('✗ Patch 1: qWe() pattern not found!');
  console.error('  Note: This patch requires prettier-formatted code.');
}

// =============================================================================
// PATCH 2: zWe() - quietPenguin - Enable on Linux (optional)
// =============================================================================
// Original (after prettier):
//   function zWe() {
//     return process.platform !== "darwin"
//       ? { status: "unavailable" }
//       : { status: "supported" };
//   }
//
// This may be needed for full Cowork functionality

const zWePattern = /function zWe\(\)\s*\{\s*return process\.platform\s*!==\s*"darwin"\s*\?\s*\{\s*status:\s*"unavailable"\s*\}\s*:\s*\{\s*status:\s*"supported"\s*\};\s*\}/;

const zWeReplacement = `function zWe() {
  // LINUX PATCH: Enable quietPenguin on Linux
  if (process.platform === "linux") {
    return { status: "supported" };
  }
  return process.platform !== "darwin"
    ? { status: "unavailable" }
    : { status: "supported" };
}`;

if (zWePattern.test(content)) {
  content = content.replace(zWePattern, zWeReplacement);
  console.log('✓ Patch 2: zWe() (quietPenguin) - enabled for Linux');
  patchCount++;
} else {
  console.error('✗ Patch 2: zWe() pattern not found!');
  console.error('  Note: This patch requires prettier-formatted code.');
}

// =============================================================================
// Write output
// =============================================================================
if (patchCount > 0) {
  // Backup original
  const backupPath = inputFile + '.cowork-backup';
  if (!fs.existsSync(backupPath)) {
    fs.copyFileSync(inputFile, backupPath);
    console.log(`Created backup: ${backupPath}`);
  }

  fs.writeFileSync(inputFile, content);
  console.log(`\nPatched ${inputFile}`);
  console.log(`  Original size: ${originalLength} bytes`);
  console.log(`  New size: ${content.length} bytes`);
  console.log(`  Patches applied: ${patchCount}/2`);
} else {
  console.error('\nNo patches applied! Check the patterns.');
  console.error('Make sure the file has been formatted with prettier first.');
  process.exit(1);
}
