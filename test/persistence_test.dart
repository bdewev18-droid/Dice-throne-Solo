import 'package:dice_throne_survie/main.dart';
import 'package:dice_throne_survie/supabase_service.dart';
import 'package:dice_throne_survie/history_repository.dart';
import 'package:dice_throne_survie/data/enemy_profile_repository.dart';
import 'package:dice_throne_survie/models/enemy_profile.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  group('Persistence Serialization Tests', () {
    test('GameRecord toSupabase encodes correctly', () {
      final now = DateTime.now();
      final record = GameRecord(
        id: null, // should not be in toSupabase (added by SupabaseService)
        hero: HeroType.alchemist,
        mode: SurvivalMode.mediumFixed,
        date: now,
        isVictory: true,
        score: 125,
        healthRemaining: 15,
        bossHealthRemaining: 0,
      );

      final map = record.toSupabase();
      
      expect(map['hero'], equals('alchemist'));
      expect(map['mode'], equals('mediumFixed'));
      expect(map['played_at'], equals(now.toUtc().toIso8601String()));
      expect(map['is_victory'], isTrue);
      expect(map['score'], equals(125));
      expect(map['health_remaining'], equals(15));
      expect(map['boss_health_remaining'], equals(0));
      expect(map.containsKey('id'), isFalse);
    });

    test('GameRecord fromSupabase decodes correctly', () {
      final nowStr = DateTime.now().toIso8601String();
      final map = {
        'id': 'db-uuid-1234',
        'hero': 'benjamin',
        'mode': 'mediumRandom',
        'played_at': nowStr,
        'is_victory': false,
        'score': 10,
        'health_remaining': 0,
        'boss_health_remaining': 5,
      };

      final record = GameRecord.fromSupabase(map);
      
      expect(record.id, equals('db-uuid-1234'));
      expect(record.hero, equals(HeroType.benjamin));
      expect(record.mode, equals(SurvivalMode.mediumRandom));
      expect(record.date.toIso8601String(), equals(nowStr));
      expect(record.isVictory, isFalse);
      expect(record.score, equals(10));
      expect(record.healthRemaining, equals(0));
      expect(record.bossHealthRemaining, equals(5));
    });

    test('GameRecord fromSupabase handles nulls gracefully', () {
      final map = <String, dynamic>{}; // Empty map (bad data)
      final record = GameRecord.fromSupabase(map);
      
      expect(record.id, isNull);
      expect(record.hero, equals(HeroType.alchemist)); // fallback
      expect(record.mode, equals(SurvivalMode.mediumFixed)); // fallback
      expect(record.isVictory, isFalse); // fallback
      expect(record.score, equals(0));
    });
  });

  group('HistoryRepository Tests', () {
    late FakeSupabaseService fakeSupabase;
    final Map<String, String> fakeStorage = {};

    setUp(() {
      fakeSupabase = FakeSupabaseService();
      SupabaseService.instance = fakeSupabase;
      
      const channel = MethodChannel('dt_solo_quest/active_adventure');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        final args = call.arguments as Map<dynamic, dynamic>?;
        final key = args?['key'] as String?;
        if (call.method == 'read') {
          return fakeStorage[key];
        } else if (call.method == 'write') {
          fakeStorage[key!] = args?['value'] as String;
          return null;
        } else if (call.method == 'clear') {
          fakeStorage.remove(key);
          return null;
        }
        return null;
      });
    });

    test('add record offline falls back to local cache, load online fetches from db', () async {
      final record = GameRecord(
        hero: HeroType.alchemist,
        mode: SurvivalMode.mediumFixed,
        date: DateTime.now(),
        isVictory: true,
        score: 125,
        healthRemaining: 15,
        bossHealthRemaining: 0,
      );
      
      final saved = await HistoryRepository.instance.add(record);
      expect(saved.id, isNull); // Offline, so no server ID is assigned
      
      // Load offline, should return local cache containing the record
      final offlineLoaded = await HistoryRepository.instance.load();
      expect(offlineLoaded.length, equals(1));
      
      fakeSupabase.setSignedIn();
      final onlineLoaded = await HistoryRepository.instance.load();
      
      // Since simulatedDb is empty, online load overwrites cache with empty db
      expect(onlineLoaded.length, equals(0)); 
    });

    test('add record online syncs to db and returns with ID', () async {
      fakeSupabase.setSignedIn();
      
      final record = GameRecord(
        hero: HeroType.alchemist,
        mode: SurvivalMode.mediumFixed,
        date: DateTime.now(),
        isVictory: true,
        score: 125,
        healthRemaining: 15,
        bossHealthRemaining: 0,
      );
      
      final saved = await HistoryRepository.instance.add(record);
      expect(saved.id, isNotNull); 
      expect(fakeSupabase.simulatedDb.length, equals(1));
    });

    test('EnemyNode applyJson non-regression: passives are correctly updated', () async {
      await EnemyProfileRepository.load();
      final config = const SurvivalConfig(mode: SurvivalMode.free, targetScore: 100);
      final state = AdventureState(hero: HeroType.barbare, config: config);
      
      // Inject a fake passive to the first enemy to simulate a reused instance
      final enemy = state.enemies.first;
      enemy.passives = const [MinionPassive(text: 'Leaked passive')];
      
      // Call applyJson simulating a restore to 'fee' which has NO passives
      enemy.applyJson({
        'id': enemy.id,
        'profileKey': 'fee',
      });
      
      // If the bug is present, this will fail because passives wasn't updated
      expect(enemy.passives.isEmpty, isTrue, reason: 'Passives should be cleared when restoring to Fee');
    });

    test('AppSettings.load restores remote defeated_enemies when local storage is empty', () async {
      fakeStorage.clear();
      AppSettings.instance.resetForTesting();
      fakeSupabase.setSignedIn();
      fakeSupabase.userMetadata = {
        'defeated_enemies': ['goblin', 'orc'],
      };

      await AppSettings.instance.load();

      expect(
        AppSettings.instance.defeatedEnemyKeys,
        containsAll(['goblin', 'orc']),
      );
    });

    test('AppSettings.syncFromSupabase merges metadata, combat logs and boss history', () async {
      fakeStorage.clear();
      AppSettings.instance.resetForTesting();
      await EnemyProfileRepository.load();
      fakeSupabase.setSignedIn();
      fakeSupabase.userMetadata = {
        'defeated_enemies': ['goblin'],
      };
      fakeSupabase.victoryCombatLogs = [
        {'enemy_key': 'rat', 'enemy_name': 'Rat'},
        {'enemy_key': null, 'enemy_name': 'Ourokhor'},
      ];

      await AppSettings.instance.syncFromSupabase(
        historyRecords: [
          GameRecord(
            hero: HeroType.barbare,
            date: DateTime(2026, 11, 10),
            score: 100,
            mode: SurvivalMode.naraxus,
            isVictory: true,
            bossKey: 'naraxus',
          ),
        ],
      );

      expect(
        AppSettings.instance.defeatedEnemyKeys,
        containsAll(['goblin', 'rat', 'ourokhor', 'naraxus']),
      );
      expect(
        fakeSupabase.lastUpdatedDefeatedEnemies,
        containsAll(['goblin', 'rat', 'ourokhor', 'naraxus']),
      );
    });

    test('AppSettings.markEnemyDefeated preserves remote defeated_enemies before syncing', () async {
      fakeStorage.clear();
      AppSettings.instance.resetForTesting();
      await AppSettings.instance.load(); // loaded while signed out (empty)

      // User signs in asynchronously later with existing remote bestiary
      fakeSupabase.setSignedIn();
      fakeSupabase.userMetadata = {
        'defeated_enemies': ['goblin', 'orc'],
      };

      await AppSettings.instance.markEnemyDefeated('slime');

      expect(
        AppSettings.instance.defeatedEnemyKeys,
        containsAll(['goblin', 'orc', 'slime']),
      );
      expect(
        fakeSupabase.lastUpdatedDefeatedEnemies,
        containsAll(['goblin', 'orc', 'slime']),
      );
    });

  });
}


