#!/usr/bin/env python3
import os
import sys
import json
import shutil
import urllib.request
import urllib.parse
import zipfile
import subprocess
import tempfile
from pathlib import Path

CACHE_DIR = Path.home() / ".cache" / "quickshell"
CACHE_FILE = CACHE_DIR / "google_fonts_cache.json"
FONT_DIR = Path.home() / ".local/share/fonts"

# Popular fonts fallback if offline
POPULAR_FALLBACK = [
    {"family": "Roboto", "category": "Sans Serif", "variants": ["Regular", "Bold", "Italic"], "designers": ["Christian Robertson"]},
    {"family": "Inter", "category": "Sans Serif", "variants": ["Regular", "Bold"], "designers": ["Rasmus Andersson"]},
    {"family": "Open Sans", "category": "Sans Serif", "variants": ["Regular", "Bold", "Italic"], "designers": ["Steve Matteson"]},
    {"family": "Montserrat", "category": "Sans Serif", "variants": ["Regular", "Bold"], "designers": ["Julieta Ulanovsky"]},
    {"family": "Lato", "category": "Sans Serif", "variants": ["Regular", "Bold"], "designers": ["Łukasz Dziedzic"]},
    {"family": "Poppins", "category": "Sans Serif", "variants": ["Regular", "Bold"], "designers": ["Indian Type Foundry"]},
    {"family": "Playfair Display", "category": "Serif", "variants": ["Regular", "Bold"], "designers": ["Claus Eggers Sørensen"]},
    {"family": "Outfit", "category": "Sans Serif", "variants": ["Regular", "Bold"], "designers": ["Outfit"]},
    {"family": "Fira Sans", "category": "Sans Serif", "variants": ["Regular", "Bold"], "designers": ["Carois Type Design"]},
    {"family": "JetBrains Mono", "category": "Monospace", "variants": ["Regular", "Bold"], "designers": ["JetBrains"]},
    {"family": "Source Code Pro", "category": "Monospace", "variants": ["Regular", "Bold"], "designers": ["Paul D. Hunt"]},
    {"family": "Merriweather", "category": "Serif", "variants": ["Regular", "Bold"], "designers": ["Sorkin Type"]},
    {"family": "Lora", "category": "Serif", "variants": ["Regular", "Bold"], "designers": ["Cyreal"]},
    {"family": "Oswald", "category": "Sans Serif", "variants": ["Regular", "Bold"], "designers": ["Vernon Adams"]},
    {"family": "Ubuntu", "category": "Sans Serif", "variants": ["Regular", "Bold"], "designers": ["Dalton Maag"]},
    {"family": "Raleway", "category": "Sans Serif", "variants": ["Regular", "Bold"], "designers": ["Multiple Designers"]},
    {"family": "Nunito", "category": "Sans Serif", "variants": ["Regular", "Bold"], "designers": ["Vernon Adams"]},
    {"family": "Pacifico", "category": "Handwriting", "variants": ["Regular"], "designers": ["Vernon Adams"]}
]

def ensure_dirs():
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    FONT_DIR.mkdir(parents=True, exist_ok=True)

def list_installed():
    try:
        out = subprocess.check_output(["fc-list", ":", "family"], text=True)
        families = set()
        for line in out.splitlines():
            for name in line.split(","):
                name = name.strip()
                if name and not name.startswith(".") and not name.startswith("@"):
                    families.add(name)
        
        result = [{"name": name} for name in sorted(list(families))]
        print(json.dumps(result))
    except Exception as e:
        print(json.dumps({"error": str(e)}))

def get_google_fonts():
    ensure_dirs()
    import time
    if CACHE_FILE.exists() and (time.time() - CACHE_FILE.stat().st_mtime < 259200): # 3 days cache
        try:
            with open(CACHE_FILE, "r") as f:
                return json.load(f)
        except Exception:
            pass
            
    try:
        req = urllib.request.Request(
            "https://fonts.google.com/metadata/fonts",
            headers={"User-Agent": "Mozilla/5.0 (X11; Linux x86_64)"}
        )
        with urllib.request.urlopen(req, timeout=8) as res:
            raw_data = json.loads(res.read().decode("utf-8"))
            
        formatted = []
        for item in raw_data.get("familyMetadataList", []):
            family = item.get("family")
            category = item.get("category", "Unknown")
            variants = list(item.get("fonts", {}).keys())
            designers = item.get("designers", [])
            formatted.append({
                "family": family,
                "category": category,
                "variants": variants,
                "designers": designers
            })
            
        with open(CACHE_FILE, "w") as f:
            json.dump(formatted, f)
        return formatted
    except Exception:
        # Graceful network failure fallback
        return POPULAR_FALLBACK

def search_google(query):
    fonts = get_google_fonts()
    if not query:
        print(json.dumps(fonts[:50]))
        return
        
    query_lower = query.lower()
    matches = []
    for item in fonts:
        if query_lower in item["family"].lower() or query_lower in item["category"].lower():
            matches.append(item)
            if len(matches) >= 50:
                break
    print(json.dumps(matches))

