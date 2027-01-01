"""Configuration loaded by dmgbuild from the project root."""
format = "UDZO"
compression_level = 9
files = ["build/ScreenHiDPI.app"]
symlinks = {"Applications": "/Applications"}
background = "build/installer.png"
window_rect = ((160, 180), (620, 350))
icon_locations = {"ScreenHiDPI.app": (155, 167), "Applications": (465, 167)}
icon_size = 104
text_size = 13
show_icon_preview = True
default_view = "icon-view"
show_toolbar = False
show_pathbar = False
show_status_bar = False
