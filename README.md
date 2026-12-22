# OceanSim Turing Setup

This guide sets up NVIDIA Isaac Sim 6.0.1 and a patched version of [OceanSim](https://github.com/umfieldrobotics/OceanSim) on WPI's Turing cluster, with two ways to use it: batch jobs from the command line, and a GUI through the Apptainer Desktop.

- **OceanSim:** https://github.com/umfieldrobotics/OceanSim
- **OceanSim assets:** [OceanSim_assets (Google Drive)](https://drive.google.com/drive/folders/1qg4-Y_GMiybnLc1BFjx0DsWfR0AgeZzA)
- **Isaac Sim:** [What Is Isaac Sim](https://docs.isaacsim.omniverse.nvidia.com/latest/index.html)

> [!NOTE]
> In the commands below, replace `<username>` with your WPI username (for example, `jsmith`). It is not your email address. Commands that run on Turing use `$USER` and `$HOME`, which fill in your username automatically.

**Requirements:** a WPI account, a terminal (PowerShell is fine on Windows), and about 50 GB of space on Turing (about 25 GB for Isaac Sim and 22 GB for the assets).

## Contents

- [Step 0: WPI VPN](#step-0-wpi-vpn)
- [Step 1: Turing Account](#step-1-turing-account)
- [Step 1.5: Basic Turing Usage](#step-15-basic-turing-usage)
- [Step 2: Install Isaac Sim and OceanSim](#step-2-install-isaac-sim-and-oceansim)
- [Step 3: OceanSim Assets](#step-3-oceansim-assets)
- [Step 4: Desktop Setup (GUI)](#step-4-desktop-setup-gui)
- [Step 5: Running from the Command Line (Batch)](#step-5-running-from-the-command-line-batch)
- [Credits](#credits)

## Step 0: WPI VPN

If you are not on WPI WiFi, connect to the GlobalProtect VPN first: [Self Service Portal](https://help.wpi.edu/portal/kb?text=globalprotect&entity=all&id=62)

## Step 1: Turing Account

Register for a Turing account here: [Account Requests — Academic & Research Computing — WPI](https://arc.wpi.edu/accounts.html). Select the "Request Turing Access" option and fill out the Google form.

## Step 1.5: Basic Turing Usage

Once you have Turing access, it's a good idea to learn how it works and its basic usage. Documentation can be found here: [Turing Documentation](https://docs.turing.wpi.edu/). Jobs are submitted through SLURM, which is described here: [Running Jobs on Compute Nodes Using SLURM](https://docs.turing.wpi.edu/getting-started/how_to_run/).

Log in from your laptop's terminal:

```bash
ssh <username>@turing.wpi.edu
```

Some useful commands:

| Command | What it does |
| --- | --- |
| `sbatch your_script.sh` | Submits a batch job |
| `squeue -u $USER` | Checks the status of your jobs (`PD` = waiting, `R` = running) |
| `squeue -u $USER --start` | Shows when a waiting job is expected to start |
| `sacct -j <jobid> --format=JobID,State,Elapsed,NodeList` | Shows how a finished job ended |
| `scancel <jobid>` | Cancels a job |

Things to know:

- **Never run Isaac Sim on a login node.** Always use `sbatch` or the Apptainer Desktop, which run on GPU compute nodes.
- **Use tmux for long tasks** so a dropped connection doesn't kill them: `tmux new -s setup` to start, Ctrl+b then d to detach, `tmux attach -t setup` to reconnect.
- **Storage:** install in your home folder (backed up). `/scratch` is temporary and may be cleaned up. Check your quota with `getfattr -n ceph.quota.max_bytes $HOME`.

## Step 2: Install Isaac Sim and OceanSim

On a Turing login node, inside tmux:

```bash
cd ~
git clone https://github.com/blee1705/oceansim-turing-setup.git
cd oceansim-turing-setup
bash setup.sh
```

This takes about 10 minutes and uses about 25 GB. By default everything installs into `~/oceansim`. To install somewhere else, run `OCEANSIM_DIR=/path/to/folder bash setup.sh`, and set the same `OCEANSIM_DIR` when you submit jobs.

The script:

1. Clones OceanSim at a pinned version (commit `7ab3a3a`) and applies the Isaac Sim 6 patches (`oceansim-isaacsim6.patch`)
2. Creates a Python 3.12 environment and installs Isaac Sim 6.0.1 with pip
3. Creates the Vulkan ICD file (see below), if it doesn't already exist
4. Registers the OceanSim assets, if they're already in `~/OceanSim_assets`

Every step checks whether it has already been done, so it's safe to run the script again (for example, after uploading the assets).

> [!IMPORTANT]
> Isaac Sim is licensed by NVIDIA. Review NVIDIA's EULA (Isaac Sim shows it the first time it starts) before using it. `submission.sh` accepts the EULA automatically for batch runs.

**Why the patches are needed:** OceanSim was written for Isaac Sim 5.0, but Isaac Sim 5.0 crashes with Turing's GPU driver (595.x), so this setup uses Isaac Sim 6.0.1. These OceanSim functions had to be updated for Isaac Sim 6:

| Isaac Sim 5.0 | Isaac Sim 6.0.1 |
| --- | --- |
| `add_update_semantics` | `add_labels` (from Jackson's ARC example) |
| `CustomMultiIntField` / `CustomMultiFloatField` | `_CustomMultiIntField` / `_CustomMultiFloatField` |
| `acquire_physx_interface` | `get_physx_interface` |
| `_update_scenario(self, step)` | `_update_scenario(self, step, *args)` |

**Why the Vulkan ICD file is needed:** Turing's standard NVIDIA graphics driver entry (`libGLX_nvidia`) fails to load on the GPU nodes, so Isaac Sim reports `ERROR_INCOMPATIBLE_DRIVER`. A small file at `~/.local/share/vulkan/icd.d/nvidia_egl.json` points Vulkan to NVIDIA's headless driver (`libEGL_nvidia`) instead:

```json
{
    "file_format_version" : "1.0.0",
    "ICD": {
        "library_path": "/usr/lib/x86_64-linux-gnu/libEGL_nvidia.so.0",
        "api_version" : "1.3.275"
    }
}
```

## Step 3: OceanSim Assets

Start this step early. The download and upload can take a few hours, and can run while the setup script installs.

**1. Download (on your laptop).** Download the OceanSim assets from this Google Drive folder: [OceanSim_assets (Google Drive)](https://drive.google.com/drive/folders/1qg4-Y_GMiybnLc1BFjx0DsWfR0AgeZzA). The download is very large (about 15 GB), so Drive splits it into about 11 zip parts. You need every part. Allow your browser to download multiple files if it asks.

**2. Upload to Turing (PowerShell on your laptop):**

```powershell
scp $HOME\Downloads\OceanSim_assets*.zip <username>@turing.wpi.edu:~/
```

The transfer may take a couple of hours depending on your WiFi speed. Campus WiFi is usually much faster than home plus VPN.

**3. Unzip (on Turing):**

```bash
cd ~
for z in OceanSim_assets*.zip; do unzip -n "$z"; done
```

`-n` skips files that already exist, so re-running is safe.

**4. Check the result (on Turing):**

```bash
ls ~/OceanSim_assets
du -sh ~/OceanSim_assets
```

You should see 6 folders (`Bluerov`, `collected_MHL`, `collected_rock`, `DMWilson`, `sample_sdg`, `Towfish`), about 22 GB in total.

**5. Register the asset path with OceanSim (on Turing).** Either re-run `bash setup.sh` (it registers them automatically), or run:

```bash
source $HOME/oceansim/.venv/bin/activate
python $HOME/oceansim/exts/isaacsim.oceansim/config/register_asset_path.py $HOME/OceanSim_assets
deactivate
```

**6. Clean up the zips (on Turing):** `rm ~/OceanSim_assets*.zip`

## Step 4: Desktop Setup (GUI)

Go to [ondemand.turing.wpi.edu](https://ondemand.turing.wpi.edu/pun/sys/dashboard/batch_connect/sessions) and select **Apptainer Desktop**. Fill out the specifications. A good starting point is: 2 hours, 4 CPUs, 32 GB, RTX6000B GPU. Startup and scene loading take a while, so 1 hour can be tight. This submits a request to the queue, and the wait will vary. When it's ready, click **Launch Desktop**.

> [!NOTE]
> The desktop's ISAACSIM app uses its own Isaac Sim 6.0.1 install (set up by ARC's app on first launch), separate from the one `setup.sh` installs for batch jobs. Both load the same patched OceanSim.

**Open Isaac Sim:**

1. Open the **ISAACSIM** app on the desktop and choose **Execute**.
2. Wait for it to finish loading. The first launch is slow; wait until the progress bar in the bottom-right disappears.
3. Check **Help → About** shows Isaac Sim 6.0.1.
4. **Don't click "update"** if Isaac Sim says a new version is available. The patches are made for 6.0.1.

**Load OceanSim (first time only):**

1. **Window → Extensions.**
2. Click the ☰ menu next to the search bar → **Settings**.
3. Under **Extension Search Paths**, click the green **+** and add `/home/<username>/oceansim/exts`.
4. Search for **oceansim**, **enable** it, and tick **AUTOLOAD** so it loads in future sessions.

**Run the Sensor Example:**

1. Open **OceanSim → Sensor Example** from the top menu.
2. **Untick Enable ROS** (ROS doesn't work in this setup).
3. Tick the sensors you want (start with **Underwater Camera**).
4. Click **LOAD**, wait for the scene, then click **RUN**.

Useful links:

- [Running Graphical Applications - Turing Documentation](https://docs.turing.wpi.edu/software/graphical/)
- [Using OpenOnDemand - Turing Documentation](https://docs.turing.wpi.edu/getting-started/ondemand/)
- [Adding and Updating Extensions - Isaac Sim 6.0.1](https://docs.isaacsim.omniverse.nvidia.com/6.0.1/utilities/updating_extensions.html)

## Step 5: Running from the Command Line (Batch)

Batch jobs run without a GUI and save their output to files. Use them for actual experiments and data generation.

**Run the smoke test (on Turing):**

```bash
cd ~/oceansim-turing-setup
sbatch submission.sh
squeue -u $USER
```

If you installed somewhere other than `~/oceansim`, submit with `sbatch --export=ALL,OCEANSIM_DIR=/path/to/folder submission.sh`.

**Check the result when it finishes:**

```bash
tail -3 oceansim-<jobid>.out
ls $HOME/oceansim/output/<jobid> | wc -l
```

Success looks like `SUCCESS: 60 underwater frames rendered`, with 60 PNGs in `~/oceansim/output/<jobid>/`.

**Copy the images to your laptop (PowerShell):**

```powershell
scp -r <username>@turing.wpi.edu:~/oceansim/output/<jobid> ./oceansim-frames
```

**Run your own script:** `sbatch submission.sh my_script.py`. Start from `oceansim_smoke_test.py`. Isaac Sim 6 needs two things that differ from OceanSim's 5.0 instructions:

1. **Loading the extension:** pass `--ext-folder $HOME/oceansim/exts` in `SimulationApp`'s `extra_args`, then call `enable_extension("isaacsim.oceansim")`.
2. **Stepping:** use `rep.orchestrator.step()`. With `world.step()` alone, the underwater camera silently produces no images.

## Credits

- **Jackson, WPI Academic & Research Computing (ARC):** original OceanSim-on-Turing example (`setup.sh`, `submission.sh`, `oceansim_smoke_test.py`), the `add_labels` patch, and the Vulkan ICD fix. This repo extends that work.
- **[OceanSim](https://github.com/umfieldrobotics/OceanSim)** by the University of Michigan Field Robotics Group (BSD-3-Clause). The patch in this repo modifies OceanSim's code.
- **[NVIDIA Isaac Sim](https://developer.nvidia.com/isaac/sim):** installed from NVIDIA's servers by `setup.sh`; not redistributed here.