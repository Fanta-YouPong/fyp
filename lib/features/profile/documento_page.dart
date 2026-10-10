import 'package:flutter/material.dart';

import '../../core/services/documenti_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/error_messages.dart';
import '../../core/constants/legal_urls.dart';
import '../../core/widgets/legal_links.dart';
import 'widgets/fasce_explorer.dart';

/// Visualizzatore dei documenti informativi (regolamento, privacy, termini).
///
/// Una pagina sola per tutti e tre: cambiano il titolo e il testo, non il modo
/// di leggerli. Tre pagine quasi identiche avrebbero significato correggere
/// tre volte lo stesso difetto di resa.
class DocumentoPage extends StatefulWidget {
  const DocumentoPage({
    super.key,
    required this.tipo,
    this.service,
    this.apri = apriIndirizzo,
  });

  final TipoDocumento tipo;

  /// Come si apre l'indirizzo pubblico. Iniettabile: i widget test non
  /// aprono browser.
  final ApriIndirizzo apri;

  /// Iniettabile per i test.
  final DocumentiService? service;

  @override
  State<DocumentoPage> createState() => _DocumentoPageState();
}

class _DocumentoPageState extends State<DocumentoPage> {
  late final DocumentiService _service = widget.service ?? DocumentiService();
  late Future<DocumentoInformativo> _future = _service.documento(widget.tipo);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.tipo.titolo)),
      body: FutureBuilder<DocumentoInformativo>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return _vuoto(
              icona: Icons.wifi_off_rounded,
              testo:
                  'Impossibile caricare il documento.\n'
                  '${friendlyError(snap.error!)}',
              azione: Column(
                children: [
                  TextButton(
                    onPressed: () => setState(() {
                      _future = _service.documento(widget.tipo);
                    }),
                    child: const Text('Riprova'),
                  ),
                  ApriSulSito(url: _urlPubblico, apri: widget.apri),
                ],
              ),
            );
          }

          final doc = snap.data!;
          // Non pubblicato ≠ errore: dirlo esplicitamente evita che una
          // pagina bianca venga scambiata per un guasto, e spiega perché.
          // Senza copia in app, l'originale sul sito c'è comunque: in
          // produzione `config/documenti` è mancato fino alla 2.0.1, e le tre
          // voci si aprivano su una frase senza via d'uscita.
          if (!doc.pubblicato) {
            return _vuoto(
              icona: Icons.description_outlined,
              testo:
                  '${doc.titolo} non è ancora disponibile nell\'app.\n'
                  'Puoi leggerlo sul sito.',
              azione: ApriSulSito(url: _urlPubblico, apri: widget.apri),
            );
          }

          return ListView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppLayout.pagePadding,
              vertical: AppSpacing.lg,
            ),
            children: [
              if (doc.versione != null || doc.aggiornatoAl != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Text(
                    _intestazione(doc),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textDisabled,
                    ),
                  ),
                ),
              // Nel regolamento, prima del testo, la spiegazione interattiva
              // delle fasce: è la parte che la prosa spiega peggio.
              if (widget.tipo == TipoDocumento.regolamento) ...[
                const FasceExplorer(),
                const SizedBox(height: AppSpacing.lg),
              ],
              SelectableText(doc.testo, style: const TextStyle(fontSize: 15)),
              const SizedBox(height: AppSpacing.lg),
              // Il rimando all'ORIGINALE. Il testo qui sopra e' una copia di
              // servizio letta da Firestore; la versione pubblicata e
              // versionata vive sul sito, ed e' quella che i documenti legali
              // citano e che il sito mostra a chi si iscrive.
              Align(
                alignment: Alignment.centerLeft,
                child: ApriSulSito(url: _urlPubblico, apri: widget.apri),
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          );
        },
      ),
    );
  }

  /// L'indirizzo pubblico corrispondente al tipo di documento.
  String get _urlPubblico => switch (widget.tipo) {
    TipoDocumento.privacy => kUrlPrivacy,
    TipoDocumento.termini => kUrlTermini,
    TipoDocumento.regolamento => kUrlRegolamento,
  };

  String _intestazione(DocumentoInformativo doc) {
    final parti = <String>[];
    if (doc.versione != null) parti.add('Versione ${doc.versione}');
    if (doc.aggiornatoAl != null) {
      final d = doc.aggiornatoAl!;
      parti.add(
        'aggiornato al ${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}',
      );
    }
    return parti.join(' · ');
  }

  Widget _vuoto({
    required IconData icona,
    required String testo,
    Widget? azione,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icona, size: 48, color: AppColors.textDisabled),
            const SizedBox(height: AppSpacing.md),
            Text(testo, textAlign: TextAlign.center),
            if (azione != null) azione,
          ],
        ),
      ),
    );
  }
}
