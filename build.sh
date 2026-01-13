#!/bin/bash
set -euo pipefail

# --- Architecture Detection ---
echo -e "\033[1;36m--- Architecture Detection ---\033[0m"
echo "⚙️ Detecting system architecture..."
HOST_ARCH=$(dpkg --print-architecture)
echo "Detected host architecture: $HOST_ARCH"
cat /etc/os-release && uname -m && dpkg --print-architecture

# Set variables based on detected architecture
if [ "$HOST_ARCH" = "amd64" ]; then
    CLAUDE_DOWNLOAD_URL="https://storage.googleapis.com/osprey-downloads-c02f6a0d-347c-492b-a752-3e0651722e97/nest-win-x64/Claude-Setup-x64.exe"
    ARCHITECTURE="amd64"
    CLAUDE_EXE_FILENAME="Claude-Setup-x64.exe"
    echo "Configured for amd64 build."
elif [ "$HOST_ARCH" = "arm64" ]; then
    CLAUDE_DOWNLOAD_URL="https://storage.googleapis.com/osprey-downloads-c02f6a0d-347c-492b-a752-3e0651722e97/nest-win-arm64/Claude-Setup-arm64.exe"
    ARCHITECTURE="arm64"
    CLAUDE_EXE_FILENAME="Claude-Setup-arm64.exe"
    echo "Configured for arm64 build."
else
    echo "❌ Unsupported architecture: $HOST_ARCH. This script currently supports amd64 and arm64."
    exit 1
fi
echo "Target Architecture (detected): $ARCHITECTURE" # Renamed echo
echo -e "\033[1;36m--- End Architecture Detection ---\033[0m"


if [ ! -f "/etc/debian_version" ]; then
    echo "❌ This script requires a Debian-based Linux distribution"
    exit 1
fi

if [ "$EUID" -eq 0 ]; then
   echo "❌ This script should not be run using sudo or as the root user."
   echo "   It will prompt for sudo password when needed for specific actions."
   echo "   Please run as a normal user."
   exit 1
fi

ORIGINAL_USER=$(whoami)
ORIGINAL_HOME=$(getent passwd "$ORIGINAL_USER" | cut -d: -f6)
if [ -z "$ORIGINAL_HOME" ]; then
    echo "❌ Could not determine home directory for user $ORIGINAL_USER."
    exit 1
fi
echo "Running as user: $ORIGINAL_USER (Home: $ORIGINAL_HOME)"

# Check for NVM and source it if found - this may provide a Node.js 20+ version
if [ -d "$ORIGINAL_HOME/.nvm" ]; then
    echo "Found NVM installation for user $ORIGINAL_USER, checking for Node.js 20+..."
    export NVM_DIR="$ORIGINAL_HOME/.nvm"
    if [ -s "$NVM_DIR/nvm.sh" ]; then
        # Source NVM script to set up NVM environment variables temporarily
        # shellcheck disable=SC1091
        \. "$NVM_DIR/nvm.sh" # This loads nvm
        # Initialize and find the path to the currently active or default Node version's bin directory
        NODE_BIN_PATH=""
        NODE_BIN_PATH=$(nvm which current | xargs dirname 2>/dev/null || find "$NVM_DIR/versions/node" -maxdepth 2 -type d -name 'bin' | sort -V | tail -n 1)

        if [ -n "$NODE_BIN_PATH" ] && [ -d "$NODE_BIN_PATH" ]; then
            echo "Adding NVM Node bin path to PATH: $NODE_BIN_PATH"
            export PATH="$NODE_BIN_PATH:$PATH"
        else
            echo "Warning: Could not determine NVM Node bin path."
        fi
    else
        echo "Warning: nvm.sh script not found or not sourceable."
    fi
fi # End of if [ -d "$ORIGINAL_HOME/.nvm" ] check


echo "System Information:"
echo "Distribution: $(grep "PRETTY_NAME" /etc/os-release | cut -d'"' -f2)"
echo "Debian version: $(cat /etc/debian_version)"
echo "Target Architecture: $ARCHITECTURE" 
PACKAGE_NAME="claude-desktop"
MAINTAINER="Claude Desktop Linux Maintainers"
DESCRIPTION="Claude Desktop for Linux"
PROJECT_ROOT="$(pwd)" WORK_DIR="$PROJECT_ROOT/build" APP_STAGING_DIR="$WORK_DIR/electron-app" DOWNLOADS_DIR="$PROJECT_ROOT/downloads" VERSION="" 
echo -e "\033[1;36m--- Argument Parsing ---\033[0m"
BUILD_FORMAT="deb"    CLEANUP_ACTION="no"  TEST_FLAGS_MODE=false  SKIP_DOWNLOAD=false  REPACK_ONLY=false  USE_DMG=true  RUN_PRETTIER=true  PATCH_CLAUDE_CODE=true
while [[ $# -gt 0 ]]; do
    key="$1"
    case $key in
        -b|--build)
        if [[ -z "$2" || "$2" == -* ]]; then              echo "❌ Error: Argument for $1 is missing" >&2; exit 1
        fi
        BUILD_FORMAT="$2"
        shift 2 ;; # Shift past flag and value
        -c|--clean)
        if [[ -z "$2" || "$2" == -* ]]; then              echo "❌ Error: Argument for $1 is missing" >&2; exit 1
        fi
        CLEANUP_ACTION="$2"
        shift 2 ;; # Shift past flag and value
        --test-flags)
        TEST_FLAGS_MODE=true
        shift # past argument
        ;;
        -s|--skip-download)
        SKIP_DOWNLOAD=true
        shift # past argument
        ;;
        -r|--repack-only)
        REPACK_ONLY=true
        shift # past argument
        ;;
        -d|--use-dmg)
        USE_DMG=true
        shift # past argument
        ;;
        -e|--use-exe)
        USE_DMG=false
        shift # past argument
        ;;
        -p|--prettier)
        RUN_PRETTIER=true
        shift # past argument
        ;;
        --no-prettier)
        RUN_PRETTIER=false
        shift # past argument
        ;;
        --no-claude-code-patch)
        PATCH_CLAUDE_CODE=false
        shift # past argument
        ;;
        -h|--help)
        echo "Usage: $0 [--build deb|appimage] [--clean yes|no] [--skip-download] [--repack-only] [--use-exe] [--no-prettier] [--no-claude-code-patch] [--test-flags]"
        echo "  --build: Specify the build format (deb or appimage). Default: deb"
        echo "  --clean: Specify whether to clean intermediate build files (yes or no). Default: no"
        echo "  --skip-download, -s: Skip downloading the installer if it already exists in build/"
        echo "  --repack-only, -r: Skip download and extraction, repack asar from existing app.asar.contents and build package"
        echo "  --use-exe, -e: Use Windows .exe source instead of macOS DMG (default is DMG)"
        echo "  --use-dmg, -d: (Default) Use macOS DMG (auto-downloads if not present)"
        echo "  --prettier, -p: (Default) Run prettier on extracted JS files for readability"
        echo "  --no-prettier: Disable prettier formatting"
        echo "  --no-claude-code-patch: Disable Claude Code CLI patch for Linux"
        echo "  --test-flags: Parse flags, print results, and exit without building."
        exit 0
        ;;
        *)            echo "❌ Unknown option: $1" >&2
        echo "Use -h or --help for usage information." >&2
        exit 1
        ;;
    esac
