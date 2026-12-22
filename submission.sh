#!/bin/bash
#SBATCH --job-name=oceansim
#SBATCH --mem=32G
#SBATCH --cpus-per-task=4
#SBATCH --gres=gpu:1
#SBATCH --constraint="RTX6000B"   # Isaac Sim needs the RTX PRO 6000 nodes
#SBATCH --time=0-00:30:00
#SBATCH --output=oceansim-%j.out
#
# Usage:  sbatch submission.sh [script.py]     (defaults to oceansim_smoke_test.py)

export OCEANSIM_DIR="${OCEANSIM_DIR:-/scratch/$USER/oceansim}"
source "$OCEANSIM_DIR/.venv/bin/activate"

# Keep Isaac Sim / Warp / shader caches off $HOME (a full home quota breaks Isaac Sim)
export XDG_CACHE_HOME="$OCEANSIM_DIR/.cache"
export WARP_CACHE_PATH="$XDG_CACHE_HOME/warp"
mkdir -p "$WARP_CACHE_PATH"
# Note: do NOT set XDG_DATA_HOME or CUDA_CACHE_PATH here; both break Isaac Sim on the GPU nodes

# Accept the NVIDIA Isaac Sim EULA non-interactively. Review the EULA before using this.
export OMNI_KIT_ACCEPT_EULA=YES

nvidia-smi --query-gpu=name,driver_version --format=csv,noheader
python "${1:-oceansim_smoke_test.py}"
