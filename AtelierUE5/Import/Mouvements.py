"""Blender 4.3.2 en mode arrière-plan, argument après -- = chemin vers costume.glb."""
import bpy as b,pathlib,math,sys,re
from mathutils import Vector as V,Matrix
from math import sin,cos,pi,tau
source=pathlib.Path(sys.argv[-1]).resolve();out=pathlib.Path(__file__).resolve().parents[1]/'Animations'
out.mkdir(exist_ok=True)
b.ops.wm.read_factory_settings(use_empty=True)
b.ops.import_scene.gltf(filepath=str(source))
s=b.context.scene;arm=next(o for o in s.objects if o.type=='ARMATURE')
bones={p.name.split('_')[0]:p for p in arm.pose.bones}
arm.animation_data_create()
for track in list(arm.animation_data.nla_tracks):arm.animation_data.nla_tracks.remove(track)
idle=next(a for a in b.data.actions if '_Idle_' in a.name)
arm.animation_data.action=idle;s.frame_set(0)
start={n:p.matrix_basis.copy() for n,p in bones.items()}
def refresh():b.context.view_layer.update()
def move(n,position):
 p=bones[n];m=p.matrix.copy();m.translation=V(position);p.matrix=m;refresh()
def point(n,child,goal):
 p=bones[n];q=bones[child];v=(q.head-p.head).normalized();rot=v.rotation_difference(V(goal).normalized());m=p.matrix.copy();t=m.translation.copy();m=rot.to_matrix().to_4x4()@m;m.translation=t;p.matrix=m;refresh()
def curve(t):
 t=max(0,min(t,1));return t*t*(3-2*t)
arm.animation_data.action=None
s.render.fps=30;s.frame_start=1
b.ops.object.select_all(action='DESELECT');arm.select_set(True);b.context.view_layer.objects.active=arm
for name,frames in [('Saisie',48),('CoupRecu',24),('Chute',45),('Ramper',54),('Devorer',66)]:
 action=b.data.actions.new('A_'+name);arm.animation_data.action=action;s.frame_end=frames+1
 for f in range(0,frames+1,3):
  for n,p in bones.items():p.matrix_basis=start[n];p.rotation_mode='QUATERNION'
  refresh()
  t=f/frames;beat=sin(t*tau);crawl=name=='Ramper';eat=name=='Devorer'
  grab=curve(t/.36)*(1-curve((t-.62)/.38)) if name=='Saisie' else 0
  hit=curve(t/.22)*(1-curve((t-.22)/.78)) if name=='CoupRecu' else 0
  fall=curve((t-.08)/.76) if name=='Chute' else 0
  chew=.52+.48*cos(4*pi*t) if eat else 0
  hip=(.037*beat if crawl else .032*hit,.39*fall+.065*hit,.70-.57*fall-.52*crawl-.315*eat-.058*grab+(.021*cos(t*4*pi) if crawl else .014*chew))
  move('Hips',hip)
  bend=.12+.34*grab-.43*hit-1.67*fall+1.23*crawl+(.89+.41*chew if eat else 0)
  point('Spine','Spine3',(.18*hit,-sin(bend),cos(bend)))
  point('Neck','Head',(.13*beat,-.51 if not fall else fall,.92 if crawl else 1.-1.74*eat*chew))
  for side,r in [('Left',1),('Right',-1)]:
   wave=beat*r
   thigh=(r*.28,-.61,-.81);shin=(-r*.13,.47,-.92)
   if crawl:
    thigh=(r*.34,1,-.12+.09*wave);shin=(r*.12,1,.04+.16*wave)
   if eat:thigh=(r*.42,-.59,-.76);shin=(r*.11,1,.016)
   if fall:
    thigh=V(thigh).lerp(V((r*.27,-1,.064)),fall);shin=V(shin).lerp(V((.07*r,-1,-.09)),fall)
   point(side+'UpLeg',side+'Leg',thigh);point(side+'Leg',side+'Foot',shin)
   if crawl or eat:point(side+'Foot',side+'ToeBase',(r*.15,1,-.18))
   upper=V((r*.4,-.23,-1));lower=V((r*.19,-.66,-.81))
   if grab:
    upper=upper.lerp(V((r*(.43-.29*t),-1,.16)),grab);lower=lower.lerp(V((-r*.28,-1,.02+.12*r)),grab)
   if hit:upper=upper.lerp(V((r*.8,.55,-.25)),hit);lower=lower.lerp(V((r*.24,-1,.18)),hit)
   if fall:upper=upper.lerp(V((r,.24,-.18)),fall);lower=lower.lerp(V((r*.63,.86,.06)),fall)
   if crawl:upper=V((r*.61,-.21-.69*wave,-.51));lower=V((-r*.29,-1,-.20+.11*wave))
   if eat:upper=V((r*.59,-.36,-.97));lower=V((-r*.49,-.69,-.38+.23*chew))
   point(side+'Arm',side+'ForeArm',upper);point(side+'ForeArm',side+'Hand',lower)
   if grab:point(side+'Hand',side+'HandMiddle1',(-r*.37,-1,-.21))
  low=min(p.head.z for p in arm.pose.bones if p.name!='_rootJoint')
  if low<.012:move('Hips',V(hip)+V((0,0,.012-low)))
  for p in arm.pose.bones:
   p.keyframe_insert('rotation_quaternion',frame=1+f)
   p.keyframe_insert('location',frame=1+f)
   p.keyframe_insert('scale',frame=1+f)
 action.use_fake_user=True
 s.frame_set(1)
 b.ops.export_scene.fbx(filepath=str(out/('A_'+name+'.fbx')),use_selection=True,object_types={'ARMATURE'},add_leaf_bones=False,axis_forward='-Y',axis_up='Z',bake_anim=True,bake_anim_use_all_actions=False,bake_anim_use_nla_strips=False,bake_anim_simplify_factor=0)
 print('EXPORT',name,flush=True)
for path in out.glob('*.fbx'):
 b.ops.wm.read_factory_settings(use_empty=True);b.ops.import_scene.fbx(filepath=str(path))
 assert len(b.data.actions)==1
 a=b.data.actions[0];assert a.frame_range[1]>a.frame_range[0]
 print('CONTROLE',path.name,list(a.frame_range),len(a.fcurves),flush=True)
