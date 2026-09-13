/// Converte un errore tecnico in un messaggio leggibile dall'utente.
///
/// I servizi rilanciano già Exception con testi user-friendly; qui togliamo
/// il prefisso "Exception: " e neutralizziamo i casi rimasti tecnici.
String friendlyError(Object error) {
  var message = error.toString();
  if (message.startsWith('Exception: ')) {
    message = message.substring('Exception: '.length);
  }
  // Messaggi grezzi non pensati per l'utente (stack, codici, inglese tecnico):
  // meglio un fallback onesto che un dump. Il confronto su «firebase» e'
  // senza maiuscole: `AuthService` rilancia «Errore Firebase (codice): …» per
  // i codici che non conosce, e con la F maiuscola quel testo arrivava
  // intatto all'utente (#50).
  final looksTechnical =
      message.toLowerCase().contains('firebase') ||
      message.contains('cloud_firestore') ||
      message.contains('[') && message.contains(']') && message.contains('/') ||
      message.length > 180;
  if (looksTechnical) {
    return 'Si è verificato un errore. Controlla la connessione e riprova.';
  }
  return message;
}
