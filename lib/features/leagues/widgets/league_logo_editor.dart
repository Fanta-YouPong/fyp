import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import 'league_visuals.dart';

/// Lato massimo dell'immagine inviata al server.
///
/// Uno stemma si disegna a 64 logici, cioè ~200 fisici sui telefoni densi:
/// 512 è già il doppio di quel che serve. Ridurre QUI e non solo lato server
/// è ciò che tiene l'invio sotto il tetto senza far scegliere all'utente una
/// foto «piccola» — dalla galleria escono scatti da 4000 pixel.
const int kLatoMaxLogo = 512;

/// Qualità JPEG dell'immagine ritagliata: sotto l'80 gli angoli morbidi dello
/// stemma iniziano a sporcarsi, sopra il 90 il file cresce senza differenza
/// visibile a questa dimensione.
const int kQualitaLogo = 85;

/// Stemma della lega con i comandi di modifica per owner e admin.
///
/// COSA NON FA: non autorizza niente. [modificabile] governa soltanto la
/// comparsa del comando — chi può cambiare il logo lo decide `setLeagueLogo`,
/// che riverifica il ruolo nella lega a ogni chiamata. Nascondere un pulsante
/// non è una misura di sicurezza, e qui non è usato come tale.
///
/// Durante il caricamento il logo ATTUALE resta visibile sotto l'indicatore:
/// finché il server non conferma, quello è ancora il logo della lega, e
/// sostituirlo subito con l'immagine scelta mostrerebbe come fatto qualcosa
/// che può ancora essere rifiutato.
class LeagueLogoEditor extends StatelessWidget {
  const LeagueLogoEditor({
    super.key,
    required this.name,
    required this.logoUrl,
    required this.modificabile,
    required this.inCorso,
    required this.onImmagineScelta,
    required this.onRimuovi,
    this.size = 64,
  });

  final String name;
  final String? logoUrl;
  final bool modificabile;
  final bool inCorso;
  final ValueChanged<Uint8List> onImmagineScelta;
  final VoidCallback onRimuovi;
  final double size;

  bool get _haLogo => logoUrl != null && logoUrl!.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final stemma = LeagueLogo(name: name, logoUrl: logoUrl, size: size);
    if (!modificabile) return stemma;

    return Semantics(
      button: true,
      label: _haLogo ? 'Cambia lo stemma della lega' : 'Aggiungi uno stemma',
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        // Durante l'invio il comando è spento: un secondo tocco aprirebbe il
        // foglio sopra un caricamento in corso.
        onTap: inCorso ? null : () => _apriMenu(context),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            stemma,
            if (inCorso)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.brandBlue.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              )
            else
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: AppColors.brandBlue,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(context).colorScheme.surface,
                      width: 2,
                    ),
                  ),
                  child: const Icon(
                    Icons.photo_camera_rounded,
                    size: 12,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _apriMenu(BuildContext context) async {
    final azione = await showAppBottomSheet<_AzioneLogo>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Scegli dalla galleria'),
              onTap: () => Navigator.pop(sheetContext, _AzioneLogo.galleria),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('Scatta una foto'),
              onTap: () => Navigator.pop(sheetContext, _AzioneLogo.fotocamera),
            ),
            if (_haLogo)
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(sheetContext).colorScheme.error,
                ),
                title: Text(
                  'Rimuovi lo stemma',
                  style: TextStyle(
                    color: Theme.of(sheetContext).colorScheme.error,
                  ),
                ),
                onTap: () => Navigator.pop(sheetContext, _AzioneLogo.rimuovi),
              ),
          ],
        ),
      ),
    );

    if (azione == null) return;
    if (azione == _AzioneLogo.rimuovi) {
      onRimuovi();
      return;
    }
    if (!context.mounted) return;
    await _scegliImmagine(
      context,
      azione == _AzioneLogo.galleria ? ImageSource.gallery : ImageSource.camera,
    );
  }

  Future<void> _scegliImmagine(
    BuildContext context,
    ImageSource sorgente,
  ) async {
    final scelta = await ImagePicker().pickImage(source: sorgente);
    if (scelta == null) return;
    if (!context.mounted) return;

    // Quadrato imposto qui e non lasciato al server: `LeagueLogo` disegna in
    // un riquadro quadrato con `BoxFit.cover`, quindi un'immagine larga
    // verrebbe comunque tagliata — meglio che a decidere DOVE tagliarla sia
    // chi la sta scegliendo.
    final ritagliata = await ImageCropper().cropImage(
      sourcePath: scelta.path,
      maxWidth: kLatoMaxLogo,
      maxHeight: kLatoMaxLogo,
      compressFormat: ImageCompressFormat.jpg,
      compressQuality: kQualitaLogo,
      aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Ritaglia lo stemma',
          toolbarColor: AppColors.brandBlue,
          toolbarWidgetColor: Colors.white,
          initAspectRatio: CropAspectRatioPreset.square,
          lockAspectRatio: true,
        ),
        IOSUiSettings(
          title: 'Ritaglia lo stemma',
          aspectRatioLockEnabled: true,
        ),
        if (context.mounted)
          WebUiSettings(context: context, presentStyle: WebPresentStyle.page),
      ],
    );
    if (ritagliata == null) return;

    onImmagineScelta(await ritagliata.readAsBytes());
  }
}

enum _AzioneLogo { galleria, fotocamera, rimuovi }
