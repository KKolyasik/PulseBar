"""Layout for dmgbuild. Run Tools/dmg.sh from a macOS development machine."""
import os

app = os.path.abspath("dist/Пульс.app")
files = [app]
symlinks = {"Applications": "/Applications"}
icon = os.path.join(app, "Contents/Resources/Pulse.icns")
background = os.path.abspath(".build/Install.png")
window_rect = ((180, 160), (620, 340))
icon_locations = {"Пульс.app": (155, 178), "Applications": (465, 178)}
icon_size = 104
text_size = 14
format = "UDZO"
