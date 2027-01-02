"""The Orc's player frame, the first race (dev copy only: .pkgmeta leaves its files out). Media/orc_frame.png is the user's design, 2027-01-02, cut out.
From the repo root: python Media/make_orc_art.py      -> Textures/OrcFrame{,Small,Tiny}.tga and OrcHoles.tga, as make_class_art.py makes a class's; it prints the boxes for
Dev/RaceCard.lua. Nothing of it moves."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_class_art as art  # noqa: E402
import make_class_moves as moves  # noqa: E402

art.GROUND['orc'] = ((.2, .16, .14), (.075, .06, .05))      # (behind the level: dark hide)
moves.Cut = lambda key, pic: pic
art.make('orc')
