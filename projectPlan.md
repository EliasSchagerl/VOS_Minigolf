# visionOS Minigolf – Projektplan

## 1. Projektübersicht

### Ziel
Entwicklung einer kleinen Minigolf-Anwendung für visionOS mit einer erzählerischen Rahmenhandlung: **Der Spieler ist Versuchsperson in einem Forschungslabor.** Er steht in einem großen Glaskasten, rundherum beobachten ihn Überwachungskameras und Forscher in Laborkitteln, die auf jeden Schlag reagieren.

Beim Start erscheint im Glaskasten ein großer Hebel („Experiment starten“). Der Spieler greift den Hebel mit der Hand (bzw. per Maus im Simulator) und zieht ihn nach unten. Sobald der Hebel einen definierten Auslösewinkel erreicht, erscheint eine Minigolf-Bahn mit:

- einem Golfschläger (Putter),
- einem Golfball mit echter Physik (Rollen, Abprallen, Ausrollen),
- einem Golfloch mit Einloch-Erkennung,
- einer grünen Spielfläche mit Banden,
- einem Labor-Monitor mit Schlagzähler.

Der Spieler schlägt den Ball mit dem Putter ins Loch. Liegt der Ball knapp vor dem Loch, kann er als Spezialfunktion den **„Seismischen Putt“** einsetzen: Er schlägt mit dem Schläger kräftig auf den Rasen, der Boden wellt sich und der Ball hüpft ins Loch – sehr zur Begeisterung der Forscher.

Raumerkennung, Hindernisse und eine automatisch generierte Strecke sind weiterhin spätere Ausbaustufen.

### Technischer Rahmen

- **Plattform:** Apple visionOS
- **Deployment Target:** visionOS 26.0 (im bestehenden Xcode-Projekt bereits gesetzt; damit sind alle benötigten RealityKit-APIs verfügbar)
- **Entwicklungsumgebung:** Xcode
- **Programmiersprache:** Swift
- **3D-Darstellung, Physik und Interaktion:** RealityKit (`PhysicsBodyComponent`, `CollisionComponent`, `CollisionEvents`, eigene `System`s)
- **UI und App-Struktur:** SwiftUI (inkl. `RealityView`-Attachments für den Labor-Monitor)
- **Projektbasis:** Das bestehende Projekt `Minigolf_Simulator/Minigolf_Simulator.xcodeproj` wird als Grundstruktur verwendet. Vorhandene Immersive-Space-Router, `RealityView`-Beispiele und `HoverRotateModifier.swift` (`InputTargetComponent` + `DragGesture`) werden wiederverwendet. Inhalte, die für Minigolf nicht benötigt werden, wurden bereits entfernt.
- **Testgeräte:** Ein physisches visionOS-Gerät ist verfügbar. Zusätzlich wird ein expliziter **Maus-/Trackpad-Fallback** für den Simulator eingeplant, damit alle Interaktionen (Hebel, Schlag, Seismischer Putt) ohne Hände entwickelt und geprüft werden können.
- **3D-Assets:** Zunächst ausschließlich RealityKit-Grundformen (Sphere, Box, Cylinder, Capsule, Torus/Ring) – auch für Labor, Kameras und Forscher. USDZ-Modelle sind erst für spätere Ausbaustufen vorgesehen.
- **Modellquellen später:** Reality Composer Pro, Sketchfab und andere Asset-Bibliotheken; Lizenzen vor Import prüfen.

### Grundprinzip
Die Anwendung wird in kleine, voneinander getrennte Komponenten aufgeteilt und in die bestehende App-Struktur eingegliedert. Spiellogik (`GameManager`), Physik-Überwachung (`BallMonitorSystem`), Interaktion (Hebel, Putter, Trickschlag) und Labor-Atmosphäre (Kameras, Forscher) kommunizieren nur über klar definierte Spielereignisse (`GameEvent`). Dadurch können Labor-Reaktionen, Sounds oder spätere Erweiterungen ergänzt werden, ohne die Spiellogik anzufassen.

---

## 2. Umfang der geplanten Version

Die Umsetzung erfolgt in zwei Stufen: **Stufe A (MVP)** liefert Hebel und statisches Setup, **Stufe B** ergänzt Ballphysik, Spielmechanik, Labor-Welt und den Seismischen Putt. Beide Stufen gehören zur geplanten Version.

### Enthalten – Stufe A (MVP)

| Bestandteil | Beschreibung |
|---|---|
| Immersive Szene | Eine immersive Szene am Immersive-Space-Ursprung |
| Start-Hebel | Ein großer Hebel („Experiment starten“) steht seitlich vor dem Spieler auf Griffhöhe |
| Handinteraktion | Der Spieler kann den Hebel greifen und nach unten ziehen; Maus-/Trackpad-Drag als Simulator-Fallback |
| Auslösebedingung | Beim Erreichen eines Winkels von 45° an der X-Achse wird das Setup erzeugt |
| Spielfläche | Eine grüne Fläche als Bahn |
| Golfschläger | Ein aus RealityKit-Grundformen zusammengesetzter Putter |
| Golfball | Eine RealityKit-Sphere |
| Golfloch | Eine dunkle Öffnung mit sichtbarem Ring-Rand |
| Platzierung | Alle Spielelemente erscheinen unter `setupRoot` in einer fest definierten Anordnung |

### Enthalten – Stufe B (Ballphysik, Labor, Fun-Feature)

| Bestandteil | Beschreibung |
|---|---|
| Ballphysik | Ball ist ein dynamischer Physikkörper: rollt, prallt an Banden ab, rollt durch Reibung aus |
| Schlagen | Putter wird per Drag (Hand-Pinch auf dem Gerät, Maus im Simulator) bewegt; beim Kontakt erhält der Ball einen Impuls aus der Schlägerkopf-Geschwindigkeit |
| Banden | Niedrige Begrenzungen an der Bahn, damit der Ball nicht von der Fläche rollt |
| Einloch-Erkennung | Ball nahe Lochmitte und langsam genug → wird eingelocht (Einsink-Animation); zu schnell → rollt darüber („Lip-out“) |
| Schlag- und Versuchsanzahl | Schläge pro Bahn, Par, Anzahl Versuche (Hebelzüge) – angezeigt auf einem Labor-Monitor |
| Aus-Erkennung | Fällt der Ball von der Bahn, wird er an die letzte Ruheposition zurückgesetzt (+1 Strafschlag) |
| Labor-Welt | Glaskasten um die Bahn (2 m freie Fläche ringsum, wandert mit der Bahn), Laborraum dahinter, Überwachungskameras und Forscher aus Grundformen |
| Labor-Reaktionen | Kameras verfolgen den Ball; Forscher reagieren auf Schläge, Treffer, Fehlschläge und Trickschläge |
| Seismischer Putt | Liegt der Ball nahe am Loch, schlägt der Spieler mit dem Schläger auf den Rasen → Rasen wellt sich, Ball hüpft Richtung Loch |

### Nicht Bestandteil der geplanten Version

- Automatische Erkennung von Boden, Wänden oder Möbeln
- Automatische Anpassung der Strecke an den realen Raum
- Modulare oder zufällig generierte Hindernisse
- Mehr als drei Bahnen oder ein Levelsystem *(drei Bahnen, die sich abwechseln, sind enthalten – siehe Phasen 7 und 9b)*
- Bestenliste oder Mehrspielerfunktion
- Animierte USDZ-Figuren für Forscher (zunächst Grundformen mit einfachen Code-Animationen)
- Aufwendige Menüs und Einstellungen

---

## 3. Geplanter Ablauf aus Sicht des Spielers

1. Der Spieler startet die Anwendung.
2. Die immersive Szene öffnet sich: Der Spieler steht in einem Glaskasten mitten in einem Labor. Kameras an der Decke richten sich auf ihn, Forscher stehen mit Klemmbrettern draußen.
3. Neben dem Spieler steht ein großer Hebel mit der Aufschrift „Experiment starten“.
4. Der Spieler greift den Hebel und zieht ihn nach unten.
5. Bei 45° wird die Aktivierung ausgelöst; der Hebel federt zurück. Der Labor-Monitor zeigt „Versuch #1“.
6. Die Bahn mit Banden, Putter, Ball und Loch erscheint vor dem Spieler.
7. Der Spieler greift den Putter und schlägt den Ball. Der Ball rollt, prallt an Banden ab und rollt aus. Der Monitor zählt die Schläge; die Forscher notieren eifrig.
8. Ist der Ball wieder in Ruhe, wird der Spieler „zum Ball gezogen“: Die Bahn gleitet, bis der Ball wieder vor ihm liegt und das Loch geradeaus zeigt; der Putter steht hinter dem Ball. Dann kann der nächste Schlag erfolgen.
9. **Ball liegt nah am Loch (≤ 25 cm):** Ein Hinweis erscheint („Seismischer Putt verfügbar“). Der Spieler schlägt den Schläger kräftig auf den Rasen – der Rasen wellt sich, der Ball hüpft Richtung Loch.
10. Der Ball fällt ins Loch: Einsink-Animation, die Forscher jubeln, der Monitor zeigt das Ergebnis (z. B. „3 Schläge – Par 3“).
11. Zieht der Spieler den Hebel erneut, wird das Setup entfernt und der Zustand auf `ready` zurückgesetzt; der nächste Zug startet „Versuch #2“.

