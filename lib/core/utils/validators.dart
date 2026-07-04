/// Validatori di input riutilizzabili lato client.
class Validators {
  Validators._();

  static final RegExp _emailRegExp = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');

  static bool isValidEmail(String email) => _emailRegExp.hasMatch(email.trim());
}
