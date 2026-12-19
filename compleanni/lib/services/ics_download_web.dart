import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Scarica il file `.ics` tramite il browser.
///
/// Su iPhone il file compare nei download di Safari: aprendolo si aggiunge
/// l'evento al Calendario, con ricorrenza annuale e promemoria.
void scaricaFileIcs(String contenuto, String nomeFile) {
  final blob = web.Blob(
    <JSAny>[contenuto.toJS].toJS,
    web.BlobPropertyBag(type: 'text/calendar;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);

  final collegamento = web.HTMLAnchorElement();
  collegamento.href = url;
  collegamento.download = nomeFile;
  collegamento.style.setProperty('display', 'none');

  web.document.body?.appendChild(collegamento);
  collegamento.click();
  collegamento.remove();

  // Lascia il tempo al browser di avviare il download prima di liberare
  // l'URL temporaneo.
  unawaited(
    Future<void>.delayed(const Duration(minutes: 1), () {
      web.URL.revokeObjectURL(url);
    }),
  );
}