done

# Validate arguments
BUILD_FORMAT=$(echo "$BUILD_FORMAT" | tr '[:upper:]' '[:lower:]') CLEANUP_ACTION=$(echo "$CLEANUP_ACTION" | tr '[:upper:]' '[:lower:]')
if [[ "$BUILD_FORMAT" != "deb" && "$BUILD_FORMAT" != "appimage" ]]; then
    echo "❌ Invalid build format specified: '$BUILD_FORMAT'. Must be 'deb' or 'appimage'." >&2
    exit 1
fi
if [[ "$CLEANUP_ACTION" != "yes" && "$CLEANUP_ACTION" != "no" ]]; then
    echo "❌ Invalid cleanup option specified: '$CLEANUP_ACTION'. Must be 'yes' or 'no'." >&2
    exit 1
fi

echo "Selected build format: $BUILD_FORMAT"
echo "Cleanup intermediate files: $CLEANUP_ACTION"
echo "Skip download: $SKIP_DOWNLOAD"
echo "Repack only: $REPACK_ONLY"
echo "Use DMG source: $USE_DMG"
echo "Run prettier: $RUN_PRETTIER"

PERFORM_CLEANUP=false
if [ "$CLEANUP_ACTION" = "yes" ]; then
    PERFORM_CLEANUP=true
fi

# Add -mac suffix to package name when building from DMG
if [ "$USE_DMG" = true ]; then
    PACKAGE_NAME="claude-desktop-mac"
    echo "Package name set to: $PACKAGE_NAME (DMG source)"
fi
echo -e "\033[1;36m--- End Argument Parsing ---\033[0m"

# Exit early if --test-flags mode is enabled
if [ "$TEST_FLAGS_MODE" = true ]; then
    echo "--- Test Flags Mode Enabled ---"
    # Target Architecture is implicitly detected now
    echo "Build Format: $BUILD_FORMAT"
    echo "Clean Action: $CLEANUP_ACTION"
    echo "Skip Download: $SKIP_DOWNLOAD"
    echo "Repack Only: $REPACK_ONLY"
    echo "Use DMG: $USE_DMG"
    echo "Run Prettier: $RUN_PRETTIER"
    echo "Exiting without build."
    exit 0
fi


check_command() {
    if ! command -v "$1" &> /dev/null; then
        echo "❌ $1 not found"
        return 1
    else
        echo "✓ $1 found"
        return 0
    fi
}

echo "Checking dependencies..."
DEPS_TO_INSTALL=""
# Base dependencies for all builds
BASE_DEPS="p7zip convert"
# Source-specific dependencies: DMG uses icns2png, EXE uses wrestool/icotool
if [ "$USE_DMG" = true ]; then
    SOURCE_DEPS="icns2png"
else
    SOURCE_DEPS="wget wrestool icotool"
fi
COMMON_DEPS="$BASE_DEPS $SOURCE_DEPS"
DEB_DEPS="dpkg-deb"
APPIMAGE_DEPS=""
ALL_DEPS_TO_CHECK="$COMMON_DEPS"
if [ "$BUILD_FORMAT" = "deb" ]; then
    ALL_DEPS_TO_CHECK="$ALL_DEPS_TO_CHECK $DEB_DEPS"
elif [ "$BUILD_FORMAT" = "appimage" ]; then
    ALL_DEPS_TO_CHECK="$ALL_DEPS_TO_CHECK $APPIMAGE_DEPS"
fi

for cmd in $ALL_DEPS_TO_CHECK; do
    if ! check_command "$cmd"; then
        case "$cmd" in
            "p7zip") DEPS_TO_INSTALL="$DEPS_TO_INSTALL p7zip-full" ;;
            "wget") DEPS_TO_INSTALL="$DEPS_TO_INSTALL wget" ;;
            "wrestool"|"icotool") DEPS_TO_INSTALL="$DEPS_TO_INSTALL icoutils" ;;
            "icns2png") DEPS_TO_INSTALL="$DEPS_TO_INSTALL icnsutils" ;;
            "convert") DEPS_TO_INSTALL="$DEPS_TO_INSTALL imagemagick" ;;
            "dpkg-deb") DEPS_TO_INSTALL="$DEPS_TO_INSTALL dpkg-dev" ;;
        esac
    fi
done

if [ -n "$DEPS_TO_INSTALL" ]; then
    echo "System dependencies needed: $DEPS_TO_INSTALL"
    echo "Attempting to install using sudo..."
        if ! sudo -v; then
        echo "❌ Failed to validate sudo credentials. Please ensure you can run sudo."
        exit 1
    fi
        if ! sudo apt update; then
        echo "❌ Failed to run 'sudo apt update'."
        exit 1
    fi
    # Here on purpose no "" to expand the 'list', thus
    # shellcheck disable=SC2086
    if ! sudo apt install -y $DEPS_TO_INSTALL; then
         echo "❌ Failed to install dependencies using 'sudo apt install'."
         exit 1
    fi
    echo "✓ System dependencies installed successfully via sudo."
fi

mkdir -p "$DOWNLOADS_DIR"
mkdir -p "$WORK_DIR"
mkdir -p "$APP_STAGING_DIR"

echo -e "\033[1;36m--- Node.js Setup ---\033[0m"
echo "Checking Node.js version..."
NODE_VERSION_OK=false
if command -v node &> /dev/null; then
    NODE_VERSION=$(node --version | cut -d'v' -f2)
    NODE_MAJOR=$(echo "$NODE_VERSION" | cut -d'.' -f1)
    echo "System Node.js version: v$NODE_VERSION"
    
    if [ "$NODE_MAJOR" -ge 20 ]; then
        echo "✓ System Node.js version is adequate (v$NODE_VERSION)"
        NODE_VERSION_OK=true
    else
        echo "⚠️ System Node.js version is too old (v$NODE_VERSION). Need v20+"
    fi
else
    echo "⚠️ Node.js not found in system"
fi

