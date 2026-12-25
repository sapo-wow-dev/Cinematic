"""Builds Tools/style-lab/out/preview-scenes-mock.html (git-ignored: it holds the game's own art, read from the Forever
art export): a picker for the places behind the previews (ns.PREVIEW_SCENES): the game's loading-screen paintings, each tried in them.
python -I Tools/preview-scenes-mock-build.py"""
import base64, io, json, pathlib, struct
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
ROOT = pathlib.Path(__file__).resolve().parent.parent
GAME = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface/Glues/LoadingScreens")

def blp(path):
    """A BLP2's full picture, by Pillow's own block decoder (its BLP reader takes seconds a file)."""
    b = path.read_bytes()
    _, enc, alpha, kind, _, w, h = struct.unpack_from("<IBBBBII", b, 4)
    at, size = struct.unpack_from("<I", b, 20)[0], struct.unpack_from("<I", b, 84)[0]
    assert b[:4] == b"BLP2" and enc == 2, path
    n = 1 if alpha <= 1 else 3 if kind == 7 else 2
    return Image.frombytes("RGBA", (w, h), b[at:at + size], "bcn", n).convert("RGB")

def url(im, **how):
    buf = io.BytesIO()
    im.save(buf, "WEBP", method=4, **how)
    return "data:image/webp;base64," + base64.b64encode(buf.getvalue()).decode()

