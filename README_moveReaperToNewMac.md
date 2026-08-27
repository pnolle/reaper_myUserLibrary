# REAPER-Umzug auf den neuen Mac (Apple Silicon)

Setup: Zwei User-Accounts teilen sich REAPER + Daten in einem Shared-Ordner. Ziel: sauberer Umzug ohne Architektur- oder Lizenzprobleme.

---

## 1. Neuinstallation & Grundgerüst (bereits erledigt)

- REAPER frisch heruntergeladen und auf dem neuen Mac lizenziert.
- Resource-Ordner aus `~/Library/Application Support/REAPER` in den Shared-Ordner verschoben, REAPER.app dazugelegt.
- Lizenz war danach automatisch wieder aktiv.

Dieser Ansatz ist die richtige Basis — nicht rückgängig machen. Alles Weitere wird jetzt gezielt reinkopiert bzw. neu installiert.

---

## 2. Konfigurationsdateien kopieren

Kopiert alle reinen Konfig-Ordner/-Dateien aus dem alten REAPER-Ordner in einen Zwischenordner `REAPER_movehouse` neben dem alten Ordner. Von dort aus dann manuell (z. B. per Finder oder `cp -Rn`) in den neuen Resource-Ordner mergen, damit nichts aus der frischen Installation versehentlich überschrieben wird.

```bash
#!/bin/bash

SRC="/Volumes/Shared/REAPER"                # <-- alten REAPER-Ordner eintragen
DEST="/Volumes/Shared/REAPER_movehouse"     # <-- Zielordner, wird neu angelegt

mkdir -p "$DEST"

# Ordner
for folder in ColorThemes KeyMaps LangPack MenuSets MIDINoteNames OSC presets ProjectTemplates TrackTemplates Data Effects FXChains; do
  if [ -d "$SRC/$folder" ]; then
    cp -R "$SRC/$folder" "$DEST/$folder"
    echo "Kopiert: $folder"
  else
    echo "FEHLT: $folder"
  fi
done

# Einzeldateien
for file in reaper-kb.ini reaper-menu.ini reaper-mouse.ini reaper-themeconfig.ini reaper-fxtags.ini "S&M.ini" sws-autocoloricon.ini reapack.ini reaper-jsfx.ini reaper-recentfx.ini reaper-midihw.ini; do
  if [ -f "$SRC/$file" ]; then
    cp "$SRC/$file" "$DEST/$file"
    echo "Kopiert: $file"
  else
    echo "FEHLT: $file"
  fi
done

echo "Fertig. Inhalt von $DEST prüfen, dann manuell in den neuen REAPER-Resource-Ordner mergen."
```

**Was diese Dateien tun:**
- `ColorThemes, KeyMaps, LangPack, MenuSets, MIDINoteNames, OSC, presets, ProjectTemplates, TrackTemplates, Data, Effects, FXChains` — Templates, Themes, Presets, OSC-Setups.
- `reaper-kb.ini` — Tastaturkürzel/Actions.
- `reaper-menu.ini`, `reaper-mouse.ini`, `reaper-themeconfig.ini` — Menüs, Maus-Modifier, Theme-Konfiguration.
- `reaper-fxtags.ini` — FX-Tags/Kategorien.
- `S&M.ini`, `sws-autocoloricon.ini` — SWS-eigene Einstellungen.
- `reapack.ini` — deine registrierten ReaPack-Repository-URLs (für Schritt 4).
- `reaper-jsfx.ini` — Liste installierter JSFX-Plugins.
- `reaper-recentfx.ini` — "Zuletzt verwendet"-Liste im FX-Browser (optional/bequem).
- `reaper-midihw.ini` — MIDI-Hardware-Routing/Namen.

**Bewusst nicht kopiert:**
- `reaper-license.rk` — neue Lizenz funktioniert bereits, nicht überschreiben.
- `reaper-vstplugins64.ini` — wird in Schritt 5 durch einen frischen Rescan neu aufgebaut.

---

## 3. SWS Extension neu installieren