# If system Node.js is not adequate, install a local copy
if [ "$NODE_VERSION_OK" = false ]; then
    echo "Installing Node.js v20 locally in build directory..."
    
    # Determine Node.js download URL based on architecture
    if [ "$ARCHITECTURE" = "amd64" ]; then
        NODE_ARCH="x64"
    elif [ "$ARCHITECTURE" = "arm64" ]; then
        NODE_ARCH="arm64"
    else
        echo "❌ Unsupported architecture for Node.js: $ARCHITECTURE"
        exit 1
    fi
    
    NODE_VERSION_TO_INSTALL="20.18.1"
    NODE_TARBALL="node-v${NODE_VERSION_TO_INSTALL}-linux-${NODE_ARCH}.tar.xz"
    NODE_URL="https://nodejs.org/dist/v${NODE_VERSION_TO_INSTALL}/${NODE_TARBALL}"
    NODE_INSTALL_DIR="$WORK_DIR/node"
    
    echo "Downloading Node.js v${NODE_VERSION_TO_INSTALL} for ${NODE_ARCH}..."
    cd "$WORK_DIR"
    if ! wget -O "$NODE_TARBALL" "$NODE_URL"; then
        echo "❌ Failed to download Node.js from $NODE_URL"
        cd "$PROJECT_ROOT"
        exit 1
    fi
    
    echo "Extracting Node.js..."
    if ! tar -xf "$NODE_TARBALL"; then
        echo "❌ Failed to extract Node.js tarball"
        cd "$PROJECT_ROOT"
        exit 1
    fi
    
    # Move extracted files to a consistent location
    mv "node-v${NODE_VERSION_TO_INSTALL}-linux-${NODE_ARCH}" "$NODE_INSTALL_DIR"
    
    # Add local Node.js to PATH for this script
    export PATH="$NODE_INSTALL_DIR/bin:$PATH"
    
    # Verify local Node.js installation
    if command -v node &> /dev/null; then
        LOCAL_NODE_VERSION=$(node --version)
        echo "✓ Local Node.js installed successfully: $LOCAL_NODE_VERSION"
    else
        echo "❌ Failed to install local Node.js"
        cd "$PROJECT_ROOT"
        exit 1
    fi
    
    # Clean up tarball
    rm -f "$NODE_TARBALL"
    
    cd "$PROJECT_ROOT"
fi
echo -e "\033[1;36m--- End Node.js Setup ---\033[0m" 
echo -e "\033[1;36m--- Electron & Asar Handling ---\033[0m"
CHOSEN_ELECTRON_MODULE_PATH="" ASAR_EXEC=""

echo "Ensuring local Electron and Asar installation in $WORK_DIR..."
cd "$WORK_DIR"
if [ ! -f "package.json" ]; then
    echo "Creating temporary package.json in $WORK_DIR for local install..."
    echo '{"name":"claude-desktop-build","version":"0.0.1","private":true}' > package.json
fi

ELECTRON_DIST_PATH="$WORK_DIR/node_modules/electron/dist"
ASAR_BIN_PATH="$WORK_DIR/node_modules/.bin/asar"

INSTALL_NEEDED=false
if [ ! -d "$ELECTRON_DIST_PATH" ]; then
    echo "Electron distribution not found."
    INSTALL_NEEDED=true
fi
if [ ! -f "$ASAR_BIN_PATH" ]; then
    echo "Asar binary not found."
    INSTALL_NEEDED=true
fi

if [ "$INSTALL_NEEDED" = true ]; then
    echo "Installing Electron and Asar locally into $WORK_DIR..."
        if ! npm install --no-save electron @electron/asar; then
        echo "❌ Failed to install Electron and/or Asar locally."
        cd "$PROJECT_ROOT"
        exit 1
    fi
    echo "✓ Electron and Asar installation command finished."
else
    echo "✓ Local Electron distribution and Asar binary already present."
fi

if [ -d "$ELECTRON_DIST_PATH" ]; then
    echo "✓ Found Electron distribution directory at $ELECTRON_DIST_PATH."
    CHOSEN_ELECTRON_MODULE_PATH="$(realpath "$WORK_DIR/node_modules/electron")"
    echo "✓ Setting Electron module path for copying to $CHOSEN_ELECTRON_MODULE_PATH."
else
    echo "❌ Failed to find Electron distribution directory at '$ELECTRON_DIST_PATH' after installation attempt."
    echo "   Cannot proceed without the Electron distribution files."
    cd "$PROJECT_ROOT"     exit 1
fi

if [ -f "$ASAR_BIN_PATH" ]; then
    ASAR_EXEC="$(realpath "$ASAR_BIN_PATH")"
    echo "✓ Found local Asar binary at $ASAR_EXEC."
else
    echo "❌ Failed to find Asar binary at '$ASAR_BIN_PATH' after installation attempt."
    cd "$PROJECT_ROOT"
    exit 1
fi

cd "$PROJECT_ROOT" 
if [ -z "$CHOSEN_ELECTRON_MODULE_PATH" ] || [ ! -d "$CHOSEN_ELECTRON_MODULE_PATH" ]; then
     echo "❌ Critical error: Could not resolve a valid Electron module path to copy."
     exit 1
fi
echo "Using Electron module path: $CHOSEN_ELECTRON_MODULE_PATH"
echo "Using asar executable: $ASAR_EXEC"

# --- Repack-only mode: skip download, extraction, and patching ---
if [ "$REPACK_ONLY" = true ]; then
    echo -e "\033[1;36m--- Repack-Only Mode ---\033[0m"

    # Validate that app.asar.contents exists
    if [ ! -d "$APP_STAGING_DIR/app.asar.contents" ]; then
        echo "❌ Repack-only mode requires existing app.asar.contents directory"
        echo "   Expected: $APP_STAGING_DIR/app.asar.contents"
        echo "   Run a full build first, then modify files and use --repack-only"
        exit 1
    fi
    echo "✓ Found existing app.asar.contents"

    # Read VERSION from stored file
    if [ ! -f "$WORK_DIR/.claude-version" ]; then
        echo "❌ Repack-only mode requires version file from previous build"
        echo "   Expected: $WORK_DIR/.claude-version"
        echo "   Run a full build first to generate this file"
        exit 1
    fi
    VERSION=$(cat "$WORK_DIR/.claude-version")
    echo "✓ Using stored version: $VERSION"

    # Jump to repacking
    echo "⏭️  Skipping download, extraction, and patching..."
    cd "$APP_STAGING_DIR"

    echo "📦 Repacking app.asar from modified contents..."
    "$ASAR_EXEC" pack app.asar.contents app.asar
    echo "✓ app.asar repacked"

    # Skip to packaging (jump past the normal build flow)
    cd "$PROJECT_ROOT"
    echo -e "\033[1;36m--- End Repack-Only Mode ---\033[0m"

    # Continue to packaging section (the rest of the script handles this)
    # We need to skip the download/extraction/patching sections below
else
    # Normal build flow continues below
    :
fi

# Only run download/extraction/patching if NOT in repack-only mode
if [ "$REPACK_ONLY" = false ]; then

# Clean build directory to prevent mixing files from different versions
echo "🧹 Cleaning build directory..."
rm -r "$WORK_DIR" 2>/dev/null || true
mkdir -p "$WORK_DIR"
mkdir -p "$APP_STAGING_DIR"

