# STATUS – City of Thieves

Senast uppdaterad: 18 dec 2026. Aktuell fas: **M5 – hela bågen, klar (del 1: första tio minuterna, nästa mål, troférummet; del 2: Frank, slutscenen, hamnen).** Gate: "En ny spelare når Bosse utan hjälp".

Philip testade M1: spelet fungerar och konceptet är bra, men det behövs mycket mer för att det ska bli kul. Därför M2 nu.

Philip testade M2 och tyckte att utseendet var för dåligt för att testa (rörig skärm, bilen parkerad in i huset). Därför en ny grafisk omgång före gate-testet, se "Nytt utseende" nedan.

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

## Nytt utseende (efter Philips M2-test)

| Del | Vad som ändrats | Hur det testas |
|---|---|---|
| Ljus och himmel | Varje vy har nu ett eget ljus med dis, färgkorrigering och lätt glöd (`Util/Look`). Staden: varm eftermiddag. Kuppen: skymning, blått ute och varma lampor inne. Blackout: månljus som är mörkt men går att se i. | Starta spelet, gör en kupp, välj Blackout med ⚙️ → Night. |
| Staden | Hela gatan är ombyggd (`Shared/Decor`). Husen har fönster (vissa tända), takkanter och några butiker med markiser och skyltar. Gatan har trottoarkanter, plattor, övergångsställen, gatlampor, träd, bänkar, en brandpost och parkerade bilar. The Hideout har en orange garageport och en upplyst skylt. | Gå runt på gatan. |
| Bilen i staden | Står parallellparkerad vid trottoaren (inte inne i huset). En lysande ring bakom bakdörrarna startar kuppen om du går dit, och HEIST!-knappen fungerar som förut. | Titta på bilen framför The Hideout. |
| Ny bil | Bättre form: sluttande vindruta, sidorutor, strålkastare, baklyktor, navkapslar och takräcke. Bakdörrarna kan öppnas och stängas. | Syns i stan och vid butiken. |
| Ankomsten | När kuppen börjar rullar bilen in längs gatan, bromsar med en gungning, bakdörrarna slår upp och du kliver ut. Kameran står på andra sidan gatan och glider sedan till vanliga vyn. Tar 3 s (`Config/Heist IntroSeconds`). Servern håller dig still och osynlig för vakterna så länge. | Tryck HEIST! |
| Pantbanken | Grannhus på båda sidor, en gränd vid bakdörren, en parkering vid kontorsfönstret, en låg mur bakom och hus längre bort. Butiken har skyltfönster, en PAWN SHOP-skylt och en lampa över dörren. Golven skiljer sig per rum: rutigt i shop, heltäckningsmatta i kontoret, betong i lagret och stålplåt i valvet. Ytterväggarna är av tegel och innerväggarna har panel och puts, med en mörk kant ovanpå. Möblerna är på riktigt: glasdisk med kassaapparat, hyllor med prylar, lagerställ med lådor, Steves skrivbord med skärm och lampa, och en vägg med bankfack i valvet. Rummen har varma lampor och gröna EXIT-skyltar. | Gör en kupp. |
| Mindre på skärmen | Rumsnamnen som svävade i luften är borta. HIDE syns bara inom 14 studs, lås och nyckelkort inom 30, och bytets lapp inom 11. Lapparna har storlek i studs, så de krymper när de är långt bort. Vakternas "?", "!" och "z" är mindre och i proportion till vakten. Pizza- och WET FLOOR-lapparna är borta (WET FLOOR är nu en skylt på golvet). | Gå runt i banken. |
| Kuppens knappar och rutor | Bilvärdet och traven ligger i Roblox-raden högst upp, bredvid Roblox-knapparna (i stan samma plats för Cash och Rep, så de inte hamnar under menyn). Larmet är en smal glasrad. Runda tumknappar nere till höger: stor handlingsknapp, THROW till vänster om den och prylen ovanför. Handlingsknappen syns bara när det finns något att göra. Tipsen står lågt i mitten och kvällens namn är mindre. | Spela en kupp på iPhone. |
| Kameran | Lite närmare och snedare (höjd 34, bakåt 24, synfält 58°). | Spela. |