---

## 4. Schritt-für-Schritt-Implementierungsplan

> Phasen 0–5 bilden Stufe A (MVP). Phasen 6–9b bilden Stufe B. Phase 10 testet beides.

**Legende:** `[x]` erledigt · `[ ]` offen. Erledigte Punkte werden direkt in den Phasen abgehakt.

| Phase | Inhalt | Status |
|---|---|---|
| 0 | Technische Entscheidungen | 🟢 erledigt (Physik-Spike mit Phase 6 umgesetzt) |
| 1 | Projekt einrichten | 🟢 erledigt |
| 2 | Hebel erstellen und platzieren | 🟢 erledigt (im Simulator geprüft) |
| 3 | Hebel greifen und bewegen | 🟢 erledigt (im Simulator geprüft) |
| 4 | Minigolf-Objekte | 🟢 erledigt (im Simulator geprüft) |
| 5 | Zustände und Ablauf | 🟢 erledigt (im Simulator geprüft) |
| 6 | Ballphysik und Schlagen | 🟢 erledigt (im Simulator geprüft); Hand-Modus umgesetzt, Gerätetest offen |
| 7 | Loch, Schlagzähler, Regeln | 🟢 erledigt (inkl. „zum Ball ziehen“ und zweiter Bahn „Hügel“, im Simulator geprüft) |
| 8 | Labor-Welt | 🟢 erledigt (inkl. Spieler-Kollision, im Simulator geprüft; optional: Sprechblasen/Sounds offen) |
| 9 | Seismischer Putt | 🟢 erledigt (inkl. Bandenstoß, im Simulator geprüft; Variante „Rasen anheben“ offen) |
| 9a | Ausgebrochene Versuchsobjekte (Gegner) | 🟢 erledigt (im Simulator geprüft) |
| 9b | Bahn 3 „Boss“ | 🟢 erledigt (im Simulator geprüft; Bahnen wechseln sich wieder ab) |
| 10 | Testen und Präsentation | ⚪ offen |

### Phase 0 – Technische Entscheidungen absichern

**Ziel:** Die offenen technischen Fragen klären, bevor Implementierungscode entsteht.

Aufgaben:
- [x] Deployment Target prüfen: im bestehenden Projekt bereits auf visionOS 26.0 gesetzt, keine Änderung nötig.
- [x] Bestehendes Projekt öffnen und Inventar aufnehmen: welche Labs/Assets werden entfernt, welche bleiben als Vorlage.
- [x] Drag-Interaktion an einer Test-Entity nachweisen (bestehender `HoverRotateModifier` als Basis, Maus-Fallback im Simulator).
- [x] Platzierung relativ zum Immersive-Space-Ursprung und ein gemeinsames `setupRoot` verifizieren. **Achtung:** Der Ursprung liegt auf **Bodenhöhe** unter dem Nutzer, nicht auf Augenhöhe (siehe Abschnitt 7).
- [x] Winkelmodell (0° → 60°, Rotation um X-Achse) und Reset per erneutem Zug festschreiben.
- [x] Kurzer Physik-Spike: Eine dynamische Sphere auf einer statischen Box rollen lassen und einen Impuls anwenden (`applyLinearImpulse`), um Physik-Parameter früh einzuschätzen. *(direkt mit Phase 6 umgesetzt)*

**Ergebnis:** Alle technischen Grundentscheidungen sind dokumentiert und kurz verifiziert.

### Phase 1 – Projekt einrichten

**Ziel:** Die bestehende visionOS-App als lauffähige Grundlage für Minigolf vorbereiten.

Aufgaben:
- [x] Bestehendes Projekt `Minigolf_Simulator.xcodeproj` in Xcode öffnen.
- [x] Nicht benötigte Labs, Assets und Abhängigkeiten entfernen; Immersive-Space-Router und `RealityView`-Vorlagen behalten.
- [x] Neue Route/neuen Lab-Eintrag für Minigolf anlegen (statt eigenständiger App).
- [x] Einen Immersive Space für Minigolf einrichten (Immersionsstil siehe Phase 8 und Abschnitt 7).
- [x] Eine `RealityView` in die Szene einbinden.
- [x] Eine einfache Test-Entity erzeugen und anzeigen.
- [x] Auf Simulator (Maus-Fallback) und visionOS-Gerät testen.

**Ergebnis:** Die bestehende App öffnet eine Minigolf-Szene und zeigt mindestens ein 3D-Objekt an.

### Phase 2 – Hebel erstellen und platzieren

**Ziel:** Der Hebel ist sichtbar und sinnvoll in der Szene positioniert.

Aufgaben:
- [x] Den Hebel aus RealityKit-Grundformen zusammensetzen: fester Träger (Cylinder/Box, optional als „Laborkonsole“ mit Schild) und beweglicher Griff.
- [x] Den Drehpunkt festlegen: Rotation des Griffs um die X-Achse, Bereich 0°–60°.
- [x] Platzierung seitlich vor dem Spieler auf Griffhöhe (ca. `[0.7, 1.0, -0.6]`), damit der Hebel später nicht über der Bahn steht und beim Schlagen nicht stört.
- [x] Größe, Ausrichtung und Sichtbarkeit prüfen.
- [x] Den Hebel nach jeder Auslösung in die Ausgangsposition zurückführen, damit er erneut greifbar bleibt. *(aktuell: Rückfederung beim Loslassen; Kopplung an die 60°-Auslösung folgt in Phase 3)*

**Ergebnis:** Beim Start der immersiven Szene steht ein vollständiger Hebel neben dem Spieler, ist um die X-Achse drehbar und kehrt nach der Auslösung selbstständig zurück.

### Phase 3 – Hebel mit der Hand greifen und bewegen

**Ziel:** Der Spieler kann den Hebel tatsächlich greifen und nach unten ziehen.

Aufgaben:
- [x] Die benötigten RealityKit-Komponenten für Eingabe und Interaktion einrichten (`InputTargetComponent`, Kollisionsformen, Hover-Effekt).
- [x] Den beweglichen Griff als interaktives Objekt vorbereiten; Vorlage: `HoverRotateModifier.swift`.
- [x] Handbasierte Drag-Interaktion auf dem Gerät und Maus-/Trackpad-Drag als Simulator-Fallback implementieren.
- [x] Die Drag-Geste auf den Hebelgriff beschränken (wichtig, sobald auch der Putter per Drag bewegt wird). *(umgesetzt mit `.targetedToAnyEntity()` + Prüfung `lever.isHandlePart(_:)`)*
- [x] Die Bewegung auf die Rotation um die X-Achse beschränken (0°–60°).
- [x] Den aktuellen Winkel auswerten und den Auslösepunkt festlegen. *(Auslösung bei 45°; mechanischer Bereich weiterhin 0°–60°)*
- [x] Ein `hasTriggered`-Flag **pro Zyklus** verwenden, damit ein Zug genau ein Ereignis auslöst.
- [x] Nach der Auslösung den Hebel zurückfedern lassen; das Flag wird erst beim Loslassen (Ende des Zugs) zurückgesetzt.
- [x] Den zweiten Zug als Reset-Signal verwenden (Setup entfernen, Zustand `ready`). *(Signal `onReset` steht; das Entfernen des Setups folgt mit Phase 4/5)*
- [x] Auslöse-Test: Bei Aktivierung wird ein Konfetti-Burst (`ConfettiEntity`) abgefeuert.
- [x] Auslösung und Reset im Simulator und auf dem Gerät testen. *(im Simulator geprüft; Gerätetest folgt in Phase 10)*

**Ergebnis:** Der Hebel lässt sich mit der Hand (Gerät) bzw. Maus (Simulator) greifen und nach unten ziehen. Beim Erreichen von 45° wird genau ein Aktivierungsereignis ausgelöst; der nächste Zug löst den Reset aus.

### Phase 4 – Minigolf-Objekte erstellen und platzieren

**Ziel:** Nach der Hebelbetätigung erscheint ein einfaches Minigolf-Setup.

Aufgaben:
- [x] Eine grüne Spielfläche aus einer RealityKit-Box erstellen (ca. 0,8 m × 2,5 m, 2 cm dick, auf dem Boden vor dem Spieler).
- [x] Den Golfball als RealityKit-Sphere erzeugen (Ø 4,3 cm, realistische Größe).
- [x] Den Putter aus einfachen Formen (Cylinder als Schaft + Box als Schlägerkopf) zusammensetzen.
- [x] Das Golfloch mit dunkler Öffnung (Ø 10,8 cm) und sichtbarem Ring-Rand gestalten. *(RealityKit hat kein Torus-Mesh – Rand als flache weiße Scheibe unter der Öffnung)*
- [x] Eine feste Anordnung und Abstände zwischen Ball, Schläger und Loch definieren (Ball am vorderen Bahnende, Loch ca. 2 m entfernt).
- [x] Alle Objekte unter einem gemeinsamen `setupRoot` platzieren. *(als Gruppe `minigolfCourse` aus `CourseBuilder`)*
- [x] Die Objekte erst nach erfolgreicher Hebelbetätigung zur Szene hinzufügen und beim Reset als Gruppe entfernen.
- [x] Erscheinen und Entfernen der Bahn im Simulator und auf dem Gerät prüfen (Größen, Abstände, Sichtbarkeit). *(im Simulator geprüft; Gerätetest folgt in Phase 10)*

