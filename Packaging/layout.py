# dmgbuild settings for a read-only, drag-to-Applications disk image.
format = "UDZO"
size = "20M"
files = ["build/SnapToClip.app", ("LICENSE", "MIT License.txt")]
symlinks = {"Applications": "/Applications"}
background = "build/Installer.png"
window_rect = ((170, 140), (600, 400))
icon_locations = {"SnapToClip.app": (151, 190), "Applications": (449, 190), "MIT License.txt": (300, 302)}
icon_size = 92
text_size = 14
