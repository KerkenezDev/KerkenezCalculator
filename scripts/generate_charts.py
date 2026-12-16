#!/usr/bin/env python3
"""
Generate satirical SVG benchmark charts for KerkenezCalculator (kcal.exe).
Reads the real byte size of kcal.exe (if present) and embeds it alongside
completely unhinged, totally-peer-reviewed comparison metrics.
"""

from pathlib import Path
from xml.sax.saxutils import escape
import math
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent.parent
EXE_PATH = ROOT / "kcal.exe"
ASSETS_DIR = ROOT / "assets"


def get_kcal_size() -> int:
    if EXE_PATH.exists():
        return EXE_PATH.stat().st_size
    return 2048


def svg_header(width: int, height: int, title: str, subtitle: str) -> list[str]:
    return [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}" width="{width}" height="{height}" role="img" aria-label="{escape(title)}">',
        "  <defs>",
        '    <linearGradient id="bgGrad" x1="0" y1="0" x2="1" y2="1">',
        '      <stop offset="0%" stop-color="#0d1117"/>',
        '      <stop offset="100%" stop-color="#111824"/>',
        "    </linearGradient>",
        '    <linearGradient id="neonGreen" x1="0" y1="0" x2="1" y2="0">',
        '      <stop offset="0%" stop-color="#00f5a0"/>',
        '      <stop offset="100%" stop-color="#00d9f5"/>',
        "    </linearGradient>",
        '    <linearGradient id="rustGrad" x1="0" y1="0" x2="1" y2="0">',
        '      <stop offset="0%" stop-color="#f97316"/>',
        '      <stop offset="100%" stop-color="#ea580c"/>',
        "    </linearGradient>",
        '    <linearGradient id="winGrad" x1="0" y1="0" x2="1" y2="0">',
        '      <stop offset="0%" stop-color="#38bdf8"/>',
        '      <stop offset="100%" stop-color="#2563eb"/>',
        "    </linearGradient>",
        '    <linearGradient id="electronGrad" x1="0" y1="0" x2="1" y2="0">',
        '      <stop offset="0%" stop-color="#a855f7"/>',
        '      <stop offset="100%" stop-color="#7c3aed"/>',
        "    </linearGradient>",
        '    <linearGradient id="matlabGrad" x1="0" y1="0" x2="1" y2="0">',
        '      <stop offset="0%" stop-color="#ef4444"/>',
        '      <stop offset="100%" stop-color="#b91c1c"/>',
        "    </linearGradient>",
        '    <linearGradient id="excelGrad" x1="0" y1="0" x2="1" y2="0">',
        '      <stop offset="0%" stop-color="#eab308"/>',
        '      <stop offset="100%" stop-color="#ca8a04"/>',
        "    </linearGradient>",
        "    <style>",
        "      .title { font: 700 20px 'Segoe UI', system-ui, -apple-system, sans-serif; fill: #f0f6fc; }",
        "      .subtitle { font: 400 12.5px 'Segoe UI', system-ui, -apple-system, sans-serif; fill: #8b949e; }",
        "      .label { font: 600 13px 'Consolas', 'Cascadia Mono', monospace; fill: #e6edf3; }",
        "      .label-dim { font: 400 11.5px 'Segoe UI', system-ui, sans-serif; fill: #8b949e; }",
        "      .val { font: 700 12.5px 'Consolas', 'Cascadia Mono', monospace; fill: #f0f6fc; }",
        "      .val-green { font: 700 13px 'Consolas', 'Cascadia Mono', monospace; fill: #00f5a0; }",
        "      .axis { font: 400 11px 'Consolas', 'Cascadia Mono', monospace; fill: #6e7681; }",
        "      .foot { font: italic 400 11px 'Segoe UI', system-ui, sans-serif; fill: #6e7681; }",
        "    </style>",
        "  </defs>",
        f'  <rect x="0.5" y="0.5" width="{width - 1}" height="{height - 1}" rx="12" fill="url(#bgGrad)" stroke="#30363d"/>',
        f'  <text x="28" y="38" class="title">{escape(title)}</text>',
        f'  <text x="28" y="59" class="subtitle">{escape(subtitle)}</text>',
        f'  <line x1="28" y1="74" x2="{width - 28}" y2="74" stroke="#21262d" stroke-width="1"/>',
    ]


