"""紹介画像を書き出す。python3 build.py
6.9 インチ（1320×2868）は ../、6.3 インチ（1206×2622）は ../6.3/ に出す。
撮った画面は、表示する幅にあらかじめ縮めておき、Chrome では縮めずに 1:1 で描く（文字をぼかさないため）。"""
import os, re, subprocess, shutil
HERE = os.path.dirname(os.path.abspath(__file__))
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
# ページごとの、画像の表示幅（CSS の px、6.9 インチのとき）
WIDTHS = {
    "concept": {"raw-guide-question.png": 1180},
    "1": {"raw-guide-flood.png": 1180},
    "2": {"raw-guide-measures.png": 1180},
    "3": {"raw-guide-pin.png": 1180},
    "4": {"raw-guide-template.png": 1180},
    "5": {"raw-menu.png": 1180},
    "6": {"sharecard.png": 840, "raw-sharesheet.png": 820},
    "7": {"raw-note2-dark.png": 1180},
    "8": {"raw-note5.png": 1180},
}
TARGETS = [(1.0, (1320, 2868), ".."), (1206 / 1320, (1206, 2622), "../6.3")]
build = os.path.join(HERE, "_build")
shutil.rmtree(build, ignore_errors=True); os.makedirs(build)
shutil.copy(os.path.join(HERE, "base.css"), build)
for scale, (w, h), outdir in TARGETS:
    for page, imgs in WIDTHS.items():
        html = open(os.path.join(HERE, f"{page}.html")).read()
        for name, cssw in imgs.items():
            px = round(cssw * scale)
            out = f"{name[:-4]}-{px}.png"
            subprocess.run(["sips", "--resampleWidth", str(px), os.path.join(HERE, "raw", name), "--out", os.path.join(build, out)], check=True, capture_output=True)
            html = html.replace(f'src="raw/{name}"', f'src="{out}"')
        if scale != 1.0:
            html = html.replace("</head>", f"<style>html{{zoom:{scale:.6f}}}</style></head>")
        path = os.path.join(build, f"{page}-{w}.html")
        open(path, "w").write(html)
        png = os.path.abspath(os.path.join(HERE, outdir, f"{page}.png"))
        subprocess.run([CHROME, "--headless", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                        "--allow-file-access-from-files", f"--window-size={w},{h}", f"--screenshot={png}", "file://" + path],
                       check=True, capture_output=True)
        print(png)
shutil.rmtree(build)
