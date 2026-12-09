# Salvadanaio

App Android in Flutter per tenere traccia di entrate e uscite, con salvataggio
permanente dei dati sul telefono (`shared_preferences`).

## Funzionalità

- **Saldo totale** in alto, con riepilogo di entrate e uscite.
- Due pulsanti grandi: **Entrata (+)** e **Uscita (−)**.
- Schermata di inserimento con:
  - importo numerico (accetta virgola o punto);
  - motivo selezionabile tra **Paghetta, Regalo, Spesa, Altro** oppure scritto
    a mano;
  - data automatica (oggi), modificabile con il calendario.
- **Lista cronologica** dei movimenti (dal più recente), in **verde** le entrate
  e in **rosso** le uscite, con motivo, data, importo ed eliminazione
  (icona cestino o swipe verso sinistra, con conferma).
- **Salvataggio permanente** su telefono tramite `shared_preferences`
  (i movimenti sono serializzati in JSON).
- Tema chiaro/scuro automatico.

## Struttura

```
lib/
  main.dart                        avvio dell'app
  models/movimento.dart            modello dati di un movimento
  services/movimenti_repository.dart  persistenza su shared_preferences
  screens/home_screen.dart         saldo, pulsanti, lista
  screens/aggiungi_movimento_screen.dart  inserimento entrata/uscita
  widgets/movimento_tile.dart      riga della lista
  theme/app_theme.dart             colori e tema
android/                           progetto Android (Gradle, manifest, icone)
.github/workflows/build-apk.yml    compilazione APK su GitHub Actions
```

## Compilare l'APK senza Flutter sul PC

Il workflow `.github/workflows/build-apk.yml` compila l'APK **direttamente su
GitHub**, ad ogni push:

1. installa Java 21 e Flutter (canale `stable`);
2. esegue `flutter pub get`;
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
- Versione: `1.0.0+1` (modificabile in `pubspec.yaml`)