# --- Source Extraction (DMG or EXE) ---
# This section extracts app.asar and resources from either macOS DMG or Windows EXE
CLAUDE_EXTRACT_DIR="$WORK_DIR/claude-extract"
mkdir -p "$CLAUDE_EXTRACT_DIR"

if [ "$USE_DMG" = true ]; then
    # ===================== DMG SOURCE =====================
    echo -e "\033[1;36m--- Download/Extract macOS DMG ---\033[0m"
    CLAUDE_DMG_PATH="$DOWNLOADS_DIR/Claude.dmg"
    CLAUDE_DMG_URL="https://claude.ai/api/desktop/darwin/universal/dmg/latest/redirect"

    if [ "$SKIP_DOWNLOAD" = true ] && [ -f "$CLAUDE_DMG_PATH" ]; then
        echo "⏭️  Skipping download (--skip-download flag set and Claude.dmg exists)"
    elif [ -f "$CLAUDE_DMG_PATH" ]; then
        echo "✓ Found existing Claude.dmg: $(du -h "$CLAUDE_DMG_PATH" | cut -f1)"
    else
        echo "📥 Downloading Claude Desktop DMG..."
        if ! wget -L -O "$CLAUDE_DMG_PATH" "$CLAUDE_DMG_URL"; then
            echo "❌ Failed to download Claude Desktop DMG from $CLAUDE_DMG_URL"
            exit 1
        fi
        echo "✓ Download complete: Claude.dmg ($(du -h "$CLAUDE_DMG_PATH" | cut -f1))"
    fi

    echo "📦 Extracting resources from Claude.dmg..."
    # 7z returns exit code 1 for warnings (like ignored symlinks in DMG)
    # We check for critical files afterward instead of relying on exit code
    7z x -y "$CLAUDE_DMG_PATH" -o"$CLAUDE_EXTRACT_DIR" || true

    # macOS app bundle paths
    APP_BUNDLE="$CLAUDE_EXTRACT_DIR/Claude/Claude.app/Contents"
    RESOURCES_DIR="$APP_BUNDLE/Resources"

    # Verify extraction succeeded by checking critical files
    if [ ! -d "$APP_BUNDLE" ]; then
        echo "❌ DMG extraction failed - app bundle not found at $APP_BUNDLE"
        cd "$PROJECT_ROOT" && exit 1
    fi
    if [ ! -f "$RESOURCES_DIR/app.asar" ]; then
        echo "❌ DMG extraction failed - app.asar not found"
        cd "$PROJECT_ROOT" && exit 1
    fi
    echo "✓ DMG extracted successfully"

    # Extract version from Info.plist
    INFO_PLIST="$APP_BUNDLE/Info.plist"
    if [ ! -f "$INFO_PLIST" ]; then
        echo "❌ Info.plist not found at $INFO_PLIST"
        cd "$PROJECT_ROOT" && exit 1
    fi
    VERSION=$(grep -A1 "CFBundleShortVersionString" "$INFO_PLIST" | grep -oP '(?<=<string>)[^<]+')
    if [ -z "$VERSION" ]; then
        echo "❌ Could not extract version from Info.plist"
        cd "$PROJECT_ROOT" && exit 1
    fi
    echo "✓ Detected Claude version: $VERSION (from Info.plist)"
    echo "$VERSION" > "$WORK_DIR/.claude-version"

    # Copy app.asar and unpacked resources
    echo "⚙️ Processing app.asar from macOS bundle..."
    cp "$RESOURCES_DIR/app.asar" "$APP_STAGING_DIR/"
    cp -a "$RESOURCES_DIR/app.asar.unpacked" "$APP_STAGING_DIR/"

    # Store paths for later use (icons, locales)
    CLAUDE_RESOURCES_SRC="$RESOURCES_DIR"
    ICON_SOURCE="dmg"

else
    # ===================== EXE SOURCE =====================
    echo -e "\033[1;36m--- Download/Extract Windows EXE ---\033[0m"
    CLAUDE_EXE_PATH="$DOWNLOADS_DIR/$CLAUDE_EXE_FILENAME"

    if [ "$SKIP_DOWNLOAD" = true ] && [ -f "$CLAUDE_EXE_PATH" ]; then
        echo "⏭️  Skipping download (--skip-download flag set and $CLAUDE_EXE_FILENAME exists)"
    else
        echo "📥 Downloading Claude Desktop installer for $ARCHITECTURE..."
        if ! wget -O "$CLAUDE_EXE_PATH" "$CLAUDE_DOWNLOAD_URL"; then
            echo "❌ Failed to download Claude Desktop installer from $CLAUDE_DOWNLOAD_URL"
            exit 1
        fi
        echo "✓ Download complete: $CLAUDE_EXE_FILENAME"
    fi

    echo "📦 Extracting resources from $CLAUDE_EXE_FILENAME..."
    if ! 7z x -y "$CLAUDE_EXE_PATH" -o"$CLAUDE_EXTRACT_DIR"; then
        echo "❌ Failed to extract installer"
        cd "$PROJECT_ROOT" && exit 1
    fi

    cd "$CLAUDE_EXTRACT_DIR"
    NUPKG_PATH_RELATIVE=$(find . -maxdepth 1 -name "AnthropicClaude-*.nupkg" | head -1)
    if [ -z "$NUPKG_PATH_RELATIVE" ]; then
        echo "❌ Could not find AnthropicClaude nupkg file in $CLAUDE_EXTRACT_DIR"
        cd "$PROJECT_ROOT" && exit 1
    fi
    echo "Found nupkg: $NUPKG_PATH_RELATIVE"

    VERSION=$(echo "$NUPKG_PATH_RELATIVE" | LC_ALL=C grep -oP 'AnthropicClaude-\K[0-9]+\.[0-9]+\.[0-9]+(?=-full|-arm64-full)')
    if [ -z "$VERSION" ]; then
        echo "❌ Could not extract version from nupkg filename: $NUPKG_PATH_RELATIVE"
        cd "$PROJECT_ROOT" && exit 1
    fi
    echo "✓ Detected Claude version: $VERSION"
    echo "$VERSION" > "$WORK_DIR/.claude-version"

    if ! 7z x -y "$NUPKG_PATH_RELATIVE"; then
        echo "❌ Failed to extract nupkg"
        cd "$PROJECT_ROOT" && exit 1
    fi
    echo "✓ Resources extracted from nupkg"

    # Copy app.asar and unpacked resources
    echo "⚙️ Processing app.asar from Windows installer..."
    cp "$CLAUDE_EXTRACT_DIR/lib/net45/resources/app.asar" "$APP_STAGING_DIR/"
    cp -a "$CLAUDE_EXTRACT_DIR/lib/net45/resources/app.asar.unpacked" "$APP_STAGING_DIR/"

    # Store paths for later use (icons, locales)
    CLAUDE_RESOURCES_SRC="$CLAUDE_EXTRACT_DIR/lib/net45/resources"
    ICON_SOURCE="exe"
