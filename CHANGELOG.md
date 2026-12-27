# ArmoryForever – Änderungen

## 1.1.1 (25.12.2026)
- Neues Aussehen: dunkles, leicht durchsichtiges Fenster mit schmalen goldenen Kanten. Das Hintergrundbild und der Nebel sind weg, das Addon ist dadurch rund 2 MB kleiner.
- „Absolute BiS“ und „Pre-Raid-BiS“ stehen wieder als Text direkt am Teil, in allen Listen im Reiter „Ausrüstung“: Stufe, Pre-Raid, Raid, „Alle Plätze“ und „Beste Dungeons“. Der Text ersetzt dort die Platznummer, die Punkte bleiben. Alle anderen Teile zeigen weiter #1, #2 usw.
- Neue Liste „Absolute BiS“ neben „Raid“: zeigt für jede Skillung alle absoluten BiS-Teile aller Plätze auf einmal und nur diese, egal ob aus Schlachtzug, Dungeon, Beruf, Ruf, Quest oder PvP. Befehl: /armory absolut.
- Die Liste „Pre-Raid“ zeigt keine absoluten BiS-Teile mehr.
- Absolute BiS neu und vollständig: Alle 27 Skillungen haben an jedem Platz ein Teil und stehen auf dem Stand der BiS-Listen für WoW Forever auf Wowhead vom 27.12.2026 (Druide Wilder Kampf: Icy Veins). 49 Teile kamen dazu, 112 veraltete Empfehlungen in 17 Skillungen wurden ersetzt. Zwei Heiler-Stäbe zählen jetzt als Zweihandwaffe.
- Lange Fundorte laufen nicht mehr in die Kennzeichnung rechts. Der ganze Fundort steht wie bisher im Tooltip.
- Behoben: Lua-Fehler und fehlender Hilfetext, wenn man über die Knöpfe der Listen-Leiste fährt (Stufe, „Meine“, 20 bis 50, Pre-Raid, Raid).
- Behoben: Im Reiter „Sets“ gelten „Absolute BiS“, „Pre-Raid-BiS“ und die Platznummer jetzt nur für die gewählte Skillung. Vorher zeigten manche Sets die Kennzeichnung einer anderen Skillung. Sets mit BiS-Teilen deiner Skillung stehen oben.
- Mehr und genauere Fundorte, nur mit Quellen für WoW Forever: Bei den Tier-1-Sets steht jetzt an jedem Teil der Boss mit der Marke. Erstklassige PvP-Teile nennen den Händler statt nur „PvP“. Fünf Raid-Teile und der Umhang „Unbeugsamer Schleier des Reiters“ haben jetzt einen Fundort.
- Reiter „Sets“: 72 Teile aus den T0.5-Sets entfernt, die es in WoW Forever nach heutigem Stand nicht gibt. Alle neun Sets bleiben sichtbar.
- Behoben: Rund 670 hergestellte Teile (z. B. der Löwenherzhelm) standen als Dungeon-Drop, Händler- oder PvP-Teil da. Gemeint war der Fundort des Rezepts. Jetzt steht dort der Beruf.
- Bei allen hergestellten Teilen steht der Fundort des Rezepts direkt in der Zeile, z. B. „Schmiedekunst · Rezept: Drop in Düsterbruch“, und mit Beruf und Skill im Tooltip. Die Suche findet Teile auch über den Fundort des Rezepts.
- Ist der Fundort eines Teils nicht bekannt, steht dort jetzt „Fundort noch unbekannt“ statt „Unbekannt source“ oder „Set-Teil“.

