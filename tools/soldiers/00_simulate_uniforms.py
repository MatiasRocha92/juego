"""Simula la tela de una prenda (JUG-342) y la guarda en source/sim_<prenda>.blend. Tarda menos de un minuto; correr las dos en paralelo.

  blender -b --factory-startup --python-exit-code 1 --python tools/soldiers/00_simulate_uniforms.py -- jacket|pants
"""
import importlib.util
import math
import os
import sys
import time

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import garment as G  # noqa: E402

sp = importlib.util.spec_from_file_location("base", os.path.join(HERE, "01_build_base_soldier_and_rig.py"))
B = importlib.util.module_from_spec(sp)
sp.loader.exec_module(B)
V, which = B.V, sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
A = lambda p: Vector((abs(p.x), p.y, p.z))
ax = (V("hand") - V("upperarm")).normalized()
t0 = time.time()
import numpy as np
def table(e,n,L):
    x=np.linspace(0,L,n); return x,np.concatenate([[0],np.cumsum((e(x[1:])+e(x[:-1]))/2*(L/(n-1)))])
G1=lambda x,m,s: np.exp(-((x-m)/s)**2)
if which=="jacket":
    ob=B.to_object("j",B.jacket_parts()); B.fuse(ob,.0125,5)
    wr=lambda p:(A(p)-V("hand")).dot(ax)
    el=(V("forearm")-V("upperarm")).dot(ax); L=(V("hand")-V("upperarm")).length
    X1,D1=table(lambda x:.13+.20*G1(x,el,.06)+.18*G1(x,L*.85,.05),200,L)
    X2,D2=table(lambda x:.06+.16*G1(x,.26,.07),200,.40)
    def stretch(p):
        q=A(p); s=(q-V("upperarm")).dot(ax)
        if q.x>.19 and s>0:
            k=ax*float(np.interp(s,X1,D1)); return p+Vector((k.x*(1 if p.x>0 else -1),k.y,k.z))
        return p-Vector((0,0,float(np.interp(1.28-p.z,X2,D2)))) if p.z<1.28 and q.x<.21 else p
    G.simulate(ob,lambda p:p.z<.892 or p.z>1.549 or wr(p)>-.004, stretch, lambda p:max(p.z<.912,p.z>1.48,wr(p)>-.030 and A(p).x>.4))
else:
    ob=B.to_object("p",B.pants_parts()); B.fuse(ob,.0125,5)
    kz=V("shin").z
    X1,D1=table(lambda x:.09+.20*G1(x,.86-kz+.02,.07)+.24*G1(x,.86-.30,.05)+.06*G1(x,.02,.04),300,.66)
    def stretch(p): return p-Vector((0,0,float(np.interp(.86-p.z,X1,D1)))) if p.z<.86 else p
    G.simulate(ob,lambda p:p.z>1.000 or p.z<.228, stretch, lambda p:max(p.z>.975,p.z<.255))
ob.name = ob.data.name = "sim_" + which
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(B.OUT, "sim_%s.blend" % which))
print("SIMULADO", which, "%.0f s" % (time.time() - t0), len(ob.data.vertices), "vertices")
