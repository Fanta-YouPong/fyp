// LESSICO VIETATO NEI TESTI DELL'APP (#56).
//
// L'ingresso nell'app si chiama ISCRIZIONE, e vale per chi ha completato la
// procedura sul sito. L'app non nomina pagamenti, acquisti, abbonamenti,
// donazioni, Stripe, cifre in euro né la ragione sociale: quei fatti vivono
// sul sito, e un testo che li richiama qui è un errore di lessico prima che di
// contenuto.
//
// La prova legge le STRINGHE LETTERALI di `lib/` — non i commenti, non gli
// identificatori — perché sono le sole che una persona può leggere sullo
// schermo. Le interpolazioni (`$nome`, `${a.b}`) vengono tolte prima del
// confronto: `'$acquistati atleti'` mostra un numero, non la parola.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Ciò che nessun testo dell'app deve contenere.
final RegExp kLessicoVietato = RegExp(
  r'acquist|pagat|pagament|abbonament|donazion|stripe|€|youpong asd',
  caseSensitive: false,
);

/// Le SOLE eccezioni, per file, come sottostringa esatta del letterale.
///
/// Ognuna deve restare in uso: la prova fallisce anche se un'eccezione non
/// serve più, così l'elenco non cresce per inerzia.
///
/// «acquisti» qui è il lessico del MERCATO FANTASY — quanti allenatori hanno
/// un atleta in rosa — non un pagamento: è il nome del campo Firestore
/// (`skAcquisti`, `stats.acquisti`) e dell'etichetta che lo mostra. Cambiare
/// l'etichetta è una scelta di prodotto da fare a parte; cambiare il campo è
/// un cambio di schema in gestfyp.
const Map<String, List<String>> kEccezioni = {
  'lib/features/top_players/services/top_players_repository.dart': [
    'skAcquisti',
  ],
  'lib/features/top_players/models/top_player_row.dart': ['acquisti'],
  'lib/features/top_players/top_players_page.dart': ['Più acquistati'],
  'lib/features/home/home_dashboard.dart': ['più acquistati e schierati'],
};

/// Estrae i letterali stringa di un sorgente Dart, saltando commenti di riga
/// e di blocco. Gestisce `'`, `"`, le triple, il prefisso `r` e gli escape.
List<String> letteraliStringa(String sorgente) {
  final out = <String>[];
  var i = 0;
  final n = sorgente.length;
  while (i < n) {
    final c = sorgente[i];
    // Commenti.
    if (c == '/' && i + 1 < n && sorgente[i + 1] == '/') {
      final fine = sorgente.indexOf('\n', i);
      i = fine == -1 ? n : fine + 1;
      continue;
    }
    if (c == '/' && i + 1 < n && sorgente[i + 1] == '*') {
      final fine = sorgente.indexOf('*/', i + 2);
      i = fine == -1 ? n : fine + 2;
      continue;
    }
    if (c == "'" || c == '"') {
      final raw = i > 0 && sorgente[i - 1] == 'r';
      final tripla = i + 2 < n && sorgente[i + 1] == c && sorgente[i + 2] == c;
      final delim = tripla ? c * 3 : c;
      var j = i + delim.length;
      final buf = StringBuffer();
      while (j < n) {
        if (!raw && sorgente[j] == r'\' && j + 1 < n) {
          buf.write(sorgente[j + 1]);
          j += 2;
          continue;
        }
        if (sorgente.startsWith(delim, j)) break;
        buf.write(sorgente[j]);
        j++;
      }
      out.add(buf.toString());
      i = j + delim.length;
      continue;
    }
    i++;
  }
  return out;
}

/// Toglie le interpolazioni: `${...}` e `$identificatore`.
String senzaInterpolazioni(String s) => s
    .replaceAll(RegExp(r'\$\{[^}]*\}'), '')
    .replaceAll(RegExp(r'\$[A-Za-z_]\w*'), '');

void main() {
  final sorgenti = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('lo scanner riconosce stringhe, escape, raw e commenti', () {
    const esempio = r"""
      // 'commento con acquisto'
      final a = 'Ciao $nome';
      final b = "L'altra \"riga\"";
      /* 'blocco' */
      final c = r'raw\n';
      final d = '''tripla 'interna' ''';
    """;
    expect(letteraliStringa(esempio), [
      r'Ciao $nome',
      'L\'altra "riga"',
      r'raw\n',
      "tripla 'interna' ",
    ]);
    expect(senzaInterpolazioni(r'Hai $n su ${a.b} atleti'), 'Hai  su  atleti');
  });

  test('nessun testo dell\'app nomina pagamenti, acquisti o abbonamenti', () {
    final violazioni = <String>[];
    for (final f in sorgenti) {
      final path = f.path.replaceAll('\\', '/');
      final ammesse = kEccezioni[path] ?? const [];
      for (final letterale in letteraliStringa(f.readAsStringSync())) {
        final testo = senzaInterpolazioni(letterale);
        if (!kLessicoVietato.hasMatch(testo)) continue;
        if (ammesse.any(testo.contains)) continue;
        violazioni.add('$path: "$testo"');
      }
    }
    expect(
      violazioni,
      isEmpty,
      reason: 'lessico vietato (#56):\n${violazioni.join('\n')}',
    );
  });

  test('ogni eccezione è ancora in uso', () {
    for (final voce in kEccezioni.entries) {
      final file = File(voce.key);
      expect(file.existsSync(), isTrue, reason: voce.key);
      final letterali = letteraliStringa(file.readAsStringSync());
      for (final ammessa in voce.value) {
        expect(
          letterali.any((l) => l.contains(ammessa)),
          isTrue,
          reason: '"$ammessa" non serve più in ${voce.key}: toglila',
        );
      }
    }
  });
}
