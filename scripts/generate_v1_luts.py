from pathlib import Path

profiles = {
    "neutral_clean": (1.00, 1.00, 1.00),
    "soft_film_daylight": (1.02, 1.00, 0.98),
    "warm_indoor": (1.06, 1.01, 0.94),
    "night_clean": (0.96, 0.98, 1.04),
    "landscape_vivid": (0.98, 1.04, 1.03),
}

out_dir = Path("Angela/Resources/LUTs")
out_dir.mkdir(parents=True, exist_ok=True)

size = 17
for lut_id, gains in profiles.items():
    lines = [f'TITLE "{lut_id}"', f"LUT_3D_SIZE {size}"]
    for b in range(size):
        for g in range(size):
            for r in range(size):
                rv = min(1.0, (r / (size - 1)) * gains[0])
                gv = min(1.0, (g / (size - 1)) * gains[1])
                bv = min(1.0, (b / (size - 1)) * gains[2])
                lines.append(f"{rv:.6f} {gv:.6f} {bv:.6f}")
    (out_dir / f"{lut_id}.cube").write_text("\n".join(lines) + "\n", encoding="utf-8")
