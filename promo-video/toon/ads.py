"""Shared by the cartoon ads: the renderer and a phone with real gameplay. Its frames (git-ignored) are cut once, from promo-video/:
ffmpeg -i public/gameplay/throws.mp4 -vf "select='between(n,50,330)*not(mod(n,2))',setpts=N/30/TB,scale=420:-2" -fps_mode passthrough out/phone/%03d.png"""
import glob, os, subprocess, sys
from functools import lru_cache, partial
from multiprocessing import Pool
import imageio_ffmpeg
from cast import *
HERE = os.path.dirname(os.path.abspath(__file__)); SHOTS = sorted(glob.glob(os.path.join(HERE, "..", "out", "phone", "*.png"))); FPS = 30; B = .5


@lru_cache(4)
def shot(i): return C.ImageSurface.create_from_png(SHOTS[i])


def phone(c, x, y, s, t, rot=0.):
    """(x, y) = middle; s 1 = 420 px wide"""
    z = shot(int(t * FPS) % len(SHOTS)); w, h = z.get_width(), z.get_height(); c.save(); c.translate(x, y); c.rotate(rot); c.scale(s, s); box(c, rr(-w / 2 - 14, -h / 2 - 14, w + 28, h + 28, 56), "15121f", 7); path(c, rr(-w / 2, -h / 2, w, h, 44)); c.clip(); c.set_source_surface(z, -w / 2, -h / 2); c.paint(); c.restore()


def frame(scenes, i):
    t = i / FPS; b = t / B; k = max(j for j, (a, f) in enumerate(scenes) if a <= b + 1e-9); Z = C.ImageSurface(C.FORMAT_RGB24, W, H); c = C.Context(Z); u = b - scenes[k][0]; c.save(); scenes[k][1](c, u, t); c.restore()
    if k and u < .14: c.set_source_rgba(1, 1, 1, .55 * (1 - u / .14)); c.paint()
    Z.flush(); return bytes(Z.get_data())


def run(scenes, end):
    n = int(end * B * FPS); f = partial(frame, scenes)
    if sys.argv[1] == "--sheet":
        from PIL import Image
        N = list(range(10, n, 15)); cols = 13
        with Pool(8) as p: R = p.map(f, N)
        im = Image.new("RGB", (cols * 190, -(-len(N) // cols) * 338))
        for j, r in enumerate(R): im.paste(Image.frombuffer("RGB", (W, H), r, "raw", "BGRX").resize((188, 334)), (j % cols * 190, j // cols * 338))
        im.save(sys.argv[2], quality=90); return
    p = subprocess.Popen([imageio_ffmpeg.get_ffmpeg_exe(), "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "bgr0", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-i", sys.argv[2], "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-af", "loudnorm=I=-13:TP=-1:LRA=9", "-vf", "scale=out_color_matrix=bt709:out_range=tv", "-c:v", "libx264", "-crf", "17", "-preset", "medium", "-pix_fmt", "yuv420p", "-colorspace", "bt709", "-color_range", "tv", "-movflags", "+faststart", "-shortest", sys.argv[1]], stdin=subprocess.PIPE)
    with Pool(8) as q:
        for r in q.imap(f, range(n), 4): p.stdin.write(r)
    p.stdin.close(); sys.exit(p.wait())
