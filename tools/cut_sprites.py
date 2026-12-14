import sys, numpy as np
from PIL import Image
from scipy import ndimage as ndi
src, out = sys.argv[1], sys.argv[2]
im = np.asarray(Image.open(src).convert('RGB')).astype(np.float32)
H, W, _ = im.shape
lum = im.mean(2)
cols = ['red','yellow','green','blue','purple']
rows = ['normal','stripe_h','stripe_v','bomb']
# locate centers: find gem bboxes roughly via strong local contrast
cx = [110, 312, 512, 714, 914]; cy = [112, 305, 497, 690]
cells = []
for r, rn in enumerate(rows):
    for c, cn in enumerate(cols):
        cells.append((f'{cn}_{rn}', cx[c], cy[r]))
cells.append(('rainbow', 512, 893))
S = 100  # half size
def fit_bg(crop):
    h, w, _ = crop.shape
    yy, xx = np.mgrid[0:h, 0:w]
    band = np.zeros((h, w), bool); b = 8
    band[:b] = band[-b:] = True; band[:, :b] = band[:, -b:] = True
    X = np.stack([np.ones_like(xx), xx, yy, xx*xx, yy*yy, xx*yy], -1).astype(np.float32)/np.array([1,w,h,w*w,h*h,w*h],np.float32)
    A = X[band]
    bg = np.zeros_like(crop)
    for ch in range(3):
        coef, *_ = np.linalg.lstsq(A, crop[band][:, ch], rcond=None)
        bg[..., ch] = X @ coef
    return bg
for name, x, y in cells:
    x0, y0 = max(0, x-S), max(0, y-S); x1, y1 = min(W, x+S), min(H, y+S)
    crop = im[y0:y1, x0:x1]
    bg = fit_bg(crop)
    diff = np.abs(crop - bg).max(2)
    core = diff > 70
    core = ndi.binary_closing(core, iterations=3)
    core = ndi.binary_fill_holes(core)
    lab, n = ndi.label(core)
    if n:
        sizes = ndi.sum(core, lab, range(1, n+1))
        keep = np.zeros(n+1, bool); keep[1:] = sizes > 40
        core = keep[lab]
    core = ndi.binary_fill_holes(core)
    soft = np.clip((diff - 22) / 70.0, 0, 1)
    alpha = np.maximum(core.astype(np.float32), soft)
    # remove soft alpha far from gem
    dist = ndi.distance_transform_edt(~core)
    alpha *= np.clip(1 - (dist - 14) / 10, 0, 1)
    a3 = alpha[..., None]
    fg = np.where(a3 > 0.02, (crop - (1 - a3) * bg) / np.maximum(a3, 0.02), 0)
    fg = np.clip(fg, 0, 255)
    rgba = np.dstack([fg, alpha * 255]).astype(np.uint8)
    img = Image.fromarray(rgba, 'RGBA')
    ys, xs = np.nonzero(core)
    ccx, ccy = (xs.min()+xs.max())/2, (ys.min()+ys.max())/2
    half = 92
    canvas = img.crop((int(ccx-half), int(ccy-half), int(ccx+half), int(ccy+half)))
    canvas = canvas.resize((128,128), Image.LANCZOS)
    bb = (xs.min(), ys.min(), xs.max(), ys.max())
    canvas.save(f'{out}/{name}.png')
    print(name, bb)
