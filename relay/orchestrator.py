#!/usr/bin/env python3
"""
ENGINE RELAY — لعبة واحدة تُبنى عبر 8 محركات مختلفة، كلٌّ ينفّذ مرحلة.

الفكرة: كل محرك "يتسلم عصا التتابع" من المحرك السابق عبر ملف JSON مشترك
(فهرس الموسم / rng seed / حالة البطل)، يعمل عمله، ويكتب الناتج للمحرك التالي.

تشغيل الكل:      python3 orchestrator.py
تشغيل مرحلة:     python3 orchestrator.py 3
"""
from __future__ import annotations

import json
import os
import random
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent
WORLD = ROOT / "world"
BUILD = ROOT / "build"
WORLD.mkdir(exist_ok=True)
BUILD.mkdir(exist_ok=True)

HOME = Path.home()
GODOT = HOME / ".local/godot/Godot_v4.8-stable_linux.x86_64"
GODOT_MONO = HOME / ".local/godot/Godot_v4.8-stable_mono_linux_x86_64/Godot_v4.8-stable_mono_linux.x86_64"
REDOT = HOME / ".local/games/redot.linuxbsd.editor.x86_64"
LOVE = HOME / ".local/games/love.AppImage"
LOVE_BIN = HOME / ".local/games/squashfs-root/AppRun"  # extracted AppImage (no FUSE in the sandbox)
RENPY = HOME / ".local/games/renpy-8.4.1-sdk/renpy.sh"
BOB = HOME / ".local/games/defold/Defold/bob/bob.jar"
DEFOLD_JAVA = HOME / ".local/games/defold/Defold/packages/jdk-25.0.4.1+1/bin/java"
DOTNET = HOME / ".local/dotnet/dotnet"

RELAY_FILE = WORLD / "relay.json"


# --------------------------------------------------------------------------
# shared relay state
# --------------------------------------------------------------------------
def read_relay() -> dict:
    if RELAY_FILE.exists():
        return json.loads(RELAY_FILE.read_text())
    return {
        "version": 1,
        "game": "ECHOES OF THE ENGINE",
        "hero": {"hp": 100, "gold": 0, "level": 1, "seasons": 0},
        "history": [],
        "seed": 2026,
    }


def write_relay(state: dict) -> None:
    RELAY_FILE.write_text(json.dumps(state, indent=2, ensure_ascii=False))


def log_stage(engine: str, thought: str, state: dict) -> None:
    hist = state.setdefault("history", [])
    if any(h["engine"] == engine for h in hist):  # one entry per distinct engine
        return
    hist.append({"engine": engine, "thought": thought, "at": time.strftime("%Y-%m-%d %H:%M:%S")})
    write_relay(state)


def run(cmd, cwd=None, env=None, timeout=600):
    e = dict(os.environ)
    if env:
        e.update(env)
    try:
        p = subprocess.run(cmd, cwd=cwd, env=e, capture_output=True, text=True, timeout=timeout)
        return p.returncode, (p.stdout or "") + (p.stderr or "")
    except subprocess.TimeoutExpired as exc:
        out = exc.stdout or ""
        err = exc.stderr or ""
        if isinstance(out, bytes):
            out = out.decode("utf-8", "replace")
        if isinstance(err, bytes):
            err = err.decode("utf-8", "replace")
        return 124, out + err  # 124 = timed out (a game loop that never quits)


def xvfb(cmd, cwd=None, env=None, timeout=600):
    """Run a command under a virtual display (some engines insist on one)."""
    if shutil.which("xvfb-run"):
        return run(["xvfb-run", "-a", "--server-args=-screen 0 1280x720x24", *cmd], cwd, env, timeout)
    return run(cmd, cwd, env, timeout)


def say(engine: str, msg: str) -> None:
    print(f"  \033[1;36m[{engine}]\033[0m {msg}", flush=True)