**Omgång 2 (efter Philips andra skärmdumpar):**
- **Fönster:** inga glödande vita rutor längre (Neon plus glöd såg hemskt ut). Varje fönster har nu ram, mörk ruta eller varmt tänd ruta utan glöd, spröjs, fönsterbräda och överstycke (`Decor.window`). Skyltfönster och dörrar är byggda på samma sätt (`Decor.shopfront`, `Decor.door`). The Hideout är högre och har fönstren ovanför skylten.
- **Ut ur bilen:** bilen körde igenom dig på väg in och knuffade ut dig framför den. Nu går den inte att krocka med medan den kör in, och du kliver ut bakom den när bakdörrarna öppnas.
- **Bilen stannar längre ner på gatan,** framför kontoret i stället för butiksdörren (`Bank.Van` x = 58). Det blir en kort sträcka att springa med bytet.
- **Större bank:** hela insidan är 1,5 gånger större, 108 × 84 studs (`Bank.Scale`). Rum, dörrar, bytesplatser, gömställen, vakternas rundor, poster, kameran och pizzaplatserna skalas på samma ställe. Dörrbredder, väggarnas höjd och vakternas synavstånd är oförändrade, så det finns mer plats att smyga på. Testerna räknar med samma skala.
- **Mindre röra:** larmet sitter i samma rad som bilvärdet och traven högst upp, så inget överlappar. Steves "zz" är mindre. Synfälten är platt färg på golvet i stället för glödande, utom i Blackout.
- **Lägre grannhus** närmast banken, så de inte täcker kameran.

**Buggar som hittades och rättades (omgång 1):**
- En dyrkad dörr lämnade en vägg kvar i dörröppningen, så du kom inte igenom.
- Vid ytterdörren visade knappen DRIVE! i stället för PICK LOCK, eftersom bilen var nära. Nu vinner den låsta dörren om du står närmare den.

**Beslut:** Bilen vid banken står längs trottoaren, kör in från vänster och har lastplatsen (`Bank.VanBack`) bakom bakdörrarna. Soptunnan står mot butiksväggen till vänster om dörren. Vakternas synavstånd ändrades inte när banken blev större. Säg till om vakterna känns för svaga.

## M2 – Rolig kupp

Allt nytt gäller från **andra kuppen**. Första kuppen är fortfarande den snälla (bara Gary, inga lås, ingen kamera, ingen polis).

