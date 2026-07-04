import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

class LastMatchdayPage extends StatelessWidget {
  const LastMatchdayPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Dati mockati temporanei
    final List<Map<String, dynamic>> playersScore = [
      {'name': 'Mutti L.', 'votoBase': 6.0, 'bonus': 2.5, 'malus': 0.0, 'totale': 8.5},
      {'name': 'Bobocica M.', 'votoBase': 6.0, 'bonus': 1.0, 'malus': 0.0, 'totale': 7.0},
      {'name': 'Puppo A.', 'votoBase': 6.0, 'bonus': 0.5, 'malus': 0.0, 'totale': 6.5},
      {'name': 'Oyebode J.', 'votoBase': 6.0, 'bonus': 0.0, 'malus': 1.0, 'totale': 5.0},
      {'name': 'Rossi C.', 'votoBase': 6.0, 'bonus': 0.0, 'malus': 0.0, 'totale': 6.0},
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text('Dettaglio Giornata', style: TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w900)),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16.0),
        itemCount: playersScore.length,
        itemBuilder: (context, index) {
          final p = playersScore[index];
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.electricBlue.withValues(alpha:0.1),
                  child: const Icon(Icons.person, color: AppColors.electricBlue),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87)),
                      const SizedBox(height: 4),
                      Text('Voto base: ${p['votoBase']} | Bonus: +${p['bonus']} | Malus: -${p['malus']}', 
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12)
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.electricBlue.withValues(alpha:0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    p['totale'].toString(),
                    style: const TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w900, fontSize: 18),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}