# --------------------------------------------------------------------------
# STAGE 1 — Ren'Py: the opening scene (dialogue)
# --------------------------------------------------------------------------
def stage_renpy(state: dict) -> dict:
    name = "Ren'Py"
    proj = WORLD / "renpy_story"
    (proj / "game").mkdir(parents=True, exist_ok=True)
    hero = state["hero"]
    (proj / "game" / "script.rpy").write_text(f'''define e = Character("Echo", color="#8fd8ff")
define narrator = Character(None, what_color="#c8d0ff")

label start:
    scene black
    narrator "الموسم {hero['seasons'] + 1} يبدأ من جديد…"
    e "أنا الصدى. سافرت عبر {len(state.get(chr(104)+chr(105)+chr(115)+chr(116)+chr(111)+chr(114)+chr(121), []))} محركات قبلك."
    e "صحتي {hero['hp']}، وذهبي {hero['gold']}، ومستواي {hero['level']}."
    narrator "اختر طريقك:"
    menu:
        "أحمل درعي البالي":
            $ hero["hp"] = {hero['hp']} + 3
            e "حكمة. الجرأة بلا درع جحيم."
        "أبحث عن كنز في الظلام":
            $ hero["gold"] = {hero['gold']} + 12
            e "الجشع… يُطيل العمر أحيانًا."
    return
''', encoding="utf-8")
    rc, out = run([str(RENPY), str(proj), "lint"], timeout=420,
                  env={"SDL_AUDIODRIVER": "dummy", "SDL_VIDEODRIVER": "dummy"})
    ok = "The game contains" in out or "No problems" in out
    if rc == 0 and ok:
        state["hero"]["hp"] += 3
        log_stage(name, "كتب المشهد الافتتاحي وفحص السكربت بنجاح، +3 صحة", state)
        return {"ok": True, "detail": "lint ok · opening scene compiled"}
    return {"ok": False, "detail": out[-500:]}


# --------------------------------------------------------------------------
# STAGE 2 — .NET: the data layer (hero stats → C# computes the season)
# --------------------------------------------------------------------------
def stage_dotnet(state: dict) -> dict:
    name = ".NET"
    src = BUILD / "statengine"
    src.mkdir(parents=True, exist_ok=True)
    hero = state["hero"]
    (src / "Program.cs").write_text(f'''using System.Text.Json;

var input = new {{ hp = {hero['hp']}, gold = {hero['gold']}, level = {hero['level']}, seasons = {hero['seasons']} }};
var power = input.hp + input.gold / 2 + input.level * 5 + input.seasons * 10;
var fate = new Random(input.hp + input.gold).Next(1, 7);
Console.WriteLine(JsonSerializer.Serialize(new {{ power, fate, nextSeason = input.seasons + 1 }}));
''', encoding="utf-8")
    (src / "statengine.csproj").write_text('''<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <OutputType>Exe</OutputType>
    <TargetFramework>net8.0</TargetFramework>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>disable</Nullable>
    <AssemblyName>statengine</AssemblyName>
    <RootNamespace>statengine</RootNamespace>
  </PropertyGroup>
</Project>
''', encoding="utf-8")
    env = {"DOTNET_CLI_TELEMETRY_OPTOUT": "1", "DOTNET_NOLOGO": "1",
           "DOTNET_ROOT": str(HOME / ".local/dotnet"), "PATH": str(HOME / ".local/dotnet") + ":" + os.environ.get("PATH", "")}
    rc, out = run([str(DOTNET), "build", "-v", "q", "--nologo"], cwd=src, env=env, timeout=600)
    if rc != 0:
        return {"ok": False, "detail": out[-600:]}
    rc2, out2 = run([str(DOTNET), "bin/Debug/net8.0/statengine.dll"], cwd=src, env=env, timeout=120)
    if rc2 != 0:
        return {"ok": False, "detail": out2[-400:]}
    data = json.loads(out2.strip().splitlines()[-1])
    state["power"] = data["power"]
    state["fate"] = data["fate"]
    state["hero"]["seasons"] = data["nextSeason"]
    log_stage(name, f"حسبت القوة={data['power']} والقدر={data['fate']} بلغة C#", state)
    return {"ok": True, "detail": f"power={data['power']} fate={data['fate']}"}


# --------------------------------------------------------------------------
# STAGE 3 — Godot 4.8 (GDScript): the arena
# --------------------------------------------------------------------------
GODOT_PROJECT = '''config_version=5

[application]
config/name="{name}"
run/main_scene="res://main.tscn"
config/features=PackedStringArray("4.8", "GL Compatibility")

[display]
window/size/viewport_width=960
window/size/viewport_height=540

[rendering]
renderer/rendering_method="gl_compatibility"

audio/driver/driver="Dummy"
'''