fi

echo -e "\033[1;36m--- Patch app.asar ---\033[0m"
cd "$APP_STAGING_DIR"
"$ASAR_EXEC" extract app.asar app.asar.contents

echo "Creating BrowserWindow frame fix wrapper..."
# Get the original main entry point first
ORIGINAL_MAIN=$(node -e "const pkg = require('./app.asar.contents/package.json'); console.log(pkg.main);")
echo "Original main entry: $ORIGINAL_MAIN"

# Create the wrapper that intercepts electron module
cat > app.asar.contents/frame-fix-wrapper.js << 'EOFFIX'
// Inject frame fix before main app loads
const Module = require('module');
const originalRequire = Module.prototype.require;

console.log('[Frame Fix] Wrapper loaded');

Module.prototype.require = function(id) {
  const module = originalRequire.apply(this, arguments);

  if (id === 'electron') {
    console.log('[Frame Fix] Intercepting electron module');
    const OriginalBrowserWindow = module.BrowserWindow;

    module.BrowserWindow = class BrowserWindowWithFrame extends OriginalBrowserWindow {
      constructor(options) {
        console.log('[Frame Fix] BrowserWindow constructor called');
        if (process.platform === 'linux') {
          options = options || {};
          const originalFrame = options.frame;
          // Force native frame
          options.frame = true;
          // Remove custom titlebar options
          delete options.titleBarStyle;
          delete options.titleBarOverlay;
          console.log(`[Frame Fix] Modified frame from ${originalFrame} to true`);
        }
        super(options);
      }
    };

    // Copy static methods and properties (but NOT prototype, that's already set by extends)
    for (const key of Object.getOwnPropertyNames(OriginalBrowserWindow)) {
      if (key !== 'prototype' && key !== 'length' && key !== 'name') {
        try {
          const descriptor = Object.getOwnPropertyDescriptor(OriginalBrowserWindow, key);
          if (descriptor) {
            Object.defineProperty(module.BrowserWindow, key, descriptor);
          }
        } catch (e) {
          // Ignore errors for non-configurable properties
        }
      }
    }
  }

  return module;
};
EOFFIX

# Create new entry point that loads fix then original main
cat > app.asar.contents/frame-fix-entry.js << EOFENTRY
// Load frame fix first
require('./frame-fix-wrapper.js');
// Then load original main
require('./${ORIGINAL_MAIN}');
EOFENTRY

echo "Searching and patching BrowserWindow creation in main process files..."
# Find all JavaScript files that create BrowserWindow
find app.asar.contents/.vite/build -type f -name "*.js" -exec grep -l "BrowserWindow" {} \; > /tmp/bw-files.txt

# Patch each file to force frame: true
while IFS= read -r file; do
    if [ -f "$file" ]; then
        echo "Patching $file for native frames..."
        # Replace frame:false with frame:true
        sed -i 's/frame[[:space:]]*:[[:space:]]*false/frame:true/g' "$file"
        sed -i 's/frame[[:space:]]*:[[:space:]]*!0/frame:true/g' "$file"
        sed -i 's/frame[[:space:]]*:[[:space:]]*!1/frame:true/g' "$file"
        # Replace titleBarStyle with empty to disable custom titlebar
        sed -i 's/titleBarStyle[[:space:]]*:[[:space:]]*[^,}]*/titleBarStyle:""/g' "$file"
        echo "✓ Patched $file"
    fi
done < /tmp/bw-files.txt
rm -f /tmp/bw-files.txt

echo "Modifying package.json to load frame fix..."
# Update package.json to use our entry point
node -e "
const fs = require('fs');
const pkg = require('./app.asar.contents/package.json');
pkg.originalMain = pkg.main;
pkg.main = 'frame-fix-entry.js';
fs.writeFileSync('./app.asar.contents/package.json', JSON.stringify(pkg, null, 2));
console.log('Updated package.json main to frame-fix-entry.js');
"

echo "Creating stub native module..."
# Create stub in both possible locations (Windows uses claude-native, macOS uses @ant/claude-native)
STUB_CONTENT='// Stub implementation of claude-native for Linux
const KeyboardKey = { Backspace: 43, Tab: 280, Enter: 261, Shift: 272, Control: 61, Alt: 40, CapsLock: 56, Escape: 85, Space: 276, PageUp: 251, PageDown: 250, End: 83, Home: 154, LeftArrow: 175, UpArrow: 282, RightArrow: 262, DownArrow: 81, Delete: 79, Meta: 187 };
Object.freeze(KeyboardKey);

// AuthRequest stub - not available on Linux, will cause fallback to system browser
class AuthRequest {
  static isAvailable() {
    return false;
  }

  async start(url, scheme, windowHandle) {
    throw new Error("AuthRequest not available on Linux");
  }

  cancel() {
    // no-op
  }
}

module.exports = {
  getWindowsVersion: () => "10.0.0",
  setWindowEffect: () => {},
  removeWindowEffect: () => {},
  getIsMaximized: () => false,
  flashFrame: () => {},
  clearFlashFrame: () => {},
  showNotification: () => {},
  setProgressBar: () => {},
  clearProgressBar: () => {},
  setOverlayIcon: () => {},
  clearOverlayIcon: () => {},
  KeyboardKey,
  AuthRequest
};'

# Windows path: node_modules/claude-native
mkdir -p app.asar.contents/node_modules/claude-native
echo "$STUB_CONTENT" > app.asar.contents/node_modules/claude-native/index.js

# macOS path: node_modules/@ant/claude-native
mkdir -p app.asar.contents/node_modules/@ant/claude-native
echo "$STUB_CONTENT" > app.asar.contents/node_modules/@ant/claude-native/index.js
echo "✓ Native module stubs created"

mkdir -p app.asar.contents/resources
mkdir -p app.asar.contents/resources/i18n

cp "$CLAUDE_RESOURCES_SRC/"*-*.json app.asar.contents/resources/i18n/

echo "##############################################################"
echo "Removing "'!'" from 'if ("'!'"isWindows && isMainWindow) return null;'"
echo "detection flag to to enable title bar"

echo "Current working directory: '$PWD'"

SEARCH_BASE="app.asar.contents/.vite/renderer/main_window/assets"
TARGET_PATTERN="MainWindowPage-*.js"  # Use wildcard to match any version hash

echo "Searching for '$TARGET_PATTERN' within '$SEARCH_BASE'..."
# Find the target file recursively (ensure only one matches)
TARGET_FILES=$(find "$SEARCH_BASE" -type f -name "$TARGET_PATTERN")
# Count non-empty lines to get the number of files found
NUM_FILES=$(echo "$TARGET_FILES" | grep -c .)

if [ "$NUM_FILES" -eq 0 ]; then
  echo "Error: No file matching '$TARGET_PATTERN' found within '$SEARCH_BASE'." >&2
  exit 1
