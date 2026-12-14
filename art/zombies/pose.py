# Repère les articulations de chaque zombie (mediapipe) et détoure (rembg) → art/zombies/out/<id>.png + pose.json
import json, sys, numpy as np, cv2
import mediapipe as mp
from mediapipe.tasks.python import vision, BaseOptions
from rembg import remove, new_session
IDS = ['civil', 'femme', 'tactique', 'brute', 'soldat']
det = vision.PoseLandmarker.create_from_options(vision.PoseLandmarkerOptions(base_options=BaseOptions(model_asset_path='art/src/pose_landmarker_heavy.task')))
NAMES = {0: 'nose', 11: 'shL', 12: 'shR', 13: 'elL', 14: 'elR', 15: 'wrL', 16: 'wrR', 23: 'hipL', 24: 'hipR', 25: 'knL', 26: 'knR', 27: 'anL', 28: 'anR'}
sess = new_session('isnet-general-use')
out = {}
import os; os.makedirs('art/zombies/out', exist_ok=True)
for i in IDS:
    img = cv2.imread(f'art/zombies/src/{i}.jpg'); h, w = img.shape[:2]
    P = 400; big = cv2.copyMakeBorder(img, P, P, P * 2, P * 2, cv2.BORDER_CONSTANT, value=(255, 255, 255)); H, W = big.shape[:2]
    r = det.detect(mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(cv2.cvtColor(big, cv2.COLOR_BGR2RGB))))
    if not r.pose_landmarks: print('pas de pose', i); continue
    lm = r.pose_landmarks[0]
    pts = {n: [round(lm[k].x * W - P * 2, 1), round(lm[k].y * H - P, 1)] for k, n in NAMES.items()}
    rgba = np.array(remove(cv2.cvtColor(img, cv2.COLOR_BGR2RGB), session=sess))
    a = rgba[..., 3]; ys, xs = np.where(a > 20)
    pts['box'] = [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())]
    cv2.imwrite(f'art/zombies/out/{i}.png', cv2.cvtColor(rgba, cv2.COLOR_RGBA2BGRA))
    out[i] = pts; print(i, pts)
json.dump(out, open('art/zombies/out/pose.json', 'w'), indent=1)
