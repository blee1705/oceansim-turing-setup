#!/bin/bash
# One-time setup for OceanSim on Turing (Isaac Sim 6.0.1).
# Run on a login node:   bash setup.sh
#
# Based on the OceanSim example by Jackson, WPI ARC.
# Extended by Bryson Lee: additional Isaac Sim 6 patches, Vulkan ICD fix, asset registration.
#
# Everything large (Isaac Sim install ~23 GB, caches, outputs) goes into $OCEANSIM_DIR (default: $HOME/oceansim).
set -euo pipefail

EXAMPLE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OCEANSIM_DIR="${OCEANSIM_DIR:-$HOME/oceansim}"
OCEANSIM_COMMIT=7ab3a3abb8b0f904ac6028b4fa4ad86896e870b5   # version tested with this example

echo "Installing into $OCEANSIM_DIR"
mkdir -p "$OCEANSIM_DIR/exts" "$OCEANSIM_DIR/.cache"

# Keep uv's package cache and its Python downloads inside $OCEANSIM_DIR
export UV_CACHE_DIR="$OCEANSIM_DIR/.cache/uv"
export UV_PYTHON_INSTALL_DIR="$OCEANSIM_DIR/.cache/uv-python"

module load uv

# 1. OceanSim, pinned and patched for Isaac Sim 6
#    (the folder must be named isaacsim.oceansim: that's the extension's name)
EXT="$OCEANSIM_DIR/exts/isaacsim.oceansim"
if [ ! -d "$EXT/.git" ]; then
    git clone https://github.com/umfieldrobotics/OceanSim.git "$EXT"
fi
git -C "$EXT" checkout -q "$OCEANSIM_COMMIT"
if git -C "$EXT" apply --check "$EXAMPLE_DIR/oceansim-isaacsim6.patch" 2>/dev/null; then
    git -C "$EXT" apply "$EXAMPLE_DIR/oceansim-isaacsim6.patch"
    echo "Applied Isaac Sim 6 patch to OceanSim"
else
    echo "OceanSim patch already applied (or not needed); skipping"
fi

# 2. Python 3.12 environment with Isaac Sim 6.0.1
if [ ! -x "$OCEANSIM_DIR/.venv/bin/python" ]; then
    uv venv --python 3.12 "$OCEANSIM_DIR/.venv"
fi
source "$OCEANSIM_DIR/.venv/bin/activate"
uv pip install --prerelease=allow "isaacsim[all,extscache]==6.0.1.0" \
    --extra-index-url https://pypi.nvidia.com --index-strategy unsafe-best-match

# 3. Vulkan ICD fix: point Vulkan at the headless EGL NVIDIA driver (needed on Turing GPU nodes)
ICD_FILE="$HOME/.local/share/vulkan/icd.d/nvidia_egl.json"
if [ ! -f "$ICD_FILE" ]; then
    mkdir -p "$(dirname "$ICD_FILE")"
    cat > "$ICD_FILE" <<'EOF'
{
    "file_format_version" : "1.0.0",
    "ICD": {
        "library_path": "/usr/lib/x86_64-linux-gnu/libEGL_nvidia.so.0",
        "api_version" : "1.3.275"
    }
}
EOF
    echo "Created Vulkan ICD file: $ICD_FILE"
fi

# 4. Register OceanSim assets if they're already uploaded
ASSETS="${OCEANSIM_ASSETS:-$HOME/OceanSim_assets}"
if [ -d "$ASSETS/collected_MHL" ]; then
    python "$EXT/config/register_asset_path.py" "$ASSETS"
    echo "Registered OceanSim assets at $ASSETS"
else
    echo "OceanSim assets not found at $ASSETS. See the README to download them, then re-run this script."
fi

echo
echo "Done. Installed to $OCEANSIM_DIR ($(du -sh "$OCEANSIM_DIR" | cut -f1))."
echo "Next: if assets weren't registered above, see the README. Then run:  sbatch submission.sh"


