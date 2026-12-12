"""ctypes wrapper for raster.c (compiled on first use)."""
import ctypes
import pathlib
import subprocess

import numpy as np

_here = pathlib.Path(__file__).parent
_so = pathlib.Path("/tmp/refmodel_raster.so")
if not _so.exists() or _so.stat().st_mtime < (_here / "raster.c").stat().st_mtime:
    subprocess.check_call(["gcc", "-O3", "-march=native", "-ffast-math", "-shared", "-fPIC", "-o", str(_so), str(_here / "raster.c"), "-lm"])
_lib = ctypes.CDLL(str(_so))
_f = ctypes.POINTER(ctypes.c_float)
_i = ctypes.POINTER(ctypes.c_int)


def zbuf(pix, faces, w, h):
    """pix: (N,3) pixel x, y, depth. Returns (depth (h,w), triangle id (h,w))."""
    P = np.ascontiguousarray(pix, np.float32)
    F = np.ascontiguousarray(faces, np.int32)
    d = np.empty(h * w, np.float32)
    t = np.empty(h * w, np.int32)
    _lib.zbuf(P.ctypes.data_as(_f), F.ctypes.data_as(_i), len(F), w, h, d.ctypes.data_as(_f), t.ctypes.data_as(_i))
    return d.reshape(h, w), t.reshape(h, w)


def uvfill(uv, faces, size):
    """Returns (triangle id (s,s), barycentrics (s,s,3)) for a UV layout."""
    U = np.ascontiguousarray(uv, np.float32)
    F = np.ascontiguousarray(faces, np.int32)
    t = np.empty(size * size, np.int32)
    b = np.zeros(size * size * 3, np.float32)
    _lib.uvfill(U.ctypes.data_as(_f), F.ctypes.data_as(_i), len(F), size, t.ctypes.data_as(_i), b.ctypes.data_as(_f))
    return t.reshape(size, size), b.reshape(size, size, 3)
