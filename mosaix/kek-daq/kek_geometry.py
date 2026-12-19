"""Generate the six-plane KEK compact geometry in ARTEMIS coordinates.
Reference: mosaix/tanaka/tracks.py, order, z, xy(), and offsets_mm.txt.
Beam along global X. Global Y,Z are ARTEMIS x,y in mm.
"""
import math
from pathlib import Path
from geometry.mosaix import Geometry

ORDER = (1,0,2,3,4,5)
Z = (0,49,106,260,318,374)
ORIGIN = 150  # DD4hep barrel needs positive radii. Relative distances are unchanged.

def write(path, offsets):
    shifts=[list(map(float,line.split())) for line in Path(offsets).read_text().splitlines()]
    if len(shifts)!=6: raise ValueError("Require six ordered alignment rows")
    cfg=Geometry().config
    cfg.pop("tile_spacing_mm")
    cfg["layer_x_mm"]=[ORIGIN+z for z in Z]
    cfg["tile_poses"]=[]
    for t in range(12):
        u=(157*(t%6)+77.5-470)*.0228
        v=(221.5+4)*(.0208 if t<6 else -.0208)
        cfg["tile_poses"].append(dict(center_mm=[-u,-v,0],
            rotation_vector_rad=[0,0,math.pi] if t<6 else [0,math.pi,0]))
    cfg["updates"]=[{str(i):dict(translation_mm=[0,-dx,-dy],rotation_vector_rad=[0,0,0])
                     for i,(dx,dy) in enumerate(shifts)}]
    tree=Geometry(cfg,pose="corrected").compact(acts_metadata=True)
    layers=tree.findall("./detectors/detector/layer")
    if len(layers)!=6: raise ValueError("Expected 6 layers")
    # Preserve physical placement order and the original layer bits of every CellID.
    for node,plane in zip(layers,ORDER): node.set("id",str(plane))
    with Path(path).open("xb") as out:
        tree.write(out,encoding="utf-8",xml_declaration=True)

if __name__=="__main__":
    import sys
    write(*sys.argv[1:])