# The painting inside each file, without frame and logo: top, bottom (shares of the file; every file is shown 16:9).
CUTS = {"C": (.285, .845), "M": (.285, .815), "L": (.305, .845), "W": (.325, .845), "X": (.17, .828), "O": (.285, .775)}
E8, E9, E10 = "Expansion08/Main/LoadScreen_", "Expansion09/Main/LoadScreen_", "Expansion10/Main/Loadscreen_"
OWN = "Camelot160/Main/LoadScreen_Camelot_"  # Forever's own: retail may not have them
PLACES = {  # group: (file, cut, name)
    "Forever's own": [(OWN + file, "X", label) for file, label in (
        ("Dalaran", "Dalaran"), ("Excavation", "Excavation"), ("OldIronforge", "Old Ironforge"),
        ("RuinsofLordaeron", "Ruins of Lordaeron"), ("ZephrasIsle", "Zephras Isle"),
        ("EasternKingdom", "Eastern Kingdoms"), ("Kalimdor", "Kalimdor"))],
    "Original": [("LoadScreen" + file, "O", label) for file, label in (
        ("Deadmines", "Deadmines"), ("Monastery", "Scarlet Monastery, original"), ("DireMaul", "Dire Maul"),
        ("Enviroment", "Dark forest"), ("Maraudon", "Maraudon"), ("Gnomeregan", "Gnomeregan"),
        ("RuinedCity", "Ruined city"), ("Strathome", "Stratholme"), ("ZulFarrak", "Zul'Farrak"),
        ("ZulGurub", "Zul'Gurub"), ("SunkenTemple", "Sunken Temple"), ("BlackrockDepths", "Blackrock Depths"),
        ("MoltenCore", "Molten Core"), ("RagefireChasm", "Ragefire Chasm"), ("Dungeon", "Dungeon"),
        ("Cave", "Cave"), ("StormwindStockade", "The Stockade"), ("Scholomance", "Scholomance"))],
    "Green": [
        ("LoadScreenTwinPeaksBG", "C", "Twin Peaks"), ("LoadScreenWanderingIsle", "M", "Wandering Isle"),
        ("LoadScreenUldumDungeon", "L", "Lost City"), ("Loadingscreen_ArathiBasin_update_wide", "L", "Arathi Basin"),
        (E9 + "NokhudOffensiveDungeon", "X", "Ohn'ahran Plains"), (E8 + "ZerethMortis", "X", "Zereth Mortis"),
        (E9 + "EmeraldDreamZone", "X", "Emerald Dream"), ("LoadingScreen_SeethingShore", "L", "Seething Shore"),
        ("LoadingScreen_goldencityexterior_wide_BattleforAzeroth", "L", "Dazar'alor"),
        ("LoadingScreen_ZuldazarArena", "L", "Zuldazar arena"), (E10 + "EarthenBattleground", "X", "Deephaul Ravine"),
        (E10 + "TheDawnbreakerDungeon", "X", "Hallowfall"), (E8 + "NewPlayerExperience", "X", "Exile's Reach"),
        ("LoadScreen_GoldRush", "M", "Deepwind Gorge"), ("LoadScreenJadeTemple", "M", "Jade Serpent Temple"),
        ("LoadScreenSiegeofNizaoTemple", "M", "Niuzao Temple"), ("LoadScreenWailingCaverns", "O", "Wailing Caverns")],
    "Warm": [
        ("LoadScreenTolvirArena", "M", "Tol'vir arena"), ("LoadScreenNorthrendBG", "W", "Strand of the Ancients"),
        ("LoadScreenBlackrockTrainDepot", "L", "Grimrail Depot"), ("LoadScreenGateoftheSettingSun", "M", "Setting Sun gate"),
        ("LoadScreenTempleofKotmogu", "M", "Kotmogu"), ("LoadScreenValleyofPower", "M", "Vale of Blossoms"),
        ("LoadScreen_FreeholdDungeon", "L", "Freehold"), ("LoadingScreen_HallsofValor_wide", "L", "Halls of Valor"),
        ("LoadScreenScarletMonastery2", "M", "Scarlet Monastery"), (E9 + "CentaurArena", "X", "Nokhudon arena"),
        ("Expansion07/Main/LoadingScreen_MechagonZone", "X", "Mechagon"), ("Expansion08/Main/LoadingScreen_BastionBlizzconDEMO", "X", "Bastion"),
        ("LoadScreenSunwell5Man", "O", "Magisters' Terrace")],
    "Snow": [
        ("LoadingScreen_HordeGarrison", "C", "Frostwall"), ("LoadScreenShadowpanMonastery", "M", "Shado-Pan Monastery"),
        ("LoadingScreen_Shadowpan_bg", "M", "Tiger's Peak"), ("LoadScreenWintergrasp", "W", "Wintergrasp"),
        ("LoadScreenHourofTwilight", "L", "Dragonblight"), ("LoadScreenPitofSaron", "W", "Pit of Saron"),
        ("Loadingscreen_ArathiBasinwinter", "L", "Arathi in winter"), ("LoadScreen_ChromieScenario_wide", "L", "Wyrmrest Temple")],
    "Storm": [
        ("LoadScreenTolBarad", "C", "Tol Barad"), ("LoadScreenGilneasBG", "L", "Gilneas"),
        ("LoadScreenGilneasBG2", "L", "Gilneas coast"), ("LoadscreenThunderkingRaid", "M", "Throne of Thunder"),
        ("LoadScreen_NagaDungeon", "L", "Eye of Azshara"), ("LoadingScreen_TrialsofValor", "L", "Trial of Valor"),
        ("LoadingScreen_MasterWidescreen_ShrineoftheStorm_Wide", "L", "Shrine of the Storm"),
        ("LoadScreenMaelstrom", "L", "The Maelstrom"), ("Loadingscreen_NazmirRaid", "L", "Nazmir"),
        (E8 + "DarkmaulCitadel", "X", "Darkmaul Citadel"), ("LOADSCREENSHADOWFANGKEEP", "L", "Shadowfang Keep"),
        ("LoadScreenIcecrownCitadel", "W", "Icecrown Citadel")],
    "Fire": [
        ("LoadScreenFirelandsRaid", "L", "Firelands"), ("LoadScreenFirelands", "L", "Firelands lava"),
        ("LoadScreenChamberBlack", "L", "Obsidian Sanctum"), ("LoadScreenEndTime", "L", "End Time"),
        ("LoadScreenRubySanctum", "W", "Ruby Sanctum"), (E9 + "NeltharusDungeon", "X", "Neltharus"),
        (E10 + "TheStonevaultDungeon", "X", "The Stonevault"), (E9 + "VaultOfTheIncarnates", "X", "Vault of the Incarnates")],
    "Night": [
        ("LoadScreen_AllianceGarrison", "L", "Lunarfall"), ("LoadScreen_SuramarRaid", "L", "The Nighthold"),
        ("LoadScreen_SuramarCityDungeon", "L", "Suramar City"), ("LoadingScreen_ReturntoKarazhan", "W", "Karazhan"),
        ("LoadscreenThunderIsle", "M", "Isle of Thunder"), ("LoadingScreen_ArenaValSharah_wide", "L", "Black Rook arena"),
        ("LoadScreenDarkmoonIsland", "L", "Darkmoon Island"), ("LoadScreenDeathKnight", "W", "Acherus"),
        ("LoadScreenZulAman2", "L", "Zul'Aman"), ("LoadingScreen_ShadowmoonBurialGrounds", "L", "Shadowmoon"),
        (E9 + "BrackenhideHollowDungeon", "X", "Brackenhide")],
    "Magic": [
        ("LoadingScreen_MacAree_wide", "L", "Mac'Aree"), ("LoadingScreen_DruidOrderHall_Wide", "L", "Dreamgrove"),
        ("LoadScreen_Everbloom", "L", "The Everbloom"), ("LoadScreenTerraceofEndlessSprings", "M", "Endless Spring"),
        ("LoadScreenWellofEternity", "L", "Well of Eternity"), ("LoadScreenDeepholm", "L", "Deepholm"),
        ("Expansion07/Main/LoadingScreen_Nazjatar", "X", "Nazjatar"), (E8 + "SpiresofAscension", "X", "Spires of Ascension"),
        ("LoadScreenSkywall", "L", "Vortex Pinnacle"), ("LoadScreenSkywallRaid", "L", "Throne of the Four Winds"),
        ("LoadScreenThroneoftheTides", "L", "Throne of the Tides")],
    "Halls": [
        ("LoadingScreen_LightHopesChapel_wide", "L", "Light's Hope"), (E10 + "PrioryOfTheSacredFlameDungeon", "X", "Sacred Flame"),
        ("LoadScreen_HunterOrderHall_wide", "L", "Trueshot Lodge"), ("LoadScreenMogushanPalace", "M", "Mogu'shan Palace"),
        ("LoadScreen_ZuldazarRaid_Wide", "L", "Zandalari hall"), (E9 + "LifePoolsDungeon", "X", "Ruby Life Pools"),
        (E8 + "SepulcherOfTheFirstOnes", "X", "First Ones"), (E8 + "CastleNathriaRaid", "X", "Castle Nathria"),
        ("LoadScreenUlduar77", "W", "Ulduar")],
}
# Of the others, the places in the original world too.
FOREVER = {"LoadScreenWailingCaverns", "Loadingscreen_ArathiBasin_update_wide", "Loadingscreen_ArathiBasinwinter",
           "LoadScreenScarletMonastery2", "LOADSCREENSHADOWFANGKEEP"}

