# MacBookPro16,1 hardware on Linux

| Part | Detail | Linux status |
|---|---|---|
| CPU | Intel Core i7-9750H / i9-9880H / i9-9980HK (Coffee Lake, 45 W) | ✅ `intel_pstate`; RAPL power limits writable |
| GPU | AMD Radeon Pro 5300M / 5500M (Navi 14) + hidden Intel UHD 630 | ✅ `amdgpu` drives everything (default; iGPU stays hidden); VA-API decodes H.264, HEVC, VP9 — **no AV1**. Optional iGPU: see IGPU.md |
| Display | 16" 3072×1920 | ✅ use 200 % scaling |
| T2 chip | keyboard, trackpad, Touch Bar, audio, camera, SSD, Touch ID | ✅ with a T2 kernel (t2bce/apple-bce); Touch ID Ubuntu/Debian only |
| SSD | Apple AP0512/AP1024/… NVMe | ✅ |
| Wi-Fi / BT | Broadcom BCM4364 family | ✅ `brcmfmac` + firmware copied from macOS |
| Speakers | 6 drivers: 2 force-cancelling woofers + 1 tweeter per side | ✅ via `60-audio-dsp` (raw 6-channel + DSP) |
| Mics | 3-mic array | ⚠️ low level without DSP (t2linux); **dead on the unit this kit was built on (hardware)** |
| Fans | 2 fans, 1,700–5,600 rpm | ✅ SMC auto, or `30-fans` |
| SMC driver | `macsmc_hwmon` (new, kernel 7.x) or `applesmc` (t2linux kernels) | ✅ both supported by `mbp-fans` |
| Ambient light | ALS via iio | ✅ (kit turns auto-brightness off) |
| Sleep | | ⚠️ "partially working" (t2linux). Don't unload T2 modules before suspend. |
| Thunderbolt 3 | 4 ports | ✅ (`pcie_ports=native` if not) |

## SMC sensors worth knowing (`macsmc_hwmon` labels)
- `TC0P`/`TCXC`… CPU, `TG0P`/`TGDD` GPU, `TH0a/TH0b` SSD (Drive 0), `TH1a/TH1b` "Drive 1" (**no second SSD on this
  model** — on the build machine this sensor was shorted and read 87–89 °C), `TH0F/TH0X` = max of the drive sensors.
- Fans: `fan1/fan2` `_input/_min/_max/_target`. Writing targets needs `macsmc_hwmon.fan_control=Y`.
- Charger: `/sys/class/power_supply/macsmc-ac/input_power_limit` (96 W charger → 91.5 W).

## Power budget without a battery
CPU (Apple default PL1 100 W / PL2 125 W) + GPU (fixed 50 W cap) + system can exceed the charger. Apple relies on the
battery for peaks; the SMC asserts BD PROCHOT (800 MHz) when it can't. `20-power-cap` sets 30/40 W.
