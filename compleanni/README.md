# Compleanni

App Flutter per salvare le date di compleanno e collegarle al calendario del
telefono con un evento che **si ripete automaticamente ogni anno**. Così il
promemoria non va più creato a mano anno per anno.

Funziona con:

- **Android Calendar** (Google Calendar, calendari locali e gli altri account
  presenti sul telefono);
- **Apple Calendar** su iPhone e iPad, tramite EventKit e i calendari iCloud;
- **versione web** per iPhone/iPad senza IPA: si usa da Safari o Chrome e
  scarica un file `.ics` da aprire nel Calendario di Apple (o Google Calendar).

## Funzionalità

- Inserimento di nome, data e note facoltative.
- Anno di nascita facoltativo: l'app mostra anche quanti anni compie.
- Elenco dei prossimi compleanni, ordinato per giorni mancanti.
- Evento **tutto il giorno** nel calendario scelto, con ricorrenza annuale.
- Promemoria configurabile: nessuno, il giorno stesso, 1 giorno, 3 giorni o
  1 settimana prima.
- **Notifica dall'app**: oltre all'evento nel calendario, l'app invia una sua
  notifica annuale all'orario che scegli (predefinito 9:00), con lo stesso
  anticipo del promemoria, anche se il calendario è disattivato.
  Esempio: «1 giorno prima» + orario 22:34 = notifica alle 22:34 del giorno
  prima.
- Scelta del calendario tra quelli scrivibili presenti sul telefono.
- Modifica ed eliminazione del compleanno con rimozione dell'evento dal
  calendario.
- I dati restano sul telefono (`shared_preferences`); il calendario viene
  aggiornato solo quando si salva. Nella versione web si può accedere
  (facoltativo) con Google o con email e password per salvare i compleanni
  anche nel cloud.
- Tema chiaro/scuro automatico e interfaccia in italiano.

Il 29 febbraio viene gestito anche negli anni non bisestili: nel calendario
compare il 28 febbraio, mentre la data salvata nell'app resta il 29 febbraio.

## Come funziona il collegamento

Alla prima aggiunta l'app chiede il permesso di leggere e scrivere nel
calendario. Poi:

1. legge l'elenco dei calendari scrivibili;
2. crea un evento tutto il giorno con regola `FREQ=YEARLY`;
3. aggiunge il promemoria scelto;
4. salva l'identificativo dell'evento nel telefono, per poterlo aggiornare o
   eliminare in seguito.

Su Android viene usato `CalendarContract`; su iOS viene usato `EventKit`.
L'evento resta nel calendario anche se in futuro l'app viene disinstallata.

Sul web non esiste un calendario di sistema accessibile dal browser: l'app
genera un evento identico in un file **`.ics`** (tutto il giorno, `FREQ=YEARLY`
e `VALARM` per il promemoria) e lo fa scaricare dal browser. Aprendo il file su
iPhone, iOS propone di aggiungerlo al Calendario; da lì la ricorrenza annuale
funziona da sola.

## Struttura

```
lib/
  main.dart                         avvio e tema
  models/compleanno.dart            modello e calcolo del prossimo compleanno
  services/birthday_repository.dart salvataggio locale
  services/calendar_service.dart    ponte verso Android Calendar / Apple Calendar / web
  services/notification_service.dart ponte per le notifiche locali annuali
  services/cloud_service.dart       account e backup cloud (web, Android, iPhone)
  services/cloud_auth_*.dart        accesso cloud (web/auth.js, nativo, stub)
  services/pbkdf2.dart              PBKDF2-SHA256 per la password (Android/iPhone)
  services/ics_builder.dart         generazione del file .ics per la versione web
  services/ics_download_*.dart      download del file .ics nel browser
  screens/home_screen.dart          elenco e prossimo compleanno
  screens/birthday_form_screen.dart inserimento, calendario e promemoria
  widgets/birthday_card.dart        scheda del compleanno
  theme/app_theme.dart              colori chiaro/scuro
android/.../CalendarBridge.kt       CalendarContract (Android)
android/.../NotificationBridge.kt   notifiche locali annuali (AlarmManager)
ios/Runner/AppDelegate.swift        EventKit (Apple Calendar) e notifiche locali
web/                                PWA: index.html, manifest e icone
```

