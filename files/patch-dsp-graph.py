#!/usr/bin/env python3
"""Adjust lemmyg/t2-apple-audio-dsp's MacBookPro16,1 speaker graph (configs/16_1/graph.json) for everyday listening.

Changes (each measured on a real 16,1 - see docs/FIXES.md "Speakers"):
  1. remove the two LSP loud_comp stages (loudness compensation tied to the volume slider) -> plain volume
  2. raise the FIR convolvers: woofers x7.1 (+17 dB), tweeters x6.3 (+16 dB). The stock graph is far too quiet
     (woofers -22 / tweeters -27 dBFS peak for -11 dBFS pink noise). The first fix (+25/+27 dB) was loud but made the
     limiters squash almost everything: fuzz/noise on videos and harsh, painful highs at max volume (FIXES 17).
  3. add a safety limiter on the tweeters too (the stock graph only limits the woofers); both limiters release in 250 ms
  4. virtual bass (bankstown LV2, amt 4.6) + a gentle +3.5 dB low shelf at 120 Hz; if bankstown is NOT installed the
     virtual-bass stage is left out so the graph still loads
Usage: patch-dsp-graph.py path/to/graph.json [--woofer-gain 7.1] [--tweeter-gain 6.3] [--no-bass]"""
import json, shutil, subprocess, sys

args = sys.argv[1:]
if not args: sys.exit(__doc__)
path = args[0]
def opt(name, default):
    return float(args[args.index(name) + 1]) if name in args else default
WG, TG = opt("--woofer-gain", 7.1), opt("--tweeter-gain", 6.3)

def have_bankstown():
    for d in ("/usr/lib/lv2", "/usr/lib64/lv2", "/usr/local/lib/lv2", "/usr/lib/x86_64-linux-gnu/lv2"):
        try:
            if subprocess.run(["sh", "-c", f"ls -d {d}/*bankstown*"], capture_output=True).returncode == 0: return True
        except OSError: pass
    return False

shutil.copy(path, path + ".orig")
g = json.load(open(path)); fg = g["filter.graph"]

# 1) no loudness compensation
first_in = {"ell:in": "copyL:In", "elr:in": "copyR:In"}
fg["nodes"] = [n for n in fg["nodes"] if n["name"] not in ("ell", "elr")]
links = []
for l in fg["links"]:
    if l["output"] in ("ell:out", "elr:out"): continue
    if l["input"] in first_in: l = {"output": l["output"], "input": first_in[l["input"]]}
    links.append(l)
fg["links"] = links
fg.pop("capture.volumes", None)

# 2) level
for n in fg["nodes"]:
    if n.get("label") == "convolver":
        n.setdefault("config", {})["gain"] = TG if n["name"] in ("convLT", "convRT") else WG

# 3) tweeter safety limiter
if not any(n["name"] == "tweeter_lim" for n in fg["nodes"]):
    wl = next((n for n in fg["nodes"] if n["name"] == "woofer_lim"), None)
    if wl:
        fg["nodes"].append({"type": "lv2", "plugin": wl["plugin"], "name": "tweeter_lim", "control": dict(wl["control"])})
        fg["outputs"] = ["tweeter_lim:out_l" if o == "convLT:Out" else "tweeter_lim:out_r" if o == "convRT:Out" else o for o in fg["outputs"]]
        fg["links"] += [{"output": "convLT:Out", "input": "tweeter_lim:in_l"}, {"output": "convRT:Out", "input": "tweeter_lim:in_r"}]
for n in fg["nodes"]:
    if n["name"] in ("woofer_lim", "tweeter_lim"): n["control"]["rt"] = 250.0   # smoother release, less pumping

# 3b) gentle bass shelf (+3.5 dB below 120 Hz) in front of the speaker split
if not any(n["name"] == "shelfL" for n in fg["nodes"]):
    for ch, cp in (("L", "copyL"), ("R", "copyR")):
        fg["nodes"].insert(0, {"type": "builtin", "label": "bq_lowshelf", "name": "shelf" + ch,
                               "control": {"Freq": 120.0, "Q": 0.7, "Gain": 3.5}})
        fg["links"].append({"output": "shelf%s:Out" % ch, "input": cp + ":In"})
    fg["inputs"] = ["shelfL:In", "shelfR:In"]

# 3c) virtual bass in front of everything (some upstream versions already have one: re-tune and re-link it)
VB = {"bypass": 0, "amt": 4.6, "sat_second": 1.5, "sat_third": 1.5, "blend": 0.8, "ceil": 200.0, "floor": 30.0}
vb = next((n for n in fg["nodes"] if n["name"] == "virtualbass"), None)
if vb: vb["control"] = dict(VB)
else: fg["nodes"].insert(0, {"type": "lv2", "plugin": "https://chadmed.au/bankstown", "name": "virtualbass", "control": dict(VB)})
fg["links"] = [l for l in fg["links"] if not l["output"].startswith("virtualbass:")]
fg["links"] = [{"output": "virtualbass:out_l", "input": "shelfL:In"}, {"output": "virtualbass:out_r", "input": "shelfR:In"}] + fg["links"]
fg["inputs"] = ["virtualbass:in_l", "virtualbass:in_r"]

# 4) virtual bass only if the plugin exists
if "--no-bass" in args or not have_bankstown():
    if any(n["name"] == "virtualbass" for n in fg["nodes"]):
        fg["nodes"] = [n for n in fg["nodes"] if n["name"] != "virtualbass"]
        fg["links"] = [l for l in fg["links"] if not l["output"].startswith("virtualbass:")]
        fg["inputs"] = ["shelfL:In", "shelfR:In"]
        print("bankstown not installed - virtual bass left out (install it and re-run for fuller bass)")

json.dump(g, open(path, "w"), indent=4)
print("graph patched:", path, {n["name"]: n.get("config", {}).get("gain") for n in fg["nodes"] if n.get("label") == "convolver"})