| Del | Status | Hur det testas |
|---|---|---|
| Före kuppen | Klar | Tryck **HEIST!** i staden. Medan banken byggs visas ett kort: kvällens namn och vad den gör, tre prylar att välja mellan (låsta visar hur mycket Rep som krävs) och **GO!**. **AGAIN!** hoppar över kortet och använder samma pryl, och kvällens namn visas stort när du kommer fram. |
| Lås | Klar | Ytterdörren (2 träffar), bakdörren (4) och valvet (5) är låsta. Gå fram till dörren: knappen blir **PICK LOCK**. En stapel visas nere i mitten där en vit markör glider fram och tillbaka. Tryck **TAP!** (eller på stapeln) när markören är i det gröna. Det gröna krymper för varje träff. Miss: stapeln skakar, "Clank!" och en orange ring visar hur långt det hörs (24 studs), och vakter där inom går dit. Går du därifrån avbryts det. Kontorsfönstret är aldrig låst. |
| Nyckelkortet | Klar | Ligger och lyser på Sleepy Steves skrivbord. **GRAB** tar det, och vid valvdörren står det då **OPEN**, som öppnar direkt. |
| Sleepy Steve | Klar | Sover vid skrivbordet ("z"), ser ingenting och har inget synfält. Han vaknar bara av ljud i sitt eget rum (t.ex. något du kastar i kontoret), tittar runt i 10 s och somnar om. |
| Big Ron | Klar | Sitter i lagret med ryggen mot rummet (📺, kort synfält mot väggen). När larmet når 2 reser han sig ("Big Ron got up!") och går lagret–hallen. Han är större än de andra. |
| Kameran | Klar | Sitter på hallens östra vägg och sveper fram och tillbaka (rosa kägla). Står du i den i 1 s: "📷 CAMERA SAW YOU!" och larmet +1, högst var 15:e s (linsen lyser grön under tiden). Från larm 3 sveper den fortare. |
| Gömställen | Klar | 2 i hallen (skåp, krukväxt), 1 i shop (låda), 1 i kontoret (skåp), 1 i lagret (låda). Nära ett står det **HIDE**. Du försvinner in och vakterna ser dig inte. **COME OUT** tar dig ut. En vakt som letar efter dig kollar närmaste gömställe med 25 % chans: "FOUND YOU!". |
| Kvällarna | Klar | Slumpas varje kupp: **Normal Night**. **Blackout**: mörkt, vakterna har ficklampor och ser 30 % kortare. **Pizza Night**: Gary och Ron äter pizza vid disken (🍕, ser kort) i 60 s. **Fresh Floor Wax**: blank hall med skylt, du glider (svårt att stanna och svänga) och vakterna halkar när de springer. **Auction Day**: 2 extra stora byten i lagret, men Ron är vaken från start. |
| Prylar | Klar | Lila knapp till vänster om THROW, en gång per kupp. **💨 Smoke Bomb** (0 Rep): vakter och kameran inom 12 studs ser inget i 4 s. **🥸 Fake Mustache** (20 Rep): vakterna tror att du jobbar där i 20 s så länge du bär högst 2 platser. **🛹 Skateboard** (60 Rep): full fart i 5 s oavsett last. Mustasch och skateboard syns på gubben. |
| Känslan (§6) | Klar | Bytet hoppar i en båge upp på traven. Vid LOAD VAN flyger bytena in ett och ett allt fortare, värdet tickar upp och bilen sjunker på fjädringen. Synfältet går gult→orange medan "?" fylls. Upptäckt: kameran fryser 0,15 s, "!" och skärmkanten blinkar röd **åt det håll vakten står**. Fast: du flyger i slow motion i en båge och landar i soptunnan utanför (locket slår upp). Polis: röda och blå ljus blinkar på gatan och skärmkanterna pulserar rött/blått. Åker du med under 5 s kvar: "CLOSE CALL!" i slow motion och +10 % (inom taket på 200 %). |
| Utan ljud | Klar | Vakter utanför skärmen syns som pulserande ringar i skärmkanten när de går. Ljud du gör (kast, missat lås) ritas som en ring på golvet. Vibration vid upptäckt, fast, låsträff, miss, polis och CLOSE CALL (på telefoner som stöder det). |
| ADMIN | Klar | Nytt: **+50 Rep** (lås upp prylar), **Night: …** (tryck för att välja nästa kupps kväll: Random → Normal → Blackout → Pizza → Wax → Auction). Larm 2 väcker Ron. "Guard brain" visar nu också Steve och Ron. |

### Så testar du M2 på iPhone (testet i DESIGN.md §8)

1. Har du redan gjort första kuppen räcker det att trycka **HEIST!**. Annars: ⚙️ → **Skip 1st heist**.
2. Kortet visas: läs kvällen, välj **Smoke Bomb**, tryck **GO!**.
3. Prova tre vägar in: ytterdörren (2 träffar, Gary i shop), bakdörren på vänster sida (4 träffar, rakt in i lagret med Ron) och kontorsfönstret på höger sida (inget lås, Steve sover, nyckelkortet på skrivbordet).
4. Ta nyckelkortet, smyg över hallen när kameran tittar bort och öppna valvet (OPEN).
5. Låt en vakt jaga dig och göm dig i ett skåp. Kasta något i kontoret och se Steve vakna.
6. Testa kvällarna med ⚙️ → **Night: …** och sedan HEIST. Ge dig **+50 Rep** två gånger för att låsa upp alla prylar.
7. Spela sedan tio kupper i rad och svara på de fem frågorna i DESIGN.md §8 ("Är kuppen rolig?"). Fyra av fem ska stämma innan M3.

### Beslut i M2 (avvikelser och tolkningar)

| Beslut | Varför |
|---|---|
| Lås, kamera, nyckelkort, Steve och Ron finns inte i första kuppen. | Designen: "I första kuppen finns bara Gary". Lås kommer i "andra kuppen" (§5). |
| Låsets markör styrs av serverns klocka och en tryckning räknas om markören var grön någon gång de senaste 0,25 s. | Servern bestämmer, men en telefon med fördröjning ska inte straffas. |
| En sovande Steve hör bara ljud i kontoret. Ron hör ljud som vanligt (han undersöker och sätter sig sedan igen). | Designen nämner bara Steves rum. Ron sitter men är vaken. |
| Pizza- och sittande vakter ser 35 % så långt. | Annars ser de dig rakt över disken och pizzan blir ingen fördel. |
| Gömställen kan användas med last på ryggen, men du kan inte ta, kasta eller dyrka medan du gömmer dig. | Enklast. Traven syns inte inne i gömstället. |
| Rökbomben blindar även kameran. | Det känns rätt och gör bomben användbar i hallen. |
| Fresh Floor Wax: du glider genom att rörelsen tar fart och bromsar långsamt i hallen. Vakterna vänder långsamt och springer 20 % långsammare där. | Roblox gubbar glider inte på hal is av sig själva. |
| Vakter har nycklar: deras vägar går genom låsta dörrar, men stängda dörrar blockerar sikt, kast och GRAB. | Vakterna ska aldrig fastna. |
| Fake Mustache slutar fungera om du bär mer än 2 platser (den sitter kvar men lurar ingen). Har du för mycket när du trycker sparas prylen. | Designen: "så länge du bär högst 2 platser". |

