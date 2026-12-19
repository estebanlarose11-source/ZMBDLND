"""Prépare les modèles du métro (lot U8e) pour l'import de la carte : la rame, la rangée de sièges de quai et le
tourniquet (unreal/Import/Sources/souterrain, licences dans CREDITS.md).

Chaque glb d'origine a plusieurs nœuds (repère Sketchfab, échelles) : Unreal en ferait plusieurs maillages. Ici tout
est aplati en un seul nœud sans transformation, un maillage, une primitive par matière d'origine (textures gardées),
et écrit dans Import/Carte/modeles/souterrain__<nom>.glb, que zmb_import_carte.py importe et inscrit au registre
(assets_ue.json, « souterrain/<nom> »).

La rame est faite comme dans souterrain.gd : mise à 15,70 m de long, centrée, plancher (au tiers de la hauteur,
343/1036) à y = 0 ; les deux baies arrachées (côté nord au milieu, côté sud à la deuxième porte) sont ôtées du
maillage ; les affiches réelles et le plan en anglais sont remplacés par les nôtres (bandeau_rame.jpg, plan_rame.jpg,
UV refaites panneau par panneau) ; inox terni, vitres sales, éclairage mort.

Lecture des glb : à lancer avec python3 -I (fichiers venus d'ailleurs).
"""
import json
import math
import os
import struct
import sys

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
SOURCES = os.path.join(ICI, "..", "Import", "Sources", "souterrain")
MODELES = os.path.join(ICI, "..", "Import", "Carte", "modeles")

CAR_LEN = 15.7
FLOOR_K = 343.0 / 1036.0
DOOR_N = 0.0
DOOR_S = 4.67

COMP = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NB = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def lire(p):
    d = open(p, "rb").read()
    mg, ver, ln = struct.unpack("<III", d[:12])
    if mg != 0x46546C67:
        raise ValueError("pas un glb : " + p)
    o = 12
    j, binb = None, b""
    while o < ln:
        cl, ct = struct.unpack("<II", d[o:o + 8])
        c = d[o + 8:o + 8 + cl]
        if ct == 0x4E4F534A:
            j = json.loads(c)
        elif ct == 0x004E4942:
            binb = c
        o += 8 + cl
    return j, bytearray(binb)


def acc(j, binb, i):
    a = j["accessors"][i]
    n = NB[a["type"]]
    dt = np.dtype(COMP[a["componentType"]])
    cnt = a["count"]
    if "bufferView" not in a:
        return np.zeros((cnt, n), dtype=dt)
    bv = j["bufferViews"][a["bufferView"]]
    o = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    st = bv.get("byteStride", 0) or n * dt.itemsize
    raw = np.frombuffer(bytes(binb), dtype=np.uint8, count=st * (cnt - 1) + n * dt.itemsize, offset=o)
    out = np.empty((cnt, n), dtype=dt)
    for k in range(cnt):
        out[k] = np.frombuffer(raw[k * st:k * st + n * dt.itemsize].tobytes(), dtype=dt)
    if a.get("normalized") and dt != np.float32:
        out = out.astype(np.float64) / np.iinfo(dt).max
    return out


def acc_rapide(j, binb, i):
    """Lecture vectorisée (sommets serrés ou entrelacés)."""
    a = j["accessors"][i]
    n = NB[a["type"]]
    dt = np.dtype(COMP[a["componentType"]])
    cnt = a["count"]
    bv = j["bufferViews"][a["bufferView"]]
    o = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    st = bv.get("byteStride", 0) or n * dt.itemsize
    if st == n * dt.itemsize:
        return np.frombuffer(bytes(binb[o:o + cnt * st]), dtype=dt).reshape(cnt, n).copy()
    raw = np.frombuffer(bytes(binb[o:o + st * cnt]) + b"\0" * st, dtype=np.uint8)[:st * cnt].reshape(cnt, st)[:, :n * dt.itemsize]
    return np.frombuffer(raw.tobytes(), dtype=dt).reshape(cnt, n).copy()