## 1.1.0 (21.12.2026)
- Neues Aussehen: die Werkstatt der Addon Schmiede als Hintergrund mit einem leichten Nebel davor, statt dunklem Fenster.
- Reiter „Ausrüstung“ neu aufgebaut: Oben wählst du die Liste – Stufe mit < und > (Start: deine Stufe), „Meine“, 20, 30, 40, 50, Pre-Raid und Raid. Klick auf einen Platz zeigt rechts die besten 8 Teile dieser Liste für deine Skillung, mit Prozent besser oder schwächer als dein angelegtes Teil.
- Klick auf ein Teil öffnet seine eigene Seite: wie du es bekommst (Art, Fundort, Ort, Stufe, Rezept), wie gut es ist, Knopf „Kartennadel setzen“ und „Anprobieren“. Oben geht es mit „Zurück“ wieder zur Liste.
- Ringe an den Plätzen: grün = du trägst schon das Beste der Liste, gold = es gibt ein Upgrade. Unter dem Modell steht, welche Liste gerade gilt.
- „Alle Plätze“ zeigt das beste Teil für jeden Platz in der gewählten Liste (bei Ringen und Schmuck die besten zwei).
- Punkte: Jedes Teil hat jetzt eine Punktzahl aus den Werten deiner Skillung. Alle Listen, auch Pre-Raid und Raid, sind nach Punkten sortiert, die höchste zuerst. Absolute BiS behält ihren Stern.
- Beste Dungeons: Der neue Knopf unter dem Charakter zeigt, welche Dungeons dir in der gewählten Liste die meisten Upgrades bringen, mit allen besseren Teilen und Prozent. Bei der Liste Raid sind es die besten Schlachtzüge. Befehl: /armory dungeons.
- Treffer- und Krit-Wertung von Teilen ohne Daten wird jetzt richtig in Prozent umgerechnet (vorher waren die Punkte bei manchen Pre-Raid- und Raid-Teilen viel zu hoch).
- Charakter-Feld mit drei Reitern: „Ausrüstung“ (Modell und Plätze), „Verzaub.“ (beste Verzauberung je Platz mit Punkten und ob dein Teil schon verzaubert ist, Fundort beim Zeigen) und „Werte“ (deine aktuellen Werte und angelegt gegen dein Bestes aus der gewählten Liste, mit Änderung und Punkten). Über dem Modell stehen Name, Stufe und Fraktion.
- Nebel grauer, Grün gedämpft (auch bei grünen Gegenständen). Das Fenster ist etwa 18 % größer.
- Verzauberungen: Zu jedem Platz stehen die 3 besten Verzauberungen und Rüstungsverstärkungen für deine Skillung, mit Punkten, Beruf, Skill und Fundort. „Alle Plätze“ zeigt die beste Verzauberung für jeden Platz. Es stehen nur Verzauberungen da, die es in Forever gibt.
- Pre-Raid und Raid-BiS sind jetzt Listen im Reiter „Ausrüstung“ statt eigener Reiter. Befehle: /armory preraid, /armory raid. Raid-BiS zeigt nur die beste Rüstungsart der Klasse und keine Teile gegen bestimmte Gegnerarten.
- Nur noch Gegenstände, die es in WoW Forever wirklich gibt: Alles, was der Forever-Client nicht kennt, ist aus Listen, Sets, Rezepten und Kartenpunkten entfernt.
- Wunschliste: Rechtsklick auf ein Teil im Fenster setzt einen Stern. Die Liste steht klein am Bildschirm (verschiebbar, einklappbar). Klick öffnet den Platz im Fenster, Rechtsklick entfernt. Sobald du das Teil bekommst, kommt die Meldung „Hab ich!“ und es fliegt von der Liste. Befehl: /armory wunsch.
- Inspizieren: /armory inspizieren oder der Knopf „Armory“ im Betrachten-Fenster vergleicht die Ausrüstung eines anderen Spielers mit seiner BiS-Liste. Die Skillung wird aus seinen Talenten gelesen oder aus seiner Ausrüstung geschätzt. Bei jedem Teil steht, was er trägt und ob es besser oder schwächer ist. „Zurück zu mir“ zeigt wieder dich.
- Twinks: Das Addon merkt sich deine Charaktere auf dem Realm (Klasse und Skillung). Im Tooltip steht, wenn ein Teil BiS für einen deiner Twinks ist. Solche Teile werden nicht mehr als „Weg damit“ markiert, sondern als „Nicht wegwerfen: Name braucht das“. Befehl: /armory twinks, ausblenden mit /armory twink <Name>.
- Sets: neuer Reiter „Sets“ mit allen passenden Item-Sets des Spiels für die gewählte Klasse (z. B. Kampfplatte der Gerechtigkeit), mit allen Teilen, allen Set-Boni (auch Effekt-Boni wie verkürzte Abklingzeiten, in der Sprache deines Spiels) und Fortschritt. Es stehen nur Sets da, die deine Klasse sinnvoll tragen kann (z. B. beim Paladin und Krieger nur Platte, ab Stufe 40). Sets deiner Klasse und von den BiS-Listen stehen oben. Befehl: /armory sets.
- Suche: Suchfeld oben rechts in der Liste. Findet Teile nach Name, Boss, Instanz oder Ort in allen Plätzen der gezeigten Skillung. Befehl: /armory suche <Text>.
- Kartennadel: Alt-Klick auf ein Teil im Fenster setzt eine Nadel zum Fundort (Instanz-Eingang oder Rezept-Händler). Mit TomTom wird dessen Pfeil benutzt. Kennt das Addon nur das Gebiet, öffnet es die Karte dort.
- Rezepte: neuer Reiter „Rezepte“ mit allen 2.215 Rezepten aller 9 Berufe: Schmiedekunst, Lederverarbeitung, Schneiderei, Ingenieurskunst, Verzauberkunst (auch alle Verzauberungen), Alchemie, Kochkunst, Erste Hilfe und Bergbau. Pro Rezept: Skill zum Lernen, die Skill-Stufen für gelb, grün und grau, Materialien, Rezept und wo man es lernt (Lehrer mit Kosten, Rezept-Händler, Drop oder Quest). Suche über alle Berufe, Alt-Klick setzt eine Kartennadel. Rezepte, die es in Forever derzeit nirgends gibt, stehen grau am Ende. Befehl: /armory rezepte.
- Rezepte zeigen jetzt die Namen der Händler, die sie verkaufen, und der Gegner, die sie droppen (mit Gebiet und Drop-Chance). Klick auf einen Namen setzt eine Kartennadel genau dorthin, bei Gegnern in Instanzen zum Eingang. Deine Fraktion steht zuerst. Die Karte öffnet sich direkt an der Stelle.
- Rezept-Fundorte selbst lernen: Öffnest du einen Händler oder lootest ein Rezept, merkt sich Armory den Ort (für alle deine Charaktere) und zeigt ihn grün im Rezepte-Reiter.
- Kartennadel für über 9.000 Gegenstände (Eingang, Händler, Queststart, Rare, Farmgebiet).
- Beim Leveln zeigt der Tooltip die Wertung des Teils gegen dein angelegtes Teil (abschaltbar).
- Neue Einstellungen: Wunschliste am Bildschirm, Twinks im Tooltip, Leveln-Wertung im Tooltip.

