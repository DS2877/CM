# STATUS – City of Thieves

Senast uppdaterad: 16 dec 2026. Aktuell fas: **M1 – spelbar kupp (publicerad, version 47). Väntar på Philips test på iPhone innan M2.**

Carrot Market är ersatt av City of Thieves (designdokumentet ligger i `DESIGN.md`).

## Publicering

| Del | Status | Kommentar |
|---|---|---|
| Arkivtagg | Klar | `archive/carrot-market` pekar på `4dd9793`, sista Carrot Market. |
| `main` | Klar | Grenen `claude/kind-dijkstra-h55hns` är sammanslagen. |
| Publiceringsnyckel | Ny | Den gamla nyckeln var ogiltig. Den nya behövde universe-places **Write** för universe 10769879996. Workflowen tar nu bort osynliga mellanslag/radbrytningar runt nyckeln (vanligt när man klistrar in från telefonen). |
| Roblox-sidan | Nästan klar | Ikon + 5 miniatyrer uppladdade och satta (väntar på Robloxs moderering). Gamla Carrot Market-pass (5) och -produkter (15) är borttagna från försäljning. **Namn/beskrivning saknas:** nyckeln behöver scope `universe.place` write. |

## Spelsidan (avstickare före M1-testet)

- **Bilder:** ikon 1024×1024 och fem miniatyrer 1920×1080 (hjälte, "Stack it sky high", "Throw it", "Load the van… drive", "Sneak past the guards"). De ritas som SVG i `tools/store/art.js` och görs om till PNG med `node tools/store/render.js <typsnittsmapp>` (Luckiest Guy + Fredoka från google/fonts, ligger inte i repot). PNG-filerna ligger i repot så att workflowen kan ladda upp dem.
- **Skriptet** `tools/ops/store_page.py` (körs bara i Actions, nyckeln läses från hemligheten):
  1. Sätter namn "City of Thieves", engelsk beskrivning och Max Players 8.
  2. Laddar upp bilderna (ID sparas i `tools/ops/store-assets.json`, så bara ändrade bilder laddas upp igen).
  3. Sätter ikon och miniatyrer. Nekar Assets-API:t faller skriptet tillbaka på de engelska lokaliseringsvägarna.
  4. Tar bort gamla Carrot Market-pass och -produkter från försäljning.
  5. Loggar till `tools/ops/ops-log.md` (aldrig nyckeln).
- **Körning 1 (16 dec):** bilder, ikon, miniatyrer och off-sale OK. Namn/beskrivning/Max Players gav 403 "Scope not authorized". Lägg till `universe.place` → write på nyckeln och kör igen genom att pusha grenen `ops/store-page` (bilderna laddas inte upp igen).
- **Behörigheter nyckeln behöver** (Creator Hub → API Keys → nyckeln → Access Permissions, universe 10769879996 där det går): `universe-places` write (publicering), `universe.place` write (namn/beskrivning), `universe` read, `asset` read + write, `legacy-universe` manage, `game-pass` read + write, `developer-product` read + write.
- Gamla `tools/ops/roblox_setup.py` är borttagen (den byggde på Carrot Markets produktlista).

## M0 – Rensa

| Del | Status | Kommentar |
|---|---|---|
| Arkiv av Carrot Market | Klar | Taggen `archive/carrot-market` (skapad av Philip). |
| Ny gren | Klar | `claude/kind-dijkstra-h55hns` (sessionens tilldelade gren) i stället för `rob-the-city`. |
| Gammal kod bort | Klar | All morots-, farm-, marknads- och världskod, produkter och gamla tester är borta. Kvar: Data (ny datamall), ProfileStore, Remotes (ny lista), RateLimit, Format, UI, Panel, Sound, Admin (nya kommandon). |
| Ny sparning | Klar | ProfileStore `RobCity_v1` med fälten i DESIGN.md §7. Carrot Markets sparning används aldrig. |
| Tom gata | Klar | En gata med asfalt, trottoarer, ditt gömställe (orange skylt "THE HIDEOUT"), ruffiga grannhus, gatlyktor och din orange skåpbil. |
| Tester och simulering | Klar | Lune-tester för HeistRules, BankGeo, GuardBrain, Idle och Format. `tools/simulate.luau` skriver tabellen i DESIGN.md §4 och bygget stoppas om bossen öppnas tidigare än 2 h (aktiv) eller senare än 48 h (idle). |

## M1 – Spelbar kupp

