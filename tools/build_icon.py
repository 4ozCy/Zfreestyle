"""The app icon: the cut Z of the wordmark with a football resting on it.

    python tools/build_icon.py .
Writes icon.svg (icon in the editor) and the two layers of the Android launcher icon.
"""
import math, pathlib, sys

INK, TEXT, ACCENT = "#12161c", "#f3f0ea", "#ff7a52"
H = 292.0
W, BAR, CUT = H * 0.86, H * 0.23, H * 0.10


def poly(points, color):
    return f'<polygon points="{" ".join(f"{x:.1f},{y:.1f}" for x, y in points)}" fill="{color}"/>'


def ball(x, y, r):
    def ring(k, turn=0.0):
        return [(x + math.sin(math.tau * (i + turn) / 5) * r * k, y - math.cos(math.tau * (i + turn) / 5) * r * k) for i in range(5)]
    out = [f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="{TEXT}"/>', poly(ring(0.42), INK)]
    for (ax, ay), (bx, by) in zip(ring(0.42), ring(0.98)):
        out.append(f'<path d="M{ax:.1f} {ay:.1f}L{bx:.1f} {by:.1f}" stroke="{INK}" stroke-width="{r * 0.13:.1f}"/>')
    return "".join(out)


def mark(cx, cy, k):
    s = 1.25 * BAR
    body = [
        poly([(CUT, 0), (W, 0), (W, BAR), (0, BAR)], TEXT),
        poly([(W * 0.60, s), (W, s), (W * 0.40, H - s), (0, H - s)], ACCENT),
        poly([(0, H - BAR), (W, H - BAR), (W - CUT, H), (0, H)], TEXT),
        ball(W - 36, H - BAR - 42, 37),
    ]
    return f'<g transform="translate({cx - W * k / 2:.1f} {cy - H * k / 2:.1f}) scale({k})">{"".join(body)}</g>'


def svg(size, inner):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 512 512">{inner}</svg>\n'


root = pathlib.Path(sys.argv[1])
(root / "icon.svg").write_text(svg(256, f'<rect width="512" height="512" rx="104" fill="{INK}"/>' + mark(256, 256, 1.12)))
layers = root / "assets/ui"
(layers / "launcher_front.svg").write_text(svg(432, mark(256, 256, 0.80)))  # launchers crop to the middle 61 %
(layers / "launcher_back.svg").write_text(svg(432, f'<rect width="512" height="512" fill="{INK}"/>'))