def matrice(node):
    if "matrix" in node:
        return np.array(node["matrix"], dtype=np.float64).reshape(4, 4).T
    t = np.array(node.get("translation", [0, 0, 0]), dtype=np.float64)
    x, y, z, w = node.get("rotation", [0, 0, 0, 1])
    s = np.array(node.get("scale", [1, 1, 1]), dtype=np.float64)
    R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                  [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                  [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    M = np.eye(4)
    M[:3, :3] = R * s[None, :]
    M[:3, 3] = t
    return M


def instances(j):
    """(maillage, matrice monde) pour chaque nœud qui porte un maillage."""
    out = []
    sc = j["scenes"][j.get("scene", 0)]

    def visite(i, M):
        nd = j["nodes"][i]
        W = M @ matrice(nd)
        if "mesh" in nd:
            out.append((nd["mesh"], W))
        for c in nd.get("children", []):
            visite(c, W)
    for r in sc["nodes"]:
        visite(r, np.eye(4))
    return out


def aplatir(j, binb):
    """Liste de primitives aplaties : dict(pos, nrm, tan, uv, idx, material)."""
    prims = []
    for mi, W in instances(j):
        N3 = np.linalg.inv(W[:3, :3]).T
        flip = np.linalg.det(W[:3, :3]) < 0
        for pr in j["meshes"][mi]["primitives"]:
            if pr.get("mode", 4) != 4:
                continue
            at = pr["attributes"]
            P = acc_rapide(j, binb, at["POSITION"]).astype(np.float64)
            P = P @ W[:3, :3].T + W[:3, 3]
            nrm = None
            if "NORMAL" in at:
                nrm = acc_rapide(j, binb, at["NORMAL"]).astype(np.float64) @ N3.T
                nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-12)
            tan = None
            if "TANGENT" in at:
                t4 = acc_rapide(j, binb, at["TANGENT"]).astype(np.float64)
                t3 = t4[:, :3] @ W[:3, :3].T
                t3 /= np.maximum(np.linalg.norm(t3, axis=1, keepdims=True), 1e-12)
                tan = np.concatenate([t3, t4[:, 3:4] * (-1 if flip else 1)], axis=1)
            uv = acc_rapide(j, binb, at["TEXCOORD_0"]).astype(np.float64) if "TEXCOORD_0" in at else np.zeros((len(P), 2))
            if "indices" in pr:
                idx = acc_rapide(j, binb, pr["indices"]).reshape(-1).astype(np.int64)
            else:
                idx = np.arange(len(P), dtype=np.int64)
            if flip:
                idx = idx.reshape(-1, 3)[:, [0, 2, 1]].reshape(-1)
            prims.append({"pos": P, "nrm": nrm, "tan": tan, "uv": uv, "idx": idx, "material": pr.get("material")})
    return prims


def ecrire(chemin, j, binb, prims, images_neuves=None):
    """Nouveau glb : matières, textures, échantillonneurs et images d'origine (images remplacées au besoin)."""
    blob = bytearray()
    views, accs = [], []

    def push(data, target=None):
        while len(blob) % 4:
            blob.append(0)
        o = len(blob)
        blob.extend(data)
        v = {"buffer": 0, "byteOffset": o, "byteLength": len(data)}
        if target:
            v["target"] = target
        views.append(v)
        return len(views) - 1

    def push_acc(arr, comp, typ, target, mnmx=False):
        iv = push(arr.tobytes(), target)
        a = {"bufferView": iv, "componentType": comp, "count": int(arr.shape[0]), "type": typ}
        if mnmx:
            a["min"] = arr.min(axis=0).astype(float).tolist()
            a["max"] = arr.max(axis=0).astype(float).tolist()
        accs.append(a)
        return len(accs) - 1

    images = []
    for ii, im in enumerate(j.get("images", [])):
        if images_neuves and ii in images_neuves:
            data, mime = images_neuves[ii]
        else:
            bv = j["bufferViews"][im["bufferView"]]
            o = bv.get("byteOffset", 0)
            data, mime = bytes(binb[o:o + bv["byteLength"]]), im.get("mimeType", "image/png")
        images.append({"bufferView": push(data), "mimeType": mime})
    out_prims = []
    for p in prims:
        if len(p["idx"]) == 0:
            continue
        used = np.unique(p["idx"])
        remap = np.full(len(p["pos"]), -1, dtype=np.int64)
        remap[used] = np.arange(len(used))
        attrs = {"POSITION": push_acc(p["pos"][used].astype(np.float32), 5126, "VEC3", 34962, True)}
        if p["nrm"] is not None:
            attrs["NORMAL"] = push_acc(p["nrm"][used].astype(np.float32), 5126, "VEC3", 34962)
        if p["tan"] is not None:
            attrs["TANGENT"] = push_acc(p["tan"][used].astype(np.float32), 5126, "VEC4", 34962)
        attrs["TEXCOORD_0"] = push_acc(p["uv"][used].astype(np.float32), 5126, "VEC2", 34962)
        ii = push_acc(remap[p["idx"]].astype(np.uint32), 5125, "SCALAR", 34963)
        pr = {"attributes": attrs, "indices": ii}
        if p["material"] is not None:
            pr["material"] = p["material"]
        out_prims.append(pr)
    while len(blob) % 4:
        blob.append(0)
    nj = {"asset": {"generator": "ZMBLAND preparer_modeles_souterrain.py", "version": "2.0"}, "scene": 0,
          "scenes": [{"nodes": [0]}], "nodes": [{"name": os.path.splitext(os.path.basename(chemin))[0], "mesh": 0}],
          "meshes": [{"primitives": out_prims}], "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    for k in ("materials", "textures", "samplers"):
        if k in j:
            nj[k] = j[k]
    if images:
        nj["images"] = images
    # extensions des textures et matières (KHR_texture_transform, etc.) : gardées telles quelles
    if j.get("extensionsUsed"):
        nj["extensionsUsed"] = [e for e in j["extensionsUsed"] if e.startswith("KHR_")]
    js = json.dumps(nj, separators=(",", ":")).encode("utf-8")
    js += b" " * ((4 - len(js) % 4) % 4)
    corps = struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob)
    with open(chemin, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + len(corps)) + corps)
    n = sum(len(np.unique(p["idx"])) for p in prims if len(p["idx"]))
    return n


