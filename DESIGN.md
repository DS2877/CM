# Skurkimperiet – designdokument för prototypen

Dec 16, 2026 · @Philip

> Spelets namn: **City of Thieves** (arbetsnamn i dokumentet: *Rob the City!*).
> Universe `10769879996`, startplats `87874194731556`.
> Byggs i repot `ds2877/cm` och ersätter Carrot Market (se STATUS.md för avvikelser från texten nedan).

## 1. Spelet i korthet

Du är en klantig småtjuv som staplar stöldgods på ryggen, köper upp staden och låter gänget tjäna pengar åt dig. Tonen är tecknad slapstick: inga vapen, inget blod, klumpiga vakter. All text i spelet är på engelska. Arbetsnamnet är **Rob the City!**

### Kroken

**Allt du stjäl syns som en vinglande trave på din rygg.** Högre trave ger mer pengar, men gör dig långsammare och lättare att upptäcka. En enda bild förklarar hela spelet.

### Loopen

1. **Kupp (cirka 4 min):** smyg in, stapla byten, lasta bilen och stick innan polisen kommer.
2. **Köp:** pengarna går till ställen som ger inkomst, även när du är borta.
3. **Väx:** kvarteret byggs ut framför ögonen på dig.
4. **Lås upp:** rykte öppnar nya ställen, prylar och områdets boss.
5. **Ta över:** slå bossen och gå vidare till nästa område.

Det finns två resurser. **Cash köper saker. Rep låser upp saker.**

### Regler som aldrig får brytas

- Det som ligger i bilen eller är köpt i staden kan ingen vakt ta. Bara polisen kan ta en del av bilens last, och bara om du stannar för länge.
- En spelare som bara tittar in då och då ska alltid komma vidare.
- Aktivt spel ska ge ungefär fem gånger så snabba framsteg som att vara borta.
- Allt går att förstå och spela utan ljud.
- En kupp startar inom 10 sekunder från att man trycker på knappen.
- Andra spelare kan aldrig ta eller förstöra något du äger.

## 2. Kuppen

Kuppen är spelets hjärta och byggs först. Spänningen kommer ur en enda fråga som ställs om och om igen: **ska jag ta en sak till?**

### Så går en kupp till

1. Skåpbilen bromsar in utanför pantbanken. Du har kontroll direkt.
2. Välj väg in: ytterdörren, bakdörren eller kontorsfönstret.
3. Plocka byten. De landar synligt på ryggen.
4. Spring till bilen och lasta av. Nu är det säkrat.
5. Gå in igen efter något bättre, eller tryck **DRIVE!** och åk.
6. När larmet når 5 kommer polisen inom 30 sekunder.

Flera korta turer är säkra men tar tid. En stor tur är snabb men riskabel. Båda ska fungera.

### Traven

- Varje byte väger 1–6 platser. Du bär 8 från början.
- Farten är 16 studs/s minus 0,5 för varje plats du bär.
- Vakter ser dig på 4 % längre håll för varje plats du bär.
- Traven lutar i svängar och studsar när du springer. Den rasar aldrig av sig själv.
- Föremålen ligger i den ordning du tog dem. Det översta är det du kan kasta.

### Knapparna

| Knapp | Vad den gör |
| --- | --- |
| **Handling** (stor, byter text) | GRAB, PICK LOCK, HIDE, LOAD VAN, DRIVE! |
| **THROW** (syns när du bär något) | Kastar det översta bytet 14 studs framåt |
| **Pryl** (mindre) | Använder kuppens pryl en gång |

Gå styrs med joysticken. Hopp krävs aldrig.

**THROW är spelets smartaste knapp.** Vakter räddar alltid grejen före de jagar dig. Kasta en brödrost så stannar vakten i 2,5 sekunder för att ta hand om den. Du köper din frihet med ditt byte och väljer själv vad den är värd.

### Vakterna

