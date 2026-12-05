# ssskare – app-ikon (variant 4, «Skrivestrek»)

## Asset catalog
`AppIcon.appiconset` ligger allerede i appen: `ssskare/Assets.xcassets/AppIcon.appiconset`.
Xcode lager alle størrelser selv fra 1024×1024.

Innhold:
- `AppIcon-1024.png` – lys/standard (1024×1024, ingen gjennomsiktighet, ingen runde hjørner – iOS runder selv)
- `AppIcon-1024-dark.png` – mørk modus (gjennomsiktig bakgrunn, iOS legger mørk bakgrunn bak)
- `AppIcon-1024-tinted.png` – tonet modus (gråtoner, iOS farger den selv)

## iOS 26 / Liquid Glass: Icon Composer (anbefalt på sikt)
Mappen `icon-composer` har lagene som separate SVG-er:
- `lag-1-s.svg` – bokstaven
- `lag-2-skrivestrek.svg` – markøren

I Icon Composer: sett bakgrunnsfarge `#F6F5F1` (mørk: `#1C1C1A`), dra inn de to lagene, og juster glass-effekt og mørk/tonet variant der. Lagre som `.icon` og legg filen i Xcode-prosjektet (den erstatter asset catalog-ikonet).

## Farger
| | Bakgrunn | s | Skrivestrek |
|---|---|---|---|
| Lys | #F6F5F1 | #55554F | #A8A59C |
| Mørk | #1C1C1A | #ECEAE4 | #8A877F |

Skrift: Jost, vekt 250 (konvertert til kurver – fonten trengs ikke).

`svg/` har master-filer i vektor, og `forhandsvisning.png` viser alle varianter og størrelser.
