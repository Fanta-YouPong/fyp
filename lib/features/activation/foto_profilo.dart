import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

/// Come si sceglie la foto profilo: galleria, poi ritaglio quadrato.
///
/// Iniettabile nella pagina di attivazione (`FotoPicker`) perché un widget
/// test non può aprire la galleria; in produzione è [scegliFotoProfilo].
typedef FotoPicker = Future<Uint8List?> Function(BuildContext context);

/// Apre la galleria e il ritaglio; `null` se la persona annulla.
///
/// I colori della barra del ritaglio vengono dal tema e sono letti PRIMA del
/// primo `await`: dopo, il context potrebbe non esistere più.
Future<Uint8List?> scegliFotoProfilo(BuildContext context) async {
  final colori = Theme.of(context).colorScheme;
  final scelta = await ImagePicker().pickImage(source: ImageSource.gallery);
  if (scelta == null) return null;
  if (!context.mounted) return null;

  final ritagliata = await ImageCropper().cropImage(
    sourcePath: scelta.path,
    aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
    uiSettings: [
      AndroidUiSettings(
        toolbarTitle: 'Ritaglia foto',
        toolbarColor: colori.secondary,
        toolbarWidgetColor: colori.onPrimary,
        initAspectRatio: CropAspectRatioPreset.square,
        lockAspectRatio: true,
      ),
      IOSUiSettings(title: 'Ritaglia foto', aspectRatioLockEnabled: true),
      WebUiSettings(context: context, presentStyle: WebPresentStyle.page),
    ],
  );
  if (ritagliata == null) return null;
  return ritagliata.readAsBytes();
}

/// L'avatar toccabile del modulo: cerchio con l'icona «aggiungi foto» finché
/// non c'è un'immagine, poi l'anteprima con il badge di modifica.
class FotoProfiloAvatar extends StatelessWidget {
  const FotoProfiloAvatar({
    super.key,
    required this.bytes,
    required this.onTap,
  });

  final Uint8List? bytes;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Aggiungi foto profilo (facoltativa)',
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          children: [
            CircleAvatar(
              radius: 40,
              backgroundColor: colori.primaryContainer,
              backgroundImage: bytes != null ? MemoryImage(bytes!) : null,
              child: bytes == null
                  ? Icon(
                      Icons.add_a_photo_rounded,
                      size: 30,
                      color: colori.onPrimaryContainer,
                    )
                  : null,
            ),
            if (bytes != null)
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: colori.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.edit, size: 14, color: colori.onPrimary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