## M5 – Hela bågen

Philip sa "fortsätt och gör spelet perfekt". M4-testet är inte rapporterat.

| Del | Status | Hur det testas |
|---|---|---|
| Direkt in i banken | Klar | En helt ny spelare (0 kupper) skickas in i första kuppen 2 s efter att ha gått med, utan att trycka på något (designen: "i banken efter 10 sekunder"). |
| Guiden i första kuppen | Klar | En rad i taget och en stor gul studsande pil: **"Grab something shiny!"** (pilen över närmaste byte) → **"See Gary's cone on the floor? Stay out of it!"** → **"Load the van! Only the van is safe."** (pilen vid bilen) → **"One more? A Golden Toilet glows in the storage!"** (pilen över toaletten) → **"Happy with the loot? DRIVE home!"**. Ser Gary dig med något på ryggen: **"THROW something! Gary always saves the loot first."** och THROW-knappen studsar. |
| Nästa mål | Klar | En rad under pengarna, alltid ett mål: "Hot Dog Stand: $60 to go", "Buy the Hot Dog Stand!" (grön när du kan), "Put Bosse in your Hot Dog Stand (CREW)", "10 Rep to Mimmi", "20 Rep to the Laundry", "50 Rep to Frank", "ROB FRANK the Hot Dog Baron!". Tryck på raden: en stor gul pil visas över stället (eller bilen) i 8 s, eller så öppnas gängpanelen (Frank-raden startar Frank-kuppen direkt). Under de tre första kupperna visas pilen av sig själv när målet går att göra. |
| Bosse säger hej | Klar | Kortet när någon går med visar en replik: Bosse "I can cook. Sort of.", Mimmi "I'm small. Nobody ever sees me coming." |
| Flygturen | Klar | Första gången någon i gänget sköter ett av dina ställen lyfter kameran högt över hela staden: **"THE CITY IS 3 % YOURS"** och "Frank the Hot Dog Baron owns the rest. For now." Sedan tillbaka. Visas en gång (sparas). |
| Troférummet | Klar | **🏆** uppe i raden. 12 rutor, en per drömbyte. De du har snurrar i 3D med namn och emoji, de andra visar "?". Det första drömbytet av varje sort som du kör hem i bilen blir din trofé (även om polisen tar halva bilen). Resultatkortet visar **"🏆 NEW TROPHY: Golden Toilet!"**. Jobb kan också ge troféer (M4). |
| Frank öppnas | Klar | Vid 150 Rep och alla tre ställen på nivå 5 dyker en guldknapp **ROB FRANK!** (🌭 The Hot Dog Baron) upp ovanför HEIST och gungar lite. Servern kollar igen när du trycker. |
| Franks kväll | Klar | Samma bank: **Frank's Night**. Big Ron är vaken, larmet börjar på 1. Valvets drömbyte är utbytt mot **Golden Hot Dog** (6 platser, värd halva K). Sex korvar (1 plats) ligger utspridda i butiken. |
| Frank | Klar | Stor, gul, kockmössa med en korv på, mustasch och förkläde. Han sitter och äter bakom disken (ser bara kort, som när vakterna äter pizza). När du lyfter guldkorven ropar han **"HEY! That's MY hot dog!"** och vet sedan alltid var du är, genom väggar. Han springer 10,5 (vanliga vakter 14,5); du med korven springer 13, med korven och två korvar 12. Kastar du något stannar han (som alla vakter). Kastade korvar äter han upp: **"Mmm... HOT DOG!"**. Göm dig så tappar han dig. Fångar han dig: **"And STAY out!"**, korven ramlar på golvet och han går tillbaka till disken. Lastar du in den i bilen: **"NOOO! My hot dog!"** och han ger upp. Tipset första gången: "Frank always knows where you are! THROW hot dogs to stop him." |
| Vinsten | Klar | Kör hem med guldkorven i bilen (även om polisen tar halva bilen): resultatkortet visar **"🌭 THE GOLDEN HOT DOG IS YOURS!"**, kvarteret är ditt (sparas) och **all inkomst +25 % för alltid** (även offline, jobb och K). |
| Slutscenen | Klar | När resultatkortet är borta: kameran åker till hörnet av ditt kvarter där skylten **🌭 FRANK'S TURF** har stått hela tiden. Den vickar och rasar mot gatan, din orange flagga med **★ ditt namn** hissas, **"THE BLOCK IS YOURS!"** och **"+25 % income forever"**. Sedan lyfter kameran över staden och bort till hamnen. |
| Hamnen | Klar | Bakom husraden på ena sidan finns en hamn: hav, brygga, containrar, två lyftkranar, två båtar och skylten **⚓ HARBOR – COMING SOON**. Slutscenen slutar där med **"NEXT: THE HARBOR"**. Ett nytt område kommer senare (designen §9). |
| Admin | Klar | **Open Frank** (150 Rep och alla ställen på nivå 5), **Beat Frank** (vinner direkt, för att se slutscenen) och **Frank: reset** (Frank äger kvarteret igen). Reset save återställer också skylten. |