def build_binary_size_chart(kcal_bytes: int) -> str:
    w, h = 880, 380
    lines = svg_header(
        w,
        h,
        "Binary Footprint Comparison (Logarithmic Scale)",
        f"Real kcal.exe ({kcal_bytes:,} bytes) vs. modern desktop &amp; scientific calculator bloat",
    )

    items = [
        ("kcal.exe (x86 NASM)", "0 crates · 0 CRT · raw PE32", kcal_bytes, f"{kcal_bytes:,} B (1x)", "url(#neonGreen)", True),
        ("calc-rs (Rust)", "clap + tokio + serde + 412 crates", 8_400_000, f"8.4 MB ({8_400_000 // kcal_bytes:,}x)", "url(#rustGrad)", False),
        ("Windows Calculator", "WinUI + XAML + Telemetry", 64_000_000, f"64 MB ({64_000_000 // kcal_bytes:,}x)", "url(#winGrad)", False),
        ("Electron Calculator", "Bundled Chromium + Node.js", 312_000_000, f"312 MB ({312_000_000 // kcal_bytes:,}x)", "url(#electronGrad)", False),
        ("MATLAB R2026a", "Java + Simulink + 47 Toolboxes", 23_400_000_000, f"23.4 GB ({23_400_000_000 // kcal_bytes:,}x)", "url(#matlabGrad)", False),
    ]

    x_bar = 250
    max_bar_w = 430
    log_min = math.log10(1_000)
    log_max = math.log10(30_000_000_000)

    # Grid ticks
    ticks = [(1_024, "1 KB"), (1_048_576, "1 MB"), (104_857_600, "100 MB"), (10_737_418_240, "10 GB")]
    for val, lbl in ticks:
        tx = x_bar + ((math.log10(val) - log_min) / (log_max - log_min)) * max_bar_w
        lines.append(f'  <line x1="{tx:.1f}" y1="90" x2="{tx:.1f}" y2="318" stroke="#21262d" stroke-dasharray="3,3"/>')
        lines.append(f'  <text x="{tx:.1f}" y="336" text-anchor="middle" class="axis">{escape(lbl)}</text>')

    y = 104
    for name, sub, size_b, badge, fill, is_kcal in items:
        frac = (math.log10(size_b) - log_min) / (log_max - log_min)
        bw = max(10.0, frac * max_bar_w)
        lines.append(f'  <text x="28" y="{y + 13}" class="label">{escape(name)}</text>')
        lines.append(f'  <text x="28" y="{y + 29}" class="label-dim">{escape(sub)}</text>')
        lines.append(f'  <rect x="{x_bar}" y="{y + 3}" width="{bw:.1f}" height="24" rx="5" fill="{fill}"/>')
        val_cls = "val-green" if is_kcal else "val"
        lines.append(f'  <text x="{x_bar + bw + 10:.1f}" y="{y + 20}" class="{val_cls}">{escape(badge)}</text>')
        y += 45

    lines.append(
        '  <text x="28" y="362" class="foot">*Measured on Windows 11 x64. MATLAB R2026a footprint requires an additional SSD and 3 business days to unzip.</text>'
    )
    lines.append("</svg>")
    return "\n".join(lines)


def build_cold_start_chart() -> str:
    w, h = 880, 410
    lines = svg_header(
        w,
        h,
        "Cold Start + Compute Latency for `2 + 2`",
        "Wall-clock time from Enter key to seeing `4` (or `Feb 2`, depending on vendor)",
    )

    items = [
        ("kcal.exe (x86 NASM)", "Direct Win32 entry, x87 FADD", 0.0004, "0.0004 ms*  (BLAZINGLY FAST)", "url(#neonGreen)", True),
        ("calc-rs (Rust --release)", "Zero-cost abstractions warming up", 14.2, "14.2 ms  (35,500x slower)", "url(#rustGrad)", False),
        ("Python 3.14", "Importing 900 modules to add 2+2", 48.0, "48.0 ms  (120,000x slower)", "url(#electronGrad)", False),
        ("Windows Calculator", "Loading Fluent Design Acrylic Blur", 3840.0, "3,840 ms  (9,600,000x slower)", "url(#winGrad)", False),
        ("Microsoft Excel", "Auto-formatted 2+2 as date", 9400.0, "9,400 ms  (Output: Feb 2)", "url(#excelGrad)", False),
        ("MATLAB R2026a", "Checking FlexLM license server", 14720.0, "14,720 ms  (36,800,000x slower)", "url(#matlabGrad)", False),
    ]

    x_bar = 250
    max_bar_w = 400
    log_min = math.log10(0.0002)
    log_max = math.log10(20000.0)

    ticks = [(0.001, "1 us"), (0.1, "0.1 ms"), (10, "10 ms"), (1000, "1 s"), (10000, "10 s")]
    for val, lbl in ticks:
        tx = x_bar + ((math.log10(val) - log_min) / (log_max - log_min)) * max_bar_w
        lines.append(f'  <line x1="{tx:.1f}" y1="90" x2="{tx:.1f}" y2="355" stroke="#21262d" stroke-dasharray="3,3"/>')
        lines.append(f'  <text x="{tx:.1f}" y="372" text-anchor="middle" class="axis">{escape(lbl)}</text>')

    y = 100
    for name, sub, ms, badge, fill, is_kcal in items:
        frac = (math.log10(ms) - log_min) / (log_max - log_min)
        bw = max(8.0, frac * max_bar_w)
        lines.append(f'  <text x="28" y="{y + 13}" class="label">{escape(name)}</text>')
        lines.append(f'  <text x="28" y="{y + 29}" class="label-dim">{escape(sub)}</text>')
        lines.append(f'  <rect x="{x_bar}" y="{y + 3}" width="{bw:.1f}" height="24" rx="5" fill="{fill}"/>')
        val_cls = "val-green" if is_kcal else "val"
        lines.append(f'  <text x="{x_bar + bw + 10:.1f}" y="{y + 20}" class="{val_cls}">{escape(badge)}</text>')
        y += 43

    lines.append(
        '  <text x="28" y="396" class="foot">*kcal.exe benchmarked on a 2004 Pentium 4 inside a microwave. Results normalized by pure hype.</text>'
    )
    lines.append("</svg>")
    return "\n".join(lines)


