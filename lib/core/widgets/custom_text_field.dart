import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'dismiss_keyboard.dart';

/// Campo di testo condiviso dei form: stile dal tema (InputDecorationTheme),
/// toggle visibilità per le password, helper text opzionale per i requisiti.
class CustomTextField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool isPassword;
  final TextInputType keyboardType;
  final String? helperText;

  /// Tasto azione della tastiera. Con [TextInputAction.next] il focus passa al
  /// campo successivo, con [TextInputAction.done] la tastiera si chiude: da
  /// impostare esplicitamente perché dipende dalla posizione nel form, che il
  /// campo da solo non conosce.
  final TextInputAction textInputAction;

  /// Invocata quando l'utente preme il tasto azione. Sull'ultimo campo di un
  /// form si passa qui la stessa funzione del pulsante di invio, così premere
  /// "Fatto" fa ciò che l'utente si aspetta invece di non fare nulla.
  final VoidCallback? onSubmitted;

  const CustomTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    this.isPassword = false,
    this.keyboardType = TextInputType.text,
    this.helperText,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
  });

  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField> {
  late bool _obscureText;

  @override
  void initState() {
    super.initState();
    _obscureText = widget.isPassword;
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      obscureText: _obscureText,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      // `next` sposta il focus da sé; su ogni altra azione la tastiera va
      // chiusa a mano, altrimenti resta aperta sopra il form appena inviato.
      onSubmitted: (_) {
        if (widget.textInputAction != TextInputAction.next) chiudiTastiera();
        widget.onSubmitted?.call();
      },
      decoration: InputDecoration(
        labelText: widget.label,
        helperText: widget.helperText,
        prefixIcon: Icon(widget.icon, color: AppColors.textSecondary),
        // Toggle "mostra/nascondi" solo per i campi password.
        suffixIcon: widget.isPassword
            ? IconButton(
                icon: Icon(
                  _obscureText
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: AppColors.textSecondary,
                ),
                tooltip: _obscureText ? 'Mostra password' : 'Nascondi password',
                onPressed: () {
                  setState(() => _obscureText = !_obscureText);
                },
              )
            : null,
      ),
    );
  }
}
