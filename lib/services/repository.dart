import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/movimento.dart';
import '../models/partita.dart';
import '../models/salvadanaio.dart';

/// Persistenza locale (shared_preferences) di salvadanai, movimenti
/// e partite arbitrate.
class Repository {
  Repository._(this._preferenze);

  static const String _chiaveSalvadanai = 'salvadanaio.salvadanai.v1';
  static const String _chiaveMovimenti = 'salvadanaio.movimenti.v2';
  static const String _chiavePartite = 'salvadanaio.partite.v1';

  /// Chiave usata dalla versione 1 dell'app (movimenti senza salvadanaio).
  static const String _chiaveMovimentiLegacy = 'salvadanaio.movimenti.v1';

  static const String _idSalvadanaioPrincipale = 'salvadanaio-principale';

  final SharedPreferences _preferenze;

  static Future<Repository> crea() async {
    final repository = Repository._(await SharedPreferences.getInstance());
    await repository._migraDallaVersione1();
    return repository;
  }

  /// Legge salvadanai, movimenti e partite, ordinando movimenti e partite
  /// dal più recente.
  ({List<Salvadanaio> salvadanai, List<Movimento> movimenti, List<Partita> partite})
      carica() {
    final movimenti = _leggiMovimenti();
    _ordina(movimenti);
    return (
      salvadanai: _leggiSalvadanai(),
      movimenti: movimenti,
      partite: caricaPartite(),
    );
  }

  /// Partite arbitrate, dalla più recente alla più vecchia.
  List<Partita> caricaPartite() {
    final partite = _leggiPartite();
    partite.sort((a, b) => b.data.compareTo(a.data));
    return partite;
  }

  List<Movimento> movimentiDi(String salvadanaioId) {
    final movimenti = _leggiMovimenti()
      ..removeWhere((movimento) => movimento.salvadanaioId != salvadanaioId);
    _ordina(movimenti);
    return movimenti;
  }

  Future<void> salva({
    required List<Salvadanaio> salvadanai,
    required List<Movimento> movimenti,
  }) async {
    _ordina(movimenti);
    await _preferenze.setString(
      _chiaveSalvadanai,
      jsonEncode(salvadanai.map((s) => s.toJson()).toList()),
    );
    await _preferenze.setString(
      _chiaveMovimenti,
      jsonEncode(movimenti.map((m) => m.toJson()).toList()),
    );
  }

  Future<void> aggiungiSalvadanaio(Salvadanaio salvadanaio) async {
    final dati = carica();
    await salva(
      salvadanai: <Salvadanaio>[...dati.salvadanai, salvadanaio],
      movimenti: dati.movimenti,
    );
  }

  Future<void> aggiornaSalvadanaio(Salvadanaio salvadanaio) async {
    final dati = carica();
    await salva(
      salvadanai: dati.salvadanai
          .map((s) => s.id == salvadanaio.id ? salvadanaio : s)
          .toList(),
      movimenti: dati.movimenti,
    );
  }

  /// Elimina un salvadanaio insieme a tutti i suoi movimenti.
  Future<void> eliminaSalvadanaio(String salvadanaioId) async {
    final dati = carica();
    await salva(
      salvadanai: dati.salvadanai
          .where((s) => s.id != salvadanaioId)
          .toList(),
      movimenti: dati.movimenti
          .where((m) => m.salvadanaioId != salvadanaioId)
          .toList(),
    );
  }

  Future<void> aggiungiMovimento(Movimento movimento) async {
    final dati = carica();
    await salva(
      salvadanai: dati.salvadanai,
      movimenti: <Movimento>[...dati.movimenti, movimento],
    );
  }

  Future<void> eliminaMovimento(String movimentoId) async {
    final dati = carica();
    await salva(
      salvadanai: dati.salvadanai,
      movimenti: dati.movimenti.where((m) => m.id != movimentoId).toList(),
    );
  }

  Future<void> aggiungiPartita(Partita partita) async {
    final partite = caricaPartite()..add(partita);
    await salvaPartite(partite);
  }