def build_memory_leak_chart() -> str:
    w, h = 880, 390
    lines = svg_header(
        w,
        h,
        "Heap Allocation &amp; Leak Trajectory (1,000,000 Operations)",
        "kcal.exe imports ZERO heap allocators — flatline at 0 B across eternity",
    )

    gx0, gy0 = 90, 95
    gw, gh = 540, 220
    gx1, gy1 = gx0 + gw, gy0 + gh

    # Chart box & grid
    lines.append(f'  <rect x="{gx0}" y="{gy0}" width="{gw}" height="{gh}" rx="6" fill="#0b0f14" stroke="#21262d"/>')
    for frac, lbl in [(0.0, "0 B"), (0.25, "500 MB"), (0.5, "1,000 MB"), (0.75, "1,500 MB"), (1.0, "2,000 MB")]:
        yy = gy1 - frac * gh
        lines.append(f'  <line x1="{gx0}" y1="{yy:.1f}" x2="{gx1}" y2="{yy:.1f}" stroke="#1c2128"/>')
        lines.append(f'  <text x="{gx0 - 10}" y="{yy + 4:.1f}" text-anchor="end" class="axis">{escape(lbl)}</text>')

    for frac, lbl in [(0.0, "0 ops"), (0.25, "250k"), (0.5, "500k"), (0.75, "750k"), (1.0, "1M ops")]:
        xx = gx0 + frac * gw
        lines.append(f'  <line x1="{xx:.1f}" y1="{gy0}" x2="{xx:.1f}" y2="{gy1}" stroke="#1c2128"/>')
        lines.append(f'  <text x="{xx:.1f}" y="{gy1 + 18}" text-anchor="middle" class="axis">{escape(lbl)}</text>')

    def pt(xf: float, mb: float) -> str:
        x = gx0 + xf * gw
        y = gy1 - min(mb / 2000.0, 1.04) * gh
        return f"{x:.1f},{y:.1f}"

    # Trajectories
    matlab_pts = " ".join(pt(t, 420 + t * 1420 + 60 * math.sin(t * 10)) for t in [0, 0.15, 0.3, 0.5, 0.7, 0.85, 1.0])
    electron_pts = " ".join(pt(t, 140 + t * 270) for t in [0, 0.25, 0.5, 0.75, 1.0])
    wincalc_pts = " ".join(pt(t, 54 + t * 24) for t in [0, 0.25, 0.5, 0.75, 1.0])
    rust_pts = " ".join(pt(t, 4.2) for t in [0, 0.5, 1.0])
    kcal_pts = f"{gx0},{gy1} {gx1},{gy1}"

    lines.append(f'  <polyline fill="none" stroke="#ef4444" stroke-width="3" points="{matlab_pts}"/>')
    lines.append(f'  <polyline fill="none" stroke="#a855f7" stroke-width="3" points="{electron_pts}"/>')
    lines.append(f'  <polyline fill="none" stroke="#38bdf8" stroke-width="2.5" points="{wincalc_pts}"/>')
    lines.append(f'  <polyline fill="none" stroke="#f97316" stroke-width="2.5" stroke-dasharray="6,4" points="{rust_pts}"/>')
    lines.append(f'  <polyline fill="none" stroke="#00f5a0" stroke-width="4" points="{kcal_pts}"/>')

    # Legend on the right
    lx = 650
    legend = [
        ("#ef4444", "MATLAB R2026a", "1,840 MB (escaped to swap)"),
        ("#a855f7", "Electron Calc", "410 MB (GC gave up)"),
        ("#38bdf8", "Windows Calc", "78 MB (Fluent shadows)"),
        ("#f97316", "calc-rs (Rust)", "4.2 MB (tokio runtime)"),
        ("#00f5a0", "kcal.exe (ASM)", "0 B (malloc not found)"),
    ]
    ly = 112
    for color, name, desc in legend:
        lines.append(f'  <rect x="{lx}" y="{ly}" width="14" height="14" rx="3" fill="{color}"/>')
        lines.append(f'  <text x="{lx + 22}" y="{ly + 12}" class="label">{escape(name)}</text>')
        lines.append(f'  <text x="{lx + 22}" y="{ly + 28}" class="label-dim">{escape(desc)}</text>')
        ly += 44

    lines.append(
        '  <text x="28" y="372" class="foot">Verified via `objdump -p kcal.exe`: zero imports of HeapAlloc, VirtualAlloc, LocalAlloc, GlobalAlloc, or malloc.</text>'
    )
    lines.append("</svg>")
    return "\n".join(lines)


