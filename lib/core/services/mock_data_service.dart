import 'package:cloud_firestore/cloud_firestore.dart';

class MockDataService {
  static Future<void> generateMockUsersAndLineups() async {
    final firestore = FirebaseFirestore.instance;

    print('⏳ Recupero giocatori per formare le rose...');
    // 1. Recupera almeno 25 giocatori attivi per creare formazioni valide
    final playersSnapshot = await firestore
        .collection('players')
        .where('isActive', isEqualTo: true)
        .limit(25)
        .get();
        
    if (playersSnapshot.docs.length < 25) {
      print('❌ Errore: Servono almeno 25 giocatori nel DB per generare le rose.');
      return;
    }

    final playerIds = playersSnapshot.docs.map((doc) => doc.id).toList();
    final titolariIds = playerIds.sublist(0, 11);
    final panchinaIds = playerIds.sublist(11, 16); // 5 panchinari
    final rosterIds = playerIds; // tutti e 25

    final batch = firestore.batch();

    print('⏳ Generazione di 55 utenti in corso...');
    // 2. Genera 55 utenti (da 1 a 55)
    for (int i = 1; i <= 55; i++) {
      final userId = 'mock_user_$i';
      final userRef = firestore.collection('users').doc(userId);
      final lineupRef = userRef.collection('lineups').doc('current');

      // Punteggi da 155 a 101. 
      // I primi 50 entreranno in classifica, gli ultimi 5 no.
      final punteggio = 155.0 - i;

      batch.set(userRef, {
        'email': 'mock$i@test.com',
        'username': 'Mister Mock $i',
        'teamName': 'F.C. Mock $i',
        'punteggioTotale': punteggio,
        'role': 'user',
        'roster': rosterIds,
        'rosterCompletato': true,
        'hasSeenOnboarding': true,
      });

      batch.set(lineupRef, {
        'titolari': titolariIds,
        'panchina': panchinaIds,
      });
    }

    // 3. Esegui il batch
    print('⏳ Scrittura su Firestore...');
    await batch.commit();
    print('✅ 55 Utenti mock generati con successo con relative formazioni!');
  }
}