## Compilare l'APK Android

L'APK viene compilato da GitHub Actions al push nella cartella `compleanni/`:

1. apri **Actions** → workflow **Build Compleanni APK**;
2. apri l'ultima esecuzione verde;
3. scarica l'artifact **compleanni-apk**;
4. installa `app-release.apk` sul telefono.

In alternativa, per avere un link diretto alla Release:

```bash
git tag compleanni-v1.1.0
git push origin compleanni-v1.1.0
```

Il workflow allega `app-release.apk` alla Release **Compleanni compleanni-v1.1.0**,
scaricabile dalla scheda **Releases** del repository.

L'APK è firmato con la chiave release salvata nei secret di GitHub; senza
quella chiave usa la chiave di debug.

In locale, con Flutter installato:

```bash
cd compleanni
flutter pub get
flutter test
flutter build apk --release
```

## Versione web per iPhone (senza IPA)

Il workflow **Pubblica Compleanni Web** compila `flutter build web` al push su
`main` e pubblica l'app su GitHub Pages.

**Una tantum:** nel repository apri **Settings → Pages** e imposta **Source** su
**GitHub Actions**.

Indirizzo dell'app:

```
https://ameerspamm.github.io/salvadanaio/
```

Da iPhone:

1. apri l'indirizzo con **Safari** (o Chrome);
2. aggiungi un compleanno e attiva **Aggiungi al calendario**;
3. premi **Salva compleanno**: il browser scarica un file `compleanno-....ics`;
4. apri il file dai download: iOS mostra **Aggiungi tutto al calendario**;
5. conferma: l'evento si ripete ogni anno con il promemoria scelto.

Per averla come icona sulla schermata Home: **Condividi → Aggiungi a Home**.

### Notifiche sul web (iPhone)

Su iPhone le notifiche push funzionano solo con iOS 16.4 o successivo, se
l'app è aggiunta alla schermata Home e aperta dall'icona. Su Android e
desktop funzionano nel browser.

1. aggiungi l'app alla schermata Home e aprila dall'icona;
2. modifica o crea un compleanno e attiva **Notifica dall'app**;
3. scegli l'orario e premi **Salva compleanno**;
4. consenti le notifiche quando il browser lo chiede.

Le notifiche sono inviate dal Worker Cloudflare in `push_worker/`
(indirizzo `https://compleanni-push.ameerspamm.workers.dev`). Il Worker gira ogni
5 minuti, legge le sottoscrizioni e i compleanni dal KV
`compleanni-push` e manda la push nel giorno e all'ora scelti.

**Una tantum per pubblicare il Worker:** imposta in GitHub **Settings →
Secrets and variables → Actions**:

| Secret | Valore |
| --- | --- |
| `CLOUDFLARE_API_TOKEN` | token API Cloudflare con permesso Workers e KV |
| `CLOUDFLARE_ACCOUNT_ID` | ID dell'account Cloudflare |
| `VAPID_PRIVATE_KEY` | chiave privata VAPID (43 caratteri base64url) |
| `SESSIONE_SEGRETO` | stringa casuale per firmare le sessioni di accesso |
| `GOOGLE_CLIENT_SECRET` | segreto client OAuth di Google (facoltativo) |

La chiave pubblica VAPID è in `web/web_push.js` e in `wrangler.toml`. Senza
i secret obbligatori il workflow salta il deploy con un avviso.

### Accesso e backup nel cloud (web, Android e iPhone)

Nel sito e nell'app Android/iPhone, sotto il prossimo compleanno compare la
scheda **Salva i compleanni nel cloud**. L'accesso è facoltativo: senza
accesso l'app funziona come prima e i dati restano sul dispositivo.