elif [ "$NUM_FILES" -gt 1 ]; then
  echo "Error: Expected exactly one file matching '$TARGET_PATTERN' within '$SEARCH_BASE', but found $NUM_FILES." >&2
  echo "Found files:" >&2
  echo "$TARGET_FILES" >&2
  exit 1
else
  # Exactly one file found
  TARGET_FILE="$TARGET_FILES" # Assign the found file path
  echo "Found target file: $TARGET_FILE"
  echo "Attempting to replace patterns like 'if(!VAR1 && VAR2)' with 'if(VAR1 && VAR2)' in $TARGET_FILE..."
  # Use character classes [a-zA-Z]+ to match minified variable names
  # Capture group 1: first variable name
  # Capture group 2: second variable name
  sed -i -E 's/if\(!([a-zA-Z]+)[[:space:]]*&&[[:space:]]*([a-zA-Z]+)\)/if(\1 \&\& \2)/g' "$TARGET_FILE"

  # Verification: Check if the original pattern structure still exists
  if ! grep -q -E 'if\(![a-zA-Z]+[[:space:]]*&&[[:space:]]*[a-zA-Z]+\)' "$TARGET_FILE"; then
    echo "Successfully replaced patterns like 'if(!VAR1 && VAR2)' with 'if(VAR1 && VAR2)' in $TARGET_FILE"
  else
    echo "Error: Failed to replace patterns like 'if(!VAR1 && VAR2)' in $TARGET_FILE. Check file contents." >&2
    exit 1
  fi
fi
echo "##############################################################"

echo "Patching tray menu handler function to prevent concurrent calls and add DBus cleanup delay..."

# Step 1: Extract function name from menuBarEnabled listener
# Pattern: on("menuBarEnabled",()=>{FUNCNAME()})
TRAY_FUNC=$(grep -oP 'on\("menuBarEnabled",\(\)=>\{\K\w+(?=\(\)\})' app.asar.contents/.vite/build/index.js)
if [ -z "$TRAY_FUNC" ]; then
    echo "❌ Failed to extract tray menu function name"
    cd "$PROJECT_ROOT" && exit 1
fi
echo "  Found tray function: $TRAY_FUNC"

# Step 2: Extract tray variable name (the variable set to null before the function)
# Pattern: });let TRAYVAR=null;function FUNCNAME (may or may not be async yet)
TRAY_VAR=$(grep -oP "\}\);let \K\w+(?==null;(?:async )?function ${TRAY_FUNC})" app.asar.contents/.vite/build/index.js)
if [ -z "$TRAY_VAR" ]; then
    echo "❌ Failed to extract tray variable name"
    cd "$PROJECT_ROOT" && exit 1
fi
echo "  Found tray variable: $TRAY_VAR"

# Step 3: Make the function async (if not already)
sed -i "s/function ${TRAY_FUNC}(){/async function ${TRAY_FUNC}(){/g" app.asar.contents/.vite/build/index.js

# Step 4: Extract first const variable name in the function
# Pattern: async function FUNCNAME(){if(FUNCNAME._running)...const VARNAME=
# (after mutex is added) or async function FUNCNAME(){const VARNAME= (before mutex)
FIRST_CONST=$(grep -oP "async function ${TRAY_FUNC}\(\)\{(?:if\(${TRAY_FUNC}\._running\)[^}]*?)?const \K\w+(?==)" app.asar.contents/.vite/build/index.js | head -1)
if [ -z "$FIRST_CONST" ]; then
    echo "❌ Failed to extract first const variable name in function"
    cd "$PROJECT_ROOT" && exit 1
fi
echo "  Found first const variable: $FIRST_CONST"

# Step 5: Add mutex guard at start of function (only if not already present)
if ! grep -q "${TRAY_FUNC}._running" app.asar.contents/.vite/build/index.js; then
    sed -i "s/async function ${TRAY_FUNC}(){const ${FIRST_CONST}=/async function ${TRAY_FUNC}(){if(${TRAY_FUNC}._running)return;${TRAY_FUNC}._running=true;setTimeout(()=>${TRAY_FUNC}._running=false,500);const ${FIRST_CONST}=/g" app.asar.contents/.vite/build/index.js
    echo "  ✓ Added mutex guard to ${TRAY_FUNC}()"
else
    echo "  ℹ️  Mutex guard already present in ${TRAY_FUNC}()"
fi

# Step 6: Add delay after Tray destroy for DBus cleanup (only if not already present)
if ! grep -q "await new Promise.*setTimeout" app.asar.contents/.vite/build/index.js | grep -q "${TRAY_VAR}"; then
    # Pattern: TRAYVAR&&(TRAYVAR.destroy(),TRAYVAR=null)
    # Replace: TRAYVAR&&(TRAYVAR.destroy(),TRAYVAR=null,await new Promise(r=>setTimeout(r,50)))
    sed -i "s/${TRAY_VAR}\&\&(${TRAY_VAR}\.destroy(),${TRAY_VAR}=null)/${TRAY_VAR}\&\&(${TRAY_VAR}.destroy(),${TRAY_VAR}=null,await new Promise(r=>setTimeout(r,50)))/g" app.asar.contents/.vite/build/index.js
    echo "  ✓ Added DBus cleanup delay after ${TRAY_VAR}.destroy()"
else
    echo "  ℹ️  DBus cleanup delay already present for ${TRAY_VAR}"
fi

echo "✓ Tray menu handler patched: function=${TRAY_FUNC}, tray_var=${TRAY_VAR}, check_var=${FIRST_CONST}"
echo "##############################################################"

# =============================================================================
# Claude Code CLI Patch for Linux
# =============================================================================
# Makes Claude Desktop use the system-installed Claude Code CLI instead of
# trying to download a native binary (which doesn't exist for Linux).
# =============================================================================

if [ "$PATCH_CLAUDE_CODE" = true ]; then
    echo -e "\033[1;36m--- Claude Code CLI Patch ---\033[0m"
    node "$PROJECT_ROOT/patch-claude-code-linux.js" "app.asar.contents/.vite/build/index.js"
    echo -e "\033[1;36m--- End Claude Code Patch ---\033[0m"
fi

# Run prettier on patched JS files if requested (after patching, before repack)
if [ "$RUN_PRETTIER" = true ]; then
    echo -e "\033[1;36m--- Running Prettier ---\033[0m"

    # Check for global prettier installation
    if ! command -v prettier &> /dev/null; then
        echo "❌ prettier not found - please run: npm install -g prettier"
        exit 1
    fi

    echo "🎨 Formatting JS files with prettier for readability..."
    JS_COUNT=$(find app.asar.contents/.vite -name "*.js" -type f | wc -l)
    echo "Formatting $JS_COUNT JavaScript files..."
    find app.asar.contents/.vite -name "*.js" -type f -exec prettier --write --parser babel {} \;
    echo "✓ Prettier formatting complete"
    echo -e "\033[1;36m--- End Prettier ---\033[0m"
