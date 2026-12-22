# Headless OceanSim smoke test for Turing (Isaac Sim 6.0.1).
# Drops a cube in front of OceanSim's underwater camera, renders 60 frames,
# and writes them to $OCEANSIM_DIR/output/<jobid>/UW_image_*.png.
# Use it as a template for your own scripts.
import os
import sys
import time

from isaacsim import SimulationApp

OCEANSIM_DIR = os.environ.get("OCEANSIM_DIR", f"/scratch/{os.environ['USER']}/oceansim")
OUT_DIR = os.path.join(OCEANSIM_DIR, "output", os.environ.get("SLURM_JOB_ID", "local"))

# (1) Start Isaac Sim headless and tell it where the OceanSim extension lives.
simulation_app = SimulationApp(
    {
        "headless": True,
        "extra_args": ["--ext-folder", os.path.join(OCEANSIM_DIR, "exts")],
    }
)

# Isaac Sim / OceanSim imports must come after SimulationApp(...)
from isaacsim.core.utils.extensions import enable_extension

if not enable_extension("isaacsim.oceansim"):
    print("FAILED: could not enable isaacsim.oceansim", flush=True)
    simulation_app.close()
    sys.exit(1)
simulation_app.update()

import numpy as np
import omni.replicator.core as rep
from isaacsim.core.api import World
from isaacsim.core.api.objects import DynamicCuboid
from isaacsim.oceansim.sensors.UW_Camera import UW_Camera

# (2) Build a scene: ground plane, a falling orange cube, and an underwater camera.
world = World(stage_units_in_meters=1.0)
world.scene.add_default_ground_plane()
world.scene.add(
    DynamicCuboid(
        prim_path="/World/cube",
        name="cube",
        position=np.array([0.0, 0.0, 1.0]),
        scale=np.array([0.5, 0.5, 0.5]),
        color=np.array([1.0, 0.5, 0.0]),
    )
)
cam = UW_Camera(
    prim_path="/World/UW_camera",
    name="UW_Camera",
    resolution=(640, 480),
    translation=np.array([-4.0, 0.0, 1.5]),
)

world.reset()
cam.initialize(viewport=False, writing_dir=OUT_DIR)  # writing_dir=None to skip saving PNGs
world.play()

# (3) Render. On Isaac Sim 6, camera data is only captured on rep.orchestrator.step();
#     world.step() alone leaves UW_Camera with no data (and no error).
#     The renderer also needs ~15 s after startup before the first frame arrives.
t0 = time.time()
while cam._rgba_annot.get_data().size == 0 and time.time() - t0 < 900:
    rep.orchestrator.step(rt_subframes=1, pause_timeline=False)
print(f"renderer warm-up took {time.time() - t0:.0f}s", flush=True)

for i in range(60):
    rep.orchestrator.step(rt_subframes=1, pause_timeline=False)  # advances physics + renders
    cam.render()  # applies OceanSim's underwater effects and writes the image
    if i % 10 == 0:
        print(f"step {i}: cube at {world.scene.get_object('cube').get_world_pose()[0]}", flush=True)

# (4) Wait for image writes to finish, then report.
if cam._id > 0:
    cam._writing_backend.wait_until_done()
cam.close()
n_png = len([f for f in os.listdir(OUT_DIR) if f.endswith(".png")]) if os.path.isdir(OUT_DIR) else 0
if cam._id > 0 and n_png > 0:
    print(f"SUCCESS: {cam._id} underwater frames rendered, {n_png} PNGs in {OUT_DIR}", flush=True)
else:
    print(f"FAILED: {cam._id} frames rendered, {n_png} PNGs written", flush=True)
simulation_app.close()