**Ergebnis:** Nach der Aktivierung erscheinen Spielfläche, Putter, Ball und Loch in einer zusammenhängenden Anordnung unter `setupRoot`; beim Reset verschwinden sie gemeinsam.

### Phase 5 – Zustände und Szenenablauf sauber organisieren

**Ziel:** Der Ablauf ist nachvollziehbar und kann erweitert werden.

Aufgaben:
- [x] Einen zentralen Spielzustand definieren: `ready`, `activating`, `aiming`, `ballRolling`, `holed` (`aiming` ersetzt das bisherige `setupCreated`).
- [x] Die Zustandswechsel im `GameManager` verwalten.
- [x] Ein Ereignis-Enum `GameEvent` definieren (`experimentStarted(attempt:)`, `strokeTaken`, `ballStopped`, `outOfBounds`, `trickShotAvailable`, `trickShotUsed`, `holed(strokes:par:)`, `reset`), das der `GameManager` veröffentlicht. Labor-Reaktionen und UI abonnieren nur diese Ereignisse. *(Konfetti hängt bereits als Abonnent an `experimentStarted`)*
- [x] Die Erzeugung der Spielelemente von der Hebelinteraktion trennen.
- [x] Doppelte Erzeugung von Objekten durch das zyklische `hasTriggered`-Flag verhindern. *(zusätzlich ignoriert der `GameManager` Züge während `activating`)*
- [x] Reset per erneutem Hebelzug implementieren: Bahn-Gruppe unter `setupRoot` entfernen, Hebel in Ausgangsposition zurücksetzen, Winkel auf 0° und `hasTriggered` auf `false` setzen, Zustand `ready`. *(Hebel setzt sich selbst zurück; der `GameManager` kennt den Hebel nicht)*
- [x] Kein separater UI-Button nötig – der Hebel bleibt das einzige Steuerelement für Start und Reset.
- [x] Einblend-Animation der Bahn (wächst aus dem Boden, 0,5 s) während `activating`.
- [x] Ablauf im Simulator prüfen: Start → Bahn wächst → Reset → erneuter Start (Versuchsnummer zählt hoch).

**Ergebnis:** Die App besitzt einen klaren, beliebig oft wiederholbaren Ablauf; die Komponenten sind nicht unnötig voneinander abhängig.

### Phase 6 – Ballphysik und Schlagen *(Erweiterung 1, Teil 1)*

**Ziel:** Der Ball lässt sich mit dem Putter schlagen und rollt physikalisch plausibel.

Aufgaben:
- [x] **Physik-Setup:**
  - [x] Spielfläche und Banden: `PhysicsBodyComponent(mode: .static)` + `CollisionComponent`.
  - [x] Ball: `PhysicsBodyComponent(mode: .dynamic)`, Masse ≈ 0,046 kg, `linearDamping` für Rollwiderstand, `angularDamping` gegen endloses Drehen, Continuous Collision Detection aktivieren (schnelle Schläge dürfen nicht durch Banden tunneln).
  - [x] `PhysicsMaterialResource` für Rasen (hohe Reibung, geringe Restitution) und Banden (höhere Restitution, damit der Ball abprallt).
  - [x] Startwerte in einer zentralen `BallPhysicsConfig` ablegen, damit sie beim Testen leicht angepasst werden können.
  - [x] Ballphysik erst nach der Einblend-Animation einschalten (`enablePhysics()` beim Wechsel nach `aiming`), damit der Ball nicht durch die noch flache Bahn fällt.
- [x] **Banden:** Vier niedrige Boxen (ca. 5 cm hoch) um die Spielfläche als neue `GolfBorderEntity`.
- [x] **Putter-Steuerung:**
  - [x] Putter per Drag bewegen (Pinch auf dem Gerät, Maus im Simulator): Der Schlägerkopf gleitet auf der Rasenoberfläche und bleibt innerhalb der Banden. *(Simulator: vertikale Mausbewegung = vor/zurück, Maus hoch = Richtung Loch)*
  - [x] Greifbereich des Putters als `CollisionComponent(mode: .trigger)` – der Schläger schiebt den Ball nie selbst physikalisch.
  - [x] Die Schlägerkopf-Geschwindigkeit wird aus den Drag-Updates berechnet und geglättet. *(statt `SceneEvents.Update`: die Position ändert sich nur bei Drag-Updates)*
- [x] **Schlag auslösen:**
  - [x] Treffer per Swept-Test statt `CollisionEvents.Began`: Die Strecke des Kopfs zwischen zwei Drag-Updates wird in 4-mm-Schritten gegen den Ball geprüft (Rechteck gegen Kreis). Grund: Der Kopf wird teleportiert und würde den Ball bei schnellen Schwüngen sonst überspringen.
  - [x] Ballgeschwindigkeit = Kopfgeschwindigkeit × Schlagfaktor (1,4), begrenzt auf 4 m/s; Richtung aus Schwungrichtung (40 %) und Kontaktnormale (60 %); gesetzt über `PhysicsMotionComponent` statt `applyLinearImpulse`. Treffer von allen Seiten möglich.
  - [x] Kurze Sperrzeit (~0,3 s) gegen Doppeltreffer.
  - [x] Schläge nur im Zustand `aiming` zulassen; danach Zustand `ballRolling`.
  - [x] Vorgezogen aus Phase 7 (vereinfacht): Ruhe-Erkennung (zurück zu `aiming`), Schlagzähler und Zurücksetzen mit Strafschlag, falls der Ball von der Bahn fällt.
- [x] **Hand-Modus (nur Gerät):** Putter direkt an die rechte Hand koppeln (ARKit `HandTrackingProvider`, `NSHandsTrackingUsageDescription`). Der Drag-Modus bleibt für den Simulator und als Rückfall erhalten. *(`HandPutterController` + gemeinsames `ARTracking` für Kopf und Hände: Griffende in der Handfläche, feste Schaftlänge – hängt die Hand hoch genug, schwebt der Kopf senkrecht darunter (Anheben/Seismischer Putt), sonst liegt er auf dem Boden (Rasen/Hügel) und rückt nach vorn, der Schaft neigt sich zur Hand. Schlagfläche zeigt vom Körper zur Hand. Kein Pinch nötig, keine Begrenzung durch die Banden. Wird die Hand > 0,4 s nicht erkannt, übernimmt der Drag-Modus. Sprünge > 15 cm pro Update gelten als Versetzen, nicht als Schlag.)*
- [ ] Hand-Modus auf dem Gerät testen (Berechtigungsabfrage, Putten, Anheben und Seismischer Putt, Hand verlieren/wiederfinden).
- [x] Schlagen, Ausrollen und Abprallen im Simulator testen; Physik-Werte bei Bedarf in `BallPhysicsConfig` anpassen. *(im Simulator geprüft, Startwerte passen)*

**Ergebnis:** Der Ball lässt sich auf Gerät und Simulator schlagen, rollt aus, prallt an Banden ab und verlässt die Bahn nicht durch Tunneling.

### Phase 7 – Loch, Schlagzähler und Spielregeln *(Erweiterung 1, Teil 2)*

**Ziel:** Ein vollständiges Spiel auf einer Bahn: schlagen, zählen, einlochen.

Aufgaben:
- [x] **`BallMonitorSystem`** (eigenes RealityKit-`System` mit `BallMonitorComponent` am Ball), das jeden Frame prüft und genau ein Ergebnis an den `GameManager` meldet:
  - [x] **Ruhe-Erkennung:** Geschwindigkeit < ~0,02 m/s für 0,3 s → Ball anhalten (Geschwindigkeit nullen), Ruheposition merken, Zustand `aiming`, Ereignis `ballStopped`.
  - [x] **Einloch-Erkennung:** Horizontaler Abstand zur Lochmitte < (Lochradius − ½ Ballradius) **und** Geschwindigkeit < ~1,0 m/s → Ball einlochen. Schneller → Ball rollt über das Loch, mit kleiner Ablenkung als „Lip-out“.
  - [x] **Aus-Erkennung:** Ball unterhalb der Spielfläche oder außerhalb der Bahngrenzen → Ball an letzte Ruheposition zurücksetzen, +1 Strafschlag, Ereignis `outOfBounds`.
