import 'dart:js_interop';

@JS('open')
external JSAny? _apri(JSString indirizzo, JSString destinazione);

/// Apre l'informativa sulla privacy in una nuova scheda del browser.
Future<void> apriInformativaPrivacy() async {
  try {
    _apri('privacy.html'.toJS, '_blank'.toJS);
  } catch (_errore) {
    // Niente da fare.
  }
}

/// Apre i termini di servizio in una nuova scheda del browser.
Future<void> apriTerminiServizio() async {
  try {
    _apri('termini.html'.toJS, '_blank'.toJS);
  } catch (_errore) {
    // Niente da fare.
  }
}