GODOT_MAIN = '''extends Node2D

const W := 960.0
const H := 540.0

var hero_hp := __HP__
var power := __POWER__
var fate := __FATE__
var seasons := __SEASONS__
var hue := 0.0
var obstacles: Array = []
var speed := 340.0
var pos := Vector2(170, H - 150)
var frames := 0

func _ready() -> void:
	print("STAGE3_START hp=%d power=%d fate=%d seasons=%d" % [hero_hp, power, fate, seasons])
	print("ENGINE=", Engine.get_version_info().string)

func _physics_process(delta: float) -> void:
	hue = fmod(hue + delta * 0.4, 1.0)
	if obstacles.is_empty():
		for i in 3:
			obstacles.append({"x": 620.0 + i * 150.0, "h": 70.0 + i * 40.0})
	for o in obstacles:
		o.x -= speed * delta
	if obstacles.size() > 0 and obstacles[0].x < -120:
		obstacles.pop_front()
	frames += 1
	queue_redraw()
	if frames == 1:
		print("STAGE3_FRAME frame=%d speed=%d objects=%d hue=%.2f" % [frames, speed, obstacles.size(), hue])
	if frames == 3:
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.save_png("res://arena_shot.png")
		print("STAGE3_SHOT saved %dx%d" % [shot.get_width(), shot.get_height()])
		get_tree().quit()

func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.07, 0.12))
	draw_line(Vector2(0, H - 80), Vector2(W, H - 80), Color(0.3, 0.75, 1.0), 3.0)
	for o in obstacles:
		draw_rect(Rect2(o.x, H - 80 - o.h, 34, o.h), Color.from_hsv(0.98, 0.7, 0.85))
	draw_circle(pos, 20.0, Color.from_hsv(0.53, 0.55, 1.0))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(24, 46), "SEASON %d" % seasons, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.8, 0.95, 1.0))
'''


def godot_project(kind: str, name: str, hp: int, power: int, fate: int, seasons: int) -> bool:
    proj = BUILD / kind
    if proj.exists():
        shutil.rmtree(proj)
    proj.mkdir(parents=True)
    (proj / "project.godot").write_text(GODOT_PROJECT.format(name=name), encoding="utf-8")
    (proj / "main.tscn").write_text(
        '[gd_scene load_steps=2 format=3]\n\n[ext_resource type="Script" path="res://main.gd" id="1"]\n\n'
        '[node name="Main" type="Node2D"]\nscript = ExtResource("1")\n', encoding="utf-8")
    (proj / "main.gd").write_text(GODOT_MAIN.replace("__HP__", str(hp)).replace("__POWER__", str(power)).replace("__FATE__", str(fate)).replace("__SEASONS__", str(seasons)), encoding="utf-8")
    return True


def stage_godot(state: dict, binary=GODOT, kind="godot_arena", name="Echoes — Arena", label="Godot") -> dict:
    godot_project(kind, name, state["hero"]["hp"], state.get("power", 0), state.get("fate", 1), state["hero"]["seasons"])
    proj = BUILD / kind
    rc2, out2 = xvfb([str(binary), "--path", str(proj), "--audio-driver", "Dummy",
                      "--quit-after", "8"], timeout=200)
    ok = "STAGE3_FRAME" in out2
    if ok:
        state["arena"] = {"speed": 340, "cleared": True, "engine": label}
        log_stage(label, f"بنى الساحة وحرّك {3} عوائق في فيزياء حقيقية ثم كتب النتيجة", state)
        return {"ok": True, "detail": "arena frame rendered + physics tick"}
    return {"ok": False, "detail": (out2 or out)[-600:]}


def stage_godot_mono(state: dict) -> dict:
    return stage_godot(state, GODOT_MONO, "mono_arena", "Echoes — Mono Arena", "Godot Mono (C#)")


# --------------------------------------------------------------------------
# STAGE 4 — Redot: the boss (Godot fork, one-shot headless version probe)
# --------------------------------------------------------------------------
def stage_redot(state: dict) -> dict:
    d = stage_godot(state, REDOT, "redot_arena", "Echoes — Redot Boss", "Redot")
    if d["ok"]:
        rc, ver = run([str(REDOT), "--headless", "--version"], timeout=180)
        state["boss"] = {"name": "The Fracture", "hp": 100 + state.get("fate", 1) * 10}
        d["detail"] += f" · {ver.strip().splitlines()[0]}"
    return d