### Så testar du M5 del 1 på iPhone (gate: "En ny spelare når Bosse utan hjälp")

1. ⚙️ **Reset save** och gå med igen (eller låt någon som aldrig spelat prova). Du ska hamna i banken direkt.
2. Följ raderna och pilen. Ta Golden Toilet och kör hem: resultatkortet visar den nya trofén.
3. Bosse går med. Följ målraden: köp korvståndet (tryck på raden för pilen), sätt Bosse där (raden öppnar CREW), se flygturen.
4. Öppna 🏆 och se toaletten snurra.

### Så testar du Frank (M5 del 2)

1. ⚙️ **Open Frank**. Den gula knappen **ROB FRANK!** dyker upp. Titta på hörnet av ditt kvarter: **FRANK'S TURF**.
2. Tryck på den. Kortet visar **Frank's Night**. Ta med Bosse om du har honom (2 platser till = fler korvar).
3. Plocka några korvar i butiken, smyg förbi Frank bakom disken, öppna valvet (nyckelkortet eller låset) och lyft guldkorven.
4. Frank kommer springande. Kasta korvar på honom, eller ta fönstret/bakdörren, och kör hem.
5. Se slutscenen: skylten rasar, flaggan hissas, +25 %, hamnen. Inkomsten per minut ska ha ökat med en fjärdedel.
6. Snabbtest av bara scenen: **Frank: reset**, sedan **Beat Frank**.

## M4 – Borta

Philip bad om "kvalitet i barnsliga färger i allt". Därför har M4 också en färgomgång, se sista raden i tabellen.

