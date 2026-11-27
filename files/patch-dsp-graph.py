#!/usr/bin/env python3
"""Adjust lemmyg/t2-apple-audio-dsp's MacBookPro16,1 speaker graph (configs/16_1/graph.json) for everyday listening.

Changes (each measured on a real 16,1 - see docs/FIXES.md "Speakers"):
  1. remove the two LSP loud_comp stages (loudness compensation tied to the volume slider) -> plain volume
  2. raise the FIR convolvers: woofers x17.8 (+25 dB), tweeters x22.4 (+27 dB). Measured with pink noise at -11 dBFS RMS:
     the stock graph peaked at -22 dBFS on the woofers / -27 dBFS on the tweeters (far too quiet), with this change at
     about -15 / -13 dBFS.
  3. add a safety limiter on the tweeters too (the stock graph only limits the woofers) - same settings as woofer_lim,
     only acts near full scale
  4. if the bankstown LV2 plugin is NOT installed, drop the virtual-bass stage so the graph still loads
Usage: patch-dsp-graph.py path/to/graph.json [--woofer-gain 17.8] [--tweeter-gain 22.4] [--no-bass]"""
import json, shutil, subprocess, sys

args = sys.argv[1:]
if not args: sys.exit(__doc__)
path = args[0]
def opt(name, default):
    return float(args[args.index(name) + 1]) if name in args else default
WG, TG = opt("--woofer-gain", 17.8), opt("--tweeter-gain", 22.4)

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

# 4) virtual bass only if the plugin exists
if "--no-bass" in args or not have_bankstown():
    if any(n["name"] == "virtualbass" for n in fg["nodes"]):
        fg["nodes"] = [n for n in fg["nodes"] if n["name"] != "virtualbass"]
        fg["links"] = [l for l in fg["links"] if not l["output"].startswith("virtualbass:")]
        fg["inputs"] = ["copyL:In", "copyR:In"]
        print("bankstown not installed - virtual bass left out (install it and re-run for fuller bass)")

json.dump(g, open(path, "w"), indent=4)
print("graph patched:", path, {n["name"]: n.get("config", {}).get("gain") for n in fg["nodes"] if n.get("label") == "convolver"})