- [x] **Einloch-Animation:** Physik des Balls deaktivieren, Ball zur Lochmitte ziehen und absinken lassen, Zustand `holed`, Ereignis `holed(strokes:par:)`.
- [x] **Zählung im `GameManager`:** Schläge der aktuellen Bahn, Par (z. B. 3), Anzahl Versuche (Hebelzüge seit App-Start), bestes Ergebnis. *(plus Ergebnisname: Hole-in-One, Birdie, Par, Bogey …)*
- [x] **Labor-Monitor:** SwiftUI-View als `RealityView`-Attachment, zuerst frei schwebend vor dem Spieler, inzwischen als **Scoreboard auf einem großen Wandbildschirm** an der Stirnwand des Labors (siehe Phase 8). Inhalt: „Versuch #n“, „Schläge: x / Par 3“, Status-Hinweise („Ball rollt…“, „Seismischer Putt verfügbar“, „Eingelocht!“). Ersetzt das bisherige Debug-Ornament. *(„Seismischer Putt verfügbar“ folgt in Phase 9)*
- [x] Konfetti auch beim Einlochen (Abonnent auf `holed`).
- [x] Einlochen, Lip-out, Aus und Monitor im Simulator testen. *(im Simulator geprüft)*
- [x] **Spieler zum Ball ziehen:** Nach jedem Schlag (und nach „Aus“) gleitet die Bahn in 0,8 s so, dass der Ball an der Startposition vor dem Spieler liegt und das Loch geradeaus (−Z) zeigt; der Putter wird hinter den Ball gestellt, Schlagfläche Richtung Loch. Hebel, Monitor und Konfetti bleiben beim Spieler. *(visionOS kann den Spieler nicht bewegen – deshalb bewegt sich die Welt. Die Bahn hat dafür eine eigene `PhysicsSimulationComponent`, damit die Physik starr mitwandert.)*
- [x] Zum-Ball-Ziehen im Simulator testen (Ball schräg/an die Bande spielen, Putter-Ausrichtung und Maussteuerung danach prüfen). *(im Simulator geprüft)*
- [x] **Zweite Bahn „Hügel“, Bahnen wechseln sich ab:** Bahn 1 „Gerade“ (flach) und Bahn 2 „Hügel“ – in der Mitte der Bahn ein glatter, runder Hügel (kreisförmige Grundfläche mit 80 % der Bahnbreite als Durchmesser = 0,64 m, 6 cm hoch, Kosinus-Kuppe ohne Kante am Rand; links und rechts je 8 cm frei zum Umspielen). Versuch 1, 3, 5 … spielt Bahn 1, Versuch 2, 4, 6 … Bahn 2. Ball, Loch und Putter stehen auf beiden Bahnen gleich, Par 3. Das Scoreboard zeigt die aktuelle bzw. nächste Bahn, der Bestwert gilt pro Bahn. Der Putter gleitet über das Gelände (Hügel), statt hindurchzufahren. *(`GolfHillEntity`: eigenes Polar-Gitter-Mesh; Kollision als EINE durchgehende Dreiecksfläche (statisches Mesh, asynchron erzeugt, vor dem Einschalten der Ballphysik fertig). Eine erste Version aus 24 konvexen Scheiben ließ den Ball an den inneren Kanten abprallen.)*
- [x] Hügel-Bahn im Simulator testen (Abwechseln, Ball über/um den Hügel, Putter auf dem Hügel, Ruhe am Hang). *(im Simulator geprüft)*

**Ergebnis:** Ein Durchgang ist komplett spielbar: Schläge werden gezählt, Einlochen und Ausrollen werden zuverlässig erkannt, das Ergebnis erscheint auf dem Labor-Monitor.

### Phase 8 – Labor-Welt: Glaskasten, Kameras und Forscher

**Ziel:** Die Rahmenhandlung „Versuchsperson im Labor“ ist sichtbar und reagiert auf das Spiel.

Aufgaben:
- [x] **Immersionsstil:** Wechsel von `.mixed` auf `.progressive` (Start bei 100 %). Der Spieler kann mit der Digital Crown stufenlos zur echten Umgebung zurückblenden – wichtig für die Sicherheit, weil beim Schlagen mit dem Arm ausgeholt wird. Der bestehende Router-Space wird entsprechend angepasst bzw. ein eigener Space ergänzt. *(umgesetzt: `RouterSpaceFull` nutzt `ProgressiveImmersionStyle(immersion: 0.2...1.0, initialAmount: 1.0)`, Minigolf-Lab auf diesen Space umgestellt)*
- [x] **Glaskasten (`GlassBoxEntity`):** umschließt die Bahn mit **2 m freier Fläche auf jeder Seite** (gemessen ab der Außenkante der Banden) → ca. **5 m × 6,6 m**, Höhe 3,1 m.
  - [x] **Bewegt sich mit der Bahn:** Glaskasten, Laborraum, Kameras, Forscher und Bahn hängen an einer gemeinsamen Welt-Gruppe (`LabWorld`), die beim „Zum-Ball-Ziehen“ gleitet und beim Reset zurückgleitet. *(Die Welt existiert schon vor dem ersten Hebelzug – der Spieler steht von Anfang an im Labor. Die Physiksimulation liegt an der Welt, damit Bahn, Banden und Glas in derselben Simulation sind.)* Beim „Zum-Ball-Ziehen“ gleitet die ganze Welt mit – für den Spieler fühlt es sich an, als ginge er durchs Labor.
  - [x] **Warum der Spieler nie außerhalb landet:** Nach dem Zum-Ball-Ziehen steht er 0,9 m hinter dem Ball (Ball bei `[0, …, -0.9]`). Selbst wenn der Ball direkt an einer Bande liegt, steht der Spieler höchstens ~0,9 m außerhalb der Bahn – bei 2 m freier Fläche bleiben also mindestens ~1,1 m bis zum Glas. **Abhängigkeit:** Der freie Rand muss größer sein als der Ball-Abstand + ~0,3 m Körperfreiraum; wird der Ball-Abstand später vergrößert, muss der Rand geprüft werden.
  - [x] Wände aus dünnen Boxen mit transparentem `PhysicallyBasedMaterial` (geringe Opazität, leichte Spiegelung), Metallrahmen an den Kanten.
  - [x] Wände erhalten statische Kollision nur als Absicherung – die Banden halten den Ball normalerweise auf, er erreicht das Glas praktisch nie.
  - [x] **Spieler-Kollision mit dem Glas (`PlayerBoundary`):** Der Kopf wird per ARKit (`WorldTrackingProvider`) verfolgt. Geht er näher als 0,25 m an das Glas heran, wird die Labor-Welt um den Überstand mitgeschoben – der Spieler kann nicht durch die Wand laufen. *(Echte physische Kollision ist auf visionOS nicht möglich, da der Spieler sich real bewegt und keinen Physikkörper hat. Greift nicht, während die Welt animiert gleitet; ohne Kopf-Tracking inaktiv.)*
  - [x] Spieler-Kollision testen: im Simulator mit W/A/S/D gegen das Glas laufen, auf dem Gerät real (auf Unwohlsein beim Mitschieben achten). *(im Simulator geprüft; Gerätetest folgt in Phase 10)*
  - [x] Der Boden im Glaskasten besteht aus Gras (rund um die Bahn, leicht dunkler/rauer als der Bahnrasen, ohne Kollision für den Ball).
- [x] **Hebel bleibt beim Spieler:** Er hängt weiter direkt an `setupRoot` und bewegt sich nicht mit der Bahn, damit er nach jedem Schlag erreichbar bleibt.
- [x] **Scoreboard auf dem Wandbildschirm:** Großer Bildschirm (Bildfläche 3,2 m × 1,8 m, Mitte auf 3,2 m Höhe) an der Stirnwand des Laborraums über den Regalen, mit Gehäuse und Deckenhalterung. Das SwiftUI-Scoreboard (16:9, groß in Punkten gestaltet für Schärfe) wird als Attachment eingehängt und exakt auf die Bildfläche skaliert. Der Bildschirm gehört zur Labor-Welt und wandert mit; da die Welt nach jedem Schlag so gedreht wird, dass das Loch geradeaus liegt, bleibt die Stirnwand meist im Blickfeld.
- [x] **Laborraum (`LabRoomEntity`):** Fliesenboden, Wände, Deckenleuchten (Boxen mit emissivem Material), Labortische, Regale und Monitore aus Grundformen; Beleuchtung über Punkt-/Spotlights bzw. Image-Based Light. *(Raum 11 m × 13 m × 4,6 m; Fliesen als zur Laufzeit gezeichnete, gekachelte Textur; 12 leuchtende Deckenpaneele (`UnlitMaterial`); 6 Labortische mit Kolben und Monitoren, 4 Regale, Whiteboard; ein Richtungslicht mit Schatten und ein Fülllicht an der Decke plus Image-Based Light des Systems; Kontaktschatten für Ball, Putter, Hebel und Forscher)*
- [x] **Überwachungskameras (`ObserverCameraEntity`):** 30 Kameras an der Decke (Box-Gehäuse, Cylinder-Objektiv, rote Status-LED). *(zwei Ringe: 18 knapp außerhalb des Glases, ca. alle 1,4 m; 12 weiter außen im Raum, ca. alle 3,3 m)*
  - [x] `ObserverCameraSystem`: Kameras drehen sich gleichmäßig gedämpft in Richtung Ball (vor dem Setup in Richtung Spieler). *(eigene Schwenk-/Neige-Berechnung mit `slerp` statt `look(at:)`, damit die Bewegung gedämpft ist; leicht unterschiedliche Nachführgeschwindigkeit pro Kamera)*
  - [x] Bei Ereignissen kurzer „Blitz“ (Licht/emissives Aufleuchten) wie bei einer Fotoaufnahme.
