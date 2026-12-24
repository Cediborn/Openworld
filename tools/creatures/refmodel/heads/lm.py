"""468 face landmarks from a picture, given roughly where the eyes are."""
import sys, paths, numpy as np, cv2
from ai_edge_litert.interpreter import Interpreter
_i=None
def net():
    global _i
    if _i is None:
        _i=Interpreter(model_path=str(paths.HERE/'face_mesh.tflite')); _i.allocate_tensors()
    return _i
def run(img, le, re, passes=4):
    """img RGB uint8; le, re: eye centres in image px (image left, image right). Returns (468,3) px."""
    i=net(); inp=i.get_input_details()[0]; outs=i.get_output_details()
    le,re=np.array(le,float),np.array(re,float)
    L=None
    for k in range(passes):
        if L is None:
            c=(le+re)/2; d=np.linalg.norm(re-le); ang=np.arctan2(re[1]-le[1],re[0]-le[0])
            size=d*3.6; c=c+np.array([-np.sin(ang),np.cos(ang)])*d*0.55
        else:
            a=L[33,:2]; b=L[263,:2]; ang=np.arctan2(b[1]-a[1],b[0]-a[0])
            lo=L[:,:2].min(0); hi=L[:,:2].max(0); c=(lo+hi)/2; size=max(hi-lo)*1.5
        s=192/size; R=np.array([[np.cos(-ang),-np.sin(-ang)],[np.sin(-ang),np.cos(-ang)]])*s
        M=np.hstack([R,(np.array([96,96])-R@c)[:,None]])
        crop=cv2.warpAffine(img,M,(192,192),flags=cv2.INTER_AREA if s<1 else cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE)
        i.set_tensor(inp['index'],(crop[None].astype(np.float32)/255.0)); i.invoke()
        o=[i.get_tensor(x['index']) for x in outs]
        pts=[x for x in o if x.size==1404][0].reshape(468,3); conf=[x for x in o if x.size==1]
        Ri=np.linalg.inv(R); L=np.empty((468,3)); L[:,:2]=(pts[:,:2]-96)@Ri.T+c; L[:,2]=pts[:,2]/s
    return L, conf[0].ravel()[0] if conf else 0
