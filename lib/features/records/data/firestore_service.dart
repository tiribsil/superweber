import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/theme_provider.dart';
import '../../game/domain/models/difficulty_level.dart';

class LeaderboardEntry {
  final String uid;
  final String displayName;
  final int score;
  final DifficultyLevel difficulty;

  const LeaderboardEntry({
    required this.uid,
    required this.displayName,
    required this.score,
    required this.difficulty,
  });
}

class FirestoreService {
  final FirebaseFirestore? firestore;
  final FirebaseAuth? auth;
  final SharedPreferences? prefs;

  FirestoreService({this.firestore, this.auth, this.prefs});

  String? get currentUserId => auth?.currentUser?.uid;

  String get _localPlatesKey => 'solved_plates_${currentUserId ?? 'guest'}';

  String _resolvedDisplayName() {
    final user = auth?.currentUser;
    if (user == null) return 'Guest';
    final name = user.displayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final email = user.email?.trim();
    if (email != null && email.isNotEmpty) {
      return email.split('@').first;
    }
    return 'Player ${user.uid.substring(0, user.uid.length.clamp(0, 6))}';
  }

  Future<void> recordSolvedPlate(String plate, int currentScore) async {
    // Always persist locally so solved plates are preserved offline/guest too.
    final localPlates = prefs?.getStringList(_localPlatesKey) ?? <String>[];
    if (!localPlates.contains(plate)) {
      await prefs?.setStringList(_localPlatesKey, [...localPlates, plate]);
    }

    final uid = currentUserId;
    final db = firestore;
    if (uid == null || db == null) return;

    try {
      final userDoc = db.collection('users').doc(uid);
      final batch = db.batch();
      batch.set(userDoc, {
        'email': auth?.currentUser?.email,
        'displayName': _resolvedDisplayName(),
        'lastScore': currentScore,
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      batch.set(userDoc.collection('solved_plates').doc(plate), {
        'plate': plate,
        'solvedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    } catch (_) {
      // Graceful fallback for mock or offline environment
    }
  }

  Future<void> recordFinalScore(
    int score, {
    DifficultyLevel difficulty = DifficultyLevel.intermediate,
  }) async {
    final uid = currentUserId;
    final db = firestore;
    if (uid == null || db == null) return;

    try {
      final userDoc = db.collection('users').doc(uid);
      final leaderDoc = db
          .collection('leaderboard')
          .doc(difficulty.name)
          .collection('entries')
          .doc(uid);
      final displayName = _resolvedDisplayName();

      await db.runTransaction((transaction) async {
        final userSnap = await transaction.get(userDoc);
        final leaderSnap = await transaction.get(leaderDoc);

        final previousHighScore =
            (userSnap.data()?['highScore'] as num?)?.toInt() ?? 0;
        final previousDiffScore =
            (leaderSnap.data()?['score'] as num?)?.toInt() ?? 0;

        transaction.set(userDoc, {
          'email': auth?.currentUser?.email,
          'displayName': displayName,
          'highScore': score > previousHighScore ? score : previousHighScore,
          'highScores': {
            difficulty.name:
                score > previousDiffScore ? score : previousDiffScore,
          },
          'lastScore': score,
          'lastUpdated': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        if (score >= previousDiffScore) {
          transaction.set(leaderDoc, {
            'uid': uid,
            'displayName': displayName,
            'score': score,
            'difficulty': difficulty.name,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      });
    } catch (e) {
      debugPrint('Failed to record final score: $e');
    }
  }

  Future<List<LeaderboardEntry>> getLeaderboard(
    DifficultyLevel difficulty, {
    int limit = 10,
  }) async {
    final db = firestore;
    if (db == null) return [];

    try {
      final snapshot = await db
          .collection('leaderboard')
          .doc(difficulty.name)
          .collection('entries')
          .orderBy('score', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return LeaderboardEntry(
          uid: doc.id,
          displayName: (data['displayName'] as String?) ?? 'Player',
          score: (data['score'] as num?)?.toInt() ?? 0,
          difficulty: difficulty,
        );
      }).toList();
    } catch (e) {
      debugPrint('Failed to load leaderboard for ${difficulty.name}: $e');
      return [];
    }
  }

  Future<List<String>> getSolvedPlates() async {
    final localPlates = prefs?.getStringList(_localPlatesKey) ?? <String>[];
    final uid = currentUserId;
    final db = firestore;
    if (uid == null || db == null) return localPlates;

    try {
      final snapshot = await db
          .collection('users')
          .doc(uid)
          .collection('solved_plates')
          .get();

      final remotePlates = snapshot.docs.map((d) => d.id).toList();
      final merged = <String>{...localPlates, ...remotePlates}.toList();
      if (merged.length != localPlates.length) {
        await prefs?.setStringList(_localPlatesKey, merged);
      }
      return merged;
    } catch (_) {
      return localPlates;
    }
  }

  Future<Map<String, dynamic>> getUserProfile() async {
    final uid = currentUserId;
    final db = firestore;
    if (uid == null || db == null) {
      return {'email': 'convidado@superweber.com', 'highScore': 0};
    }

    try {
      final doc = await db.collection('users').doc(uid).get();
      return doc.data() ?? {'email': auth?.currentUser?.email, 'highScore': 0};
    } catch (_) {
      return {'email': auth?.currentUser?.email ?? 'Usuário', 'highScore': 0};
    }
  }
}

final firestoreServiceProvider = Provider<FirestoreService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  try {
    return FirestoreService(
      firestore: FirebaseFirestore.instance,
      auth: FirebaseAuth.instance,
      prefs: prefs,
    );
  } catch (_) {
    return FirestoreService(prefs: prefs);
  }
});