- [x] **Forscher (`ResearcherEntity`):** 15 Figuren außerhalb des Glaskastens (Capsule-Körper in weißem Kittel, Sphere-Kopf, Brille aus Torus, Klemmbrett als Box). *(15 Forscher gleichmäßig rundum verteilt (ca. alle 2,1 m), 1,1 m vor dem Glas; Kapseln aus Zylinder + Kugeln und Brille aus flachen Zylindern, da RealityKit weder Kapsel- noch Torus-Mesh bietet)*
  - [x] `ResearcherSystem`: leichte Idle-Bewegung (Wippen, Kopf drehen, Richtung Spieler schauen). *(schauen dem rollenden Ball nach, sonst zum Spieler)*
  - [x] **Reaktionen** über `LabReactionController`, der `GameEvent`s abonniert:

    | Ereignis | Reaktion |
    |---|---|
    | `experimentStarted` | Forscher treten näher an das Glas, Kameras richten sich aus |
    | `strokeTaken` | Forscher „notieren“ (Klemmbrett-Wackeln) |
    | `outOfBounds` | Kopfschütteln, einzelner Forscher tippt ans Glas |
    | `trickShotUsed` | Alle drehen sich ruckartig um, hektisches Notieren, Kamerablitze |
    | `holed` (≤ Par) | Hüpfen/Jubeln |
    | `holed` (> Par) | Höfliches Nicken |

- [x] Labor-Welt im Simulator prüfen (Immersion per Digital Crown, Glaskasten/Raum, Kameras folgen dem Ball, Forscher-Reaktionen, Mitgleiten der Welt, Bildrate). *(im Simulator geprüft; Bildrate auf dem Gerät folgt in Phase 10)*
- [ ] **Optional:** Sprechblasen-Attachments mit kurzen Kommentaren („Faszinierend.“, „Notieren Sie das!“), leises Labor-Rauschen und Kamera-Klickgeräusche als `AudioFileResource`.

**Ergebnis:** Der Spieler steht sichtbar in einem Glaskasten im Labor; Kameras verfolgen den Ball und Forscher reagieren erkennbar auf jedes Spielereignis.

### Phase 9 – Fun-Feature „Seismischer Putt“

**Ziel:** Ein überraschender Trickschlag, der zur Labor-Geschichte passt („unerklärliche seismische Anomalie“).

**Idee:** Liegt der Ball in Ruhe nahe am Loch, schlägt der Spieler mit dem Schläger kräftig auf den Rasen. Der Rasen wellt sich ringförmig, das Rasenstück um das Loch hebt sich kurz an und der Ball hüpft in Richtung Loch.

Regeln:
- Verfügbar, wenn der Ball in Ruhe ist und ≤ 25 cm vom Loch entfernt liegt (Hinweis auf dem Scoreboard, Loch-Ring pulsiert leicht).
- Einmal pro Bahn; zählt als Schlag.
- Gelingt meist, aber nicht immer (Ball kann am Lochrand abprallen) – das macht ihn spannend statt zu einem Automatismus.

Aufgaben:
- [x] **Erkennung (`TrickShotInteraction`):** Der Schlägerkopf trifft mit hoher Abwärtsgeschwindigkeit (z. B. > 1,5 m/s nach unten) auf die Spielfläche, innerhalb von ~40 cm um den Ball. Auf dem Gerät durch echte Schlagbewegung (Drag nach unten bzw. Hand-Tracking), im Simulator per schnellem Maus-Drag nach unten. *(Gerät: Putter lässt sich per Hand bis 0,5 m anheben, Aufprall mit > 1,5 m/s abwärts im Umkreis von 40 cm um den Ball löst aus. Simulator: Doppelklick auf den Putter spielt eine automatische Aushol- und Schlagbewegung ab – die vertikale Maus steuert dort schon vor/zurück. Angehobene Köpfe treffen den Ball nicht.)*
- [x] **Ballbewegung:** Impuls aus kleiner Aufwärtskomponente (Hüpfer) und horizontaler Komponente Richtung Loch. Die Stärke wird aus dem Abstand berechnet, sodass der Ball das Loch knapp erreicht; eine kleine zufällige Streuung entscheidet über Erfolg oder Lip-out. Die normale Einloch-Erkennung aus Phase 7 übernimmt den Rest. *(v₀ = Dämpfung × Abstand + 0,3 m/s Ankunft, Hüpfer 0,75 m/s aufwärts; Streuung ±9° und Stärke ×0,9–1,15)*
- [x] **Visueller Effekt:**
  - [x] Ringwelle: flacher Torus/Disc, der vom Einschlagpunkt ausgehend wächst und ausblendet. *(flache Scheibe, wächst auf 0,75 m Radius und blendet in 0,6 s aus)*
  - [x] Rasenstück („Rasenlupfer“): Ein separates Rasenstück um das Loch hebt sich animiert kurz an und kippt leicht zum Loch (rein visuell, die Kollision bleibt flach). *(vier Rasenstreifen rund ums Loch heben sich um 1,5 cm und kippen 14° zum Loch)*
  - [x] Erd-/Grashalm-Partikel per `ParticleEmitterComponent`.
  - [x] Kurzes Kamerablitzen und Forscher-Reaktion (`trickShotUsed`).
- [x] **Verfügbarkeit:** Nach jedem Ruhezustand prüft der `GameManager` Abstand (≤ 25 cm) und ob der Trick auf dieser Bahn schon benutzt wurde. Dann leuchtet der Lochrand orange und pulsiert, das Scoreboard zeigt „Seismischer Putt bereit!“ samt Anleitung, die Forscher beginnen gespannt zu notieren.
- [x] Seismischen Putt im Simulator testen (Doppelklick, Effekte, Treffer/Lip-out, nur einmal pro Bahn, normale Schläge lösen nichts aus). *(im Simulator geprüft)*
- [x] **Bandenstoß:** Liegt der Ball still und höchstens 5 cm an einer Bande (oder in einer Ecke), löst derselbe Bodenschlag (Gerät: Schlag auf den Rasen, Simulator: Doppelklick auf den Putter) eine Stoßwelle aus, die den Ball mit kleinem Hüpfer ca. 25 cm von der Bande wegschiebt – in einer Ecke schräg von beiden Banden weg. Rettungshilfe: zählt nicht als Schlag, beliebig oft. Der Seismische Putt hat Vorrang, wenn beides möglich ist. Hinweis „Ball an der Bande!“ auf dem Scoreboard (cyan).
- [x] Bandenstoß im Simulator testen (Ball an der Bande und in einer Ecke). *(im Simulator geprüft)*
- [ ] **Variante für später:** „Rasen anheben“ als eigene Geste – der Spieler greift die Kante eines Rasenstücks und hebt es an; das Rasenstück wird als kinematischer Körper gekippt und der Ball rollt physikalisch ins Loch.

**Ergebnis:** Liegt der Ball nah am Loch, kann der Spieler ihn durch einen Schlag auf den Boden spektakulär einlochen; Labor und Forscher reagieren darauf.

### Phase 9a – Ausgebrochene Versuchsobjekte (Gegner)

**Ziel:** Während des Spiels tauchen Gegner auf, die man mit dem Schläger erledigen muss.

Regeln:
- **Schleim-Blobs** (auf allen Bahnen): kriechen über die Bahn zum Ball und schubsen ihn weg – zählt nicht als Schlag.
- **Fräsdrohnen** (nur auf Bahn 2, hin und wieder): fliegen auf den Spieler zu. Erreicht eine den Spieler → **+1 Strafschlag**.
  - *Später abgeschaltet (`CreatureManager.Config.dronesEnabled = false`): Beim Putten schaut man auf den Boden und sieht die Drohnen nicht.*
- Wer vom Schläger getroffen wird, zerplatzt. Blobs: Treffer mit dem Putterkopf. Drohnen: Treffer mit irgendeinem Teil des Schlägers (Kopf oder Schaft), da sie auf Brusthöhe fliegen.
- Gegner gibt es nur während des Spiels; sie pausieren, während die Welt zum Ball gleitet, und verschwinden beim Einlochen und beim Reset.
- Hinweis: Als Gegner war zuerst ein Manhack aus Half-Life 2 gewünscht. Figuren aus bestehenden Spielen werden nicht nachgebaut – die Fräsdrohne ist ein eigener Entwurf mit derselben Rolle.

Aufgaben:
- [x] `SlimeBlobEntity`: halbtransparenter, grüner, abgeflachter Tropfen mit Augen, wabbelt beim Kriechen.
- [x] `SawDroneEntity`: eigener Entwurf – dunkler Metallkörper mit gelbem Warnring, rot glühendem Auge, Antenne, Düsen und rotierendem Ring aus drei Fräsklingen.
- [x] `CreatureManager`: Auftauchen (Blobs nach 5 s, dann alle 7–11 s, max. 2; Drohnen nach 8 s, dann alle 12–18 s, max. 1), Bewegung (Blob 0,22 m/s zum Ball, Drohne 0,55 m/s schlingernd zur Brust des Spielers), Schubsen (0,5–0,8 m/s, 1,2 s Pause), Treffer und Zerplatzen mit Partikeln.
- [x] `GameManager`: `nudgeBall` (kein Schlag, nicht während die Welt gleitet), `playerHitByCreature` (Strafschlag, Hinweis „Getroffen! +1 Strafschlag“), Zähler erledigter Gegner pro Bahn; neue Ereignisse `creatureSpawned`, `creatureDefeated`, `ballNudged`, `playerHit`.
- [x] Labor-Reaktionen: Blob taucht auf → Notieren; Drohne taucht auf → Erschrecken + Kamerablitze; Gegner erledigt → Jubeln + Blitze; Ball geschubst → Kopfschütteln; Spieler getroffen → Kopfschütteln, einer klopft ans Glas.
- [x] Scoreboard: vierte Anzeige „Neutralisiert“.
- [x] Gegner im Simulator testen (Blobs schubsen, Blobs mit dem Putter erledigen, Drohnen auf Bahn 2, Strafschlag, Drohne mit dem Schläger erledigen) und Schwierigkeit abstimmen. *(im Simulator geprüft, Startwerte passen)*

