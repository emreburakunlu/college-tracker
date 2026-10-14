# App icon — "Pop Cap" (direction 1)

1024×1024 master, flat square (iOS applies the rounded mask itself). No transparency in the final PNGs.

| file | use |
| --- | --- |
| AppIcon-Light.png | default icon (grape #7B4DFF bg) |
| AppIcon-Dark.png | dark appearance (ink #1A1530 bg, shadow turns grape) |
| AppIcon-Tinted.png | tinted appearance (grayscale on black) |
| icon-layer-bg.svg / icon-layer-symbol.svg | layers for Icon Composer (symbol has a transparent background) |
| *.svg | vector sources; gen.py regenerates all of them |

Colors: lemon #FFD23F board, tangerine #FF7A2F base, mint #27C28A knob, ink #1A1530 outline and hard shadow (26 px offset right/down, 26 px stroke).
Install: replace the three PNGs in CollegeTracker/CollegeTracker/Assets.xcassets/AppIcon.appiconset/ keeping the same file names (Contents.json already maps them).
