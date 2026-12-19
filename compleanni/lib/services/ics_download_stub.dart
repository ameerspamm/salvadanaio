/// Implementazione usata fuori dal web.
///
/// Su Android e iOS il calendario viene aggiornato direttamente, quindi il
/// download del file `.ics` non serve e non deve mai essere chiamato.
void scaricaFileIcs(String contenuto, String nomeFile) {
  throw UnsupportedError(
    'Il download del file .ics è disponibile solo nella versione web.',
  );
}
