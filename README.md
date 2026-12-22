# OceanSim on Turing (headless, Isaac Sim 6.0.1)

This example runs [OceanSim](https://github.com/umfieldrobotics/OceanSim) headless on
Turing's RTX PRO 6000 nodes.

**Why Isaac Sim 6.0.1 instead of 5.0:** OceanSim's docs target Isaac Sim 5.0, but 5.0
crashes on Turing's current GPU driver (595.x) on every GPU type. Isaac Sim 6.0.1 works
on that driver, and OceanSim runs on it with a small patch, which `setup.sh` applies.

## Files
| File | Purpose |
|---|---|
| `setup.sh` | One-time install: OceanSim (pinned and patched) plus Isaac Sim 6.0.1 |
| `submission.sh` | Slurm job script; runs `oceansim_smoke_test.py` or a script you pass it |
| `oceansim_smoke_test.py` | Renders 60 frames through OceanSim's underwater camera; use it as a template |
| `oceansim-isaacsim6.patch` | Replaces one function Isaac Sim 6 removed (`add_update_semantics` → `add_labels`) |

This folder can stay in your home directory. The install (about 23 GB), caches and
output all go to `/scratch/$USER/oceansim`. To use a different location, set
`OCEANSIM_DIR` before running `setup.sh` and `sbatch`.

## 1. Install (once, on a login node, about 10 minutes)
```bash
cd ~/oceansim-example
bash setup.sh
```

## 2. Register the OceanSim assets
Download `OceanSim_assets` (Google Drive link in OceanSim's
[installation guide](https://github.com/umfieldrobotics/OceanSim/blob/main/docs/subsections/installation.md))
to /scratch, then run:
```bash
source /scratch/$USER/oceansim/.venv/bin/activate
python /scratch/$USER/oceansim/exts/isaacsim.oceansim/config/register_asset_path.py /scratch/$USER/OceanSim_assets
```
The smoke test doesn't need the assets. Until you register them, you'll see a harmless
error about `/home/haoyu-ma/Desktop/OceanSim_assets` (the OceanSim author's path).

## 3. Run the smoke test
```bash
sbatch submission.sh
```
The log (`oceansim-<jobid>.out`) should end with
`SUCCESS: 60 underwater frames rendered`. The images are in
`/scratch/$USER/oceansim/output/<jobid>/`.

## 4. Running your own scripts
```bash
sbatch submission.sh my_script.py
```
Start from `oceansim_smoke_test.py`. It's commented, and it shows the two things that
differ from OceanSim's Isaac Sim 5.0 instructions:

1. **Loading the extension.** Pass `--ext-folder /scratch/$USER/oceansim/exts` in
   `SimulationApp`'s `extra_args`, then `enable_extension("isaacsim.oceansim")`.
2. **Stepping with `rep.orchestrator.step()`.** In Isaac Sim 6, camera data is only
   captured on an orchestrator step. With `world.step()` alone, `UW_Camera` silently
   produces no images. The renderer also needs about 15 seconds before the first frame.

To use OceanSim's own `standalone/UWCam_sdg_seaclear.py`, add `--ext-folder` and the
path to `extra_args` in its YAML config. Also change the `/mnt/frog-users/...` paths in
the example configs.

## Notes
- Only the underwater camera has been tested. The sonar, DVL, GUI tools and the SDG
  pipeline haven't been tested on Isaac Sim 6.0.1 yet.
- `submission.sh` accepts the NVIDIA Isaac Sim EULA automatically
  (`OMNI_KIT_ACCEPT_EULA=YES`). Review the EULA before using it.
- Increase `--time` and `--mem` in `submission.sh` for real workloads.
- For questions, email hpchelp@wpi.edu and include your job ID and log file.
