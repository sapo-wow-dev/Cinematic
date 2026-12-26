"""The game's named pieces (atlases) the Interface pages' pictures use (UI/ShowPicture.lua's ART, UI/ShowScenes.lua), cut from
the art export's sheets, so the Menu Lab draws them as the game does instead of as grey stand-ins. build.py asks cut(name)."""

UNIT, CAST, MAP = ("Interface\\HUD\\" + n for n in ("UIUnitFrame2x", "..\\CastingBar\\UICastingBar2x", "UIMinimap2x"))
# name (lower case): sheet, x, y, w, h in the sheet's pixels.
CUTS = {
    "ui-hud-unitframe-player-portraiton": (UNIT, 0, 170, 396, 142),
    "ui-hud-unitframe-target-portraiton": (UNIT, 0, 450, 388, 136),
    "ui-hud-unitframe-targetoftarget-portraiton": (UNIT, 1115, 313, 240, 98),
    "ui-hud-unitframe-player-portraiton-bar-health": (UNIT, 890, 414, 248, 42),
    "ui-hud-unitframe-player-portraiton-bar-mana": (UNIT, 388, 570, 246, 18),
    "ui-hud-unitframe-target-portraiton-type": (UNIT, 888, 462, 266, 30),
    "ui-castingbar-filling-standard": (CAST, 0, 360, 420, 24),
    "ui-castingbar-frame": (CAST, 423, 3, 424, 25),
    "ui-castingbar-background": (CAST, 3, 187, 418, 28),
    "ui-hud-minimap-frame": (MAP, 2, 63, 430, 452),
    "nameplates-icon-elite-gold": ("Interface\\TargetingFrame\\Nameplates", 3, 3, 75, 75),
    "ui-questtracker-primary-objective-header": ("Interface\\QuestFrame\\QuestTracker2x", 16, 248, 554, 68),
}
for i, (name, x, y) in enumerate((("SpellbookAbilities", 0, 180), ("SpecTalents", 66, 12), ("Questlog", 132, 12),
                                  ("Achievements", 198, 180), ("Groupfinder", 462, 96), ("GameMenu", 594, 180))):
    CUTS["ui-hud-micromenu-%s-up" % name.lower()] = ("Interface\\HUD\\UIMicroMenu2x", x, y, 66, 68)
_sheets = {}


def cut(name, art):
    """The piece as an image, or None. art: a texture path's image (build.py's game_art)."""
    at = CUTS.get(name.lower()) if isinstance(name, str) else None
    if not at:
        return None
    sheet, x, y, w, h = at
    if sheet not in _sheets:
        _sheets[sheet] = art(sheet)
    im = _sheets[sheet]
    if im is None:
        return None
    im = im.crop((x, y, x + w, y + h))
    if name.lower() == "ui-hud-unitframe-target-portraiton":
        im.paste((0, 0, 0, 0), (382, 0, 388, 136))  # (the next piece on the sheet)
    return im