**Ergebnis:** Auf beiden Bahnen muss der Spieler den Ball vor Schleim-Blobs schützen; auf Bahn 2 kommen zusätzlich Fräsdrohnen, die abgewehrt werden müssen.

### Phase 9b – Bahn 3 „Boss“

**Ziel:** Ein Boss-Level als dritte Bahn, im Wechsel mit Bahn 1 und 2.

Regeln:
- Arena 2,4 m × 3 m (passt mit ≥ 1,2 m freiem Rand in den Glaskasten). Par 7.
- **Riesen-Blob:** wandert langsam durch die Mitte. Trifft ihn der rollende Ball (≥ 0,25 m/s), verliert er einen von **5 Lebenspunkten**, leuchtet rot auf, zuckt, schrumpft und spaltet einen kleinen Schleim-Blob ab; der Ball prallt ab. Bei 0 zerplatzt er. Berührt er den Ball sonst, stößt er ihn kräftig weg (≥ 1,2 m/s, kein Schlag); bei Überlappung wird der Ball sofort an seine Oberfläche gesetzt, damit er nie im Boss stecken bleibt. Beim Wandern plant er seine Wege so, dass er nicht durch den Ball läuft.
- **Loch:** ist zu, bis der Boss besiegt ist, und öffnet sich dann mit Animation. Bis dahin zielen Putter und „Zum-Ball-Ziehen“ auf den Boss; der Seismische Putt ist erst danach möglich.
- **Dieb:** taucht in Abständen am Arenarand auf, sobald der Ball still liegt, schnappt ihn und trägt ihn zum nächsten Rand. Trifft ihn der Schläger (Kopf oder Schaft) → er zerplatzt, der Ball fällt an Ort und Stelle. Erreicht er den Rand → **+1 Strafschlag**, Ball zurück an die letzte Ruheposition.
- Schleim-Blobs gibt es wie auf allen Bahnen zusätzlich (inkl. der abgespaltenen).

Aufgaben:
- [x] Bahngröße pro Bahn statt fest (`CourseLayout.surfaceSize`, `surfaceCenter`, `holeXZ`; Fläche und Banden mit eigener Größe; Grenzen für Ball und Putter pro Bahn).
- [x] `CourseLayout.boss` und **Test-Schalter** `CourseLayout.forcedLayout` (`nil` = Abwechseln; zum gezielten Testen einer Bahn z. B. auf `.boss` setzen).
- [x] Loch erst nach dem Sieg öffnen (`Course.setHoleOpen`, Einloch-Erkennung im `BallMonitorSystem` abschaltbar); Zielrichtung zum Boss, solange das Loch zu ist.
- [x] `BossBlobEntity` (großer Schleim-Tropfen mit wütenden Augen und einer Krone aus Laborkolben) und `ThiefEntity` (lila Wicht auf dünnen Beinen mit gelbem Auge und Beutel) – eigene Entwürfe.
- [x] `BossFightController`: Wandern, Treffer und Abprallen, Lebenspunkte, Schrumpfen, Abspalten, Sieg; Dieb: Auftauchen, Schnappen, Wegtragen, Erwischen, Entkommen.
- [x] `GameManager`: Zustand `ballStolen`, `bossHealth`, `bossHit`, `bossDefeated`, `stealBall`, `dropStolenBall`, `ballEscaped`; neue Ereignisse `bossHit`, `bossDefeated`, `ballStolen`, `ballRecovered`, `ballEscaped`.
- [x] Scoreboard zeigt auf der Boss-Bahn die Lebenspunkte („Boss 3/5“, „K.O.“); Labor-Reaktionen und Konfetti beim Sieg.
- [x] Boss-Bahn im Simulator testen und Schwierigkeit abstimmen. *(im Simulator geprüft; Boss stößt den Ball jetzt kräftig weg und weicht ihm aus)*
- [x] **Test-Schalter zurücksetzen:** `CourseLayout.forcedLayout = nil`, damit sich die drei Bahnen wieder abwechseln.

**Ergebnis:** Auf Bahn 3 muss der Spieler den Riesen-Blob fünfmal mit dem Ball treffen, den Ball vor dem Dieb schützen und danach einlochen.

### Phase 10 – Testen und Präsentation vorbereiten

**Ziel:** Die Anwendung funktioniert zuverlässig und kann in einer kurzen Demonstration gezeigt werden.

Aufgaben:
- [ ] Start und Öffnen des Immersive Space auf Simulator und Gerät testen.
- [ ] Position und Erreichbarkeit des Hebels prüfen.
- [ ] Greifen und Herunterziehen mit der Hand auf dem Gerät testen; Maus-/Trackpad-Fallback im Simulator ausführlich testen.
- [ ] Prüfen, ob der Auslösepunkt bei 45° zuverlässig erkannt wird und der Reset per zweitem Zug funktioniert.
- [ ] Physik-Parameter abstimmen: Schlagstärke, Rollweite, Abprallverhalten, Ruhe-Schwellwert, Einloch-Geschwindigkeit.
- [ ] Grenzfälle testen: sehr fester Schlag (kein Tunneling durch Banden/Glas), Ball bleibt am Lochrand liegen, Ball fällt von der Bahn, Reset während der Ball rollt.
- [ ] Seismischen Putt testen: Auslösung nur in Reichweite, nur einmal pro Bahn, keine Auslösung durch normales Schlagen.
- [ ] Performance prüfen (Anzahl Lichter, transparente Glasflächen, Partikel, 15 Forscher + 30 Kameras ≈ 600 Entities) – flüssige Bildrate ist auf dem Gerät Pflicht.
- [ ] Größen, Abstände und Materialien verbessern.
- [ ] Nicht benötigte Reste und Debug-Elemente entfernen.
- [ ] Demonstrationsabfolge festlegen: Start → Labor betrachten → Hebel → Bahn → 1–2 Schläge → Seismischer Putt → Jubel → Reset.

**Ergebnis:** Eine stabile, visuell verständliche Minigolf-Szene im Labor, die auf Gerät und Simulator beliebig oft vorgeführt werden kann.

---

## 5. Vorgeschlagene Projektstruktur

Die Struktur baut auf dem bestehenden Xcode-Projekt auf. Vorhandene Vorlagen (`MinigolfSimulatorApp.swift`, Immersive-Space-Router, `HoverRotateModifier.swift`) bleiben erhalten.

```text
Minigolf_Simulator/
├── Minigolf_Simulator.xcodeproj
│
└── Minigolf_Simulator/
    ├── MinigolfSimulatorApp.swift        (bestehend, Router beibehalten, Immersionsstil anpassen)
    │
    ├── App/
    │   └── Views/
    │       ├── LabDetail.swift          (bestehend, Router)
    │       └── LabList.swift            (bestehend, auf Minigolf-Eintrag reduziert)
    │
    ├── Labs/
    │   └── LabMinigolf.swift            (bestehend – Einstieg in die Szene)
    │
    ├── Game/
    │   ├── CourseBuilder.swift          (neu – feste Anordnung der Bahn, Erzeugen als Gruppe)
    │   ├── CreatureManager.swift        (neu – Gegner: Auftauchen, Bewegung, Treffer)
    │   ├── BossFightController.swift    (neu – Bahn 3: Boss und Dieb)
    │   ├── GameManager.swift            (neu – Ablauf, Setup, Reset, Zählung)
    │   ├── GameState.swift              (neu – ready / activating / aiming / ballRolling / holed)
    │   ├── GameEvent.swift              (neu – Ereignisse für Labor & UI)
    │   └── BallPhysicsConfig.swift      (neu – zentrale Physik-Parameter)
    │
    ├── Entities/
    │   ├── LeverEntity.swift            (neu – Träger + drehbarer Griff)
    │   ├── GolfClubEntity.swift         (neu – Putter aus Grundformen)
    │   ├── GolfBallEntity.swift         (neu – Sphere mit Physik)
    │   ├── GolfHoleEntity.swift         (neu – Öffnung + Ring)
    │   ├── GolfSurfaceEntity.swift      (neu – grüne Fläche mit Physik)
    │   ├── GolfBorderEntity.swift       (neu – Banden)
    │   ├── GolfHillEntity.swift         (neu – runder Hügel für Bahn 2)
    │   ├── Creatures/
    │   │   ├── SlimeBlobEntity.swift    (neu – Schleim-Blob, schubst den Ball)
    │   │   ├── SawDroneEntity.swift     (neu – Fräsdrohne, greift den Spieler an)
    │   │   ├── BossBlobEntity.swift     (neu – Riesen-Blob, Boss der Bahn 3)
    │   │   └── ThiefEntity.swift        (neu – Dieb, stiehlt den Ball)
    │   ├── ConfettiEntity.swift         (neu – Konfetti-Burst, Auslöse-Test / Jubel-Effekt)
    │   └── Lab/
    │       ├── GlassBoxEntity.swift     (neu – Glaskasten mit Rahmen)
    │       ├── LabRoomEntity.swift      (neu – Raum, Möbel, Licht)
    │       ├── ObserverCameraEntity.swift (neu – Überwachungskamera)
    │       └── ResearcherEntity.swift   (neu – Forscher aus Grundformen)
    │
    ├── Interaction/
    │   ├── LeverInteraction.swift       (neu – Drag, Winkel, Auslösung, Reset)
    │   ├── PutterInteraction.swift      (neu – Putter-Drag, Kopfgeschwindigkeit, Schlagimpuls)
    │   ├── ARTracking.swift             (neu – gemeinsames ARKit-Tracking: Kopf und Hände)
    │   ├── HandPutterController.swift   (neu – Hand-Modus: Putter hängt an der rechten Hand)
    │   ├── PlayerBoundary.swift         (neu – Spieler kann nicht durchs Glas laufen)
    │   └── TrickShotInteraction.swift   (neu – Seismischer Putt: Erkennung + Effekt)
    │
    ├── Systems/
    │   ├── BallMonitorSystem.swift      (neu – Ruhe, Einlochen, Aus)
    │   ├── ObserverCameraSystem.swift   (neu – Kameras verfolgen Ball)
    │   └── ResearcherSystem.swift       (neu – Idle-Animationen)
    │
    ├── Lab/
    │   ├── LabWorld.swift               (neu – Welt-Gruppe: Raum, Glaskasten, Kameras, Forscher; Physiksimulation)
    │   └── LabReactionController.swift  (neu – GameEvents → Forscher-/Kamera-Reaktionen)
    │
    ├── UI/
    │   └── LabMonitorView.swift         (neu – Scoreboard für den Wandbildschirm: Versuch, Schläge, Hinweise)
    │
    ├── Modifier/
    │   └── HoverRotateModifier.swift    (bestehend – Vorlage für Drag-Interaktion)
    │
    └── Model/
        └── DirectoryModel.swift         (bestehend – auf Minigolf-Eintrag reduziert)
```