| Läge | Vad som händer | Går över till |
| --- | --- | --- |
| Patrull | Går sin runda i 8 studs/s. Synfältet ritas på golvet | Misstänksam när du syns, Undersöker vid ljud |
| Misstänksam | Ett "?" fylls på 0,9 s, eller 0,35 s om du är närmare än 8 studs | Jakt när det är fullt, Patrull om du försvinner |
| Undersöker | Går till ljudet eller det kastade föremålet och står där i 4 s | Patrull, eller Misstänksam om du syns |
| Jakt | "!" och 14,5 studs/s. Larmet ökar med 1 | Letar efter 4 s utan att se dig |
| Letar | Tittar runt i 5 s och kollar närmaste gömställe med 25 % chans | Patrull |

Synfältet är 22 studs långt och 70 grader brett. Väggar blockerar sikten. Utan last springer du ifrån en vakt. Från 4 platser och uppåt hinner vakten ikapp.

- **Gary** går shop–hallway–shop hela kuppen.
- **Sleepy Steve** sover vid skrivbordet och ser inget. Han vaknar av ljud i sitt rum, letar i 10 s och somnar om.
- **Big Ron** sitter i storage med ryggen mot rummet tills larmet når 2. Sedan går han storage–hallway.
- **Ljud** är en miss i ett lås (24 studs) eller ett kastat föremål (18 studs). Att gå och springa hörs aldrig.

**Åker du fast** slängs du ut genom ytterdörren i en stor båge. Traven sprids på golvet där du stod, larmet ökar med 1 och kuppen fortsätter. Du kan hämta sakerna igen. Efteråt ser vakterna dig inte på 3 sekunder.

### Larmet

Larmet går från 0 till 5 och visas som en siren högst upp. Det ökar med 1 var 40:e sekund, varje gång en vakt börjar jaga dig och varje gång du åker fast.

| Larm | Nytt i banken | Bonus på det du lastar |
| --- | --- | --- |
| 0–1 | Lugnt | 0 % |
| 2 | Big Ron börjar patrullera lagret | 0 % |
| 3 | Blinkande lampor, kameran sveper snabbare | 20 % |
| 4 | Vakterna går 10 % snabbare | 40 % |
| 5 | Polisen är här om 30 s, stor nedräkning | 60 % |

Bonusen gör att de farligaste sekunderna också är de mest lönsamma. Har du inte åkt när nedräkningen är slut tar polisen **hälften av bilens last** och allt på ryggen.

### Lås

En markör glider fram och tillbaka. Tryck när den är i det gröna fältet. Ytterdörren kräver 2 träffar, bakdörren 4 och valvet 5. Fältet krymper lite för varje träff.

En miss låter, och vakter inom 24 studs undersöker dörren. Valvet öppnas direkt med nyckelkortet på Sleepy Steves skrivbord.

### Pantbanken

```
Utsnitt ovanifrån (x åt höger, z uppåt, gatan längst ned)
+----------------------+--------------+ z=56
| STORAGE  (Big Ron)   | VAULT        |
B bakdörr              | gris, dröm   |
+---------D------------+------D-------+ z=32
| HALLWAY                     kamera  |
+---------D------------+------D-------+ z=24
| SHOP  (Gary)         | OFFICE (Steve)|
|                      | nyckelkort   F fönster
+---------D------------+--------------+ z=0
        BILEN  (D = dörr)
```

Banken är 72 × 56 studs. Origo är hörnet nere till vänster i ritningen, x går åt höger och z inåt.

| Rum | x | z | Byten som placeras ut |
| --- | --- | --- | --- |
| Shop | 0–44 | 0–24 | 10 små, 4 mellan |
| Office | 44–72 | 0–24 | 3 små, 1 stor |
| Hallway | 0–72 | 24–32 | Inga, men 2 gömställen |
| Storage | 0–44 | 32–56 | 5 mellan, 4 stora |
| Vault | 44–72 | 32–56 | 1 guldgris, 3 stora, drömbytet |

- Dörrar i x = 22: gatan–shop, shop–hallway och hallway–storage.
- Dörrar i x = 58: office–hallway och hallway–vault.
- Bakdörren sitter i x = 0, z = 44. Fönstret sitter i x = 72, z = 8.
- Gömställen: 2 i hallway, 1 i shop, 1 i office och 1 i storage.
- Bilen står i x = 22, z = −10.