## 1.0.1 (21.12.2026)
- Herstellbare Teile: Der Tooltip zeigt Beruf, nötigen Skill, das Rezept und wo man es bekommt (Händler mit Gebiet und Ruf, Boss, Instanz oder Quest).
- Deutsche Version: Bossnamen, Gebiete, Instanzen, Ruf-Fraktionen und Quests mit den offiziellen deutschen Namen des Spiels.
- Zaubermachtschutzbrille Xtrem Plus aus den Listen entfernt.
- Doppelte Instanznamen in der Listenzeile behoben.

## 1.0.0 (19.12.2026)
- Erste Version (Arbeitsnamen waren „BiS-Helfer“ und „Armory“). Befehl /armory, /bis geht auch.
- Charakter-Ansicht mit 3D-Modell und 17 klickbaren Plätzen (wie das Charakterfenster).
- Klick auf einen Platz: alle Teile für diesen Platz aus Dungeons, Schlachtzügen, Quests, Berufen und Ruf – sortiert von Blau (Pre-Raid-BiS) über Lila bis zur absoluten BiS. Filter „Nur Dungeons & Raids“.
- Pro Teil: Fundort (Dungeon/Raid und Boss), Gegenstandsstufe, ob du es schon trägst oder in Tasche/Bank hast. Strg+Klick probiert es am Modell an, Shift+Klick verlinkt es.
- BiS-Listen für alle 9 Klassen und 27 Skillungen (WoW Forever, Patch 1.60.1, Raids Hyjalgipfel, Tiefengrabhügel, Onyxia).
- Tooltip-Urteil für deine Klasse und Skillung: Behalten / Upgrade / Später / Weg damit – mit Grund. Verglichen wird über den Platz auf der BiS-Liste (#2 statt #5), die Gegenstandsstufe nur bei Teilen, die nicht auf der Liste stehen.
- Im Fenster steht bei jedem Teil „besser als dein Teil“ oder „schwächer als dein Teil“ – nach BiS-Liste, nicht nach Gegenstandsstufe.
- Quest-Gegenstände: Tooltip zeigt die Quest mit Fortschritt, z. B. Behalten: für Quest "Name" (3/8); Gegenstände, die eine Quest starten, zeigen den Questnamen. Gilt auch für Stoff, Leder usw., wenn eine Quest im Log sie verlangt.
- Markierungen in den Taschen: Stern = BiS, Pfeil = Upgrade, ! = Quest, Haken = behalten, Uhr = später, Münze = weg damit. Taschen-Check mit Verkaufswert.
- Skillung wird automatisch erkannt; feste Wahl im Fenster, in den Einstellungen oder mit /armory skillung <Name> – zurück mit /armory skillung auto.
- Deutsch/Englisch, Einstellungen, Minimap-Knopf, Tastenbelegung, /armory check prüft Gegenstands-IDs, Namen und Plätze.
