import subprocess, sys, re, glob
WS, X, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
def run(a): subprocess.run(["ffmpeg","-v","error","-y"]+a, check=True)
def peak(p):
    r=subprocess.run(["ffmpeg","-i",p,"-af","volumedetect","-f","null","-"],capture_output=True,text=True).stderr
    return float(re.search(r"max_volume: (-?[\d.]+)",r).group(1))
def g(n): return [p for p in glob.glob(X+"/**/"+n, recursive=True)][0]
C="aresample=44100,aformat=sample_fmts=fltp:channel_layouts=stereo"
def loopify(src, out, L, Xf, st, target):
    # seamless loop: body + crossfade of tail into head
    run(["-i",src,"-filter_complex",
     f"[0:a]{C},asplit=2[a][b];[a]atrim={st+Xf}:{st+L},asetpts=PTS-STARTPTS[body];"
     f"[b]atrim={st}:{st+L+Xf},asetpts=PTS-STARTPTS,asplit=2[c][d];"
     f"[c]atrim={L}:{L+Xf},asetpts=PTS-STARTPTS,afade=t=out:d={Xf}:curve=qsin[tail];[d]atrim=0:{Xf},asetpts=PTS-STARTPTS,afade=t=in:d={Xf}:curve=qsin[head];"
     f"[tail][head]amix=inputs=2:normalize=0[xf];[xf][body]concat=n=2:v=0:a=1[o]","-map","[o]","/tmp/build/l.wav"])
    gain=target-peak("/tmp/build/l.wav")
    run(["-i","/tmp/build/l.wav","-af",f"volume={gain}dB","-c:a","libvorbis","-q:a","6",out])
drill=WS+"/workshop - drill long.wav"
# 1) intro_drill: plain drill motor, 1.5 s loop from the steady part
loopify(drill, OUT+"/intro_drill.ogg", 1.5, 0.2, 1.0, -3)
# 2) intro_grind: same drill under load (slightly lower, more bass) + rock debris and crunches on top
rocks=[g(f"bfh1_rock_falling_0{i}.ogg") for i in (1,2,3,4,5)]+[g("bfh1_rock_breaking_01.ogg"),g("bfh1_rock_hit_01.ogg"),g("bfh1_hit_03.ogg")]
args=["-i",drill]+sum([["-i",r] for r in rocks],[])
fc=f"[0:a]{C},atrim=0.75:3.0,asetpts=PTS-STARTPTS,asetrate=44100*0.92,aresample=44100,bass=g=4,acrusher=bits=12:mix=0.15,volume=0.9[dr];"
delays=[0,350,700,1050,1400,200,900,1600]; vols=[0.5,0.45,0.5,0.45,0.5,0.35,0.6,0.5]
for i in range(len(rocks)):
    fc+=f"[{i+1}:a]{C},highpass=f=250,adelay={delays[i]}|{delays[i]},volume={vols[i]}[r{i}];"
fc+="[dr]"+"".join(f"[r{i}]" for i in range(len(rocks)))+f"amix=inputs={len(rocks)+1}:normalize=0:duration=first[o]"
run(args+["-filter_complex",fc,"-map","[o]","/tmp/build/grind_src.wav"])
loopify("/tmp/build/grind_src.wav", OUT+"/intro_grind.ogg", 1.6, 0.25, 0.15, -2)
print("ok")