Kameran höjer larmet med 1 om du står i dess ljuskägla i 1 sekund, högst en gång var 15:e sekund.

### Samma bank blir aldrig likadan

Bytena slumpas bland fler platser än som används. Dessutom väljs en av fem kvällar med lika stor chans:

| Kväll | Effekt |
| --- | --- |
| Normal Night | Inget särskilt |
| Blackout | Mörkt. Vakternas synfält är 30 % kortare |
| Pizza Night | Gary och Ron äter pizza i shop de första 60 sekunderna |
| Fresh Floor Wax | Du och vakterna glider i hallway |
| Auction Day | Två extra stora byten i storage, men Ron är vaken från start |

**Drömbytet** är ett unikt, lysande föremål på 3 platser i varje kupp. I 20 % av kupperna ligger det i shop eller storage i stället för valvet. Det första av varje sort hamnar i ditt troférum: Golden Toilet, Haunted Gnome, World's Biggest Donut, Suspicious Duck, Royal Rubber Chicken, Moon Cheese, Disco Skull, Invisible Painting, Grandma's Secret Recipe, Angry Cactus, Diamond Plunger och The Last Sock.

### Prylar

Du väljer en inför varje kupp. De är gratis att använda när de är upplåsta.

| Pryl | Rep som krävs | Effekt |
| --- | --- | --- |
| Smoke Bomb | 0 | Vakter inom 12 studs ser inget i 4 s |
| Fake Mustache | 20 | Vakter tror att du är kollega i 20 s, så länge du bär högst 2 platser |
| Skateboard | 60 | Full fart i 5 s oavsett last |

## 3. Staden, gänget och tiden du är borta

Varje spelare har ett eget kvarter runt ett gemensamt torg. Det börjar som en ruffig bakgata och växer tills hela servern ser hur långt du har kommit. En server har 8 spelare.

### Ditt kvarter

- **Gömstället:** en källarlokal med en karta för att starta kupper, ett troférum och platser för gänget.
- **Skåpbilen:** står utanför. Gå in i den eller tryck HEIST för att starta en kupp.
- **Tre ställen:** Hot Dog Stand, Laundry och Arcade. Innan du köper dem syns en förfallen byggnad med en prislapp.

Ställena har nivå 1–10. Utseendet byts på nivå 1, 4, 7 och 10: större byggnad, fler skyltar, fler kunder. Pengar syns som sedlar som flyger från stället till din räknare. Man behöver aldrig springa och hämta dem.

### Gänget

Prototypen har två medlemmar. Var och en har en uppgift åt gången.

| Medlem | Kommer när | På en kupp med dig |
| --- | --- | --- |
| **Bosse**, stor och snäll | Direkt efter första kuppen | Du bär 2 platser till |
| **Mimmi**, liten och snabb | 40 Rep | Du ser vakterna genom väggarna |

| Uppgift | Effekt |
| --- | --- |
| Sköta ett ställe | Stället ger 50 % mer, även offline |
| Eget jobb, 30 min / 2 h / 8 h | Ger 15 / 50 / 180 minuters total inkomst och 10 % chans på ett nytt drömbyte |
| Följa med på kupp | Bonusen i tabellen ovan. Gör inget annat under tiden |

Ett jobb misslyckas aldrig. Däremot kan det gå knasigt, och det berättar rapporten: *"Bosse stole the wrong painting. It was worth double."* Skriv minst 30 rapporter så att de inte upprepas.

### Medan du är borta

Ställena tjänar full inkomst i upp till 10 timmar. Rep ökar med 1 var 15:e minut, både online och offline, med samma tak. Jobb fortsätter tills de är klara.

När du kommer tillbaka visas ett enda kort: vad du tjänade, vad gänget gjorde och vad du har råd med nu. En knapp hämtar allt.

Roblox kopplar ner en inaktiv spelare efter cirka 20 minuter. Spara därför alltid klockslaget vid utloggning och räkna ut inkomsten vid nästa inloggning. Online och offline ska använda samma funktion.

### Efterlyst

Varje kupp ger en stjärna, högst 5. En stjärna försvinner var 20:e minut, även offline. De tre första kupperna ger inga stjärnor.

