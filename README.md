# Freewood-Forever-Auction

**Deutsch & English · German & English.** Autor · Author: Lacustat. Version 0.2.1 · Interface 16001 (World of Warcraft: Forever).

## Inhalt · Contents
- [Deutsch](#deutsch)
- [English](#english)

## Deutsch

### Was ist das?
Scannt das Auktionshaus und merkt sich Preise (Minimum, Durchschnitt) mit einem kurzen Verlauf. Die Werte fließen in den Codex und in die Kaufvorschläge des Levelplans ein.

### Funktionen
- Scan per Knopf im Reiter „Auktion“; die Qualitäten sind wählbar (Standard ohne Grau).
- Preise mit 14-Tage-Verlauf und Tooltip-Zeilen.
- Nur lokal: nichts wird geteilt.

### Abhängigkeiten
- Benötigt: `Freewood-Core`
- Optional: `Freewood-Codex`

### Befehle
- `/fwauction`: Reiter öffnen

### Installation
Den Ordner `Freewood-Auction` nach `World of Warcraft\_forever_\Interface\AddOns\` kopieren. Neue Dateien lädt das Spiel erst nach einem kompletten Neustart; ein `/reload` genügt nur, wenn sich bestehende Dateien geändert haben. Fehler sichtbar machen: `/console scriptErrors 1`, danach `/reload`.

### Hinweise

- Gespeichert wird in `FreewoodAuctionDB`.

### Lizenz
GPL-3.0, siehe `LICENSE`.

---

## English

### What is it?
Scans the auction house and remembers prices (minimum, average) with a short history. The values feed the Codex and the buying suggestions of the level plan.

### Features
- Scan by button in the “Auktion” tab; the qualities are selectable (grey excluded by default).
- Prices with a 14-day history and tooltip lines.
- Local only: nothing is shared.

### Dependencies
- Required: `Freewood-Core`
- Optional: `Freewood-Codex`

### Commands
- `/fwauction`: Reiter öffnen

### Installation
Copy the folder `Freewood-Auction` to `World of Warcraft\_forever_\Interface\AddOns\`. New files only load after a full game restart; a `/reload` is enough only when existing files changed. To see errors: `/console scriptErrors 1`, then `/reload`.

### Notes

- Data is saved in `FreewoodAuctionDB`.

### License
GPL-3.0, see `LICENSE`.
