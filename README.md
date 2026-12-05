# Skipp Skipp Skare (ssskare)

En app for iPad og iPhone der Linda kan fange, ta vare på, sortere og vise fram de korte diktene sine.

*Skriv. Bevar. Samle. Form. Del.*

Grunnprinsippet som alt annet bygger på: **linjeskift er hellige.** Et dikt lagres tegn for tegn slik det kom inn. Den eneste endringen som noen gang gjøres ved import, er at `\r\n` blir til `\n`.

Hele planen ligger i Claude Doc-en «Skipp Skipp Skare – appplan».

## Hva som ligger her

| Mappe | Innhold |
|---|---|
| `SsskareKit/` | Swift Package med logikken som kan testes uten app: oppdeling på `§§§`, JSON-import, backupformatet `ssskare-backup`, repository-protokollen og round-trip-testene. Bare Foundation. |
| `ssskare/` | Appens egne filer: SwiftData-modellene (`Modeller/`), SwiftData-repositoryet (`Repository/`), oppsett av lagring og iCloud (`Oppstart/`), en enkel skrivevisning og typografien (`Visning/`; diktene bruker systemfonten, Jost i `Fonter/` brukes på omslag og som valg) og app-ikonet. |
| `ssskareTests/` | Round-trip-test gjennom ekte SwiftData. |
| `Design/ikon/` | Ikonet som vektor (SVG), lagene til Icon Composer og en forhåndsvisning. |

Xcode-prosjektet (`ssskare.xcodeproj`, `ssskareApp.swift` og `ContentView.swift`) lager du selv, se under.

## Hva appen kan nå (1.0 + 1.1)

- Åpner på et blankt ark. Alt Linda skriver lagres automatisk.
- Lim inn med forhåndsvisning (vanlig tekst delt på `§§§`, eller JSON), med markering av mulige duplikater.
- Liste med søk og filter (favoritter, utkast/ferdig, tagg) og papirkurv med gjenoppretting.
- «Om diktet»: tittel, favoritt, status, tagger og tidligere versjoner (med gjenoppretting).
- Samlinger som bøker: et dikt kan ligge i flere, rekkefølge med dra og slipp, eget utseende per samling (skrift, størrelse, linjeavstand, papirformat, papirfarge, marger), enkelt omslag og bla-modus.

## Kom i gang første gang

### 1. Lag Xcode-prosjektet

Hvis mappen `~/Developer/ssskare` finnes og er tom, slett den først. Xcode vil lage den selv.

I Xcode: **File → New → Project… → iOS → App**

- Product Name: `ssskare`
- Team: din utviklerkonto
- Organization Identifier: `no.ssskare`
- Interface: SwiftUI, Language: Swift
- Testing System: Swift Testing
- Storage: **None** (SwiftData og iCloud settes opp i koden)

Lagre i `~/Developer`, og **fjern haken for «Create Git repository on my Mac»**.

Velg target `ssskare` → **General**:

- Bundle Identifier: `no.ssskare.app`
- Minimum Deployments: iOS 27
- Supported Destinations: iPhone og iPad (fjern Mac og Vision hvis de står der)

Lukk Xcode.

### 2. Hent koden fra GitHub inn i prosjektmappen

Åpne Terminal og kjør:

```sh
cd ~/Developer/ssskare
rm -rf ssskare/Assets.xcassets/AppIcon.appiconset   # det tomme ikonet Xcode laget; det ekte kommer fra GitHub
git init -b main
git remote add origin https://github.com/nordialog/ssskare.git
git pull origin main
```

Får du feilen «untracked working tree files would be overwritten», står det hvilken fil som er i veien. Slett den og kjør `git pull origin main` på nytt.

### 3. I Xcode

Åpne `ssskare.xcodeproj`. Filene i `ssskare/Modeller`, `Repository`, `Oppstart` og `Visning` dukker opp av seg selv, fordi Xcode viser innholdet i mappen.

1. **Slett `ContentView.swift`** (høyreklikk → Delete → Move to Trash). Den erstattes av `SkriveVisning`.
2. **Erstatt hele innholdet i `ssskareApp.swift`** med:

   ```swift
   import SwiftUI
   import SwiftData

   @main
   struct ssskareApp: App {
       private let lagring = Lagring()

       var body: some Scene {
           WindowGroup {
               SkriveVisning(repo: lagring.repo)
           }
           .modelContainer(lagring.container)
       }
   }
   ```

