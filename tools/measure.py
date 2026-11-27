#!/usr/bin/env python3
"""Play sweep.wav N times through the DSP speakers at a set volume, record the FIFINE K669, deconvolve against
sweep_ref.wav, gate out room reflections, average, print 1/3-octave response (normalised to 500-2000 Hz)."""
import subprocess, sys, time, wave, json, numpy as np, os
os.environ["XDG_RUNTIME_DIR"]="/run/user/1000"
SINK="audio_effect.t2-161-speakers"; SRC="alsa_input.usb-3142_FIFINE_K669_Microphone-00.mono-fallback"
D=os.path.expanduser("~/macbook-tune/measure"); N=int(sys.argv[1]) if len(sys.argv)>1 else 2; TAG=sys.argv[2] if len(sys.argv)>2 else "r"
def rd(p):
    w=wave.open(p); x=np.frombuffer(w.readframes(w.getnframes()),dtype=np.int16).astype(float)/32768
    return x.reshape(-1,w.getnchannels())[:,0]
ref=rd(f"{D}/sweep_ref.wav")
vol=subprocess.run(["pactl","get-sink-volume",SINK],capture_output=True,text=True).stdout.split("/")[1].strip()
subprocess.run(["pactl","set-sink-volume",SINK,"60%"])
irs=[]; peaks=[]
try:
    for k in range(N):
        out=f"{D}/run/{TAG}{k}.wav"
        rec=subprocess.Popen(["pw-record","--target",SRC,"--rate","48000","--channels","1","--format","s16",out])
        time.sleep(0.7); subprocess.run(["pw-play","--target",SINK,f"{D}/sweep.wav"]); time.sleep(1.0)
        rec.terminate(); rec.wait()
        y=rd(out); peaks.append(20*np.log10(np.max(np.abs(y))+1e-9))
        n=1<<int(np.ceil(np.log2(len(y)+len(ref))))
        X=np.fft.rfft(ref,n); Y=np.fft.rfft(y,n)
        H=Y*np.conj(X)/(np.abs(X)**2+1e-3*np.max(np.abs(X)**2))
        ir=np.fft.irfft(H,n); irs.append(ir)
        time.sleep(1.5)
finally:
    subprocess.run(["pactl","set-sink-volume",SINK,vol])
SR=48000; ir=np.mean(irs,axis=0); p=int(np.argmax(np.abs(ir)))
def resp(win_ms):
    a=p-int(0.001*SR); b=p+int(win_ms*SR/1000); seg=ir[a:b]*np.r_[np.ones(b-a-int(0.002*SR)),np.hanning(2*int(0.002*SR))[int(0.002*SR):]]
    m=1<<16; F=np.fft.rfftfreq(m,1/SR); return F,20*np.log10(np.abs(np.fft.rfft(seg,m))+1e-12)
F,short=resp(6); _,long=resp(40)
cent=[50,63,80,100,125,160,200,250,315,400,500,630,800,1000,1250,1600,2000,2500,3150,4000,5000,6300,8000,10000,12500,16000]
def band(R,c):
    m=(F>=c/2**(1/6))&(F<c*2**(1/6)); return 10*np.log10(np.mean(10**(R[m]/10)))
lv={c:(band(long,c) if c<500 else band(short,c)) for c in cent}
ref_lv=np.mean([lv[c] for c in cent if 500<=c<=2000])
res={c:round(lv[c]-ref_lv,1) for c in cent}
json.dump({"peaks_dbfs":peaks,"bands":res},open(f"{D}/run/{TAG}.json","w"))
print("recording peaks dBFS:",[round(x,1) for x in peaks])
print(" ".join(f"{c}:{res[c]:+.1f}" for c in cent))