  Future<void> aggiornaPartita(Partita partita) async {
    final partite = caricaPartite()
        .map((p) => p.id == partita.id ? partita : p)
        .toList();
    await salvaPartite(partite);
  }

  Future<void> eliminaPartita(String partitaId) async {
    final partite = caricaPartite()
        .where((p) => p.id != partitaId)
        .toList();
    await salvaPartite(partite);
  }

  Future<void> salvaPartite(List<Partita> partite) async {
    partite.sort((a, b) => b.data.compareTo(a.data));
    await _preferenze.setString(
      _chiavePartite,
      jsonEncode(partite.map((p) => p.toJson()).toList()),
    );
  }

  /// Se trova i movimenti salvati dalla versione 1 (senza salvadanaio),
  /// li sposta in un salvadanaio "Salvadanaio principale".
  Future<void> _migraDallaVersione1() async {
    final grezzo = _preferenze.getString(_chiaveMovimentiLegacy);
    if (grezzo == null || grezzo.isEmpty) {
      return;
    }

    final legacy = _decodificaMovimenti(grezzo);
    if (legacy.isEmpty) {
      await _preferenze.remove(_chiaveMovimentiLegacy);
      return;
    }

    var salvadanai = _leggiSalvadanai();
    if (salvadanai.isEmpty) {
      salvadanai = <Salvadanaio>[
        const Salvadanaio(
          id: _idSalvadanaioPrincipale,
          nome: 'Salvadanaio principale',
          colore: 0xFF2E7D32,
        ),
      ];
    }

    final idPrincipale = salvadanai.first.id;
    final movimenti = _leggiMovimenti()
      ..addAll(
        legacy.map(
          (m) => Movimento(
            id: m.id,
            importo: m.importo,
            motivo: m.motivo,
            data: m.data,
            isEntrata: m.isEntrata,
            salvadanaioId: idPrincipale,
          ),
        ),
      );

    await salva(salvadanai: salvadanai, movimenti: movimenti);
    await _preferenze.remove(_chiaveMovimentiLegacy);
  }

  List<Salvadanaio> _leggiSalvadanai() {
    final grezzo = _preferenze.getString(_chiaveSalvadanai);
    if (grezzo == null || grezzo.isEmpty) {
      return <Salvadanaio>[];
    }
    try {
      return (jsonDecode(grezzo) as List<dynamic>)
          .map(
            (elemento) => Salvadanaio.fromJson(
              Map<String, dynamic>.from(elemento as Map<dynamic, dynamic>),
            ),
          )
          .toList();
    } catch (_) {
      return <Salvadanaio>[];
    }
  }

  List<Movimento> _leggiMovimenti() {
    final grezzo = _preferenze.getString(_chiaveMovimenti);
    if (grezzo == null || grezzo.isEmpty) {
      return <Movimento>[];
    }
    return _decodificaMovimenti(grezzo);
  }

  List<Partita> _leggiPartite() {
    final grezzo = _preferenze.getString(_chiavePartite);
    if (grezzo == null || grezzo.isEmpty) {
      return <Partita>[];
    }
    try {
      return (jsonDecode(grezzo) as List<dynamic>)
          .map(
            (elemento) => Partita.fromJson(
              Map<String, dynamic>.from(elemento as Map<dynamic, dynamic>),
            ),
          )
          .toList();
    } catch (_) {
      return <Partita>[];
    }
  }

  List<Movimento> _decodificaMovimenti(String grezzo) {
    try {
      return (jsonDecode(grezzo) as List<dynamic>)
          .map(
            (elemento) => Movimento.fromJson(
              Map<String, dynamic>.from(elemento as Map<dynamic, dynamic>),
            ),
          )
          .toList();
    } catch (_) {
      return <Movimento>[];
    }
  }

  void _ordina(List<Movimento> movimenti) {
    movimenti.sort((a, b) => b.data.compareTo(a.data));
  }
}