| Del | Status | Hur det testas |
|---|---|---|
| Starta kupp | Klar | Tryck den orange **HEIST!**-knappen nere till höger, eller gå in i den gula rutan bakom bilen. Skärmen blir svart en kort stund ("Off to the Pawn Shop...") och du står bakom bilen utanför pantbanken. Ska ta under 10 s. |
| Banken | Klar | 72 × 56 studs i enkla block enligt ritningen: Shop, Office, Hallway, Storage, Vault, låga väggar utan tak, hyllor, disk och Steves skrivbord. Dörröppningar, bakdörr och kontorsfönster. Rumsnamnen svävar svagt över rummen. Kameran tittar snett uppifrån så att du ser vakternas synfält. |
| Byten | Klar | Slumpas varje kupp bland fler platser än som används: Shop 10 små + 4 mellan, Office 3 små + 1 stor, Storage 5 mellan + 4 stora, Vault guldgris + 3 stora + drömbytet (20 % chans att drömbytet ligger i Shop eller Storage). Går du nära ett byte syns namn, värde och hur många platser det tar. |
| Traven | Klar | Tryck **GRAB** nära ett byte. Det hamnar på ryggen som ett färgat block, och traven lutar i svängar och studsar när du springer. Andra spelare ser din trave. Du bär 8 platser. Farten sjunker 0,5 per plats, och vakter ser dig 4 % längre per plats. Är traven full står det **TOO HEAVY**. |
| Gary | Klar | Går shop → hallway → shop. Synfältet ritas gult på golvet och stoppas av väggar. Ser han dig blir det orange och ett "?" fylls (0,9 s, eller 0,35 s närmare än 8 studs, plus 0,2 s extra marginal). Sedan "!", rött synfält, han springer (14,5 studs/s) och larmet ökar med 1. Tappar han dig i 4 s letar han i 5 s och går tillbaka. |
| Fast | Klar | Hinner Gary ikapp: "CAUGHT!", du kastas ut framför ytterdörren, traven sprids på golvet där du stod (du kan hämta den), larmet ökar med 1 och vakterna ser dig inte på 3 s. |
| THROW | Klar | Syns när du bär något. Kastar det översta bytet 14 studs framåt (stannar vid väggar) och en blå ring visar hur långt det hörs (18 studs). En vakt inom ringen springer dit och räddar bytet i 2,5 s, även mitt i en jakt, och ställer tillbaka det där det låg från början. |
| Bilen | Klar | Vid bilens bakdörrar (gul cirkel på marken) byter knappen till **LOAD VAN** när du bär något: allt blir säkert och "SAFE! $..." visas. Med tom rygg står det **DRIVE!**, som avslutar kuppen. |
| Larm | Klar | Sirenen högst upp: +1 var 40:e sekund, när en vakt börjar jaga dig och när du åker fast. Från larm 3 får det du lastar bonus (+20/40/60 %, syns i sirenen). Larm 4–5: vakterna går 10 % snabbare. |
| Polis | Klar | Vid larm 5 kommer polisen om 30 s: stor nedräkning och en blå-röd stapel överst. Har du inte åkt tar polisen hälften av bilens last och allt på ryggen, och kuppen tar slut. |
| Första kuppen | Klar | Bara Gary, larmet stannar på 2, ingen polis, en Golden Toilet ligger alltid i Storage och kuppen ger minst $120. |
| Resultatkort | Klar | Bytena räknas upp ett och ett (med bonus), eventuell polisförlust, tak och första-kuppen-bonus, summan och Rep (+10, +5 om du aldrig blev jagad). **AGAIN!** startar en ny kupp med ett tryck, **HOME** stänger kortet. |
| Cash och Rep | Klar | Pengar och Rep syns uppe till vänster i staden och sparas. Under kuppen visar samma platser bilens värde och travens platser. Utbetalningen sker en gång per kupp och sparas direkt. Lämnar du spelet mitt i en kupp betalas bilens last ut. |
| ADMIN | Klar | ⚙️ uppe till höger (bara för dig): +$1K, +$100K, +10 Rep, sätt larm 0–5, avsluta kuppen med betalning, avbryt kuppen, hoppa över första kuppen (så polisen är på), visa vakternas tänkande (läge och "?"-mätare över Gary) och nollställ sparningen (tryck två gånger). |

### Så testar du M1 på iPhone

