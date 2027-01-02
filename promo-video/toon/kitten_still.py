"""The worried kitten of SideEffects.tsx as a picture: python kitten_still.py ../public/assets/kitten.png"""
import sys
from kittens import *
Z = C.ImageSurface(C.FORMAT_ARGB32, 1080, 1040); kit(C.Context(Z), "mochi", 500, 330, 2.9, .5, "wet", (0, .1), .7, .9, "wobble", sweat=1); Z.write_to_png(sys.argv[1])