class FakeSupabaseService implements SupabaseService {
  AuthSession _session = const AuthSession(status: AuthStatus.signedOut);
  Map<String, dynamic>? userMetadata;
  List<Map<String, dynamic>> victoryCombatLogs = [];
  Set<String>? lastUpdatedDefeatedEnemies;

  void setSignedIn() {
    _session = const AuthSession(status: AuthStatus.signedIn, userId: 'test-user-id');
  }

  @override
  Stream<AuthSessionEvent> get sessionStream => const Stream.empty();

  @override
  AuthSession currentSession() => _session;

  List<Map<String, dynamic>> simulatedDb = [];

  @override
  Future<void> syncOnboardingFlag({
    required bool hidePhysicalRequirements,
  }) async {}

  @override
  Future<List<Map<String, dynamic>>> fetchHistory() async => simulatedDb;

  @override
  Future<String?> insertRecord(Map<String, dynamic> record) async {
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    record['id'] = id;
    simulatedDb.insert(0, record);
    return id;
  }

  @override
  Future<bool> deleteRecord(String id) async {
    simulatedDb.removeWhere((r) => r['id'] == id);
    return true;
  }

  @override
  Future<void> initialize() async {}
  @override
  Future<AuthSession> signInWithGoogle() async => _session;
  @override
  Future<AuthSession> signInAnonymously() async => _session;
  @override
  Future<void> signOut() async {}
  @override
  Future<void> updateHeroCollection(Set<String> heroNames) async {}
  @override
  Future<void> updateDefeatedEnemies(Set<String> enemyKeys) async {
    lastUpdatedDefeatedEnemies = Set<String>.from(enemyKeys);
    userMetadata = {
      ...?userMetadata,
      'defeated_enemies': enemyKeys.toList()..sort(),
    };
  }
  @override
  Map<String, dynamic>? get currentUserMetadata => userMetadata;
  @override
  Future<List<Map<String, dynamic>>> fetchVictoryCombatLogs() async =>
      victoryCombatLogs;
  @override
  Future<void> saveCombatRunLog({
    required String hero,
    required String? enemyKey,
    required String enemyName,
    required String enemyRank,
    required String mode,
    required String outcome,
    required bool hasAiBug,
    required int deselectCount,
    required Map<String, dynamic> runLogJson,
  }) async {}
  @override
  Future<void> submitCommunityEnemyProposal({
    required String enemyType,
    String? minionRank,
    required String name,
    String? description,
    required String imageMode,
    String? imageValue,
    int? hp,
    int? cp,
    required bool cpInfinite,
    String? attacksText,
    String? passivesText,
    String? defenseText,
  }) async {}
  @override
  Future<void> syncPlayerProfile({
    required String pseudo,
    required String genericId,
    required String countryCode,
    required String favoriteHero,
    required bool shareStats,
  }) async {}
  @override
  Future<List<Map<String, dynamic>>> fetchPublicPlayerProfiles() async =>
      const [];
  @override
  Future<List<Map<String, dynamic>>> fetchPublicGameRecords() async => const [];
  @override
  Future<bool> createClanOnServer({
    required String clanId,
    required String name,
    required String ownerPseudo,
    required String countryCode,
    required String favoriteHero,
  }) async =>
      true;
  @override
  Future<Map<String, dynamic>?> joinClanOnServer({
    required String clanId,
    required String pseudo,
    required String countryCode,
    required String favoriteHero,
  }) async =>
      null;
  @override
  Future<List<Map<String, dynamic>>> fetchUserClansWithMembers() async =>
      const [];
  @override
  Future<bool> updateClanMemberStatusOnServer({
    required String clanId,
    required String memberUserId,
    required String status,
  }) async =>
      true;
}