- **Accedi con Google**: redirect OAuth gestito dal Worker Cloudflare sul web;
  sull'app Android/iPhone l'app usa `google_sign_in` e manda l'id_token al
  Worker, che lo verifica con l'endpoint tokeninfo di Google
  (`POST /accedi-google-nativo`).
- **Accedi con email**: registrazione e accesso con email e password (almeno
  8 caratteri). La password non viene inviata al server: il browser calcola
  un hash PBKDF2-SHA256 e manda solo il risultato. La sessione è un token
  firmato (HMAC-SHA256) salvato nel browser, valido 180 giorni.
- Con l'accesso attivo i compleanni vengono copiati nel KV del Worker. Il
  pulsante di sincronizzazione nella scheda **Cloud attivo** riporta sul
  telefono le modifiche fatte da un altro dispositivo.
- «Accedi con Apple» non è disponibile: sul web richiede l'abbonamento Apple
  Developer (a pagamento).

**Per attivare l'accesso con Google (gratis):**

1. apri [Google Cloud Console](https://console.cloud.google.com/) e crea un
   progetto (o usa uno esistente);
2. in **API e servizi → Schermata di consenso OAuth** scegli **Esterno**,
   inserisci il nome dell'app e una email di supporto; puoi lasciare l'app in
   modalità **Test** e aggiungere la tua email tra gli utenti di prova;
3. in **API e servizi → Credenziali** crea un **ID client OAuth** di tipo
   **Applicazione web**;
4. in **URI di reindirizzamento autorizzati** aggiungi
   `https://ameerspamm.github.io/salvadanaio/`;
5. copia **ID client** e **Segreto client**: metti l'ID client in
   `compleanni/push_worker/wrangler.toml` (`GOOGLE_CLIENT_ID`) e il segreto
   nel secret GitHub `GOOGLE_CLIENT_SECRET` (il workflow lo copia nel
   Worker).

Senza `GOOGLE_CLIENT_ID` e `GOOGLE_CLIENT_SECRET` il pulsante Google mostra
un avviso e resta disponibile l'accesso con email e password.

**Per l'accesso con Google nell'APK Android** serve un client OAuth di tipo
**Android** nello stesso progetto Google Cloud:

1. **Google Auth Platform → Client** (o **API e servizi → Credenziali**) →
   **Crea client** → tipo **Android**;
2. nome: `Compleanni Android`;
3. **Nome del pacchetto**: `com.khalifa.compleanni`;
4. **Impronta SHA-1**: `05:2C:56:21:0A:C6:E0:2E:F6:11:83:18:B0:F9:DB:2D:55:2C:16:92`
   (chiave release di `.signing/compleanni-release.p12`);
5. premi **Crea**. Il client Android non ha segreti da copiare: l'app usa il
   client web come `serverClientId`.

L'accesso con email e password nell'APK funziona senza configurazione Google.
I compleanni si sincronizzano fra app e web usando lo stesso account
(Google o email).

Test del Worker in locale (Node 20):

```bash
cd compleanni/push_worker
node --test test/
```

La compilazione locale della versione web è possibile con Flutter installato:

```bash
cd compleanni
flutter pub get
flutter test
flutter build web --release --base-href /salvadanaio/
```

## Compilare per iPhone / Apple Calendar

Serve un Mac con Xcode. Il workflow **Build Compleanni iOS** verifica la
compilazione su macOS, ma produce un `.app` **non firmato**: per installarlo
su un iPhone serve la firma con il proprio team Apple.

```bash
cd compleanni
flutter pub get
open ios/Runner.xcworkspace
```

In Xcode scegli il team di sviluppo in **Signing & Capabilities**, collega
l'iPhone e premi Run. In alternativa:

```bash
flutter build ios --release
```

La descrizione del permesso calendario è già presente in
`ios/Runner/Info.plist` (`NSCalendarsFullAccessUsageDescription` e
`NSCalendarsUsageDescription`).

## Test

```bash
cd compleanni
flutter test
```

I test coprono il calcolo delle date (incluso il 29 febbraio), il salvataggio
locale, il ponte con il calendario e le schermate principali.