### Aufgaben der wichtigsten Dateien

| Datei | Verantwortung |
|---|---|
| `MinigolfSimulatorApp.swift` | App-Einstiegspunkt, Verwaltung des Immersive Space und Immersionsstil (bestehend) |
| `LabMinigolf.swift` | Aufbau der `RealityView`, Attachments, Registrierung der Systems |
| `GameManager.swift` | Zustandswechsel, Erzeugung/Entfernung des Setups, Reset, Schlag- und Versuchszählung, Veröffentlichung von `GameEvent`s |
| `GameState.swift` | Zustände `ready`, `activating`, `aiming`, `ballRolling`, `holed` |
| `GameEvent.swift` | Ereignisse, auf die Labor und UI reagieren |
| `BallPhysicsConfig.swift` | Masse, Dämpfung, Reibung, Restitution, Schwellwerte |
| `LeverEntity.swift` / `LeverInteraction.swift` | Hebel, Drag, Winkel, Auslösung, Reset |
| `PutterInteraction.swift` | Putter-Bewegung, Geschwindigkeitsmessung, Impuls auf den Ball |
| `TrickShotInteraction.swift` | Erkennung des Bodenschlags, Ballimpuls, Wellen-/Rasen-Effekt |
| `BallMonitorSystem.swift` | Ruhe-, Einloch- und Aus-Erkennung pro Frame |
| `GlassBoxEntity.swift` / `LabRoomEntity.swift` | Glaskasten und Laborumgebung |
| `ObserverCameraEntity.swift` / `ObserverCameraSystem.swift` | Kameras und deren Ausrichtung auf den Ball |
| `ResearcherEntity.swift` / `ResearcherSystem.swift` | Forscherfiguren und Idle-Bewegung |
| `LabReactionController.swift` | Übersetzt Spielereignisse in Labor-Reaktionen |
| `LabMonitorView.swift` | Anzeige von Versuch, Schlägen, Par und Hinweisen |

---

## 6. Umgang mit 3D-Modellen und Assets

**Für die geplante Version gilt: keine externen Modelle.** Alle Objekte – auch Labor, Kameras und Forscher – werden aus RealityKit-Grundformen erzeugt. Das vermeidet Lizenz-, Format- und Import-Risiken und macht die Szene sofort lauffähig. Der bewusst „gebaute“ Look aus Grundformen passt gut zu einem Versuchslabor.

### Bevorzugte Vorgehensweise (spätere Ausbaustufen)

1. Zuerst nach geeigneten fertigen Modellen suchen.
2. Wenn möglich USDZ- oder USD-Dateien verwenden.
3. Lizenz und erlaubte Nutzung prüfen.
4. Modelle in Xcode bzw. Reality Composer Pro importieren.
5. Größe, Ausrichtung und Materialien kontrollieren.
6. Modelle bei Bedarf vereinfachen oder in Blender anpassen.

### Geplante Assets

| Objekt | Umsetzung jetzt | Später |
|---|---|---|
| Hebel | Cylinder/Box als Träger/Konsole, separater drehbarer Griff | USDZ-Modell mit getrenntem Griff |
| Golfball | RealityKit-Sphere | USDZ-Modell mit Dimples-Textur |
| Golfschläger | Cylinder (Schaft) + Box (Schlägerkopf) | Fertiges Putter-Modell |
| Golfloch | Dunkle Scheibe + flache weiße Scheibe als Rand | Modell mit echter Geometrie |
| Spielfläche / Banden | RealityKit-Boxen, grünes bzw. weißes Material | Texturierter Kunstrasen |
| Glaskasten | Dünne Boxen mit transparentem Material + Metallrahmen | Glasmaterial aus Reality Composer Pro |
| Laborraum | Boxen für Boden, Wände, Tische, Regale; emissive Deckenleuchten | Labor-Umgebung als USDZ |
| Überwachungskameras | Box + Cylinder + rote LED | Detailliertes Kameramodell |
| Forscher | Capsule (Kittel), Sphere (Kopf), Torus (Brille), Box (Klemmbrett) | Animierte Figuren (Lizenz prüfen) |

Für den Hebel ist besonders wichtig, dass der bewegliche Griff getrennt vom festen Teil positioniert und bewegt werden kann. Die Aufteilung in `LeverEntity` (Träger) und Kind-Entity (Griff) ist daher verbindlich. Gleiches gilt für Forscher und Kameras: Kopf bzw. Kameragehäuse sind eigene Kind-Entities, damit sie unabhängig gedreht werden können.

---

## 7. Technische und konzeptionelle Entscheidungen

| Thema | Entscheidung |
|---|---|
| Darstellung | Stufe A: Mixed Reality. Stufe B: `.progressive` Immersion (20–100 %, Start 100 %) mit Labor-Umgebung; per Digital Crown zur echten Umgebung zurückblendbar |
| Projektbasis | Bestehendes `Minigolf_Simulator.xcodeproj` |
| Deployment Target | visionOS 26.0 (bereits im Projekt gesetzt) |
| Platzierung | Relativ zum Immersive-Space-Ursprung (Bodenhöhe unter dem Nutzer, Blick entlang −Z); Setup unter `setupRoot` |
| Fortbewegung | Spieler bleibt stehen, die Bahn bewegt sich: Nach jedem Schlag gleitet sie, bis der Ball wieder vor dem Spieler liegt (Loch geradeaus). Glaskasten, Labor und Wandbildschirm wandern mit; der Hebel bleibt spielerbezogen |
| Bahnen | Drei Bahnen (Gerade, Hügel mit runder Grundfläche, Boss-Arena) wechseln sich pro Versuch ab; Bestwert pro Bahn. Zum Testen kann `CourseLayout.forcedLayout` eine Bahn erzwingen (Standard: `nil`) |
| Glaskasten | 2 m freie Fläche zwischen Bahn und Glas auf jeder Seite (≈ 4,9 m × 6,6 m × 3,1 m); muss größer bleiben als Ball-Abstand (0,9 m) + Körperfreiraum |
| Hebel | Seitlich vor dem Spieler auf Griffhöhe (~`[0.7, 1.0, -0.6]`); Rotation um X, 0°–60° (Auslösung bei 45°), danach Rückführung |
| Interaktionsart | Hebel: Drag per Hand-Pinch bzw. Maus. Putter: auf dem Gerät Hand-Modus (hängt an der rechten Hand), im Simulator bzw. ohne erkannte Hand Drag |
| Gestenzuordnung | Jede Drag-Geste per `.targetedToEntity(_:)` auf ihr Objekt (Hebelgriff, Putter) beschränkt |
| Auslösung | Winkel ≥ 45°, `hasTriggered` pro Zyklus |
| Reset | Zweiter Hebelzug setzt Setup, Winkel und Zustand zurück – kein extra Button |
| Ballphysik | RealityKit-Physik: Ball dynamisch, Fläche/Banden/Glas statisch, Putter nur als Trigger-Greifbereich; Treffer per Swept-Test, Ballgeschwindigkeit per Code |
| Einlochen | Logische Erkennung (Abstand + Geschwindigkeit) statt echter Lochgeometrie, plus Einsink-Animation |
| Kopplung | Spiellogik → `GameEvent` → Labor/UI; Labor-Komponenten greifen nie direkt in die Spiellogik ein |
| Fun-Feature | Seismischer Putt: ≤ 25 cm, 1× pro Bahn, zählt als Schlag, nicht garantiert erfolgreich |
| 3D-Modelle | Ausschließlich RealityKit-Grundformen; USDZ erst später |
| Testung | Physisches visionOS-Gerät + Simulator mit Maus-Fallback |
| Raumerkennung | Erst in einer späteren Ausbaustufe (nur für einen optionalen Mixed-Modus relevant) |
| Hindernisse | Erst in einer späteren Ausbaustufe |

