/// Testi del CALENDARIO UFFICIALE FANTAGIORNATE FYP 2026/27.
///
/// Date, scadenze e tipo di ogni giornata NON stanno qui: arrivano da
/// `fantagiornate/{gNN}`, scritte dall'importer del calendario (gestfyp,
/// CF-001 §2), e restano l'unica fonte runtime. Il dataset importato però non
/// porta le parole che il calendario pubblicato usa per dire *che cosa si
/// gioca* — «Campionati a squadre», «Torneo assoluto», «inclusa la V giornata
/// di Serie A1 M…» — e senza di esse la pagina Calendario mostrava venti righe
/// indistinguibili.
///
/// La voce vale SOLO se la giornata cade nel giorno previsto dal calendario
/// pubblicato: [dataInizio] è la chiave insieme al numero. Se l'organizzazione
/// sposta una giornata o se ne carica una di un'altra stagione con lo stesso
/// numero, la descrizione sparisce invece di raccontare l'evento sbagliato. Un
/// documento che porta i campi `evento`/`nota` vince comunque su questa
/// tabella (vedi `FantagiornataModel.titoloEvento`).
class VoceCalendario {
  const VoceCalendario({
    required this.numero,
    required this.anno,
    required this.mese,
    required this.giorno,
    required this.evento,
    this.nota,
  });

  final int numero;

  /// Giorno d'inizio previsto (ora italiana), chiave insieme a [numero].
  final int anno;
  final int mese;
  final int giorno;

  /// Che cosa si gioca: «Campionati a squadre», «Torneo assoluto»…
  final String evento;

  /// Precisazione del calendario, quando c'è: le giornate di serie incluse.
  final String? nota;

  /// Confronto sul giorno ITALIANO, non su quello del telefono.
  ///
  /// `dataInizio` è la mezzanotte di Roma (22:00 o 23:00 UTC del giorno
  /// prima): letto con il fuso del dispositivo, un telefono impostato su UTC
  /// vedrebbe il giorno precedente e la voce non combacerebbe mai. Spostare
  /// l'istante UTC di tre ore riporta la mezzanotte di Roma dentro il suo
  /// giorno con l'ora legale e con quella solare.
  bool _stessoGiorno(DateTime d) {
    final roma = d.toUtc().add(const Duration(hours: 3));
    return roma.year == anno && roma.month == mese && roma.day == giorno;
  }
}

const String _squadre = 'Campionati a squadre';

/// Le venti fantagiornate della stagione 2026/27, nell'ordine del calendario.
const List<VoceCalendario> kCalendarioFyp202627 = [
  VoceCalendario(numero: 1, anno: 2026, mese: 10, giorno: 10, evento: _squadre),
  VoceCalendario(numero: 2, anno: 2026, mese: 10, giorno: 17, evento: _squadre),
  VoceCalendario(
    numero: 3,
    anno: 2026,
    mese: 11,
    giorno: 2,
    evento: _squadre,
    nota: 'Incluse la V giornata di Serie A1 M e la IV di Serie A1 F',
  ),
  VoceCalendario(
    numero: 4,
    anno: 2026,
    mese: 11,
    giorno: 14,
    evento: _squadre,
    nota: 'Inclusa la III giornata di Serie A2 F',
  ),
  VoceCalendario(numero: 5, anno: 2026, mese: 11, giorno: 21, evento: _squadre),
  VoceCalendario(
    numero: 6,
    anno: 2026,
    mese: 12,
    giorno: 4,
    evento: 'Tornei nazionali di categoria',
  ),
  VoceCalendario(numero: 7, anno: 2026, mese: 12, giorno: 12, evento: _squadre),
  VoceCalendario(
    numero: 8,
    anno: 2026,
    mese: 12,
    giorno: 16,
    evento: _squadre,
    nota:
        'Incluse la VII giornata di Serie A1 M, la VII di Serie A1 F '
        'e la V di Serie A2 F',
  ),
  VoceCalendario(
    numero: 9,
    anno: 2027,
    mese: 1,
    giorno: 3,
    evento: 'Torneo nazionale 4ª, 5ª e 6ª categoria',
  ),
  VoceCalendario(numero: 10, anno: 2027, mese: 1, giorno: 16, evento: _squadre),
  VoceCalendario(numero: 11, anno: 2027, mese: 1, giorno: 30, evento: _squadre),
  VoceCalendario(
    numero: 12,
    anno: 2027,
    mese: 2,
    giorno: 6,
    evento: _squadre,
    nota: 'Inclusa la II giornata di ritorno di Serie A2 F',
  ),
  VoceCalendario(
    numero: 13,
    anno: 2027,
    mese: 2,
    giorno: 12,
    evento: 'Torneo assoluto',
  ),
  VoceCalendario(numero: 14, anno: 2027, mese: 2, giorno: 20, evento: _squadre),
  VoceCalendario(
    numero: 15,
    anno: 2027,
    mese: 2,
    giorno: 26,
    evento: 'Campionati italiani giovanili U21 e U19',
  ),
  VoceCalendario(
    numero: 16,
    anno: 2027,
    mese: 3,
    giorno: 6,
    evento: _squadre,
    nota: 'Inclusa la IV giornata di ritorno di Serie A2 F',
  ),
  VoceCalendario(
    numero: 17,
    anno: 2027,
    mese: 3,
    giorno: 13,
    evento: 'Campionati italiani 3ª, 2ª e 1ª categoria',
  ),
  VoceCalendario(numero: 18, anno: 2027, mese: 4, giorno: 10, evento: _squadre),
  VoceCalendario(numero: 19, anno: 2027, mese: 4, giorno: 17, evento: _squadre),
  VoceCalendario(
    numero: 20,
    anno: 2027,
    mese: 5,
    giorno: 17,
    evento: 'Campionati italiani 6ª, 5ª e 4ª categoria',
  ),
];

/// La voce del calendario pubblicato per la giornata [numero] che inizia il
/// giorno [dataInizio], o `null` se numero e giorno non corrispondono.
VoceCalendario? voceCalendarioUfficiale(int numero, DateTime? dataInizio) {
  if (dataInizio == null) return null;
  for (final voce in kCalendarioFyp202627) {
    if (voce.numero == numero && voce._stessoGiorno(dataInizio)) return voce;
  }
  return null;
}