fi

"$ASAR_EXEC" pack app.asar.contents app.asar

# Create stub native modules in unpacked directory (both paths)
mkdir -p "$APP_STAGING_DIR/app.asar.unpacked/node_modules/claude-native"
echo "$STUB_CONTENT" > "$APP_STAGING_DIR/app.asar.unpacked/node_modules/claude-native/index.js"
mkdir -p "$APP_STAGING_DIR/app.asar.unpacked/node_modules/@ant/claude-native"
echo "$STUB_CONTENT" > "$APP_STAGING_DIR/app.asar.unpacked/node_modules/@ant/claude-native/index.js"

echo "Copying chosen electron installation to staging area..."
mkdir -p "$APP_STAGING_DIR/node_modules/"
ELECTRON_DIR_NAME=$(basename "$CHOSEN_ELECTRON_MODULE_PATH")
echo "Copying from $CHOSEN_ELECTRON_MODULE_PATH to $APP_STAGING_DIR/node_modules/"
cp -a "$CHOSEN_ELECTRON_MODULE_PATH" "$APP_STAGING_DIR/node_modules/" 
STAGED_ELECTRON_BIN="$APP_STAGING_DIR/node_modules/$ELECTRON_DIR_NAME/dist/electron"
if [ -f "$STAGED_ELECTRON_BIN" ]; then
    echo "Setting executable permission on staged Electron binary: $STAGED_ELECTRON_BIN"
    chmod +x "$STAGED_ELECTRON_BIN"
else
    echo "Warning: Staged Electron binary not found at expected path: $STAGED_ELECTRON_BIN"
fi

