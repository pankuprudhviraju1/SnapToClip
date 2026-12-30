# dmgbuild settings for a read-only, drag-to-Applications disk image.
format = "UDZO"
size = "20M"
files = ["build/SnapToClip.app"]
symlinks = {"Applications": "/Applications"}
background = "build/Installer.png"
window_rect = ((170, 140), (600, 344))
icon_locations = {"SnapToClip.app": (151, 206), "Applications": (449, 206)}
icon_size = 108
text_size = 14