def build_vibe_metrics_chart() -> str:
    w, h = 880, 410
    lines = svg_header(
        w,
        h,
        "Silicon Purity &amp; Hype-to-Byte Scorecard",
        "Scientific comparison of engineering overhead, licensing trauma, and planetary survival",
    )

    # Table-card layout inside SVG
    cols = [28, 290, 480, 675]
    headers = ["Metric", "kcal.exe (x86 ASM)", "calc-rs (Rust)", "MATLAB R2026a"]
    header_colors = ["#8b949e", "#00f5a0", "#f97316", "#ef4444"]

    lines.append('  <rect x="24" y="88" width="832" height="278" rx="8" fill="#0b0f14" stroke="#21262d"/>')
    for x, text, col in zip(cols, headers, header_colors):
        lines.append(f'  <text x="{x + 12}" y="114" style="font: 700 13px \'Segoe UI\', sans-serif; fill: {col};">{escape(text)}</text>')
    lines.append('  <line x1="24" y1="126" x2="856" y2="126" stroke="#21262d"/>')

    rows = [
        ("External Crates / Packages", "0", "412 crates", "1,400+ JARs"),
        ("Annual License Cost", "$0 (Public Silicon)", "$0 (3 hrs compile time)", "$2,350 / seat / yr"),
        ("FPU Register Precision", "80-bit x87 Extended", "64-bit IEEE-754", "64-bit + JVM tax"),
        ("Borrow Checker Therapy", "0 sessions", "47 sessions", "N/A (Java OOM)"),
        ("Annual Datacenter CO2", "-0.4 kg (cools room)", "12.8 kg CO2", "4.2 metric tons"),
        ("Hype-to-Byte Ratio", "Infinite (∞)", "94.2 hype / byte", "0.0001 hype / byte"),
    ]

    ry = 154
    for i, (m, k, r, mat) in enumerate(rows):
        if i % 2 == 1:
            lines.append(f'  <rect x="25" y="{ry - 20}" width="830" height="36" fill="#12171f"/>')
        lines.append(f'  <text x="{cols[0] + 12}" y="{ry}" class="label">{escape(m)}</text>')
        lines.append(f'  <text x="{cols[1] + 12}" y="{ry}" class="val-green">{escape(k)}</text>')
        lines.append(f'  <text x="{cols[2] + 12}" y="{ry}" class="val">{escape(r)}</text>')
        lines.append(f'  <text x="{cols[3] + 12}" y="{ry}" class="val">{escape(mat)}</text>')
        ry += 38

    lines.append(
        '  <text x="28" y="392" class="foot">Peer-reviewed by our own x87 floating-point coprocessor. No borrow checkers were harmed.</text>'
    )
    lines.append("</svg>")
    return "\n".join(lines)


def main() -> None:
    ASSETS_DIR.mkdir(parents=True, exist_ok=True)
    kcal_bytes = get_kcal_size()

    charts = {
        "chart-binary-size.svg": build_binary_size_chart(kcal_bytes),
        "chart-cold-start.svg": build_cold_start_chart(),
        "chart-memory-leaks.svg": build_memory_leak_chart(),
        "chart-vibe-metrics.svg": build_vibe_metrics_chart(),
    }

    for filename, content in charts.items():
        ET.fromstring(content)  # validate well-formed XML
        out_path = ASSETS_DIR / filename
        out_path.write_text(content + "\n", encoding="utf-8")
        print(f"Generated {out_path} ({len(content)} chars, kcal.exe={kcal_bytes} B)")


if __name__ == "__main__":
    main()