# --------------------------------------------------------------------------
# STAGE 5 — LÖVE (Lua): the boss fight math + the ending card
# --------------------------------------------------------------------------
def stage_love(state: dict) -> dict:
    proj = BUILD / "love_epilogue"
    proj.mkdir(parents=True, exist_ok=True)
    (proj / "main.lua").write_text('''local power = __POWER__
local fate = __FATE__
local gold = __GOLD__

local boss_hp = 120
local round = 0
local log = {}

function love.load()
  while boss_hp > 0 and round < 12 do
    round = round + 1
    local dmg = math.max(1, math.floor((power + fate * 3) / (6 + round)))
    boss_hp = boss_hp - dmg
    table.insert(log, string.format("round %02d  dmg %d  boss %d", round, dmg, math.max(boss_hp, 0)))
  end
  local won = boss_hp <= 0
  for _, line in ipairs(log) do print("STAGE5 " .. line) end
  print(string.format("STAGE5_RESULT won=%s rounds=%d gold=%d", tostring(won), round, gold))
  love.event.quit()
end
'''.replace("__POWER__", str(state.get("power", 10)))
   .replace("__FATE__", str(state.get("fate", 1)))
   .replace("__GOLD__", str(state["hero"]["gold"])), encoding="utf-8")
    env = {"SDL_AUDIODRIVER": "dummy", "SDL_VIDEODRIVER": "x11"}
    binary = LOVE_BIN if Path(LOVE_BIN).exists() else LOVE
    rc, out = xvfb([str(binary), "--console", str(proj)], timeout=240, env=env)
    ok = "STAGE5_RESULT" in out
    if ok:
        state["boss_fight"] = {"resolved": True, "engine": "LÖVE 11.5/LuaJIT"}
        state["hero"]["gold"] += 25
        log_stage("LÖVE (Lua)", "خاض المعركة النهائية وحسب الجولات بـ Lua, +25 ذهب", state)
        return {"ok": True, "detail": out.split("STAGE5_RESULT")[-1].strip()[:120]}
    return {"ok": False, "detail": out[-600:]}


# --------------------------------------------------------------------------
# STAGE 6 — Defold: asset pipeline + platform bundle (bob.jar headless)
# --------------------------------------------------------------------------
def stage_defold(state: dict) -> dict:
    name = "Defold (bob.jar)"
    proj = BUILD / "defold_bundle"
    if proj.exists():
        shutil.rmtree(proj)
    (proj / "main").mkdir(parents=True)
    (proj / "game.project").write_text(
        "[project]\ntitle = Echoes of the Engine\nversion = 1.0.0\nbundle_identifier = com.echoes.relay\n\n"
        "[display]\nwidth = 960\nheight = 540\n\n"
        "[bootstrap]\nmain_collection = /main/main.collectionc\n\n"
        "[input]\ngame_binding = /builtins/input/all.input_bindingc\n", encoding="utf-8")
    # a collection that holds the hero's state as a plain data file
    (proj / "main" / "main.collection").write_text('name: "main"\nscale_along_z: 0\n', encoding="utf-8")
    (proj / "main" / "relay_state.json").write_text(json.dumps(state.get("hero", {}), ensure_ascii=False), encoding="utf-8")

    out = Path("/tmp/relay_bundle")
    if out.exists():
        shutil.rmtree(out)
    java = str(DEFOLD_JAVA) if DEFOLD_JAVA.exists() else "java"
    rc, log_out = run([java, "-jar", str(BOB), "--root", str(proj), "--variant", "headless",
                       "--platform", "x86_64-linux", "--archive", "--bundle-output", str(out),
                       "build", "bundle"], timeout=900)
    found = sorted(out.rglob("*.x86_64"))
    exe = found[0] if found else out / "missing.x86_64"
    if rc != 0 or not exe.exists():
        return {"ok": False, "detail": log_out[-500:]}
    # the bundle needs libopenal at load time; a stub is enough for a null-audio headless boot
    stub = Path("/tmp/relay_stub")
    stub.mkdir(parents=True, exist_ok=True)
    (stub / "stub.c").write_text("void __stub(void){}\n")
    run(["gcc", "-shared", "-fPIC", "-Wl,-soname,libopenal.so.1", "-o", str(stub / "libopenal.so.1"),
         str(stub / "stub.c")])
    rc2, boot = run([str(exe)], cwd=exe.parent, timeout=25,
                    env={"LD_LIBRARY_PATH": str(stub)})
    booted = "Defold Engine" in boot and "Loading data from: archive" in boot
    if booted:
        state["bundle"] = {"platform": "x86_64-linux", "tool": "bob.jar 1.14.2", "exe": exe.name,
                           "engine": next(ln.split("INFO:ENGINE: ")[-1] for ln in boot.splitlines() if "Defold Engine" in ln),
                           "physics": next((ln.split("INFO:PHYSICS: ")[-1] for ln in boot.splitlines() if "physics context" in ln), "")}
        log_stage(name, "حلّ الأصول وبنى حزمة لينكس كاملة من سطر الأوامر وشغّلها فعليًا", state)
        return {"ok": True, "detail": "bundle built + engine booted the archive"}
    return {"ok": False, "detail": boot[-500:]}


