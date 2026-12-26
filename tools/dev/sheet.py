"""sheet.py out.jpg columns width file...: pictures side by side."""
import sys, cv2, numpy as np
out, cols, w = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
im = []
for f in sys.argv[4:]:
    x = cv2.imread(f)
    if x is None: print("no", f); continue
    x = cv2.resize(x, (w, int(x.shape[0] * w / x.shape[1])), interpolation=cv2.INTER_AREA)
    cv2.putText(x, f.split("/")[-1][:-4], (8, 20), 0, 0.55, (0, 0, 0), 3); cv2.putText(x, f.split("/")[-1][:-4], (8, 20), 0, 0.55, (255, 255, 255), 1)
    im.append(x)
while len(im) % cols: im.append(np.zeros_like(im[0]))
cv2.imwrite(out, np.vstack([np.hstack(im[i:i + cols]) for i in range(0, len(im), cols)]), [1, 88])