| Del | Status | Hur det testas |
|---|---|---|
| Bosse | Klar | Går med direkt efter första kuppen. Ett stort kort säger "BOSSE JOINED YOUR CREW!". På en kupp med dig bär du 2 platser till. Han är stor, orange och skäggig. |
| Mimmi | Klar | Går med vid 40 Rep. På en kupp med dig ser du vakterna genom väggarna (de lyser vitt omkring). Hon är liten och ljusblå med gult hår. |
| Gängpanelen | Klar | **👥 CREW** uppe i raden (röd prick när någon är ledig). Ett färgglatt kort per medlem: **RUN A PLACE** (🌭 🧺 🕹️, stället ger 50 % mer, även offline; tryck på ✔ igen för att kalla hem) och **SEND ON A JOB** (30 min / 2 h / 8 h med belöningen på knappen). Under ett jobb visas en stapel och "Back in 1:23:45". Låsta medlemmar visar hur man får dem. |
| Jobb | Klar | Misslyckas aldrig. Ger 15 / 50 / 180 minuters inkomst (minst som om du tjänade $3/min, så att nya spelare får något) och 10 % chans på ett nytt drömbyte till troférummet. 32 olika roliga rapporter ("Bosse stole the wrong painting. It was worth double."). Jobb fortsätter när du är borta. |
| Gänget i staden | Klar | Lediga medlemmar står vid gömställets dörr, och den som sköter ett ställe står framför det. Den som är på jobb syns inte. Alla har namn ovanför huvudet. |
| Medhjälpare på kupp | Klar | Kortet före kuppen har en ny rad **BRING A HELPER**: Nobody, Bosse eller Mimmi (grå om de är upptagna). Hjälparen väntar vid bilens bakdörrar under kuppen. AGAIN tar med samma hjälpare om den är ledig. |
| Välkomstkortet | Klar | När du kommer tillbaka: "WELCOME BACK!" med vad ställena tjänade och hur länge du var borta, Rep, varje jobbrapport med belopp, nya troféer och "Now you can afford: …". En knapp, **COLLECT $X**, och sedlarna flyger till kassan. Jobb som blir klara medan du spelar ger samma kort ("YOUR CREW IS BACK!"). Kortet väntar tills en kupp och dess resultatkort är klara. Trycker du inte sparas allt till nästa gång. |
| Stjärnor | Klar | Varje kupp ger en stjärna från den fjärde kuppen, högst 5. En försvinner var 20:e minut, även offline. 🚨 ★★☆☆☆ syns uppe i raden. På kortet före kuppen: vid 4 "👀 Big Ron is awake!", vid 5 "🚨 Alarm starts at 1!". Belöningen ändras aldrig. |
| ADMIN | Klar | **Skip 1 h / 10 h** lägger nu inkomst och Rep på välkomstkortet och flyttar fram gängets jobb lika mycket. Det är gate-testet på en knapp. Ny: **Stars: N** (tryck för att välja 0–5). |
| Färger | Klar | Ljusare dagsljus (14:36, mindre dis, mer mättnad). Staden har klargrönt gräs, krämigt torg, vita kantstenar, blå fontän, pastellfärgade hus i bakgrunden, vitt staket kring lediga tomter, röda bänkar och blå lyktstolpar. Gömstället är lila med orange port och gul dörr. Hot Dog är gul och röd, Laundry mintgrön och blå, Arcade lila och rosa. Banken har korallrött tegel, turkos panel med gul list, blåare kontor och ljusare golv. |

### Så testar du M4 på iPhone (testet i DESIGN.md §8)

1. Gå med. Har du gjort kupper visas "BOSSE JOINED YOUR CREW!". Tryck **YAY!**.
2. Tryck **👥 CREW**. Låt Bosse sköta korvståndet (🌭): han går dit och stället visar "+50 %".
3. Ge dig ⚙️ **+50 Rep**: Mimmi går med. Skicka henne på ett jobb på **30 min**.
4. **Gate-testet:** titta på din inkomst per minut i köpkortet, stäng spelet i en timme och gå med igen. Välkomstkortet ska visa en timmes inkomst (60 × $/min), +4 Rep och Mimmis rapport. Tryck **COLLECT**. (Snabbversion: ⚙️ **Skip 1 h**.)
5. Gör en kupp med Bosse som hjälpare: traven rymmer 2 platser till. Gör en med Mimmi: vakterna lyser genom väggarna.
6. Ge dig ⚙️ **Stars: 4** och sedan **5**, tryck HEIST och läs kortet.

### Beslut i M4

| Beslut | Varför |
|---|---|
| Hjälparen väljs på kortet före kuppen, inte som en uppgift i gängpanelen. | Designen visar valet på kortet. Hjälparen kan bara vara ledig (inte på jobb eller i ett ställe). |
| Ett jobb går inte att avbryta. Ett ställe kan man kalla hem från. | Enklast. Jobbet misslyckas aldrig, så det finns inget att rädda. |
| Jobb ger minst 15/50/180 minuter × $3. | Med $0 i inkomst skulle jobbet ge $0. |
| Allt från tiden borta (och klara jobb) väntar på välkomstkortet tills du trycker COLLECT. Rep också. | "En knapp hämtar allt" (designen). |
| Bara en medlem per ställe ger bonus. | Annars kunde två medlemmar stapla bonusen på samma ställe. |
| Med 5 stjärnor står larmet på 1 när du kliver ur bilen (inte under första kuppen). | Designen. |
| Ett kvarter med allt på max har nu cirka 249 delar (gräns 250). | Gänget (7 delar per medlem) kom till. Nästa sak i kvarteret måste ta bort något annat. |