Aktuellen SWS-Installer für Apple Silicon (arm64) von [sws-extension.org](https://www.sws-extension.org) laden und regulär installieren. Die `.dylib` landet automatisch im `UserPlugins`-Ordner der Standard-Installation (`~/Library/Application Support/REAPER/UserPlugins`) — von dort manuell in den Shared-REAPER-Ordner (`UserPlugins`) verschieben, wie beim ursprünglichen Setup.

**Optionale Python-Wrapper für ReaScript:** Nicht zwingend nötig. ReaScript selbst (Lua/EEL2/Python) ist REAPER-Kernbestandteil und läuft unabhängig von SWS. Die SWS-Python-Wrapper (`reaper_python.py`/`sws_python.py`/`sws_python64.py`) werden nur gebraucht, wenn eigene Python-Scripts SWS-spezifische Funktionen (Präfixe `BR_`, `SNM_`, `CF_`) aufrufen. Bei reinen Lua-Scripts oder Core-API-Aufrufen (`RPR_...`) irrelevant — bei Bedarf später jederzeit nachrüstbar.

---

## 4. ReaPack Extension neu installieren

1. Aktuelle `reaper_reapack-arm64.dylib` von [reapack.com](https://reapack.com) laden und manuell in den `UserPlugins`-Ordner des Shared-REAPER-Ordners legen.
2. REAPER neu starten.
3. `reapack.ini` aus `REAPER_movehouse` (siehe Schritt 2) in den neuen Resource-Ordner kopieren — enthält deine Repository-Liste (ReaTeam, Sexan_Scripts, MPL Scripts, FTC Tools, Saike Tools, X-Raym Scripts, Suzuki Scripts, BirdBird).
4. Extensions → ReaPack → Synchronize packages. ReaPack lädt alle Pakete passend zur neuen Architektur automatisch neu herunter — kein manuelles Kopieren der Scripts nötig.

---

## 5. Eigenes Git-Repo mit Custom Scripts übertragen

- Liegt das Repo remote (GitHub/GitLab etc.): frisch in den neuen REAPER-Root klonen.
- Nur lokal vorhanden: kompletten Ordner (inkl. `.git`) 1:1 in den neuen REAPER-Root kopieren.

Git-Repos sind plattformunabhängig — keine Architektur-Probleme.

---

## 6. VSTs (Baby Audio & Co.) neu installieren

- Installer beim jeweiligen Hersteller neu herunterladen, installieren, Lizenzkeys online neu aktivieren (keine Kopierlösung möglich).
- Danach in REAPER: Preferences → Plug-ins → VST → **Re-scan**, damit `reaper-vstplugins64.ini` neu aufgebaut wird.

---

## 7. EZDrummer 3 + EZX-Bibliotheken wiederherstellen

1. Toontrack Product Manager auf dem neuen Mac installieren, EZDrummer 3 (Standalone + Plugin) neu installieren/autorisieren.
2. Content-Ordner (`EZX2_ProgressiveRock`, `EZX3_BrightRoom/MainRoom/TightRoom`, `EZX3_Post-Metal`, `EZX3_Synthwave` usw.) 1:1 in den Shared-Ordner kopieren.
3. In EZDrummer über die Relocate-Funktion auf den neuen Pfad zeigen lassen.
4. Presets (`_EZdrummer3/Presets_Folder`, `EZdrummer3_Presets`) einfach mitkopieren — reine Text-/MIDI-Dateien.

---

## 8. Interface- und Bühnen-Tools übertragen

- **Focusrite:** Focusrite Control (2) frisch installieren, `.ff`-Profildateien aus `_Focusrite` importieren.
- **XAir18:** App (X AIR Edit / Mixing Station) neu installieren, `.scn`-Szenen und `.chn`-Presets kopieren und laden.
- **QLC+:** `QLC+.app` direkt aus dem Shared-Ordner mitkopieren (Gatekeeper-Meldung beim ersten Start bestätigen), zusätzliche `.qxw`-Showfiles nicht vergessen, falls sie an anderer Stelle liegen.

---

## 9. Abschluss-Check

- REAPER starten, SWS- und ReaPack-Menüs vorhanden?
- Tastaturkürzel, Themes, Track-Templates da?
- VST-Rescan durchgeführt, alle Instrumente sichtbar?
- EZDrummer lädt Sounds ohne "missing files"-Warnung?
- Testprojekt öffnen und durchspielen.