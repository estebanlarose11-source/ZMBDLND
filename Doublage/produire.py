import torch,sys,time,json,os,re,soundfile as sf,numpy as np
from qwen_tts import Qwen3TTSModel
torch.set_num_threads(4)
L=json.load(open('/home/user/ZMBDLND/Doublage/textes.json')); C=json.load(open('casting.json')); os.makedirs('brut',exist_ok=True)
seul=set(sys.argv[2:]) ; seed=int(sys.argv[1]) if len(sys.argv)>1 else 1
def dire(t):
    for a,b in (('4071','quatre, zéro, sept, un'),('2,50 m','deux mètres cinquante'),('sujet 01','sujet un'),('sujet 06','sujet six'),(' 60 ',' soixante '),('T’','T’'),('’',"'")): t=t.replace(a,b)
    return t
m=Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-Base",device_map="cpu",dtype=torch.bfloat16)
P={}; t0=time.time(); tot=0
F=[l for l in L if (l['id'] in seul if seul else not os.path.exists(f"brut/{l['id']}.wav"))]
ordre=['Julien','Roussel','Elise','Valcourt','Camille','Marc','Pilote','Operateur']
F.sort(key=lambda l:(l['id'].startswith('j')and l['id'][1:2] in 'mc' , ordre.index(l['role']) if l['role'] in ordre else 9, len(l['txt'])))
i=0
while i<len(F):
    r=F[i]['role']; n=len(F[i]['txt']); B=[F[i]]; i+=1
    while i<len(F) and len(B)<6 and F[i]['role']==r and len(F[i]['txt'])<n*1.5+12: B.append(F[i]); i+=1
    if r not in P: P[r]=m.create_voice_clone_prompt(ref_audio=f'ref/{r}_0.wav',ref_text=C[r]['txt'])
    torch.manual_seed(seed+i); T=[dire(b['txt']) for b in B]; t=time.time()
    w,sr=m.generate_voice_clone(text=T,language=['French']*len(T),voice_clone_prompt=P[r],max_new_tokens=int(max(map(len,T))*1.35+25))
    for b,x in zip(B,w): sf.write(f"brut/{b['id']}.wav",x,sr); tot+=len(x)/sr
    print(r,len(B),[b['id'] for b in B][:3],round(sum(len(x) for x in w)/sr,1),'s en',round(time.time()-t,1),'·',i,'/',len(F),flush=True)
print('FIN',tot,time.time()-t0)