**Hinweis zur Interaktion:** Greifen, Ziehen, Kollisionsabfragen, Winkelbegrenzung, Schlagimpuls und die Maus-/Trackpad-Variante sind eigene Implementierungsaufgaben und werden nicht automatisch durch das 3D-Modell bereitgestellt. Der bestehende `HoverRotateModifier` dient als Startpunkt.

**Hinweis zur Platzierung (Korrektur):** `AnchorEntity(.camera)` ist auf visionOS **nicht verfügbar**. Stattdessen wird der Immersive-Space-Ursprung als Bezugspunkt genutzt. Dieser liegt **auf dem Boden unter dem Nutzer**, Blickrichtung −Z. Die bisherige Test-Entity bei `[0, -0.15, -1.2]` liegt damit knapp *unter* dem Boden; für Objekte auf Griff- bzw. Augenhöhe wird y ≈ 1,0–1,4 m verwendet. Die Bahn liegt direkt auf dem Boden (y ≈ 0), was für Glaskasten und Laborboden ohnehin ideal ist.

**Hinweis zur Sicherheit:** Beim Schlagen holt der Spieler mit dem Arm aus. Deshalb `.progressive` statt `.full`: Die echte Umgebung bleibt per Digital Crown erreichbar, und der Spieler bleibt real immer an derselben Stelle – beim „Zum-Ball-Ziehen“ bewegt sich nur die virtuelle Welt. Die Größe des Glaskastens (4,9 m × 6,6 m) braucht daher keinen echten Platz im Raum.

---

## 8. Mögliche spätere Erweiterungen

*Die frühere Erweiterung 1 (Ballphysik und Spielmechanik) ist jetzt Teil der geplanten Umsetzung (Phasen 6 und 7).*

### Erweiterung 2 – Raumerkennung
- Reale Umgebung erfassen und Bodenflächen erkennen.
- Geeignete freie Bereiche für die Minigolf-Bahn bestimmen.
- Optionaler Mixed-Modus: Glaskasten und Bahn im echten Raum statt im virtuellen Labor.

### Erweiterung 3 – Modulare Hindernisse
- Verschiedene Hindernistypen als wiederverwendbare Module, passend zum Labor: Erlenmeyerkolben, Förderband, rotierender Magnet, Teleporter-Röhren.
- Positionen und Ausrichtungen variieren.
- Kollisionen mit dem Ball berücksichtigen.

### Erweiterung 4 – Automatische Streckengenerierung
- Eine freie Fläche als Grundlage verwenden.
- Start- und Zielposition festlegen.
- Hindernisse passend zum verfügbaren Platz verteilen.
- Sicherstellen, dass die Strecke grundsätzlich spielbar bleibt.

### Erweiterung 5 – Spielkomfort und Präsentation
- Soundeffekte und Musik ausbauen.
- Weitere Bahnen als „Versuchsreihen“ mit Levelwechsel (drei Bahnen gibt es bereits).
- „Rasen anheben“ als zweite Trickschlag-Geste (siehe Phase 9, Variante).
- Animierte USDZ-Forscher, Sprachausgabe der Forscher.
- Gestaltung und visuelle Qualität verbessern.

### Erweiterung 6 – Verfolgungsjagd auf einer Zickzack-Bahn (Idee)
Alternative zum Boss-Level (Variante B aus der Boss-Planung), als eigene weitere Bahn denkbar.

- **Spielidee:** Ein Monster verfolgt den Ball. Der Spieler kann nur schlagen, wenn der Ball liegt – jeder Schlag wird zum Wettlauf. Holt das Monster den Ball ein, frisst es ihn und der Versuch ist verloren. Ziel: das Loch erreichen, bevor das passiert.
- **Bahnform:** keine gerade Bahn, sondern eine lange, **eckige S- bzw. Zickzack-Form** – mehrere gerade Abschnitte, die im rechten Winkel (oder schräg) abknicken. Dadurch passt eine lange Strecke in den bestehenden Glaskasten, und an jeder Ecke muss man über die Bande spielen oder sauber um die Kurve zielen.
- **Technische Punkte:**
  - Bahn aus mehreren rechteckigen Abschnitten zusammensetzen (Fläche + Banden je Abschnitt), mit Innen- und Außenbanden an den Knicken; Banden dürfen sich an den Ecken nicht doppeln, sonst entstehen Kanten, an denen der Ball hängen bleibt.
  - Ball- und Putter-Grenzen sind dann kein einfaches Rechteck mehr: „Aus“-Erkennung und Putter-Begrenzung brauchen eine Prüfung „liegt der Punkt in einem der Abschnitte?“.
  - Das Monster folgt nicht direkt dem Ball (sonst läuft es durch die Banden), sondern einem Pfad entlang der Mittellinie der Abschnitte bis zum Ball.
  - Größe prüfen: Die Bahn muss inklusive 0,9 m Spielerabstand + Körperfreiraum in den Glaskasten passen – sonst Glaskasten/Raum für diese Bahn vergrößern.
  - Wiederverwendbar: Ballphysik, Zum-Ball-Ziehen, Gegner-Logik, Treffer-Erkennung (Monster mit dem Schläger kurz zurückschlagen/betäuben?), Labor-Reaktionen, Scoreboard.
- **Offene Fragen:** Kann man das Monster mit dem Schläger aufhalten (z. B. kurz betäuben)? Was passiert nach dem „Fressen“ – Versuch verloren oder Strafschläge und zurück zum Start?

---

## 9. Definition of Done

### Stufe A – MVP

- [ ] Die bestehende visionOS-App startet ohne Fehler.
- [ ] Die immersive Szene wird geöffnet.
- [ ] Ein großer Hebel erscheint vor dem Spieler auf Griffhöhe.
- [ ] Der Hebel kann auf dem visionOS-Gerät mit der Hand gegriffen werden.
- [ ] Der Hebel lässt sich über Maus-/Trackpad-Drag im Simulator bedienen.
- [ ] Der Hebel lässt sich kontrolliert um die X-Achse ziehen und löst bei 45° aus.
- [ ] Beim Erreichen des Auslösewinkels wird das Setup genau einmal erzeugt.
- [ ] Der Hebel kehrt anschließend in die Ausgangsposition zurück.
- [ ] Spielfläche, Golfschläger, Golfball und Golfloch werden sichtbar und sind unter `setupRoot` sinnvoll positioniert.
- [ ] Ein zweiter Zug entfernt das Setup und setzt den Zustand auf `ready` zurück.

### Stufe B – Ballphysik und Spielmechanik

- [ ] Der Ball lässt sich mit dem Putter auf Gerät und Simulator schlagen.
- [ ] Der Ball rollt plausibel aus und prallt an Banden ab, ohne durchzutunneln.
- [ ] Schläge werden gezählt und auf dem Labor-Monitor angezeigt (inkl. Par und Versuchsnummer).
- [ ] Der nächste Schlag ist erst möglich, wenn der Ball in Ruhe ist.
- [ ] Ein langsamer Ball über dem Loch wird eingelocht; ein zu schneller rollt darüber.
- [ ] Ein Ball, der die Bahn verlässt, wird mit Strafschlag zurückgesetzt.

### Stufe B – Labor-Welt

- [ ] Der Spieler steht in einem sichtbaren Glaskasten innerhalb eines Laborraums.
- [ ] Die 30 Kameras verfolgen sichtbar den Ball.
- [ ] Die 15 Forscher bewegen sich im Idle und reagieren unterscheidbar auf Schlag, Aus, Trickschlag und Einlochen.
- [ ] Die echte Umgebung ist per Digital Crown erreichbar.

### Stufe B – Seismischer Putt

- [ ] Der Hinweis erscheint nur, wenn der Ball in Ruhe und ≤ 25 cm vom Loch entfernt ist.
- [ ] Ein kräftiger Schlag auf den Rasen löst Welle, Rasenlupfer, Partikel und Ballhüpfer aus.
- [ ] Der Trickschlag ist einmal pro Bahn möglich und zählt als Schlag.
- [ ] Normale Schläge lösen den Trickschlag nicht versehentlich aus.

### Gesamt

- [ ] Der komplette Ablauf (Start → Hebel → Spielen → Seismischer Putt → Einlochen → Reset) lässt sich auf Gerät und Simulator beliebig oft vorführen, bei flüssiger Bildrate.

**Priorität:** Zuerst Stufe A vollständig fertigstellen. Danach in dieser Reihenfolge: Ballphysik und Schlagen → Loch und Zählung → Glaskasten mit Monitor → Seismischer Putt → Kameras und Forscher mit Reaktionen. So ist zu jedem Zeitpunkt eine vorführbare Version vorhanden.