1. Öppna spelet och håll telefonen liggande. Du står på trottoaren vid gömstället och tittar på bilen.
2. Tryck **HEIST!**. Inom några sekunder står du bakom bilen vid pantbanken. Raden "Grab something shiny!" syns.
3. Gå in genom ytterdörren med joysticken. Titta på Garys gula synfält och gå runt det.
4. Gå nära ett byte och tryck **GRAB** några gånger. Se traven växa och att du blir långsammare.
5. Låt Gary se dig med flit: "?" fylls och sedan "!". Tryck **THROW** och se honom springa till bytet i stället för till dig.
6. Gå tillbaka till bilen, tryck **LOAD VAN** och sedan **DRIVE!**. Resultatkortet räknar upp pengarna (minst $120 första gången).
7. Tryck **AGAIN!**. Nu gäller hela larmet: vänta tills larmet når 5 (eller ⚙️ → Alarm 5) och se polisnedräkningen. Åk innan den tar slut, eller stanna kvar och se polisen ta halva lasten.
8. Hämta Golden Toilet i Storage i första kuppen och kolla att du åker fast om Gary hinner ikapp när du bär mycket.

## Avvikelser från designen (beslut)

| Avvikelse | Varför |
|---|---|
| Byggs i `ds2877/cm` och ersätter Carrot Market (designen säger `ds2877/rtr` och Dig Out!). | Det här repot och universe 10769879996 är de du angav. Delarna som inte finns här (vaktkläder, Patrol, Juice m.fl.) är skrivna från grunden. |
| Spelet heter City of Thieves i spelet (designens arbetsnamn är Rob the City!). | Namnet du angav överst. |
| Grenen heter `claude/kind-dijkstra-h55hns`. | Sessionen får bara pusha till den grenen. |
| Arkivtaggen heter `archive/carrot-market` och skapades av Philip. | Det är Carrot Market som arkiveras, och sessionen får inte skapa taggar. |
| Alla dörrar, bakdörren, fönstret och valvet är öppna i M1. | Lås och nyckelkort hör till M2. |
| Ett räddat byte ställs tillbaka på sin ursprungliga plats. | Enklast och tydligast: du "betalar" med tid, inte med att bytet försvinner. |
| Vakter lämnar aldrig banken. Springer du ut stannar de innanför närmaste ytterdörr. | Bilen ska kännas säker. |
| Kameran tittar snett uppifrån under kuppen, och man kan inte hoppa. | Synfälten måste synas. Hopp behövs aldrig och väggarna är låga. |
| Resultat i simuleringen: "sex besök per dag" når Laundry efter 8 h (designen: 2 h). | Laundry kräver 30 Rep och i den modellen får man Rep bara av en kupp per besök plus 4 per timme. Bossen (22,5 h) och de övriga raderna ligger nära designen. Se `tools/simulation-report.md`. |
| Byten är byggda av 1–3 block per sort (klocka, brödrost, TV, jukebox, guldgris …). | Inga egna 3D-modeller i prototypen. |

## Simulering (`lune run tools/simulate`)

| Spelare | Laundry | Arcade | Bossen öppen | Allt på nivå 10 |
|---|---|---|---|---|
| Bara aktiv, speltid | 0,6 h | 1,3 h | 2,2 h | 4,8 h |
| En kupp vid sex besök per dag | 8,0 h | 16,0 h | 22,5 h | 32,0 h |
| Bara första kuppen, sedan idle | 8,0 h | 20,0 h | 35,0 h | 36,0 h |

## Saknas

| Vad | När |
|---|---|
| Steve, Ron, kameran, lås, gömställen, kvällarna, prylarna och all känsla i §6 (frysning, slow motion, soptunna, CLOSE CALL, vibrationer, fotstegsringar) | M2 |
| Ställen, nivåer, uppgraderingar (Backpack/Sneakers finns redan i datan och i reglerna) | M3 |
| Gänget, offline-inkomst, välkomstkort, stjärnor | M4 |
| Första tio minuterna, troférummet, Frank, nästa mål | M5 |
| Ljud som saknas (spelet låter ändå, med lånade ljud): Spotted ("!"), Police (siren), Caught (boing/soptunna), Denied. Ikoner för Cash/Rep (emoji används). | Ladda upp och lägg in i `Config/Assets.luau` |
| Admin: välj kväll, hoppa fram 1 h/10 h, öppna Frank | När kvällar (M2), offline (M4) och Frank (M5) finns |

## Inte testat här

Jag kan inte köra Roblox i den här miljön. Allt är kontrollerat med StyLua, Selene, Lune-testerna (regler, siktlinjer, vakternas lägen, Garys runda, vägar mellan rum, simuleringen) och ett Rojo-bygge, men själva spelkänslan och mobilknapparna behöver ditt test på iPhone.