def bornes(prims):
    lo = np.min([p["pos"].min(axis=0) for p in prims], axis=0)
    hi = np.max([p["pos"].max(axis=0) for p in prims], axis=0)
    return lo, hi


def sombre(c, k):
    return [c[0] * k, c[1] * k, c[2] * k] + list(c[3:4] or [1.0])


def rame():
    j, binb = lire(os.path.join(SOURCES, "rame.glb"))
    prims = aplatir(j, binb)
    lo, hi = bornes(prims)
    size = hi - lo
    k = CAR_LEN / size[0]
    c = (lo + hi) / 2.0
    off = np.array([-c[0] * k, -lo[1] * k - size[1] * k * FLOOR_K, -c[2] * k])
    hw = size[2] * k / 2.0
    for p in prims:
        p["pos"] = p["pos"] * k + off
    noms = [m.get("name", "") for m in j.get("materials", [])]
    # les baies arrachées
    retires = 0
    for p in prims:
        P, I = p["pos"], p["idx"].reshape(-1, 3)
        ctr = P[I].mean(axis=1)
        door = (ctr[:, 1] > 0.05) & (ctr[:, 1] < 2.0) & (
            ((np.abs(ctr[:, 0] - DOOR_N) < 0.66) & (ctr[:, 2] > hw - 0.42)) | ((np.abs(ctr[:, 0] - DOOR_S) < 0.66) & (ctr[:, 2] < -hw + 0.42)))
        retires += int(door.sum())
        # affiches et plan : une image par panneau (deux triangles à la suite), lue de l'intérieur
        nom = noms[p["material"]] if p["material"] is not None else ""
        if nom in ("LongPosters", "material"):
            strip = nom == "LongPosters"
            idx = p["idx"]
            uv = p["uv"].copy()
            q = 0
            for t in range(0, len(idx) - 5, 6):
                ps = P[idx[t:t + 6]]
                plo, phi = ps.min(axis=0), ps.max(axis=0)
                w = max(phi[0] - plo[0], 0.001)
                h = max(phi[1] - plo[1], 0.001)
                side = 1.0 if (plo[2] + phi[2]) > 0.0 else -1.0
                row = float(q % 3)
                for kk in range(6):
                    pp = ps[kk]
                    u = (phi[0] - pp[0]) / w if side > 0 else (pp[0] - plo[0]) / w
                    v = (phi[1] - pp[1]) / h
                    if strip:
                        v = (row + v) / 3.0
                    uv[idx[t + kk]] = (u, v)
                q += 1
            p["uv"] = uv
        p["idx"] = I[~door].reshape(-1)
    # vieillir les matières, nos images à la place des affiches réelles
    images_neuves = {}
    for mi, m in enumerate(j.get("materials", [])):
        n = m.get("name", "")
        pbr = m.setdefault("pbrMetallicRoughness", {})
        bc = pbr.get("baseColorFactor", [1, 1, 1, 1])
        if n in ("LongPosters", "material"):
            img = "bandeau_rame.jpg" if n == "LongPosters" else "plan_rame.jpg"
            tx = pbr.get("baseColorTexture", {}).get("index")
            if tx is not None:
                src = j["textures"][tx].get("source")
                if src is not None:
                    images_neuves[src] = (open(os.path.join(SOURCES, img), "rb").read(), "image/jpeg")
                pbr["baseColorTexture"].pop("extensions", None)
            pbr["baseColorFactor"] = [0.62, 0.62, 0.6, 1.0] if n == "LongPosters" else [0.7, 0.7, 0.66, 1.0]
        elif n in ("Light", "WhiteLgt"):
            m["emissiveFactor"] = [e * 0.06 for e in m.get("emissiveFactor", [0, 0, 0])]
            pbr["baseColorFactor"] = sombre(bc, 0.36)
        elif n == "RedLgt":
            m.pop("emissiveFactor", None)
            m.pop("emissiveTexture", None)
            pbr["baseColorFactor"] = [0.03, 0.002, 0.001, 1.0]
        elif n in ("Glass", "FrostedGlass"):
            m["alphaMode"] = "BLEND"
            pbr["baseColorFactor"] = [0.085, 0.095, 0.085, 0.62]
            pbr["roughnessFactor"] = 0.42
        else:
            m.pop("emissiveFactor", None)
            m.pop("emissiveTexture", None)
            pbr["baseColorFactor"] = sombre(bc, 0.38 if (n.startswith("SubwayBody") or n.startswith("Metal")) else 0.49)
            pbr["roughnessFactor"] = min(1.0, pbr.get("roughnessFactor", 1.0) + 0.22)
    n = ecrire(os.path.join(MODELES, "souterrain__rame.glb"), j, binb, prims, images_neuves)
    lo, hi = bornes(prims)
    print("rame : %d sommets, %d triangles ôtés aux portes, %.2f x %.2f x %.2f m, demi-largeur %.2f" % (n, retires, *(hi - lo), hw))


def simple(nom):
    j, binb = lire(os.path.join(SOURCES, nom + ".glb"))
    prims = aplatir(j, binb)
    n = ecrire(os.path.join(MODELES, "souterrain__%s.glb" % nom), j, binb, prims)
    lo, hi = bornes(prims)
    print("%s : %d sommets, de %s à %s" % (nom, n, np.round(lo, 2).tolist(), np.round(hi, 2).tolist()))


def main():
    rame()
    simple("banc")
    simple("portillon")


if __name__ == "__main__":
    if not sys.flags.isolated:
        print("à lancer avec python3 -I")
    main()