- **1–3 stjärnor:** inget händer, de bara syns.
- **4 stjärnor:** Big Ron är vaken från start.
- **5 stjärnor:** larmet börjar på 1.

Belöningen sänks aldrig. Stjärnorna säger "låt gänget jobba en stund" utan att tvinga dig att sluta.

### Bossen: Frank the Hot Dog Baron

Kupp mot Frank öppnas vid 150 Rep när alla tre ställen har nått nivå 5. Frank har lånat bankens valv till sin Golden Hot Dog, som väger 6 platser.

- Samma bank, men Ron är vaken, larmet börjar på 1 och Frank själv jagar dig när du har lyft korven.
- Frank stannar för kastade korvar, som ligger utspridda i shop.
- Får du korven till bilen och åker är kvarteret ditt. Franks skylt rasar, din flagga hissas och all inkomst ökar med 25 % för alltid.
- Den som inte vill spela kuppen kan skicka hela gänget på ett 24-timmarsjobb som alltid lyckas.

Därefter zoomar kameran ut till hamnen: **HARBOR – COMING SOON**.

## 4. Balans

En kupp är alltid värd ungefär 20 minuters inkomst. Därför känns kupper lika viktiga i början som i slutet, och det räcker att ändra ett tal för att justera hela spelets tempo.

**Kuppvärdet K = det största av $150 och 20 × din inkomst per minut.** K låses när kuppen startar.

### Byten

| Storlek | Platser | Värde av K | Exempel |
| --- | --- | --- | --- |
| Små | 1 | 4 % | Klocka, brödrost, ring |
| Mellan | 2 | 9 % | Gitarr, TV, lampa |
| Stora | 3 | 15 % | Staty, golfset |
| Stora | 4 | 22 % | Jukebox, kassaskåp |
| Drömbyte | 3 | 35 % | Golden Toilet |
| Guldgris | 5 | 40 % | Bara i valvet |

En nybörjare som gör två turer får ungefär 80 % av K. En skicklig spelare som också tömmer valvet får ungefär 160 %. Taket är 200 % per kupp, bonus inräknad. Första kuppen ger alltid minst $120, så att alla har råd med korvkiosken.

Varje kupp ger 10 Rep. Att aldrig bli jagad ger 5 extra.

### Ställen

Inkomsten är beloppet per nivå gånger nivån. Priset ökar med 55 % för varje nivå.

| Ställe | Pris nivå 1 | Inkomst per nivå och minut | Rep som krävs | Summa till nivå 5 |
| --- | --- | --- | --- | --- |
| Hot Dog Stand | $100 | $6 | 0 | $1 445 |
| Laundry | $900 | $22 | 30 | $13 004 |
| Arcade | $6 000 | $80 | 90 | $86 690 |

### Egna uppgraderingar

| Steg | Pris | Backpack | Sneakers |
| --- | --- | --- | --- |
| 1 | $250 | 10 platser | Farten minskar 0,45 per plats |
| 2 | $1 500 | 12 platser | Farten minskar 0,40 per plats |
| 3 | $8 000 | 14 platser | Farten minskar 0,35 per plats |

### Hur lång tid prototypen tar

En enkel simulering av värdena ovan ger de här tiderna. Den räknar med 100 % av K per kupp, 5 minuter per kupp inklusive pauser och att gänget höjer inkomsten med 25 %.

| Spelare | Laundry | Arcade | Bossen öppen | Allt på nivå 10 |
| --- | --- | --- | --- | --- |
| Bara aktiv, speltid | 0,6 h | 1,2 h | 2,6 h | 5,9 h |
| En kupp vid sex besök per dag | 2 h | 10 h | 24 h | 31 h |
| Bara första kuppen, sedan idle | 7 h | 24 h | 37 h | 37 h |

De två sista raderna är klocktid sedan start. Simuleringen gäller bara prototypens kvarter. Det färdiga spelet ska ta 2–3 månader, se avsnitt 9.

Lägg alla tal i `src/shared/Config`. Skriv om `tools/simulate.luau` så att den skriver ut samma tabell och stoppar bygget om bossen öppnas snabbare än 2 h för en aktiv spelare eller långsammare än 48 h för en idle-spelare.