def sync_flatpak():
    results = []
    try:
        # Configure flatpak overrides to make user fonts readable in Flatpaks
        subprocess.run([
            "flatpak", "override", "--user", 
            "--filesystem=xdg-data/fonts:ro", 
            "--filesystem=~/.local/share/fonts:ro",
            "--filesystem=~/.fonts:ro"
        ], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        results.append("Applied Flatpak user filesystem overrides.")
    except Exception as e:
        results.append(f"Flatpak override failed: {e}")
    return results

def download_google_font(family_name):
    ensure_dirs()
    try:
        family_encoded = urllib.parse.quote(family_name)
        url = f"https://fonts.google.com/download?family={family_encoded}"
        
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (X11; Linux x86_64)"})
        
        with tempfile.TemporaryDirectory() as tmpdir:
            zip_path = Path(tmpdir) / "font.zip"
            
            with urllib.request.urlopen(req) as res, open(zip_path, "wb") as out_file:
                out_file.write(res.read())
                
            with zipfile.ZipFile(zip_path, 'r') as zip_ref:
                zip_ref.extractall(tmpdir)
                
            dest_dir = FONT_DIR / "google-fonts" / family_name.replace(" ", "_")
            dest_dir.mkdir(parents=True, exist_ok=True)
            
            copied = []
            for root_dir, _, files in os.walk(tmpdir):
                for f in files:
                    if f.lower().endswith(('.ttf', '.otf')):
                        src_path = Path(root_dir) / f
                        shutil.copy2(src_path, dest_dir / f)
                        copied.append(f)
                        
            if not copied:
                print(json.dumps({"status": "error", "message": f"No TTF/OTF fonts found in Google Fonts package for {family_name}."}))
                return
                
            # Rebuild cache
            subprocess.run(["fc-cache", "-f"], check=True)
            flatpak_res = sync_flatpak()
            
            print(json.dumps({
                "status": "success",
                "message": f"Downloaded and installed '{family_name}' successfully ({len(copied)} files).",
                "installed_files": copied,
                "flatpak_sync": flatpak_res
            }))
    except Exception as e:
        print(json.dumps({"status": "error", "message": f"Error downloading Google Font: {str(e)}"}))

def install_zenity():
    try:
        proc = subprocess.run([
            "zenity", "--file-selection", 
            "--title=Select Font Files to Install",
            "--multiple",
            "--separator=|",
            "--file-filter=Font Files (*.ttf *.otf *.woff *.woff2) | *.ttf *.otf *.woff *.woff2 *.TTF *.OTF *.WOFF *.WOFF2"
        ], capture_output=True, text=True)
        
        if proc.returncode != 0 or not proc.stdout.strip():
            print(json.dumps({"status": "cancelled", "message": "Installation cancelled."}))
            return
            
        selected_files = proc.stdout.strip().split("|")
        installed = []
        errors = []
        
        ensure_dirs()
        for filepath in selected_files:
            p = Path(filepath.strip())
            if p.exists() and p.suffix.lower() in [".ttf", ".otf", ".woff", ".woff2"]:
                dest = FONT_DIR / p.name
                try:
                    shutil.copy2(p, dest)
                    installed.append(p.name)
                except Exception as e:
                    errors.append(f"Error copying {p.name}: {str(e)}")
            else:
                errors.append(f"Invalid file/extension: {p.name}")
                
        if installed:
            subprocess.run(["fc-cache", "-f"], check=True)
            sync_flatpak()
            
        msg = f"Successfully installed {len(installed)} font(s)."
        if errors:
            msg += " Errors: " + "; ".join(errors)
            
        print(json.dumps({
            "status": "success" if installed else "error",
            "message": msg,
            "installed": installed,
            "errors": errors
        }))
    except Exception as e:
        print(json.dumps({"status": "error", "message": str(e)}))

def main():
    if len(sys.argv) < 2:
        print(json.dumps({"error": "No arguments provided."}))
        sys.exit(1)
        
    cmd = sys.argv[1]
    
    if cmd == "--list":
        list_installed()
    elif cmd == "--google-search":
        query = sys.argv[2] if len(sys.argv) > 2 else ""
        search_google(query)
    elif cmd == "--google-download":
        if len(sys.argv) < 3:
            print(json.dumps({"status": "error", "message": "Missing font family name."}))
            sys.exit(1)
        download_google_font(sys.argv[2])
    elif cmd == "--install-zenity":
        install_zenity()
    elif cmd == "--sync-flatpak":
        flatpak_res = sync_flatpak()
        print(json.dumps({"status": "success", "message": "Flatpak font syncing complete.", "details": flatpak_res}))
    else:
        print(json.dumps({"error": f"Unknown option: {cmd}"}))
        sys.exit(1)

if __name__ == "__main__":
    main()
