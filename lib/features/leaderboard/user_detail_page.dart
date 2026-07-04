import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/models/user_model.dart';
import '../../core/models/player_model.dart';
import '../../core/theme/app_colors.dart';

class UserDetailPage extends StatelessWidget {
  final UserModel user;

  const UserDetailPage({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(user.teamName, style: const TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w900)),
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: Column(
        children: [
          // 1. Header Info Allenatore
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha:0.03), blurRadius: 8, offset: const Offset(0, 4))],
              ),
              child: Row(
                children: [
                  const Icon(Icons.account_circle_rounded, size: 60, color: AppColors.electricBlue),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Mister: ${user.username}', style: const TextStyle(color: Colors.black87, fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text('Punteggio: ${user.punteggioTotale.toStringAsFixed(1)} PT', 
                           style: const TextStyle(color: AppColors.electricBlue, fontSize: 16, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Rosa Giocatori', style: TextStyle(color: Colors.grey.shade600, fontSize: 14, fontWeight: FontWeight.w600)),
            ),
          ),
          
          // 2. Lista Giocatori del Roster
          Expanded(
            child: user.roster.isEmpty
                ? Center(child: Text('Questa squadra non ha ancora completato il mercato.', style: TextStyle(color: Colors.grey.shade500)))
                : FutureBuilder<QuerySnapshot>(
                    future: FirebaseFirestore.instance.collection('players').where('isActive', isEqualTo: true).get(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator(color: AppColors.electricBlue));
                      }
                      if (snapshot.hasError || !snapshot.hasData) {
                        return const Center(child: Text('Errore nel caricamento della rosa', style: TextStyle(color: AppColors.rubberRed)));
                      }
                      
                      final allPlayers = snapshot.data!.docs.map((doc) => PlayerModel.fromFirestore(doc)).toList();
                      final rosterPlayers = allPlayers.where((p) => user.roster.contains(p.id)).toList();
                      
                      rosterPlayers.sort((a, b) {
                        int cmp = a.categoria.compareTo(b.categoria);
                        if (cmp == 0) cmp = b.prezzo.compareTo(a.prezzo);
                        return cmp;
                      });

                      return ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        itemCount: rosterPlayers.length,
                        itemBuilder: (context, index) {
                          final player = rosterPlayers[index];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8.0),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundImage: NetworkImage(player.avatarUrl),
                                  backgroundColor: AppColors.electricBlue.withValues(alpha:0.1),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(player.nome, style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                                      Text('Cat: ${player.categoria}ª ${player.sesso}', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                                    ],
                                  ),
                                ),
                                Text('${player.prezzo} CR', style: const TextStyle(color: AppColors.metallicGold, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}