## 5. Första tio minuterna

Spelaren står i banken redan efter 10 sekunder. Ingen rundtur och inga textrutor att klicka bort, bara en kort rad åt gången.

| Tid | Vad som händer | Vad spelaren lär sig |
| --- | --- | --- |
| 0:00 | Bilen bromsar in. Dörren står på glänt. "Grab something shiny!" | Gå och GRAB |
| 0:20 | Traven växer. Gary vaggar förbi med synligt synfält | Vakter går att se och undvika |
| 0:50 | "Load the van!" Pengarna räknas upp stort | Bara det i bilen är säkert |
| 1:10 | En Golden Toilet lyser längre in. "One more?" | Frestelsen att gå in igen |
| 2:00 | Gary hinner troligen se dig. "THROW something!" | Vakten räddar grejen först |
| 3:00 | DRIVE! Bilen kör hem och bytena studsar ut på gatan | Kuppen gav pengar |
| 3:30 | Köp Hot Dog Stand. Den byggs upp på en sekund | Pengar ger inkomst |
| 4:00 | Bosse kommer in: "I can cook. Sort of." Sätt honom i kiosken | Gänget jobbar åt dig |
| 4:30 | Kameran lyfter och visar hela staden, med en siffra: 0 % yours | Det långa målet |
| 5–10 | Andra kuppen med lås, larm och polis | Hela spelet |

I första kuppen finns bara Gary, larmet stannar på 2 och polisen kommer aldrig. Golden Toilet ligger alltid i storage, så att alla får sin första trofé.

### Alltid ett nästa steg

En liten rad under pengarna visar det närmaste målet: "Laundry: $340 to go" eller "12 Rep to Mimmi". Trycker man på raden visas var det är.

## 6. Mobil, skärmar och känsla

Spelet görs för en iPhone i liggande läge med två tummar. Allt ska fungera med ljudet av.

### Skärmar

| Skärm | Innehåll |
| --- | --- |
| Staden | Cash och Rep uppe till vänster, nästa mål, HEIST-knapp nere till höger, knappar för Crew och Trophies |
| Före kuppen | Kvällens namn, stjärnor, val av en pryl och en medhjälpare, GO! |
| Under kuppen | Siren 0–5 högst upp, bilens värde, travens platser, knapparna i avsnitt 2 |
| Efter kuppen | Bytena räknas upp ett och ett, bonus, eventuell ny trofé, AGAIN och HOME |
| Välkommen tillbaka | Kortet i avsnitt 3 |

AGAIN ska starta en ny kupp med samma val på ett tryck.

### Känslan

Detta räknas som funktioner, inte som putsning:

- **Ta ett byte:** det hoppar upp i en båge och landar på traven, som trycks ihop och studsar.
- **Lasta bilen:** föremålen flyger in ett och ett i stigande takt medan värdet tickar upp. Bilen sjunker på fjädringen.
- **Nästan upptäckt:** synfältet går från gult till orange och ett "?" fylls över vakten.
- **Upptäckt:** 0,15 sekunders frysning, "!" och skärmkanten blinkar åt det håll vakten kommer.
- **Fast:** du flyger ut genom dörren i slow motion och landar i en soptunna.
- **Polisen:** rödblått ljus sveper genom fönstren och nedräkningen fyller skärmens överkant.
- **Precis i tid:** åker du med under 5 sekunder kvar visas "CLOSE CALL!" i slow motion och du får 10 % extra.

### Utan ljud

- Fotsteg från vakter utanför skärmen visas som små ringar i kanten.
- Ljud du själv gör ritas som en cirkel på golvet, så att du ser vem som hör.
- Korta vibrationer vid upptäckt, träff i lås och polis, på enheter som stöder det.
- Ljud finns och får vara bra, men bär aldrig information på egen hand.

### Prestanda

Sikta på minst 50 fps på en iPhone 11, samma krav som i dagens repo. En bank får ha högst 900 delar och ett kvarter högst 250.

## 7. Teknik och befintlig kod

