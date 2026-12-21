// Gestes empruntés : un pack de Cransh sans course ni sortie d'arme reçoit celles d'un autre pack du même auteur.
// Les bras sont les mêmes (mêmes os, mêmes longueurs) ; seule la prise de l'arme change. Le geste est donc ajouté
// « par différence » : pour chaque os, (pose du geste) − (pose de repos de son pack) + (pose de repos du pack qui reçoit).
// Ainsi les mains gardent la prise de leur arme et font le même mouvement.
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';

const base = (n) => n.getName().replace(/_\d+$/, '');
const qmul = (a, b) => [
  a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1],
  a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0],
  a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3],
  a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]];
const qinv = (a) => [-a[0], -a[1], -a[2], a[3]];

// première pose d'une animation (ou repos de l'os) : nœud → { translation, rotation, scale }
function firstPose(anim, nodes) {
  const pose = new Map();
  for (const n of nodes) pose.set(n, { translation: n.getTranslation(), rotation: n.getRotation(), scale: n.getScale() });
  if (anim) for (const c of anim.listChannels()) {
    const n = c.getTargetNode(), p = c.getTargetPath();
    if (!n || !pose.has(n) || !(p in pose.get(n))) continue;
    pose.get(n)[p] = c.getSampler().getOutput().getElement(0, []);
  }
  return pose;
}

// dest (Document) reçoit l'animation `clip` du fichier src sous le nom `name`.
// srcRef / dstRef : animations de repos (fin du nom) ; gun : { os de l'arme du pack source : os de l'arme qui reçoit }
export async function borrow(dest, srcFile, clip, name, srcRef, dstRef, gun = {}) {
  const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
  const sr = (await io.read(srcFile)).getRoot(), dr = dest.getRoot();
  const sa = sr.listAnimations().find((a) => a.getName().endsWith(clip));
  if (!sa) throw new Error(`${srcFile} : pas d'animation ${clip}`);
  const sJ = sr.listSkins()[0].listJoints(), dJ = dr.listSkins()[0].listJoints();
  const byBase = new Map(dJ.map((n) => [base(n), n]));
  const sPose = firstPose(sr.listAnimations().find((a) => a.getName().endsWith(srcRef)), sJ);
  const dPose = firstPose(dr.listAnimations().find((a) => a.getName().endsWith(dstRef)), dJ);
  const anim = dest.createAnimation(name), buf = dr.listBuffers()[0];
  let n = 0;
  for (const c of sa.listChannels()) {
    const sn = c.getTargetNode(), path = c.getTargetPath();
    if (!sn || !sPose.has(sn) || path === 'weights') continue;
    const dn = byBase.get(gun[base(sn)] || base(sn));
    if (!dn) continue;
    const s = c.getSampler(), inp = s.getInput(), out = s.getOutput();
    if (s.getInterpolation() === 'CUBICSPLINE') throw new Error(`${clip} : courbes non prises en charge`);
    const s0 = sPose.get(sn)[path], d0 = dPose.get(dn)[path];
    const vals = [];
    for (let i = 0; i < out.getCount(); i++) {
      const v = out.getElement(i, []);
      let w;
      if (path === 'rotation') w = qmul(d0, qmul(qinv(s0), v));
      else if (path === 'translation') w = [0, 1, 2].map((k) => d0[k] + v[k] - s0[k]);
      else w = [0, 1, 2].map((k) => d0[k] * (v[k] / (s0[k] || 1)));
      vals.push(...w);
    }
    const ti = dest.createAccessor().setType('SCALAR').setArray(new Float32Array(inp.getArray())).setBuffer(buf);
    const to = dest.createAccessor().setType(path === 'rotation' ? 'VEC4' : 'VEC3').setArray(new Float32Array(vals)).setBuffer(buf);
    const ns = dest.createAnimationSampler().setInput(ti).setOutput(to).setInterpolation(s.getInterpolation());
    anim.addSampler(ns).addChannel(dest.createAnimationChannel().setTargetNode(dn).setTargetPath(path).setSampler(ns));
    n++;
  }
  console.log(`  + ${name} (${n} pistes, de ${clip})`);
}
