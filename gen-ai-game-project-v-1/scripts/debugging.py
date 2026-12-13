import argparse
import os
import subprocess
import sys
from pathlib import Path

DEFAULT_GODOT = r"C:\Users\Lia\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
PROJECT = Path(r"C:\Users\Lia\Documents\gen-ai-game-project-v-1")

KEY_FILES = [
    "project.godot",
    "scenes/main.tscn",
    "scenes/ui/main_menu.tscn",
    "scenes/ui/pause_menu.tscn",
    "scenes/ui/ending_scene.tscn",
    "scripts/system/audio_manager.gd",
    "scripts/system/save_manager.gd",
    "ui/pause_menu.gd",
    "ui/water_ui.gd",
    "ui/main_menu.gd",
    "assets/music/clair-nature-635099.mp3",
    "export_presets.cfg",
]

ERROR_PATTERNS = [
    "SCRIPT ERROR",
    "Parse Error",
    "Failed to load script",
    "Failed to load",
    "Cannot open file",
    "ERROR:.*res://",
]


def run_cmd(cmd, timeout=300):
    try:
        p = subprocess.run(cmd, cwd=str(PROJECT), capture_output=True, text=True, timeout=timeout)
        out = (p.stdout or "") + "\n" + (p.stderr or "")
        return p.returncode, out
    except subprocess.TimeoutExpired as e:
        out = ((e.stdout or "") if isinstance(e.stdout, str) else "") + "\n" + ((e.stderr or "") if isinstance(e.stderr, str) else "")
        return 124, out + "\nTIMEOUT"


def filter_errors(output):
    import re
    lines = []
    for line in output.splitlines():
        for pat in ERROR_PATTERNS:
            if re.search(pat, line, flags=re.IGNORECASE):
                lines.append(line.strip())
                break
    # dedupe preserving order
    seen = set()
    deduped = []
    for l in lines:
        if l not in seen:
            seen.add(l)
            deduped.append(l)
    return deduped


def main():
    ap = argparse.ArgumentParser(description="Debugging test untuk project Godot The Strange Greenhouse")
    ap.add_argument("--godot", default=os.environ.get("GODOT_EXE", DEFAULT_GODOT), help="Path ke Godot console executable")
    ap.add_argument("--skip-godot", action="store_true", help="Lewati pengecekan yang menjalankan Godot")
    ap.add_argument("--skip-export-check", action="store_true", help="Lewati cek file export")
    args = ap.parse_args()

    infos = []
    warns = []
    errors = []
    godot = Path(args.godot)

    infos.append(f"Project: {PROJECT}")
    infos.append(f"Godot: {godot}")

    # Key files
    missing = [f for f in KEY_FILES if not (PROJECT / f).exists()]
    if missing:
        errors.append("File penting tidak ditemukan: " + ", ".join(missing))
    else:
        infos.append(f"Key files OK: {len(KEY_FILES)} file ditemukan")

    # Quick content checks
    pause_gd = PROJECT / "ui/pause_menu.gd"
    if pause_gd.exists():
        t = pause_gd.read_text(encoding="utf-8", errors="ignore")
        for needle in ["MUSIC_VOLUME_LEVELS", "_cycle_music_volume_down", "_step_music_volume"]:
            if needle not in t:
                warns.append(f"pause_menu.gd tidak mengandung '{needle}'")
    main_menu_gd = PROJECT / "ui/main_menu.gd"
    if main_menu_gd.exists():
        t = main_menu_gd.read_text(encoding="utf-8", errors="ignore")
        if "KEY_T" in t and "OS.is_debug_build()" in t and "_demo_open_ending_scene" in t:
            warns.append("Shortcut T main menu masih dibatasi OS.is_debug_build() (tidak aktif di release export)")
        elif "KEY_T" in t and "_demo_open_ending_scene" in t:
            infos.append("Shortcut T main menu: ada")
        else:
            warns.append("Shortcut T main menu tidak terdeteksi")

    audio_gd = PROJECT / "scripts/system/audio_manager.gd"
    if audio_gd.exists():
        t = audio_gd.read_text(encoding="utf-8", errors="ignore")
        if "DEFAULT_MUSIC_VOLUME" in t and "0.65" in t:
            infos.append("Default music volume 65%: terdeteksi")
        else:
            warns.append("Default music volume 65% tidak terdeteksi")

    if not args.skip_export_check:
        exe = PROJECT / "build/TheStrangeGreenhouse.exe"
        if exe.exists():
            infos.append(f"Build exe ditemukan: {exe} ({exe.stat().st_size} bytes)")
        else:
            warns.append("Build exe belum ditemukan: build/TheStrangeGreenhouse.exe")

    # Godot checks
    if args.skip_godot:
        warns.append("Pengecekan Godot dilewati (--skip-godot)")
    else:
        if not godot.exists():
            errors.append(f"Godot executable tidak ditemukan: {godot}")
        else:
            # 1) project import/quit check
            code, out = run_cmd([str(godot), "--headless", "--path", str(PROJECT), "--quit"], timeout=300)
            err_lines = filter_errors(out)
            if err_lines:
                errors.append("Godot --quit menemukan error:")
                for l in err_lines[:20]:
                    errors.append("  " + l)
            else:
                infos.append("Godot --quit: NO_SCRIPT_ERRORS")

            # 2) main scene load check
            code2, out2 = run_cmd([str(godot), "--headless", "--path", str(PROJECT), "res://scenes/main.tscn", "--quit"], timeout=300)
            err_lines2 = filter_errors(out2)
            if err_lines2:
                errors.append("Load res://scenes/main.tscn menemukan error:")
                for l in err_lines2[:20]:
                    errors.append("  " + l)
            else:
                infos.append("Load main.tscn: OK")

    # Report
    print("== DEBUGGING PROJECT GAME ==")
    for i in infos:
        print(f"[INFO] {i}")
    for w in warns:
        print(f"[WARN] {w}")
    for e in errors:
        print(f"[ERROR] {e}")
    if errors:
        print("RESULT: FAIL")
        return 1
    print("RESULT: PASS" + (" (dengan warning)" if warns else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
