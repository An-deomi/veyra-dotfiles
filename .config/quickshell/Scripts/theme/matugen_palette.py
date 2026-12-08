import json
import subprocess


def _scheme_type_for_accent(accent: str) -> str:
    """Use monochrome for near-greyscale accents and fidelity for chromatic ones."""
    hex_str = str(accent).strip().lstrip("#")
    if len(hex_str) >= 6:
        try:
            r = int(hex_str[0:2], 16)
            g = int(hex_str[2:4], 16)
            b = int(hex_str[4:6], 16)
            if max(r, g, b) - min(r, g, b) < 12:
                return "scheme-monochrome"
        except ValueError:
            pass
    return "scheme-fidelity"


def generate(accent, is_dark):
    mode = "dark" if is_dark else "light"
    command = [
        "matugen", "color", "hex", accent,
        "--type", _scheme_type_for_accent(accent),
        "--mode", mode,
        "--json", "hex",
        "--dry-run",
    ]
    result = subprocess.run(
        command, capture_output=True, text=True, check=True, timeout=15
    )
    output = result.stdout
    start = output.find("{")
    if start < 0:
        raise ValueError("Matugen did not return JSON color data")
    data = json.loads(output[start:])
    palette = data["colors"]
    variant = "dark" if is_dark else "light"
    semantic = {}
    for name, values in palette.items():
        entry = values.get(variant, values.get("default", {}))
        color = entry.get("color")
        if color:
            semantic["m3_" + name] = color
    return semantic