*(Skrivet för repot `ds2877/rtr` och Dig Out!. Vi bygger i `ds2877/cm` och ersätter Carrot Market; tabellen nedan gäller i tillämpliga delar. Se STATUS.md.)*

### Innan något tas bort

Skapa en arkivtagg på senaste `main` och kontrollera att den finns på GitHub. Först därefter får kod raderas.

En push till `main` publicerar direkt till det riktiga spelet. Arbeta i en egen gren och slå ihop den med `main` först när M1 är godkänd i alla automatiska kontroller.

### Vad som används och vad som tas bort

| Del i repot | Beslut |
| --- | --- |
| `.github/workflows`, `tools/install-tools.sh`, `rokit.toml`, StyLua, Selene | Behåll |
| `Packages/ProfileStore`, `Remotes`, `Util/RateLimit`, `Format` | Behåll, rensa listan i `Remotes` |
| `Services/Data` | Behåll strukturen, skriv ny datamall |
| Klientens `Util/UI`, `Panel`, `Sound` | Behåll |
| `Services/Admin` och ADMIN-panelen | Behåll idén, byt kommandon |
| `Services/Product`, `Config/Products` | Pausa. Ingen försäljning i prototypen |
| All morots-, farm- och världskod | Ta bort |
| `tools/simulate`, `tests/` för borttagen kod | Skriv om eller ta bort |

Kör inte `ops.yml` under prototypen. Skriptet ändrar spelets namn, beskrivning och produkter på Roblox.

### Nya moduler

| Modul | Ansvar |
| --- | --- |
| `Shared/Config/Bank`, `Loot`, `Guards`, `City`, `Crew`, `Heist` | All data och alla tal |
| `Shared/HeistRules` | Värde, vikt, larm, bonus och tak. Ren matematik med tester |
| `Shared/GuardBrain` | Vakternas lägen och siktlinjer. Ren logik med tester |
| `Shared/Idle` | Inkomst, Rep, jobb och stjärnor mellan två klockslag. Ren matematik med tester |
| `Services/Heist` | Startar, kör och avslutar kupper |
| `Services/City` | Kvarter, köp och nivåer |
| `Services/Gang` | Medlemmar, uppgifter och rapporter |
| `Controllers/BankRender` | Bygger banken lokalt från `Config/Bank` |
| `Controllers/HeistController` | Knappar, lås, kast och kuppens HUD |
| `Controllers/LootStack` | Traven på ryggen, även på andra spelare |
| `Controllers/CityRender`, `CityHUD` | Byggnader, pengar, mål och kort |

### Viktiga beslut

- **Servern bestämmer allt som ger pengar.** Klienten skickar bara avsikter: ta föremål 14, kasta, lasta, åk.
- **Banken ritas lokalt.** Servern har bara väggar, dörrar och byten som data. Det håller mobilen snabb och låter åtta kupper pågå samtidigt.
- **Varje kupp har en egen plats i världen,** 400 studs från nästa. Spelaren hålls stilla tills banken är byggd på klienten.
- **Vakterna räknas på servern** 10 gånger per sekund och skickas bara till dem som är med. Klienten jämnar ut rörelsen.
- **Upptäckt ska kännas rättvis.** Servern väntar 0,2 s extra innan jakt startar, för att täcka mobilens fördröjning.
- **Kontroller av fusk:** avstånd till föremål, rimlig fart, väggar mellan spelare och föremål, vikt och hastighetsgräns på varje anrop.
- **Tappad anslutning under en kupp:** bilens last betalas ut, det på ryggen försvinner.
- **Utbetalning sker en gång** per kupp-id och sparas direkt.

### Sparad data

Ny ProfileStore med namnet `RobCity_v1`. Återanvänd aldrig den gamla.

```
Version, Cash, Rep, Stars, StarsAt, LastSettled,
Businesses { HotDog, Laundry, Arcade },
Crew { Bosse, Mimmi } -> { Owned, Task, Target, StartedAt, EndsAt },
Gear { Backpack, Sneakers },
Trophies { [id] = true },
Heists { Done, Best, LastId },
District { Owned, At },
TutorialStep
```

Offline-tid räknas från `LastSettled` med serverns klocka. Negativ tid räknas som 0.