3. **Legg til Swift-pakken:** File → Add Package Dependencies… → **Add Local…** → velg mappen `SsskareKit` → Add Package. Når den spør, legg produktet `SsskareKit` til target **ssskare** (ikke testene).
4. **iCloud:** target `ssskare` → **Signing & Capabilities** → **+ Capability** → **iCloud**. Huk av for **CloudKit**, trykk **+** under Containers og skriv `iCloud.no.ssskare.app`.
5. **Bakgrunnssynk:** **+ Capability** → **Background Modes** → huk av for **Remote notifications**.
6. **Ikonet** ligger allerede i `Assets.xcassets/AppIcon` (lys, mørk og tonet). Sjekk at det vises der.

Bygg og kjør på iPad eller iPhone (⌘R). Appen åpner på et blankt ark.

### 4. Lagre Xcode-prosjektet i git

```sh
cd ~/Developer/ssskare
git add -A
git commit -m "Xcode-prosjekt"
git push -u origin main
```

## Tester

- **Logikken (raskt, uten simulator):** `cd SsskareKit && swift test`
- **Hele appen med SwiftData:** ⌘U i Xcode. Kjører også `ssskareTests/SwiftDataRoundTripTests.swift`.

Round-trip-testen importerer «Sola skinner» og andre vanskelige tekster (innrykk, tabulatorer, mellomrom på slutten, tomme linjer, NFD-tegn, emoji), lagrer, eksporterer backup, gjenoppretter og sjekker at hver eneste Unicode-skalar er lik.

**Legg gjerne til ekte dikt fra Linda** som `.txt`-filer i `SsskareKit/Tests/SsskareKitTests/Fixtures/`. Alle filene der testes automatisk, og `.gitattributes` passer på at git aldri rører linjeskiftene i dem.

## Viktige valg i koden

- **CloudKit-regler i modellene:** ingen `@Attribute(.unique)`, alle felter har standardverdi eller er optional, alle relasjoner er optional, og feltnavn bruker bare a–z.
- **Rekkefølge i samlinger** ligger i en egen modell, `Plassering`, fordi CloudKit ikke bevarer rekkefølgen i lister.
- **Repository-laget:** visningene snakker bare med `DiktRepository` og verdi-typene i SsskareKit (`DiktData` osv.). `MinneDiktRepository` brukes i tester og previews.
- **Versjoner:** når Linda kommer tilbake til et dikt etter minst 10 minutter, tas forrige tekst vare på som en versjon før endringen. Mens hun skriver sammenhengende, lagres ingen versjoner.
- **Skrivefeltet** er en `UITextView` uten automatisk stor forbokstav og uten smarte anførselstegn og bindestreker, så tegnene lagres slik hun skrev dem.
- **Lagring:** prøver iCloud først. Hvis iCloud ikke er satt opp ennå, lagres alt lokalt på enheten, så appen virker også før iCloud er lagt inn.

## Import og backup

- **Lim inn:** vanlig tekst deles på linjer som bare inneholder `§§§`. Starter teksten med `{` eller `[` (også i en ```` ```json ````-blokk fra ChatGPT), tolkes den som JSON. Ugyldig JSON gir feilmelding med linje og kolonne, og et tilbud om å lime inn som vanlig tekst.
- **JSON-import:** bare `tekst` er påkrevd. Feltene `tittel`, `dato` (`2024-05-17` eller med klokkeslett), `tagger` og `samling`/`samlinger` brukes hvis de finnes; alt annet ignoreres. En ren liste `[ {...} ]` går fint.
- **Backup:** samme oppbygning med `"format": "ssskare-backup"` og alle feltene (id-er, versjoner, samlinger med rekkefølge, stiler). Samme innhold gir alltid nøyaktig samme fil.

Eksempel på import:

```json
[
  { "tittel": "Sola skinner", "tekst": "Sola skinner\npå taket over gata\n    og katten strekker seg", "dato": "2025-06-01", "tagger": ["sommer"] }
]
```