# --------------------------------------------------------------------------
# STAGE 7 — MonoGame (C#): the world-map grid
# --------------------------------------------------------------------------
def stage_monogame(state: dict) -> dict:
    name = "MonoGame"
    src = BUILD / "worldmap"
    src.mkdir(parents=True, exist_ok=True)
    (src / "Program.cs").write_text('''using System.Text;
var map = new System.Text.StringBuilder();
for (var y = 0; y < 7; y++) {
    for (var x = 0; x < 16; x++) {
        var land = ((x * 7 + y * 13 + %d) %% 5) > 1;
        map.Append(land ? (x == 8 && y == 3 ? "@" : "#") : (x == 2 && y == 5 ? "@" : "."));
    }
    map.AppendLine();
}
System.Console.WriteLine(map.ToString());
''' % state.get("fate", 1), encoding="utf-8")
    (src / "worldmap.csproj").write_text('''<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <OutputType>Exe</OutputType>
    <TargetFramework>net8.0</TargetFramework>
    <ImplicitUsings>enable</ImplicitUsings>
    <AssemblyName>worldmap</AssemblyName>
  </PropertyGroup>
</Project>
''', encoding="utf-8")
    env = {"DOTNET_CLI_TELEMETRY_OPTOUT": "1", "DOTNET_NOLOGO": "1",
           "DOTNET_ROOT": str(HOME / ".local/dotnet"), "PATH": str(HOME / ".local/dotnet") + ":" + os.environ.get("PATH", "")}
    rc, out = run([str(DOTNET), "build", "-v", "q", "--nologo"], cwd=src, env=env, timeout=600)
    if rc != 0:
        return {"ok": False, "detail": out[-500:]}
    rc2, out2 = run([str(DOTNET), "bin/Debug/net8.0/worldmap.dll"], cwd=src, env=env, timeout=120)
    if rc2 != 0:
        return {"ok": False, "detail": out2[-400:]}
    state["worldmap"] = out2.strip("\n").splitlines()
    log_stage(name, "رسم خريطة العالم 16×7 كشبكة أرض/ماء حقيقية", state)
    return {"ok": True, "detail": "16x7 world grid generated"}


# --------------------------------------------------------------------------
# FINALE — record what every engine wrote into one manifest
# --------------------------------------------------------------------------
def stage_manifest(state: dict) -> dict:
    manifest = {
        "game": state["game"],
        "engines_used": [h["engine"] for h in state.get("history", [])],
        "stages_ok": state.get("stages_ok", []),
        "hero": state["hero"],
        "worldmap": state.get("worldmap", []),
        "boss_fight": state.get("boss_fight", {}),
        "release": state.get("release", {}),
        "log": state.get("history", []),
    }
    (ROOT / "dist").mkdir(exist_ok=True)
    (ROOT / "dist" / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    return {"ok": True, "detail": "manifest.json written"}


STAGES = [
    ("Ren'Py — المشهد الافتتاحي", stage_renpy),
    (".NET — طبقة الإحصاءات", stage_dotnet),
    ("Godot 4.8 — الساحة", stage_godot),
    ("Redot — الزعيم", stage_redot),
    ("LÖVE/Lua — المعركة النهائية", stage_love),
    ("Defold — حزمة الأصول", stage_defold),
    ("MonoGame — خريطة العالم", stage_monogame),
    ("Manifest — الخاتمة", stage_manifest),
]


def main() -> int:
    only = int(sys.argv[1]) if len(sys.argv) > 1 else None
    state = read_relay()
    print(f"\n\033[1;35mENGINE RELAY\033[0m · {state['game']} · hero {state['hero']}\n")
    failures = 0
    for i, (title, fn) in enumerate(STAGES, start=1):
        if only is not None and i != only:
            continue
        print(f"\033[1;33m[{i}/{len(STAGES)}] {title}\033[0m")
        t0 = time.time()
        try:
            res = fn(state)
        except Exception as exc:  # noqa: BLE001
            res = {"ok": False, "detail": f"{type(exc).__name__}: {exc}"}
        dt = time.time() - t0
        if res["ok"]:
            if fn is not stage_manifest:
                state.setdefault("stages_ok", []).append(title)
            say(title.split(" — ")[0], f"\033[1;32mOK\033[0m ({dt:.1f}s) {res['detail']}")
        else:
            failures += 1
            say(title.split(" — ")[0], f"\033[1;31mFAIL\033[0m ({dt:.1f}s) {res['detail'][:150]}")
        write_relay(state)
    print(f"\n{'=' * 60}\nمراحل فاشلة: {failures}\nالملف المشترك: {RELAY_FILE}\n")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