## 8. Byggordning

M1 är den första spelbara versionen och innehåller bara kuppen. Gå inte vidare från M2 förrän kuppen är rolig i sig själv.

| Steg | Bygg | Klart när |
| --- | --- | --- |
| **M0 Rensa** | Arkivtagg, ny gren, gammal kod bort, nya tester på plats | Spelet startar till en tom gata och alla kontroller är gröna |
| **M1 Spelbar kupp** | Banken i enkla block, Gary, traven, GRAB, THROW, bilen, DRIVE!, larm, polis, resultatkort, AGAIN | Philip kan spela en hel kupp på iPhone och starta en till |
| **M2 Rolig kupp** | Steve, Ron, kameran, lås, gömställen, kvällarna, prylarna, hela känslan i avsnitt 6 | Testet nedan är godkänt |
| **M3 Staden** | Kvarter, tre ställen, nivåer, uppgraderingar, Cash och Rep, sparning | Pengar från en kupp syns som en större byggnad |
| **M4 Borta** | Bosse, Mimmi, jobb, offline-inkomst, välkomstkort, stjärnor | Stäng spelet i en timme och få rätt belopp |
| **M5 Hela bågen** | Första tio minuterna, troférummet, Frank, slutscenen, nästa mål | En ny spelare når Bosse utan hjälp |
| **M6 Vänner** | Kupper för 2–4 spelare, inbjudan, gemensam bil | Två telefoner klarar en kupp ihop och båda får full lön |

Lägg till ADMIN-knappar i varje steg: ge Cash och Rep, sätt larm, välj kväll, visa vakternas tänkande, hoppa fram 1 h och 10 h, öppna Frank och nollställ.

### Är kuppen rolig?

Spela tio kupper i rad efter M2. Gå vidare om minst fyra av fem stämmer:

1. Du tryckte AGAIN minst fem gånger utan att tänka på det.
2. Du gick in en gång till fast du visste att det var dumt, i minst tre kupper.
3. Du skrattade eller svor högt minst en gång.
4. Minst två olika vägar in kändes värda att använda.
5. När du åkte fast förstod du varför.

Om testet inte klaras, ändra i den här ordningen: jaktens fart, larmets takt, var bytena ligger och sist nya funktioner.

### Ingår inte i prototypen

Fler områden, Robux-köp, handel, strid mellan spelare, topplistor, säsonger, bilkörning och egna 3D-modeller. Allt byggs av delar i kod.

## 9. Det kompletta spelet

Varje nytt område ger en ny bank, en ny regel och en ny boss. Samma knappar används hela vägen. Målet är 2–3 månader för den som spelar lite varje dag.

| Område | Stor kupp | Ny regel | Boss | Ungefärlig tid |
| --- | --- | --- | --- | --- |
| Slums | Pantbanken | Traven och THROW | Frank the Hot Dog Baron | 1–2 dagar |
| Harbor | Lastfartyget | Kranen lyfter byten som är för tunga att bära | Captain Crumb | 1 vecka |
| Downtown | Museet | Förklädnader och laser | Madame Monocle | 2 veckor |
| Finance | Storbanken | Hacka dörrar och kameror medan andra bär | The Accountant | 3 veckor |
| The Hill | Borgmästarens palats | Alla regler, hela gänget med | The Mayor | 4 veckor |

- **Staden minns dig:** lastbilarna från hamnen rullar på dina gator och museets tavlor hänger i ditt gömställe.
- **Gänget växer** till tio medlemmar med egna roller och historier.
- **Dagens kupp:** samma slumpade bank för alla i 24 timmar, med topplista mot vänner.
- **Golden Heist:** dyker upp slumpvis, har dubbla drömbyten och en tydlig nedräkning.
- **Efter slutet:** flytta till en ny stad med permanenta bonusar och behåll alla troféer.

### Intäkter senare

Sälj sådant som syns: bilar, masker, traveffekter och byggnadsstilar. Möjliga bekvämligheter är längre offline-tid och en extra plats för jobb. Sälj aldrig Rep, bossar eller slumpade lådor, och visa alltid exakt innehåll och pris.