## M3 – Staden

Staden är ombyggd till ett **kvarter runt ett torg**. I mitten ligger ett torg (140×140) med fontän, gräsrutor, träd, bänkar och en stor CITY OF THIEVES-skylt. Runt torget går en ringväg med trottoar. Utanför finns 8 tomter, två per sida, som alla vetter mot torget. Det finns parker i hörnen och höga hus längst bak.

| Del | Status | Hur det testas |
|---|---|---|
| Din tomt | Klar | När du går med får du första lediga tomten (lediga tomter har staket och en FREE PLOT-skylt). Där står ditt gömställe med ditt namn ovanför, din skåpbil vid trottoaren och dina tre ställen. Du startar, och kommer tillbaka efter en kupp, på trottoaren bredvid bilen. Bara du kan starta en kupp genom att gå till din egen bils bakdörrar. Lämnar du spelet blir tomten ledig igen. |
| Tre ställen | Klar | **Hot Dog Stand** ($100, 0 Rep), **Laundry** ($900, 30 Rep) och **Arcade** ($6 000, 90 Rep). Ett ställe du inte äger är en igenbommad butik med en FOR SALE-skylt (pris och Rep). |
| Nivåer och utseende | Klar | Nivå 1–10, varje nivå kostar 55 % mer. Utseendet ändras vid nivå **1, 4, 7 och 10**: större och högre hus, markis och skylt, takskylt från nivå 7, och en tänd takskylt med en jättefigur på taket på nivå 10 (korv, tvättmaskin, joystick). Hot Dog nivå 1–3 är en korvvagn. Antalet kunder utanför växer med utseendet. Över varje ställe svävar namn och nivå. |
| Köpkort | Klar | Gå fram till ett av dina ställen. Ett kort visas nere i mitten: namn, nivå, "+$X/min → +$Y/min" och en stor knapp **BUY $X** / **UPGRADE $X** (grå om pengarna inte räcker, "Needs N ⭐ Rep" om Rep saknas, MAX på nivå 10). |
| Prylar | Klar | Vid gömstället visar kortet **🎒 Backpack** (8 → 10 → 12 → 14 platser) och **👟 Sneakers** (tappar mindre fart per plats). Priserna är $250, $1 500 och $8 000. |
| Inkomst | Klar | Servern lägger till inkomst varje sekund, även under en kupp. Var 5:e sekund flyger sedlar ("💵 +$X") från dina ställen till kassan (bara när du ser dem). Köp ger en ring på marken, ett ljud, vibration och en text ("grew bigger!" när utseendet ändras). |
| Rep | Klar | +1 Rep var 15:e minut, både när du spelar och när du är borta. Dessutom Rep från kupper som förut. |
| Borta | Klar | När du kommer tillbaka får du inkomst och Rep för tiden du var borta, högst 10 h: "While you were away: +$X, +N Rep". |
| Sparning | Klar | Nivåer, prylar, Rep och tid sparas i `RobCity_v1`. Köp sparas direkt. |
| ADMIN | Klar | Nytt: **Skip 1 h** och **Skip 10 h** (inkomst och Rep som om du varit borta så länge). **Reset save** bygger också om dina ställen. |
| Delar | Kontrollerat | Ett kvarter med allt på nivå 10 har cirka 235 delar (gräns 250). Fönstren på ställena och gömstället är enklare (3 delar i stället för 6) för att hålla gränsen. |

### Så testar du M3 på iPhone (testet i DESIGN.md §8)

1. Gå med. Du står på trottoaren vid din bil. Titta runt: torget i mitten, dina tre igenbommade butiker och ditt gömställe.
2. Gör en kupp (HEIST! eller gå till bilens bakdörrar). Kom tillbaka med pengarna.
3. Gå till korvståndet till vänster om gömstället och tryck **BUY**. En korvvagn dyker upp, och sedlar börjar flyga till kassan.
4. Uppgradera till nivå 4 (⚙️ **+$1K** om det behövs): vagnen blir ett hus med markis. Det är gaten: *pengar från en kupp syns som en större byggnad*.
5. Testa Rep-kravet: Laundry säger "Needs 30 ⭐ Rep". Ge dig ⚙️ **+10 Rep** tre gånger och köp.
6. Testa ⚙️ **+$100K** och köp allt till nivå 10 för att se takskyltarna och figurerna.
7. Köp Backpack vid gömstället och gör en kupp: traven rymmer 10 platser.
8. Lämna spelet och kom tillbaka efter en stund: "While you were away …". ⚙️ **Skip 1 h** gör samma sak direkt.

