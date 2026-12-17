import subprocess, sys, os, glob, re, json
SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT+"/sounds", exist_ok=True); os.makedirs(OUT+"/music", exist_ok=True)
def f(name):
    m=[p for p in glob.glob(SRC+"/**/"+name, recursive=True) if "__MACOSX" not in p and not p.endswith(".sfk")]
    assert m, name; return m[0]
def run(args): subprocess.run(["ffmpeg","-v","error","-y"]+args, check=True)
def peak(p):
    r=subprocess.run(["ffmpeg","-i",p,"-af","volumedetect","-f","null","-"],capture_output=True,text=True).stderr
    return float(re.search(r"max_volume: (-?[\d.]+)",r).group(1))
def lufs(p):
    r=subprocess.run(["ffmpeg","-i",p,"-af","ebur128","-f","null","-"],capture_output=True,text=True).stderr
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS",r)[-1])
COMMON="aresample=44100,aformat=channel_layouts=stereo"
def sfx(out, inputs, extra="", gains=None, target=-1.5):
    tmp="/tmp/build/tmp.wav"
    args=[]
    for i in inputs: args+=["-i",f(i)]
    n=len(inputs)
    if n==1: fc=f"[0:a]{COMMON}{','+extra if extra else ''}[o]"
    else:
        g=gains or [1]*n
        fc="".join(f"[{k}:a]{COMMON},volume={g[k]}[a{k}];" for k in range(n))
        fc+="".join(f"[a{k}]" for k in range(n))+f"amix=inputs={n}:normalize=0{','+extra if extra else ''}[o]"
    run(args+["-filter_complex",fc,"-map","[o]",tmp])
    # trim trailing silence + short fade, normalise peak
    gain=target-peak(tmp)
    run(["-i",tmp,"-af",f"silenceremove=start_periods=1:start_threshold=-75dB:detection=peak,areverse,silenceremove=start_periods=1:start_threshold=-75dB:detection=peak,afade=t=in:d=0.02,areverse,volume={gain}dB",
         "-c:a","libvorbis","-q:a","6",f"{OUT}/sounds/{out}.ogg"])
S=[
 ("hit_stone",["bfh1_hit_03.ogg","bfh1_rock_hit_01.ogg"],"",[1,0.8]),
 ("break_stone",["bfh1_rock_breaking_01.ogg"],"",None),
 ("hit_metal",["bfh1_metal_hit_01.ogg"],"",None),
 ("break_metal",["impactMetal_000.ogg","bfh1_metal_falling_01.ogg"],"",[1,0.7]),
 ("hit_crystal",["bfh1_glass_hit_01.ogg"],"",None),
 ("break_crystal",["bfh1_glass_breaking_01.ogg"],"",None),
 ("hit_lava",["bfh1_hit_08.ogg","slime_000.ogg"],"asetrate=44100*0.85,aresample=44100,lowpass=f=3500",[1,0.35]),
 ("break_lava",["explosionCrunch_000.ogg","bfh1_rock_breaking_02.ogg"],"",[1,0.6]),
 ("hit_cosmic",["forceField_001.ogg","bfh1_glass_hit_02.ogg"],"atrim=0:0.6,afade=t=out:st=0.35:d=0.25",[0.7,0.8]),
 ("break_cosmic",["lowFrequency_explosion_001.ogg","bfh1_glass_breaking_02.ogg","forceField_003.ogg"],"",[1,0.6,0.5]),
 ("sell",["handleCoins.ogg"],"",None),
 ("buy",["chips-stack-1.ogg","confirmation_002.ogg"],"",[0.8,0.9]),
 ("click",["click1.wav"],"",None),
 ("bag_full",["error_006.ogg"],"",None),
 ("combat_hit",["bfh1_hit_05.ogg","bfh1_hit_10.ogg"],"",[1,0.7]),
 ("combat_clash",["sword_clash.1.ogg"],"",None),
 ("combat_finisher",["explosionCrunch_002.ogg","bfh1_hit_08.ogg"],"",[1,0.8]),
 ("combat_shatter",["bfh1_glass_breaking_03.ogg"],"",None),
 ("combat_quake",["lowFrequency_explosion_000.ogg","bfh1_rock_falling_01.ogg"],"",[1,0.5]),
]
for out,ins,ex,g in S:
    sfx(out,ins,ex,g, target=-3.0 if out=="click" else -1.5); print("ok",out)
# drill loop: seamless 2 s loop with 0.25 s crossfade, made from a steady part of the engine
L,X,st=2.0,0.25,1.0
src=f("spaceEngineSmall_000.ogg")
run(["-i",src,"-filter_complex",
 f"[0:a]{COMMON},asplit=2[a][b];[a]atrim={st+X}:{st+L},asetpts=PTS-STARTPTS[body];"
 f"[b]atrim={st}:{st+L+X},asetpts=PTS-STARTPTS,asplit=2[c][d];"
 f"[c]atrim={L}:{L+X},asetpts=PTS-STARTPTS,afade=t=out:d={X}[tail];[d]atrim=0:{X},asetpts=PTS-STARTPTS,afade=t=in:d={X}[head];"
 f"[tail][head]amix=inputs=2:normalize=0[xf];[xf][body]concat=n=2:v=0:a=1[o]","-map","[o]","/tmp/build/loop.wav"])
g=-3-peak("/tmp/build/loop.wav")
run(["-i","/tmp/build/loop.wav","-af",f"volume={g}dB","-c:a","libvorbis","-q:a","6",f"{OUT}/sounds/drill_loop.ogg"]); print("ok drill_loop")
# music: whole loopable tracks, static gain to -16 LUFS, peak-safe
for out,src in [("music_lobby",sys.argv[3]),("music_combat",sys.argv[4])]:
    trim=",silenceremove=start_periods=1:start_threshold=-70dB:detection=peak,areverse,silenceremove=start_periods=1:start_threshold=-70dB:detection=peak,areverse,afade=t=in:d=0.003,areverse,afade=t=in:d=0.003,areverse" if src.endswith(".mp3") else ""
    run(["-i",src,"-af",COMMON+trim,"/tmp/build/m.wav"])
    g=min(-16-lufs("/tmp/build/m.wav"), -1-peak("/tmp/build/m.wav"))
    run(["-i","/tmp/build/m.wav","-af",f"volume={g}dB","-c:a","libvorbis","-q:a","6",f"{OUT}/music/{out}.ogg"]); print("ok",out,round(g,1))
