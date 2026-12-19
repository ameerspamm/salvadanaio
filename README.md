# App Salvadanaio e Compleanni

Questo repository contiene due app Flutter separate:

- **Salvadanaio** (questa cartella): entrate, uscite, salvadanai e partite.
- **Compleanni** (`compleanni/`): date di compleanno collegate ad Android
  Calendar e Apple Calendar, con evento ricorrente ogni anno. C'è anche la
  **versione web** per iPhone/iPad senza IPA. Vedi
  [`compleanni/README.md`](compleanni/README.md).

Download di Compleanni:
- **APK Android**: scheda **Actions** → workflow **Build Compleanni APK** →
  artifact `compleanni-apk` (oppure scheda **Releases** con un tag
  `compleanni-v*`).
- **Web per iPhone**: <https://ameerspamm.github.io/salvadanaio/> (una tantum:
  **Settings → Pages → Source: GitHub Actions**).

---

# Salvadanaio

App Android in Flutter per tenere traccia di entrate e uscite, con **più
salvadanai** (Risparmio, Telefono, Vacanza…) e una sezione dedicata ai
**compensi da arbitro**. I dati restano sul telefono (`shared_preferences`).

## Funzionalità

- **Più salvadanai**, ognuno con nome, colore e saldo proprio: uno per il
  risparmio, uno per il telefono, ecc.
- La **home mostra solo l'elenco dei salvadanai**, senza il totale complessivo
  di tutti: si apre il singolo salvadanaio per vedere i suoi dati.
- **Dettaglio del salvadanaio** con saldo, entrate, uscite e movimenti. Quando
  il saldo è **negativo** la scheda del saldo diventa **rossa**.
- Due pulsanti grandi nel dettaglio: **Entrata (+)** e **Uscita (−)**.
- Schermata di inserimento con:
  - importo numerico (accetta virgola o punto);
  - motivo selezionabile tra **Paghetta, Stipendio, Regalo, Spesa, Partita,
    Altro** oppure scritto a mano;
  - data automatica (oggi), modificabile con il calendario.
- **Dettaglio salvadanaio** con saldo, pulsanti e lista cronologica dei
  movimenti (verde le entrate, rosso le uscite). Eliminazione con cestino o
  swipe, con conferma. Rinomina ed eliminazione del salvadanaio dal menu.
- **Sezione Arbitro**: elenco delle partite con data, descrizione e compenso.
  Ogni partita può essere segnata come **ricevuta** o **da ricevere**; in alto
  i totali di compensi, ricevuti e ancora da ricevere, con filtri dedicati.
  Tocca una partita per modificarla, scorri per eliminarla.
- **Migrazione automatica** dei movimenti della versione 1 in un salvadanaio
  "Salvadanaio principale".
- Tema chiaro/scuro automatico.

## Struttura

```
lib/
  main.dart                             avvio dell'app
  models/movimento.dart                 modello di un movimento
  models/salvadanaio.dart               modello di un salvadanaio
  models/partita.dart                   modello di una partita arbitrata
  services/repository.dart              persistenza su shared_preferences
  screens/home_screen.dart              saldo totale, pulsanti, salvadanai
  screens/salvadanaio_screen.dart       dettaglio e movimenti del salvadanaio
  screens/arbitro_screen.dart           partite, compensi e stato pagamenti
  screens/aggiungi_movimento_screen.dart  inserimento entrata/uscita
  widgets/                              schede, righe e dialoghi riutilizzabili
  theme/app_theme.dart                  colori e tema
android/                                progetto Android (Gradle, manifest, icone)
.github/workflows/build-apk.yml         compilazione APK su GitHub Actions
```

## Compilare l'APK senza Flutter sul PC

Il workflow `.github/workflows/build-apk.yml` compila l'APK **direttamente su
GitHub**, ad ogni push:

1. installa Java 21 e Flutter (canale `stable`);
2. esegue `flutter pub get` e `flutter test`;
3. esegue `flutter build apk --release`;
4. pubblica il file `app-release.apk` come **Artifact** del run.

Per scaricare l'APK:

1. carica il progetto su GitHub;
2. apri la scheda **Actions** → workflow **Build APK**;
3. apri l'ultima esecuzione (verde);
4. in fondo, sezione **Artifacts**, scarica **salvadanaio-apk**;
5. estrai lo zip e installa `app-release.apk` sul telefono
   (serve abilitare "Installa da origini sconosciute").

L'APK è firmato con la chiave di debug, quindi si installa e funziona
normalmente, ma non è adatto alla pubblicazione sul Play Store.

## Sviluppo locale (opzionale)

Con Flutter installato:

```bash
flutter pub get
flutter run          # su un dispositivo o emulatore collegato
flutter build apk --release
```

## Note

- `applicationId`: `com.khalifa.salvadanaio`
- Versione: `2.0.0+2` (modificabile in `pubspec.yaml`)