### Beslut i M3

| Beslut | Varför |
|---|---|
| Inkomst när du är borta finns redan nu (designen lägger den i M4). Välkomstkortet kommer i M4, nu visas bara en rad text. | Det är samma uträkning som inkomst online, och utan den känns ställena meningslösa mellan besöken. |
| Servern kräver inte att du står vid stället när du köper. | Kortet visas bara nära stället ändå, och köpet kan inte ge något du inte har råd med. |
| Prylar säljs vid gömstället. | Designen säger inte var. Gömstället är "ditt" ställe. |
| Rep-kravet gäller bara när du köper stället, inte uppgraderingar. | Designen nämner Rep för att låsa upp ställen. |
| Tomterna delas ut i ordning och sparas inte (du får första lediga tomten varje gång). | Enklast. Allt som är ditt sparas ändå. |
| M2-testet "Är kuppen rolig?" är inte rapporterat. | Philip bad om att fortsätta med nästa steg. |

## Avvikelser från designen (beslut, M0–M1)

| Avvikelse | Varför |
|---|---|
| Byggs i `ds2877/cm` och ersätter Carrot Market (designen säger `ds2877/rtr` och Dig Out!). | Det här repot och universe 10769879996 är de du angav. Delarna som inte finns här (vaktkläder, Patrol, Juice m.fl.) är skrivna från grunden. |
| Spelet heter City of Thieves i spelet (designens arbetsnamn är Rob the City!). | Namnet du angav överst. |
| Grenen heter `claude/kind-dijkstra-h55hns`. | Sessionen får bara pusha till den grenen. |
| Arkivtaggen heter `archive/carrot-market` och skapades av Philip. | Det är Carrot Market som arkiveras, och sessionen får inte skapa taggar. |
| Alla dörrar, bakdörren, fönstret och valvet var öppna i M1. | Lås och nyckelkort kom i M2. |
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
| Gängets "ta över"-jobb (vinna mot Frank utan kupp) | Inte gjort. Designen säger att man slår bossen med kuppen, så det finns bara den vägen. |
| Ett eget ljud för Frank (ropet, tuggandet) | Ladda upp och lägg in i `Config/Assets.luau` (nu lånas Spotted och Grab) |
| Ljud som saknas (spelet låter ändå, med lånade ljud): Spotted ("!"), Police (siren), Caught (boing/soptunna), Denied. Ikoner för Cash/Rep (emoji används). | Ladda upp och lägg in i `Config/Assets.luau` |
| Ljud för köp och nivå (Payout lånas) | Ladda upp och lägg in i `Config/Assets.luau` |
| Medhjälpare på kortet före kuppen och stjärnor | M4 (gänget och Efterlyst) |
| Ljud för lås (klick/klonk), kamera, rökbomb och soptunna (lånade ljud används nu) | Ladda upp och lägg in i `Config/Assets.luau` |

## Inte testat här

Jag kan inte köra Roblox i den här miljön. Allt är kontrollerat med StyLua, Selene, Lune-testerna (regler, siktlinjer, vakternas lägen, Garys och Rons rundor, Steve som sover och vaknar, gömställen, rökbomb, vax, kameran, låsets markör, CLOSE CALL, stängda dörrar, simuleringen), en Luau-typkontroll (luau-lsp) och ett Rojo-bygge. Själva spelkänslan, kortet, låsstapeln och glidandet behöver ditt test på iPhone. Gänget, välkomstkortet och stjärnorna (M4) är kontrollerade med Lune-tester (upplåsning, +50 %, jobbelöningar, 30+ rapporter utan upprepning, stjärnor som försvinner, och gate-räkningen: en timme borta = 60 minuters inkomst och 4 Rep). Frank (M5) är kontrollerad med Lune-tester av hans hjärna: han jagar genom väggar bara när han är vaken (efter att du lyft korven), är långsammare än andra vakter, stannar för kastade saker och jagar igen efteråt, tappar dig när du gömmer dig och går tillbaka till disken. Slutscenen och hamnen har jag inte sett. Kvarteret (M3) är också bara kontrollerat med tester av tomternas geometri och priserna, plus en räkning av delarna. Hur torget och husen ser ut har jag inte sett.