def place(row):
    """A painting whole: what ns.PreviewScene has to cut from (0.004 to 0.996 across, top to bottom)."""
    (name, cut, label), group = row
    im = blp(GAME / (name + ".blp"))
    (w, h), (top, bottom) = im.size, CUTS[cut]
    im = im.crop((round(w * .004), round(h * top), round(w * .996), round(h * bottom)))
    im = im.resize((1200, round(1200 * (bottom - top) / .992 / SCREEN)), Image.LANCZOS)
    return {"file": name, "top": top, "bottom": bottom, "name": label, "group": group,
            "forever": group in ("Forever's own", "Original") or name in FOREVER, "art": url(im, quality=80)}

SCREEN = 16 / 9
with ThreadPoolExecutor(4) as pool:
    places = list(pool.map(place, [(row, group) for group, rows in PLACES.items() for row in rows]))
art = {name: url(Image.open(ROOT / "Textures" / (name + ".tga")).convert("RGBA"), quality=86)
       for name in ("RainDrops", "RainStreaks", "Frost", "Vignette")}
src = (ROOT / "Tools" / "preview-scenes-mock.src.html").read_text(encoding="utf-8")
assert src.count("/*ART*/{}") == 1 and src.count("/*PLACES*/[]") == 1
out = ROOT / "Tools" / "style-lab" / "out" / "preview-scenes-mock.html"
out.write_text(src.replace("/*ART*/{}", json.dumps(art)).replace("/*PLACES*/[]", json.dumps(places)), encoding="utf-8", newline="\n")
print(out, len(places), "places", out.stat().st_size // 1024, "KB")