# Ensure Electron locale files are available
ELECTRON_RESOURCES_SRC="$CHOSEN_ELECTRON_MODULE_PATH/dist/resources"
ELECTRON_RESOURCES_DEST="$APP_STAGING_DIR/node_modules/$ELECTRON_DIR_NAME/dist/resources"
if [ -d "$ELECTRON_RESOURCES_SRC" ]; then
    echo "Copying Electron locale resources..."
    mkdir -p "$ELECTRON_RESOURCES_DEST"
    cp -a "$ELECTRON_RESOURCES_SRC"/* "$ELECTRON_RESOURCES_DEST/"
    echo "✓ Electron locale resources copied"
else
    echo "⚠️  Warning: Electron resources directory not found at $ELECTRON_RESOURCES_SRC"
fi

echo -e "\033[1;36m--- Icon Processing ---\033[0m"
cd "$CLAUDE_EXTRACT_DIR"

if [ "$ICON_SOURCE" = "dmg" ]; then
    # Extract icons from macOS .icns file
    ICNS_FILE="$CLAUDE_RESOURCES_SRC/electron.icns"
    if [ ! -f "$ICNS_FILE" ]; then
        echo "❌ Cannot find electron.icns at: $ICNS_FILE"
        cd "$PROJECT_ROOT" && exit 1
    fi
    echo "🎨 Extracting application icons from electron.icns..."
    if ! icns2png -x "$ICNS_FILE" -o "$WORK_DIR/"; then
        echo "❌ Failed to extract icons from icns"
        cd "$PROJECT_ROOT" && exit 1
    fi
    # Rename icns output to match expected naming (electron_NxN.png -> claude_N_NxNx32.png)
    for f in "$WORK_DIR"/electron_*.png; do
        if [ -f "$f" ]; then
            # Extract dimensions from filename like electron_256x256x32.png
            basename_f=$(basename "$f")
            # Rename to claude_* pattern for consistency with packaging scripts
            newname=$(echo "$basename_f" | sed 's/electron_/claude_/')
            mv "$f" "$WORK_DIR/$newname"
        fi
    done
    echo "✓ Application icons extracted from icns and copied to $WORK_DIR"
else
    # Extract icons from Windows executable
    EXE_RELATIVE_PATH="lib/net45/claude.exe"
    if [ ! -f "$EXE_RELATIVE_PATH" ]; then
        echo "❌ Cannot find claude.exe at expected path: $CLAUDE_EXTRACT_DIR/$EXE_RELATIVE_PATH"
        cd "$PROJECT_ROOT" && exit 1
    fi
    echo "🎨 Extracting application icons from $EXE_RELATIVE_PATH..."
    if ! wrestool -x -t 14 "$EXE_RELATIVE_PATH" -o claude.ico; then
        echo "❌ Failed to extract icons from exe"
        cd "$PROJECT_ROOT" && exit 1
    fi
    if ! icotool -x claude.ico; then
        echo "❌ Failed to convert icons"
        cd "$PROJECT_ROOT" && exit 1
    fi
    cp claude_*.png "$WORK_DIR/"
    echo "✓ Application icons extracted and copied to $WORK_DIR"
fi

cd "$PROJECT_ROOT"

# Copy tray icon files to Electron resources directory for runtime access
echo "🖼️  Copying tray icon files to Electron resources directory..."
if [ -d "$CLAUDE_RESOURCES_SRC" ]; then
    # Tray icons must be in filesystem (not inside asar) for Electron Tray API to access them
    cp "$CLAUDE_RESOURCES_SRC/Tray"* "$ELECTRON_RESOURCES_DEST/" 2>/dev/null || echo "⚠️  Warning: No tray icon files found at $CLAUDE_RESOURCES_SRC/Tray*"
    echo "✓ Tray icon files copied to Electron resources directory"
else
    echo "⚠️  Warning: Claude resources directory not found at $CLAUDE_RESOURCES_SRC"
fi
echo -e "\033[1;36m--- End Icon Processing ---\033[0m"

# Copy Claude locale JSON files to Electron resources directory where they're expected
echo "Copying Claude locale JSON files to Electron resources directory..."
if [ -d "$CLAUDE_RESOURCES_SRC" ]; then
    # Copy Claude's locale JSON files to the Electron resources directory
    cp "$CLAUDE_RESOURCES_SRC/"*-*.json "$ELECTRON_RESOURCES_DEST/"
    echo "✓ Claude locale JSON files copied to Electron resources directory"
else
    echo "⚠️  Warning: Claude locale source directory not found at $CLAUDE_RESOURCES_SRC"
fi

echo "✓ app.asar processed and staged in $APP_STAGING_DIR"

cd "$PROJECT_ROOT"

fi  # End of: if [ "$REPACK_ONLY" = false ]

echo -e "\033[1;36m--- Call Packaging Script ---\033[0m"
FINAL_OUTPUT_PATH="" FINAL_DESKTOP_FILE_PATH="" 
if [ "$BUILD_FORMAT" = "deb" ]; then
    echo "📦 Calling Debian packaging script for $ARCHITECTURE..."
    chmod +x scripts/build-deb-package.sh
    if ! scripts/build-deb-package.sh \
        "$VERSION" "$ARCHITECTURE" "$WORK_DIR" "$APP_STAGING_DIR" \
        "$PACKAGE_NAME" "$MAINTAINER" "$DESCRIPTION"; then
        echo "❌ Debian packaging script failed."
        exit 1
    fi
    DEB_FILE=$(find "$WORK_DIR" -maxdepth 1 -name "${PACKAGE_NAME}_${VERSION}_${ARCHITECTURE}.deb" | head -n 1)
    echo "✓ Debian Build complete!"
    if [ -n "$DEB_FILE" ] && [ -f "$DEB_FILE" ]; then
        FINAL_OUTPUT_PATH="./$(basename "$DEB_FILE")" # Set final path using basename directly
        mv "$DEB_FILE" "$FINAL_OUTPUT_PATH"
        echo "Package created at: $FINAL_OUTPUT_PATH"
    else
        echo "Warning: Could not determine final .deb file path from $WORK_DIR for ${ARCHITECTURE}."
        FINAL_OUTPUT_PATH="Not Found"
    fi

elif [ "$BUILD_FORMAT" = "appimage" ]; then
    echo "📦 Calling AppImage packaging script for $ARCHITECTURE..."
    chmod +x scripts/build-appimage.sh
    if ! scripts/build-appimage.sh \
        "$VERSION" "$ARCHITECTURE" "$WORK_DIR" "$APP_STAGING_DIR" "$PACKAGE_NAME"; then
        echo "❌ AppImage packaging script failed."
        exit 1
    fi
    APPIMAGE_FILE=$(find "$WORK_DIR" -maxdepth 1 -name "${PACKAGE_NAME}-${VERSION}-${ARCHITECTURE}.AppImage" | head -n 1)
    echo "✓ AppImage Build complete!"
    if [ -n "$APPIMAGE_FILE" ] && [ -f "$APPIMAGE_FILE" ]; then
        FINAL_OUTPUT_PATH="./$(basename "$APPIMAGE_FILE")" 
        mv "$APPIMAGE_FILE" "$FINAL_OUTPUT_PATH"
        echo "Package created at: $FINAL_OUTPUT_PATH"

        echo -e "\033[1;36m--- Generate .desktop file for AppImage ---\033[0m"
        FINAL_DESKTOP_FILE_PATH="./${PACKAGE_NAME}-appimage.desktop"
        echo "📝 Generating .desktop file for AppImage at $FINAL_DESKTOP_FILE_PATH..."
        cat > "$FINAL_DESKTOP_FILE_PATH" << EOF
[Desktop Entry]
Name=Claude (AppImage)
Comment=Claude Desktop (AppImage Version $VERSION)
Exec=$(basename "$FINAL_OUTPUT_PATH") %u
Icon=claude-desktop
Type=Application
Terminal=false
Categories=Office;Utility;Network;
MimeType=x-scheme-handler/claude;
StartupWMClass=Claude
X-AppImage-Version=$VERSION
X-AppImage-Name=Claude Desktop (AppImage)
EOF
        echo "✓ .desktop file generated."

    else
        echo "Warning: Could not determine final .AppImage file path from $WORK_DIR for ${ARCHITECTURE}."
        FINAL_OUTPUT_PATH="Not Found"
    fi
fi


echo -e "\033[1;36m--- Cleanup ---\033[0m"
if [ "$PERFORM_CLEANUP" = true ]; then     echo "🧹 Cleaning up intermediate build files in $WORK_DIR..."
        if rm -rf "$WORK_DIR"; then
        echo "✓ Cleanup complete ($WORK_DIR removed)."
    else
        echo "⚠️ Cleanup command (rm -rf $WORK_DIR) failed."
    fi
else
    echo "Skipping cleanup of intermediate build files in $WORK_DIR."
fi


echo "✅ Build process finished."

echo -e "\n\033[1;34m====== Next Steps ======\033[0m"
if [ "$BUILD_FORMAT" = "deb" ]; then
    if [ "$FINAL_OUTPUT_PATH" != "Not Found" ] && [ -e "$FINAL_OUTPUT_PATH" ]; then
        echo -e "📦 To install the Debian package, run:"
        echo -e "   \033[1;32msudo apt install $FINAL_OUTPUT_PATH\033[0m"
        echo -e "   (or \`sudo dpkg -i $FINAL_OUTPUT_PATH\`)"
    else
        echo -e "⚠️ Debian package file not found. Cannot provide installation instructions."
    fi
elif [ "$BUILD_FORMAT" = "appimage" ]; then
    if [ "$FINAL_OUTPUT_PATH" != "Not Found" ] && [ -e "$FINAL_OUTPUT_PATH" ]; then
        echo -e "✅ AppImage created at: \033[1;36m$FINAL_OUTPUT_PATH\033[0m"
        echo -e "\n\033[1;33mIMPORTANT:\033[0m This AppImage requires \033[1;36mGear Lever\033[0m for proper desktop integration"
        echo -e "and to handle the \`claude://\` login process correctly."
        echo -e "\n🚀 To install Gear Lever:"
        echo -e "   1. Install via Flatpak:"
        echo -e "      \033[1;32mflatpak install flathub it.mijorus.gearlever\033[0m"
        echo -e "       - or visit: \033[1;34mhttps://flathub.org/apps/it.mijorus.gearlever\033[0m"
        echo -e "   2. Integrate your AppImage with just one click:"
        echo -e "      - Open Gear Lever"
        echo -e "      - Drag and drop \033[1;36m$FINAL_OUTPUT_PATH\033[0m into Gear Lever"
        echo -e "      - Click 'Integrate' to add it to your app menu"
        if [ "$GITHUB_ACTIONS" = "true" ]; then
            echo -e "\n   \033[1;32m✓\033[0m This AppImage includes embedded update information!"
            echo -e "   \033[1;32m✓\033[0m Gear Lever will automatically detect and handle updates from GitHub releases."
            echo -e "   \033[1;32m✓\033[0m No manual update URL configuration needed."
        else
            echo -e "\n   \033[1;33mℹ\033[0m This locally-built AppImage does not include update information."
            echo -e "   \033[1;33mℹ\033[0m You can manually configure updates in Gear Lever:"
            echo -e "   3. Configure manual updates (optional):"
            echo -e "      - In Gear Lever, select your integrated Claude Desktop"
            echo -e "      - Choose 'Github' as update source"
            echo -e "      - Use this update URL: \033[1;33mhttps://github.com/aaddrick/claude-desktop-debian/releases/download/*/claude-desktop-*-${ARCHITECTURE}.AppImage\033[0m"
            echo -e "   \033[1;34m→\033[0m For automatic updates, download release versions: https://github.com/aaddrick/claude-desktop-debian/releases"
        fi
    else
        echo -e "⚠️ AppImage file not found. Cannot provide usage instructions."
    fi
fi
echo -e "\033[1;34m======================\033[0m"

exit 0