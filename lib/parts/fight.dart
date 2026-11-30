part of '../main.dart';

int combatDiceAnimationSeconds = 0;

class FightPage extends StatefulWidget {
  const FightPage({
    required this.adventure,
    required this.historyRecords,
    required this.enemyId,
    required this.onChanged,
    required this.onPauseExit,
    required this.onAbandon,
    this.secondaryEnemyId,
    this.onFinished,
    this.onGameOverHome,
    this.onGameOverHistory,
    super.key,
  });

  final AdventureState adventure;
  final List<GameRecord> historyRecords;
  final int enemyId;
  final int? secondaryEnemyId;
  final VoidCallback onChanged;
  final VoidCallback onPauseExit;
  final VoidCallback onAbandon;
  final VoidCallback? onFinished;
  final VoidCallback? onGameOverHome;
  final VoidCallback? onGameOverHistory;

  @override
  State<FightPage> createState() => _FightPageState();
}

class _FightStepSnapshot {
  const _FightStepSnapshot({
    required this.phase,
    required this.upkeepApplied,
    required this.heroUpkeepApplied,
    required this.heroHp,
    required this.heroCp,
    required this.heroTokens,
    required this.enemyHp,
    required this.enemyCp,
    required this.enemyTokens,
    required this.attackValue,
    required this.defenseValue,
    required this.attackUndefendable,
    required this.returnDamage,
    required this.returnDamageUndefendable,
    required this.lifeSteal,
    required this.loseHp,
    required this.enemyHeal,
    this.secondaryEnemyHeal = 0,
    required this.cpSteal,
    this.battleDiscardCards = 0,
    this.battleDiscardPositiveToken = false,
    required this.heroAttackCount,
    required this.heroAttackTotal,
    required this.lastHeroAttack,
    required this.lastBattleOutcomeMessage,
    required this.extraDiceOutcomeMessage,
    required this.battleHeroTokens,
    required this.battleMinionTokens,
    required this.battleNotes,
    required this.dice,
    required this.diceToRoll,
    required this.rollCount,
    required this.editMode,
    required this.rerollOneMode,
    required this.editingDieId,
    required this.specialAttackMode,
    required this.druidFormRolledThisUpkeep,
    required this.heroRealityWarpThisAttack,
    required this.minionRealityWarpThisAttack,
    required this.heroSilenceThisAttack,
    required this.minionSilenceThisAttack,
    this.ourokhorPoisonGauge = 0,
    this.ourokhorTriggeredMilestones = const {},
  });

  final CombatPhase phase;
  final bool upkeepApplied;
  final bool heroUpkeepApplied;
  final int heroHp;
  final int heroCp;
  final List<String> heroTokens;
  final int enemyHp;
  final int enemyCp;
  final List<String> enemyTokens;
  final int attackValue;
  final int defenseValue;
  final bool attackUndefendable;
  final int returnDamage;
  final bool returnDamageUndefendable;
  final int lifeSteal;
  final int loseHp;
  final int enemyHeal;
  final int secondaryEnemyHeal;
  final int cpSteal;
  final int battleDiscardCards;
  final bool battleDiscardPositiveToken;
  final int heroAttackCount;
  final int heroAttackTotal;
  final int lastHeroAttack;
  final String lastBattleOutcomeMessage;
  final String extraDiceOutcomeMessage;
  final List<String> battleHeroTokens;
  final List<String> battleMinionTokens;
  final List<String> battleNotes;
  final List<_DieSnapshot> dice;
  final int diceToRoll;
  final int rollCount;
  final bool editMode;
  final bool rerollOneMode;
  final int? editingDieId;
  final bool specialAttackMode;
  final bool druidFormRolledThisUpkeep;
  final bool heroRealityWarpThisAttack;
  final bool minionRealityWarpThisAttack;
  final bool heroSilenceThisAttack;
  final bool minionSilenceThisAttack;
  final int ourokhorPoisonGauge;
  final Set<int> ourokhorTriggeredMilestones;
}

class _DieSnapshot {
  const _DieSnapshot({
    required this.id,
    required this.value,
    required this.reserved,
    required this.settled,
    required this.rollTick,
  });

  final int id;
  final int? value;
  final bool reserved;
  final bool settled;
  final int rollTick;
}

class _FightPageState extends State<FightPage> {
  final Random _random = Random();
  final ScrollController _combatScrollController = ScrollController();
  final GlobalKey _attackRulesKey = GlobalKey();
  final GlobalKey _defenseRulesKey = GlobalKey();
  final GlobalKey _diceSectionKey = GlobalKey();
  final GlobalKey _extraDicePhaseKey = GlobalKey();
  final List<GameDie> _dice = [];
  int _diceToRoll = 6;
  int _rollCount = 0;
  bool _editMode = false;
  bool _rerollOneMode = false;
  int? _editingDieId;
  late CombatPhase _phase;
  bool _upkeepApplied = false;
  bool _heroUpkeepApplied = false;
  bool _heroCoalTriggered = false;
  bool _minionCoalTriggered = false;
  bool _heroDisarmSkippedIncome = false;
  bool _minionDisarmSkippedIncome = false;
  bool _heroKnockdownSkippedRoll = false;
  bool _minionKnockdownSkippedRoll = false;
  int _influenceRollReduction = 0;
  bool _specialAttackReady = false;
  bool _specialAttackMode = false;
  final bool _aiMode = true;
  bool _showManualExtraDicePhase = false;
  bool _developerMode = AppSettings.instance.developerMode;
  bool _reviewingLog = false;
  final List<Map<String, dynamic>> _combatTimeline = [];
  int _timelineSeq = 0;
  int _aiDeselectBugCount = 0;
  bool _runLogSavedToSupabase = false;
  int _battleAttackValue = 0;
  int _battleDefenseValue = 0;
  bool _battleAttackUndefendable = false;

  bool _battleAttackUndefendableFromWebbed = false;
  bool _smokeBombSuccess = false;
  bool _smokeBombUsed = false;

  bool _windShearActive = false;

  int get _availableWindShearCount {
    final targetList = _phase == CombatPhase.hero
        ? enemy.alterations
        : widget.adventure.alterations;
    return targetList
        .where((t) => _normalizeTokenKey(t).contains('windshear'))
        .length;
  }

  bool get _canUseWindShear {
    if (_windShearActive) return false;
    if (_availableWindShearCount <= 0) return false;
    if (_battleAttackValue <= 0) return false;
    return true;
  }

  void _triggerWindShearAttempt() {
    final targetList = _phase == CombatPhase.hero
        ? enemy.alterations
        : widget.adventure.alterations;
    final idx = targetList.indexWhere(
      (t) => _normalizeTokenKey(t).contains('windshear'),
    );
    if (idx == -1) return;

    setState(() {
      targetList.removeAt(idx);
      _windShearActive = true;
      _battleDefenseValue = (_battleDefenseValue + 2).clamp(0, 99);
      _battleReturnDamage += 2;
      _battleReturnDamageUndefendable = true;
    });
    widget.adventure.log(
      '[TOKEN] Wind Shear activated: +2 DEF and returns 2 undefendable damage.',
    );
    widget.onChanged();
  }

  void _checkAndTriggerWindShearOnEnemy() {
    if (_windShearActive || !mounted) return;
    if (_phase != CombatPhase.hero) return;
    if (_battleAttackValue <= 0) return;
    final idx = enemy.alterations.indexWhere(
      (t) => _normalizeTokenKey(t).contains('windshear'),
    );
    if (idx == -1) return;

    setState(() {
      enemy.alterations.removeAt(idx);
      _windShearActive = true;
      _battleDefenseValue = (_battleDefenseValue + 2).clamp(0, 99);
      _battleReturnDamage += 2;
      _battleReturnDamageUndefendable = true;
    });
    widget.adventure.log(
      '[TOKEN] Minion auto-used Wind Shear: +2 DEF and returns 2 undefendable damage.',
    );
    widget.onChanged();
  }

  bool _heroWebbedConsumedThisPhase = false;
  bool _enemyWebbedConsumedThisPhase = false;

  bool get _minionAutoAccuracy =>
      _phase == CombatPhase.minionAttack &&
      _attackerAccuracyCount > 0 &&
      _battleAttackValue > 0 &&
      !_battleAttackUndefendable &&
      !_battleAttackUndefendableFromWebbed;

  bool get _minionAutoCrit =>
      _phase == CombatPhase.minionAttack &&
      _attackerCritCount > 0 &&
      _battleAttackValue > 0;

  bool get _isCurrentAttackUndefendable {
    if (_battleAttackUndefendable) return true;
    if (_battleAttackUndefendableFromWebbed) return true;
    if (_accuracyUsed) return true;
    if (_minionAutoAccuracy) return true;
    if (_guardBreakSuccess) return true;
    if (_ninjitsuUndefendable) return true;
    return false;
  }

  bool _defenseOnlyCardsUnlocked = false;
  int _battleReturnDamage = 0;
  bool _battleReturnDamageUndefendable = false;
  int _battleLifeSteal = 0;
  int _battleLoseHp = 0;
  int _battleEnemyHeal = 0;
  int _battleSecondaryEnemyHeal = 0;
  int _battleCpSteal = 0;
  int _battleDiscardCards = 0;
  bool _battleDiscardPositiveToken = false;
  bool _battleAttackFailedCompletely = false;
  bool _battleEnemyFled = false;
  bool _handOfTheKingUsedThisTurn = false;
  bool _isApplyingUpkeep = false;
  bool _isApplyingHeroUpkeep = false;
  bool _discipleSummonLevel3 = false;
  int _heroAttackCount = 0;
  int _heroAttackTotal = 0;
  int _lastHeroAttack = 0;
  String _lastBattleOutcomeMessage = '';
  String _extraDiceOutcomeMessage = '';
  List<GameDie>? _lastExtraDice;
  final List<String> _battleHeroTokens = [];
  final List<String> _battleMinionTokens = [];
  List<String> get _currentDisplayHeroTokens {
    final list = List<String>.from(widget.adventure.alterations);
    if (_phase == CombatPhase.hero || _phase == CombatPhase.minionAttack) {
      for (final t in _battleHeroTokens) {
        final rule = TokenCatalogRepository.byLabel(t);
        final max = rule?.maxStack ?? 99;
        final k = _normalizeTokenKey(t);
        final count = list.where((x) => _normalizeTokenKey(x) == k).length;
        if (count < max) {
          list.add(t);
        }
      }
    }
    return list;
  }

  List<String> get _currentDisplayEnemyTokens {
    final list = List<String>.from(enemy.alterations);
    if (_phase == CombatPhase.hero || _phase == CombatPhase.minionAttack) {
      for (final t in _battleMinionTokens) {
        final rule = TokenCatalogRepository.byLabel(t);
        final max = rule?.maxStack ?? 99;
        final k = _normalizeTokenKey(t);
        final count = list.where((x) => _normalizeTokenKey(x) == k).length;
        if (count < max) {
          list.add(t);
        }
      }
    }
    return list;
  }
  final List<String> _battleNotes = [];
  final List<String> _naraxusRollHistory = [];
  bool _diceAnimationPending = false;
  bool _druidFormRolledThisUpkeep = false;
  int _ourokhorPoisonGauge = 0;
  Set<int> _ourokhorTriggeredMilestones = <int>{};
  bool _viseerDefensePassivePending = false;
  bool _viseerRewardGranted = false;
  bool _minionEntangledThisAttack = false;
  bool _minionHexedThisAttack = false;
  bool _heroHexedThisAttack = false;
  bool _heroRealityWarpThisAttack = false;
  bool _minionRealityWarpThisAttack = false;
  bool _heroSilenceThisAttack = false;
  bool _minionSilenceThisAttack = false;
  bool get _isMinionSilenced =>
      _minionSilenceThisAttack ||
      enemy.alterations.any((t) => _normalizeTokenKey(t) == 'silence');
  bool get _isHeroSilenced =>
      _heroSilenceThisAttack ||
      widget.adventure.alterations.any(
        (t) => _normalizeTokenKey(t) == 'silence',
      );
  late int _activeEnemyId = widget.enemyId;
  _FightStepSnapshot? _stepUndo;

  EnemyNode get _primaryEnemy => widget.adventure.enemyById(widget.enemyId);

  EnemyNode? get _secondaryEnemy => widget.secondaryEnemyId == null
      ? null
      : widget.adventure.enemyById(widget.secondaryEnemyId!);

  bool get _hasDualEnemies {
    final secondary = _secondaryEnemy;
    return secondary != null &&
        _primaryEnemy.health > 0 &&
        secondary.health > 0;
  }

  EnemyNode get enemy {
    final secondary = _secondaryEnemy;
    if (secondary != null &&
        _activeEnemyId == secondary.id &&
        secondary.health > 0) {
      return secondary;
    }
    if (_primaryEnemy.health <= 0 &&
        secondary != null &&
        secondary.health > 0) {
      return secondary;
    }
    return _primaryEnemy;
  }

  bool get _canSwitchHeroTarget =>
      _hasDualEnemies && _phase == CombatPhase.heroUpkeep;

  bool get _allFightEnemiesDefeated {
    if (checkAndApplyHydraRevival(_primaryEnemy, onLog: widget.adventure.log)) {
      return false;
    }
    final secondary = _secondaryEnemy;
    if (secondary != null &&
        checkAndApplyHydraRevival(secondary, onLog: widget.adventure.log)) {
      return false;
    }
    return _primaryEnemy.health <= 0 &&
        (secondary == null || secondary.health <= 0);
  }

  bool _combatEnded = false;

  bool get _isRollPhase =>
      _phase == CombatPhase.hero || _phase == CombatPhase.minionAttack;

  bool get _isResolutionMode =>
      _battleEnemyFled ||
      _combatEnded ||
      (!_isRollPhase &&
          (widget.adventure.health <= 0 ||
              ((_isNaraxus || enemy.rank == EnemyRank.naraxus) &&
                  enemy.health <= 0) ||
              _allFightEnemiesDefeated));

  bool get _isNaraxus =>
      enemy.profileKey == 'naraxus' ||
      ((enemy.profileKey == 'ourokhor' || enemy.profileKey == 'kaelen-voss') &&
          enemy.attackPlan.style == MinionAttackStyle.none &&
          enemy.attackPlan.displayRows.isEmpty);

  bool get _isNaraxusHard =>
      _isNaraxus && widget.adventure.config.mode == SurvivalMode.naraxusHard;

  bool _isViseerNode(EnemyNode node) => node.profileKey == 'viseer';

  bool _enemyHasInfiniteCp(EnemyNode node) =>
      node.rank == EnemyRank.naraxus ||
      node.profileKey == 'naraxus' ||
      node.profileKey == 'ourokhor' ||
      _isViseerNode(node);

  @override
  void initState() {
    super.initState();
    enforceTokenStackLimits(widget.adventure.alterations);
    enforceTokenStackLimits(enemy.alterations);
    AppSettings.instance.addListener(_handleAppSettingsChanged);
    for (var i = 0; i < 6; i++) {
      _dice.add(GameDie(id: i));
    }
    _activeEnemyId = widget.enemyId;
    if (_isNaraxus) {
      enemy.alterations.removeWhere((token) => token == 'PremiÃ¨re Frappe');
    }
    _phase = CombatPhase.intro;
    _configureDiceForPhase(autoRollAttack: false);
    _recordTimelineEvent('combat_start');
    if (enemy.profileKey == 'ourokhor') {
      _checkAndTriggerOurokhorMilestones();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _phase != CombatPhase.intro) return;
      _showCombatIntroDialog();
    });
  }

  void _showCombatIntroDialog() {
    CombatIntroDialog.show(
      context,
      adventure: widget.adventure,
      enemy: enemy,
      battleText: _openingAiLines(
        widget.adventure,
        enemy,
        widget.historyRecords,
      ),
      onNext: () {
        if (!mounted || _phase != CombatPhase.intro) return;
        _advancePhase();
      },
    );
  }

  String _currentAiMessage() {
    if (!_aiMode) return '';
    return _aiMessageFor(
      enemy,
      _phase,
      _dice,
      _rollCount,
      widget.adventure,
      widget.historyRecords,
      _lastBattleOutcomeMessage,
      _extraDiceOutcomeMessage,
      _heroAttackCount,
      _lastHeroAttack,
      _heroAttackTotal,
      blindingLightRoll: _blindingLightRoll,
      blindingLightZeroDamage: _blindingLightZeroDamage,
      blindingLightReducedDamage: _blindingLightReducedDamage,
      blindingLightBaseAttack: _blindingLightBaseAttack,
      heroCoalTriggered: _heroCoalTriggered,
      minionCoalTriggered: _minionCoalTriggered,
      heroSilenceActive: _isHeroSilenced,
      minionSilenceActive: _isMinionSilenced,
    );
  }

  String _phaseNarrativeMessage() {
    if (!_aiMode) return '';
    return _aiMessageFor(
      enemy,
      _phase,
      _dice,
      _rollCount,
      widget.adventure,
      widget.historyRecords,
      '',
      _extraDiceOutcomeMessage,
      _heroAttackCount,
      _lastHeroAttack,
      _heroAttackTotal,
      blindingLightRoll: _blindingLightRoll,
      blindingLightZeroDamage: _blindingLightZeroDamage,
      blindingLightReducedDamage: _blindingLightReducedDamage,
      blindingLightBaseAttack: _blindingLightBaseAttack,
      heroCoalTriggered: _heroCoalTriggered,
      minionCoalTriggered: _minionCoalTriggered,
      heroSilenceActive: _isHeroSilenced,
      minionSilenceActive: _isMinionSilenced,
    );
  }

  List<Map<String, dynamic>> _diceSnapshot() {
    final visible = _dice.take(_visibleDiceCount.clamp(0, 6)).toList();
    return [
      for (final d in visible)
        {
          'id': d.id + 1,
          'value': d.value,
          'reserved': d.reserved,
          'locked': d.isLocked,
          'hexed': d.isHexed,
        },
    ];
  }

  void _recordTimelineEvent(
    String type, {
    Map<String, dynamic>? extra,
  }) {
    _timelineSeq++;
    _combatTimeline.add({
      'seq': _timelineSeq,
      'timestamp': DateTime.now().toIso8601String(),
      'type': type,
      'phase': _phase.name,
      'rollCount': _rollCount,
      'maxRolls': _maxRolls,
      'heroHp': widget.adventure.health,
      'heroCp': widget.adventure.combatPoints,
      'enemyHp': enemy.health,
      'enemyCp': enemy.combatPoints,
      'aiMessage': _currentAiMessage(),
      'dice': _diceSnapshot(),
      if (extra != null) ...extra,
    });
  }

  @override
  void dispose() {
    AppSettings.instance.removeListener(_handleAppSettingsChanged);
    _combatScrollController.dispose();
    super.dispose();
  }

  void _handleAppSettingsChanged() {
    if (!mounted) {
      return;
    }
    setState(() => _developerMode = AppSettings.instance.developerMode);
  }

  bool _wasExtraDiceVisible = false;

  @override
  Widget build(BuildContext context) {
    final isExtraDiceVisible =
        _showDruidFormRollPanel ||
        _showBlindExtraDicePhase ||
        _showAiExtraDicePhase;
    if (isExtraDiceVisible && !_wasExtraDiceVisible) {
      _scrollToDiceBottom();
    }
    _wasExtraDiceVisible = isExtraDiceVisible;

    final aiMessage = _currentAiMessage();
    if (_isResolutionMode && !_runLogSavedToSupabase) {
      _runLogSavedToSupabase = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _saveCombatRunLogToSupabase();
      });
    }
    final canAdvancePhase =
        _phase != CombatPhase.minionAttack &&
        (_phase != CombatPhase.hero || _battleAttackValue == 0) &&
        !_needsDruidFormRoll;
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _openPauseDialog();
        }
      },
      child: Scaffold(
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragEnd: (details) {
            final velocity = details.primaryVelocity ?? 0;
            if (velocity < -420) {
              _handleNextStep();
            }
          },
          child: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    Expanded(
                      child: ListView(
                        controller: _combatScrollController,
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        children: [
                          CombatBottomDock(
                            phase: _phase,
                            adventure: widget.adventure,
                            enemy: enemy,
                            primaryEnemy: _primaryEnemy,
                            secondaryEnemy: _secondaryEnemy,
                            upkeepApplied: _upkeepApplied,
                            heroUpkeepApplied: _heroUpkeepApplied,
                            canAdvancePhase: canAdvancePhase,
                            onPhaseChanged: _setPhase,
                            developerMode: _developerMode,
                            onSettings: () => _openSettings(context),
                            onApplyUpkeep: () => _applyUpkeep(),
                            onApplyHeroUpkeep: () => _applyHeroUpkeep(),
                          ),
                          CombatPhaseNarrativeBanner(
                            phase: _phase,
                            adventure: widget.adventure,
                            enemy: enemy,
                            message: _phaseNarrativeMessage(),
                          ),
                          FightStatusPanel(
                            adventure: widget.adventure,
                            enemy: enemy,
                            phase: _phase,
                            heroTokens: _currentDisplayHeroTokens,
                            enemyTokens: _currentDisplayEnemyTokens,
                            naraxusRollHistory: _naraxusRollHistory,
                            onFinish: null,
                            onChanged: _syncAfterTokensChanged,
                            onEditHeroTokens: _editHeroTokens,
                            onEditEnemyTokens: _editEnemyTokens,
                            onHeroTokenRemoved: _onHeroTokenRemoved,
                            onHeroTokenAdded: _onHeroTokenAdded,
                            onEnemyTokenRemoved: _onEnemyTokenRemoved,
                            onEnemyTokenAdded: _onEnemyTokenAdded,
                          ),
                          const SizedBox(height: 12),
                      if (_isResolutionMode && !_reviewingLog)
                        _CombatResolutionPanel(
                          adventure: widget.adventure,
                          enemy: _primaryEnemy,
                          allFightEnemiesDefeated: _allFightEnemiesDefeated,
                          enemyFled: _battleEnemyFled,
                          onHistory: () {
                            if (_primaryEnemy.health <= 0) {
                              widget.adventure.completeCombat(_primaryEnemy);
                            }
                            if (_secondaryEnemy != null && _secondaryEnemy!.health <= 0) {
                              widget.adventure.completeCombat(_secondaryEnemy!);
                            }
                            widget.onChanged();
                            widget.onGameOverHistory?.call();
                          },
                          onHomepage: () {
                            if (_primaryEnemy.health <= 0) {
                              widget.adventure.completeCombat(_primaryEnemy);
                            }
                            if (_secondaryEnemy != null && _secondaryEnemy!.health <= 0) {
                              widget.adventure.completeCombat(_secondaryEnemy!);
                            }
                            widget.onChanged();
                            if (_isNaraxus || enemy.rank == EnemyRank.naraxus) {
                              widget.onFinished?.call();
                            } else {
                              widget.onGameOverHome?.call();
                            }
                          },
                          onRewardFinished: () {
                            widget.adventure.completeCombat(_primaryEnemy);
                            if (_secondaryEnemy != null) {
                              widget.adventure.completeCombat(_secondaryEnemy!);
                            }
                            widget.onChanged();
                            Navigator.of(context).pop(true);
                          },
                          onFledFinished: () {
                            widget.adventure.recordEnemyFled(_primaryEnemy);
                            if (_secondaryEnemy != null && _secondaryEnemy!.health <= 0) {
                              widget.adventure.completeCombat(_secondaryEnemy!);
                            }
                            widget.onChanged();
                            Navigator.of(context).pop(true);
                          },
                          onReview: () => setState(() => _reviewingLog = true),
                        )
                      else ...[
                        if (_reviewingLog) ...[
                          OutlinedButton(
                            onPressed: () =>
                                setState(() => _reviewingLog = false),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Color(0xff8f43ff)),
                            ),
                            child: const Text('Revenir Ã  l\'Ã©cran de fin'),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (enemy.profileKey == 'ourokhor') ...[
                          OurokhorPoisonGaugeCard(
                            value: _ourokhorPoisonGauge,
                            triggeredMilestones: _ourokhorTriggeredMilestones,
                            onChanged: (delta) {
                              setState(() {
                                _captureStepUndo();
                                final oldVal = _ourokhorPoisonGauge;
                                _ourokhorPoisonGauge = (_ourokhorPoisonGauge + delta).clamp(0, 24);
                                widget.adventure.log(
                                  '[MANUAL] Venom Gauge adjusted to $_ourokhorPoisonGauge/24 (was $oldVal).',
                                );
                                _checkAndTriggerOurokhorMilestones();
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                        ],
                        const SizedBox(height: 12),
                        EnemyRulesPanel(
                          enemy: enemy,
                          phase: _phase,
                          aiMode: _aiMode,
                          developerMode: _developerMode,
                          onDetails: _openAdventureDetails,
                          onAbandon: _openPauseDialog,
                          onExport: _openCombatExport,
                          onRestartCombat: _restartCombatFromSettings,
                          showUndo: _stepUndo != null,
                          onUndo: _undoStep,
                          attackKey: _attackRulesKey,
                          defenseKey: _defenseRulesKey,
                          showOnlyAttack: _phase != CombatPhase.hero,
                          showOnlyDefense: _phase == CombatPhase.hero,
                        ),
                        KeyedSubtree(
                          key: _diceSectionKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_aiMode) ...[
                                if (_phase != CombatPhase.heroUpkeep &&
                                    _phase != CombatPhase.minionUpkeep &&
                                    _phase != CombatPhase.intro) ...[
                                  const SizedBox(height: 12),
                                  MinionAiPanel(
                                    enemy: enemy,
                                    phase: _phase,
                                    dice: _dice,
                                    adventure: widget.adventure,
                                    rollCount: _rollCount,
                                    diceToRoll: _diceToRoll,
                                    visibleDiceCount: _visibleDiceCount,
                                    maxRolls: _maxRolls,
                                    editMode: _editMode,
                                    rerollOneMode: _rerollOneMode,
                                    editingDieId: _editingDieId,
                                    onRoll: _rollDice,
                                    onTapDie: _tapDie,
                                    onSelectFace: _selectFace,
                                    onValidateEdit: () =>
                                        setState(() => _editingDieId = null),
                                    onToggleEdit: () => setState(() {
                                      _editMode = !_editMode;
                                      _rerollOneMode = false;
                                      _editingDieId = null;
                                    }),
                                    onToggleRerollOne: () => setState(() {
                                      _rerollOneMode = !_rerollOneMode;
                                      _editMode = false;
                                      _editingDieId = null;
                                    }),
                                    hasBlindOnAttacker:
                                        _hasActiveBlindOnAttacker,
                                    hasActiveAttack: _battleAttackValue > 0,
                                    onBlindPressed: _checkAndTriggerBlindPopin,
                                    onDeselectDie: _openDeselectDieDialog,
                                    aiIntentMessage:
                                        _phase == CombatPhase.minionAttack
                                        ? _currentAiMessage()
                                        : null,
                                  ),
                                ],
                                if (_showDruidFormRollPanel) ...[
                                  const SizedBox(height: 12),
                                  ManualExtraDicePhasePanel(
                                    key: _extraDicePhaseKey,
                                    title: 'Druid form roll',
                                    initialDiceCount: 1,
                                    accent: enemy.rank.color,
                                    autoRoll: false,
                                    onChanged: _resolveDruidFormRoll,
                                  ),
                                ],
                                if (_showBlindExtraDicePhase) ...[
                                  const SizedBox(height: 12),
                                  ManualExtraDicePhasePanel(
                                    key: _extraDicePhaseKey,
                                    title: 'Blind Roll (Éblouissement)',
                                    initialDiceCount: 1,
                                    accent: const Color(0xff8f43ff),
                                    autoRoll: false,
                                    onChanged: _resolveBlindRoll,
                                  ),
                                ],
                                if (_showAiExtraDicePhase) ...[
                                  const SizedBox(height: 12),
                                  ManualExtraDicePhasePanel(
                                    key: _extraDicePhaseKey,
                                    title: _extraDicePhaseTitle,
                                    initialDiceCount: _extraDiceCount,
                                    accent: enemy.rank.color,
                                    autoRoll: false,
                                    isHexed:
                                        _phase == CombatPhase.minionAttack &&
                                        _minionHexedThisAttack,
                                    onChanged: _resolveExtraDicePhase,
                                  ),
                                ],
                              ] else ...[
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: () => setState(
                                    () => _showManualExtraDicePhase =
                                        !_showManualExtraDicePhase,
                                  ),
                                  icon: const Icon(Icons.add_circle_outline),
                                  label: Text(
                                    _showManualExtraDicePhase
                                        ? 'Hide extra dice phase'
                                        : 'Add dice phase',
                                  ),
                                ),
                                if (_showManualExtraDicePhase) ...[
                                  const SizedBox(height: 8),
                                  const ManualExtraDicePhasePanel(),
                                ],
                              ],
                              if (_heroKnockdownSkippedRoll &&
                                  _phase == CombatPhase.hero) ...[
                                const SizedBox(height: 32),
                                Center(
                                  child: Image.asset(
                                    'assets/token/A-terre.png',
                                    width: 120,
                                    height: 120,
                                    errorBuilder: (ctx, _, _) => const Icon(
                                      Icons.error,
                                      size: 64,
                                      color: Colors.red,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 32),
                              ] else if (!_aiMode) ...[
                                if (_phase != CombatPhase.heroUpkeep &&
                                    _phase != CombatPhase.minionUpkeep &&
                                    _phase != CombatPhase.intro) ...[
                                  const SizedBox(height: 12),
                                  DicePanel(
                                    dice: _dice,
                                    diceToRoll: _diceToRoll,
                                    visibleDiceCount: _visibleDiceCount,
                                    maxDiceCount: _diceMenuMax,
                                    rollCount: _rollCount,
                                    maxRolls: _maxRolls,
                                    editMode: _editMode,
                                    rerollOneMode: _rerollOneMode,
                                    editingDieId: _editingDieId,
                                    specialAttackMode: _specialAttackMode,
                                    onDiceToRollChanged: (value) =>
                                        setState(() => _diceToRoll = value),
                                    onRoll: _rollDice,
                                    onTapDie: _tapDie,
                                    onSelectFace: _selectFace,
                                    onValidateEdit: () =>
                                        setState(() => _editingDieId = null),
                                    onToggleEdit: () => setState(() {
                                      _editMode = !_editMode;
                                      _rerollOneMode = false;
                                      _editingDieId = null;
                                    }),
                                    onToggleRerollOne: () => setState(() {
                                      _rerollOneMode = !_rerollOneMode;
                                      _editMode = false;
                                      _editingDieId = null;
                                    }),
                                    rollLabel: _phase == CombatPhase.hero
                                        ? 'Roll defense'
                                        : (_rollCount == 0 ? 'Roll' : 'Reroll'),
                                    rollColor: _phase == CombatPhase.hero
                                        ? enemy.rank.color
                                        : const Color(0xff8f43ff),
                                  ),
                                ],
                              ],
                              if ((_specialAttackReady ||
                                      _shouldResolveSpecialAttack()) &&
                                  !_aiMode) ...[
                                const SizedBox(height: 12),
                                ImageActionButton(
                                  label: 'Next',
                                  icon: Icons.arrow_forward,
                                  onPressed: _resolveSpecialAttack,
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (_phase != CombatPhase.hero) ...[
                          const SizedBox(height: 12),
                          EnemyRulesPanel(
                            enemy: enemy,
                            phase: _phase,
                            aiMode: _aiMode,
                            developerMode: _developerMode,
                            onDetails: _openAdventureDetails,
                            onAbandon: _openPauseDialog,
                            onExport: _openCombatExport,
                            onRestartCombat: _restartCombatFromSettings,
                            showUndo: _stepUndo != null,
                            onUndo: _undoStep,
                            attackKey: _attackRulesKey,
                            defenseKey: _defenseRulesKey,
                            showOnlyDefense: true,
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
                if (_phase != CombatPhase.intro &&
                    (!_isResolutionMode || _reviewingLog))
                  CombatAiChatDock(
                    aiMode: _aiMode,
                    influenceRollReduction: _influenceRollReduction,
                    aiMessage: aiMessage,
                    phase: _phase,
                    adventure: widget.adventure,
                    enemy: enemy,
                    primaryEnemy: _primaryEnemy,
                    secondaryEnemy: _secondaryEnemy,
                    canSwitchTarget: _canSwitchHeroTarget,
                    shadowsActive: _shadowsActive,
                    realityWarpActive:
                        _heroRealityWarpThisAttack ||
                        _minionRealityWarpThisAttack,
                    silenceActive:
                        _heroSilenceThisAttack || _minionSilenceThisAttack,
                    webbedActive:
                        _heroWebbedConsumedThisPhase ||
                        _enemyWebbedConsumedThisPhase,
                    onSelectTarget: _selectDualEnemyTarget,
                    returnDamage: _battleReturnDamage,
                    returnDamageUndefendable: _battleReturnDamageUndefendable,
                    lifeSteal: _battleLifeSteal,
                    loseHp: _battleLoseHp,
                    enemyHeal: _battleEnemyHeal,
                    secondaryEnemyHeal: _battleSecondaryEnemyHeal,
                    cpSteal: _battleCpSteal,
                    heroTokens: _battleHeroTokens,
                    minionTokens: _battleMinionTokens,
                    notes: _battleNotes,
                    showResolution: _isBattlePhase,
                    attackValue: _battleAttackValue,
                    attackModifier: _battleAttackModifier,
                    defenseValue: _battleDefenseValue,
                    defenseModifier: _battleDefenseModifier,
                    showStunCover: _isDefenderStunned,
                    showOnlyCardsCover:
                        _isCurrentAttackUndefendable &&
                        !_defenseOnlyCardsUnlocked,
                    isAttackUndefendable: _isCurrentAttackUndefendable,
                    onOnlyCardsUnlock: () =>
                        setState(() => _defenseOnlyCardsUnlocked = true),
                    onAttackChanged: (delta) => setState(() {
                      if (_blindingLightZeroDamage) return;
                      final cap = resolveEnemyDamageCap(enemy);
                      if (_blindingLightRoll == 2 || _blindingLightRoll == 3) {
                        final nextBase = (_blindingLightBaseAttack + delta).clamp(0, cap ?? 99);
                        _blindingLightBaseAttack = nextBase;
                        _blindingLightReducedDamage =
                            (_blindingLightBaseAttack / 2.0).ceil();
                        _battleAttackValue =
                            (_blindingLightBaseAttack -
                                    _blindingLightReducedDamage)
                                .clamp(0, cap ?? 99);
                      } else {
                        if (delta > 0 && cap != null && _battleAttackValue >= cap) {
                          return;
                        }
                        _battleAttackValue = (_battleAttackValue + delta).clamp(
                          0,
                          cap ?? 99,
                        );
                      }
                      if (enemy.defenseDice == 0) {
                        _refreshBattleResolutionFromDice();
                      }
                    }),
                    onDefenseChanged: (delta) => setState(() {
                      _battleDefenseValue = (_battleDefenseValue + delta).clamp(
                        0,
                        99,
                      );
                    }),
                    onApply: _applyBattleResolution,
                    blockApply:
                        _canUsePrey ||
                        (_phase == CombatPhase.hero &&
                            widget.adventure.alterations.any(
                              _isBarbedVineToken,
                            ) &&
                            !_heroBarbedVineUsed) ||
                        (_phase == CombatPhase.hero &&
                            widget.adventure.alterations.any(
                              _isConstrictToken,
                            ) &&
                            !_heroConstrictUsed),
                    onFinish: null,
                    onChanged: _syncAfterTokensChanged,
                    onEditHeroTokens: _editHeroTokens,
                    onEditEnemyTokens: _editEnemyTokens,
                    onOpenLog: _openAdventureDetails,
                    onHeroTokenRemoved: _onHeroTokenRemoved,
                    onHeroTokenAdded: _onHeroTokenAdded,
                    onEnemyTokenRemoved: _onEnemyTokenRemoved,
                    onEnemyTokenAdded: _onEnemyTokenAdded,
                    showBlindButton: _hasActiveBlindOnAttacker,
                    onBlindPressed: _checkAndTriggerBlindPopin,
                    showEvasiveAttackCover:
                        (_phase == CombatPhase.minionAttack &&
                            (_heroEvasiveAvoided ||
                                (_heroAgilityActive &&
                                    _heroAgilitySuccesses >= 2))) ||
                        (_phase == CombatPhase.hero &&
                            (_minionEvasiveAvoided || _minionAgilityAvoided)),
                    showFlightAttackCover: _flightAvoided,
                    showParlayAttackCover: _hasActiveParlayOnAttacker,
                    showWebbedAttackCover: _battleAttackUndefendableFromWebbed,
                    heroEvasiveCount: _heroEvasiveCount,
                    heroEvasiveAvoided: _heroEvasiveAvoided,
                    onUseHeroEvasive: _triggerHeroEvasiveAttempt,
                    heroFlightCount: _heroFlightCount,
                    minionFlightCount: _minionFlightCount,
                    flightAvoided: _flightAvoided,
                    flightUndefendable: _flightUndefendable,
                    onUseHeroFlight: _triggerHeroFlightAttempt,
                    onUseMinionFlight: () =>
                        _checkAndTriggerFlightPopinOnEnemy(),
                    heroAgilityCount: _heroAgilityCount,
                    heroAgilityActive: _heroAgilityActive,
                    heroAgilitySuccesses: _heroAgilitySuccesses,
                    heroAgilityPrevented: _heroAgilityDamagePrevented,
                    onUseHeroAgility: _triggerHeroAgilityAttempt,
                    minionAgilityAvoided: _minionAgilityAvoided,
                    heroShadowsCount: _heroShadowsCount,
                    onUseHeroShadows: _triggerHeroShadowsAttempt,
                    minionShadowsCount: _minionShadowsCount,
                    minionShadowsActive: _minionShadowsActive,
                    onUseMinionShadows: _triggerMinionShadowsAttempt,
                    attackerSneakAttackCount: _phase == CombatPhase.hero
                        ? _heroSneakAttackCount
                        : _minionSneakAttackCount,
                    attackerSneakAttackActive: _phase == CombatPhase.hero
                        ? _heroSneakAttackActive
                        : _minionSneakAttackActive,
                    attackerSneakAttackBonus: _phase == CombatPhase.hero
                        ? _heroSneakAttackBonus
                        : _minionSneakAttackBonus,
                    canUseAttackerSneakAttack: _canUseAttackerSneakAttack,
                    onUseAttackerSneakAttack: _phase == CombatPhase.hero
                        ? _triggerHeroSneakAttackAttempt
                        : _triggerMinionSneakAttackAttempt,
                    defenderPreyCount: _defenderPreyCount,
                    preyUsedCount: _preyUsedCount,
                    canUsePrey: _canUsePrey,
                    onUsePrey: _triggerPreyAttempt,
                    minionHandOfTheKingCount: _minionHandOfTheKingCount,
                    onUseHandOfTheKing: _triggerHandOfTheKingUltimateDefense,
                    windShearCount: _availableWindShearCount,
                    windShearActive: _windShearActive,
                    canUseWindShear: _canUseWindShear,
                    onUseWindShear: _triggerWindShearAttempt,
                    attackerAccuracyCount: _attackerAccuracyCount,
                    accuracyUsed: _accuracyUsed || _minionAutoAccuracy,
                    canUseAccuracy: _canUseAccuracy,
                    onUseAccuracy: _triggerAccuracyAttempt,
                    attackerCritCount: _attackerCritCount,
                    critUsed: _critUsed,
                    canUseCrit: _canUseCrit,
                    onUseCrit: _triggerCritAttempt,
                    availableDamageBonus: _availableDamageBonusTokens,
                    usedDamageBonus: _usedDamageBonusTokens,
                    onUseDamageBonus: _battleAttackValue > 0
                        ? _triggerDamageBonusAttempt
                        : null,
                    salveCount: _availableSalveCount,
                    onUseSalve: _triggerSalveAttempt,
                    smokeBombCount: _availableSmokeBombCount,
                    onUseSmokeBomb: _canUseSmokeBomb
                        ? _triggerSmokeBombAttempt
                        : null,
                    smokeBombSuccess: _smokeBombSuccess,
                    honorCount: _availableHonorCount,
                    honorDamageBonus: _phase == CombatPhase.hero
                        ? _honorDamageBonus
                        : _minionAutoHonorBonus,
                    onUseHonor: _battleAttackValue > 0
                        ? _triggerHonorAttempt
                        : null,
                    ninjitsuCount: _availableNinjitsuCount,
                    ninjitsuDamageBonus: _ninjitsuDamageBonus,
                    ninjitsuUndefendable: _ninjitsuUndefendable,
                    onUseNinjitsu: _battleAttackValue > 0
                        ? _triggerNinjitsuAttempt
                        : null,
                    protectCount: _availableProtectCount,
                    protectUsed: _protectUsed,
                    minionAutoProtect: _minionAutoProtect,
                    onUseProtect: _battleAttackValue > 0
                        ? _triggerProtectAttempt
                        : null,
                    retributionCount: _availableRetributionCount,
                    retributionUsed: _retributionUsed,
                    minionAutoRetribution: _minionAutoRetribution,
                    onUseRetribution:
                        (_battleAttackValue - _battleDefenseValue) > 0
                        ? _triggerRetributionAttempt
                        : null,
                    attackerGuardBreakCount: _phase == CombatPhase.hero
                        ? _heroGuardBreakCount
                        : _minionGuardBreakCount,
                    canUseAttackerGuardBreak: _canUseAttackerGuardBreak,
                    onUseAttackerGuardBreak: _phase == CombatPhase.hero
                        ? _triggerHeroGuardBreakAttempt
                        : _triggerMinionGuardBreakAttempt,
                    guardBreakSuccess: _guardBreakSuccess,
                    barbedVineActive: _phase == CombatPhase.hero
                        ? widget.adventure.alterations.any(_isBarbedVineToken)
                        : (_phase == CombatPhase.minionAttack
                              ? enemy.alterations.any(_isBarbedVineToken)
                              : false),
                    barbedVineCount: _phase == CombatPhase.hero
                        ? _heroBarbedVineCount
                        : (_phase == CombatPhase.minionAttack
                              ? _minionBarbedVineCount
                              : 0),
                    onUseBarbedVine: _triggerBarbedVine,
                    barbedVineUsed: _heroBarbedVineUsed,
                    constrictActive: _phase == CombatPhase.hero
                        ? widget.adventure.alterations.any(_isConstrictToken)
                        : (_phase == CombatPhase.minionAttack
                              ? enemy.alterations.any(_isConstrictToken)
                              : false),
                    constrictCount: _phase == CombatPhase.hero
                        ? _heroConstrictCount
                        : (_phase == CombatPhase.minionAttack
                              ? _minionConstrictCount
                              : 0),
                    onUseConstrict: _triggerConstrict,
                    constrictUsed: _heroConstrictUsed,
                    decrepifyActive: _phase == CombatPhase.hero
                        ? widget.adventure.alterations.any(_isDecrepifyToken)
                        : (_phase == CombatPhase.minionAttack
                              ? enemy.alterations.any(_isDecrepifyToken)
                              : false),
                    diceCubeActive: _phase == CombatPhase.hero
                        ? widget.adventure.alterations.any(_isDiceCubeToken)
                        : (_phase == CombatPhase.minionAttack
                              ? enemy.alterations.any(_isDiceCubeToken)
                              : false),
                    diceCubeCount: _phase == CombatPhase.hero
                        ? widget.adventure.alterations
                              .where(_isDiceCubeToken)
                              .length
                        : (_phase == CombatPhase.minionAttack
                              ? enemy.alterations.where(_isDiceCubeToken).length
                              : 0),
                    entangleActive: _phase == CombatPhase.hero
                        ? widget.adventure.alterations.any(_isEntangleToken)
                        : (_phase == CombatPhase.minionAttack
                              ? enemy.alterations.any(_isEntangleToken)
                              : false),
                    entangleCount: _phase == CombatPhase.hero
                        ? widget.adventure.alterations
                              .where(_isEntangleToken)
                              .length
                        : (_phase == CombatPhase.minionAttack
                              ? enemy.alterations.where(_isEntangleToken).length
                              : 0),
                    heroWellspringCount: _heroWellspringCount,
                    onUseHeroWellspring: _triggerHeroWellspringAttempt,
                    enemyWellspringCount: _minionWellspringCount,
                    onUseEnemyWellspring: _triggerMinionWellspringAttempt,
                    showBlindingLightAttackCover:
                        _hasActiveBlindingLightOnAttacker,
                    onBlindingLightPressed: _checkAndTriggerBlindingLightPopin,
                    blindingLightZeroDamage: _blindingLightZeroDamage,
                    blindingLightReducedDamage: _blindingLightReducedDamage,
                    blindingLightBaseAttack: _blindingLightBaseAttack,
                    blindingLightRoll: _blindingLightRoll,
                    showUndo: _stepUndo != null,
                    onUndo: _undoStep,
                    canAdvancePhase: canAdvancePhase,
                    minionChaosDefenseTokens: (enemy.profileKey == 'vert-vert-021' ||
                            enemy.profileKey == 'bleu-bleu-003')
                        ? _defenseGainedChaos
                        : 0,
                    minionChaosDamage: (_phase == CombatPhase.minionAttack &&
                            (enemy.profileKey == 'vert-vert-021' ||
                                enemy.profileKey == 'bleu-bleu-003' ||
                                isHydraEnemy(enemy)))
                        ? (isHydraEnemy(enemy)
                            ? calculateHydraAttackBonus(enemy)
                            : enemy.alterations
                                .where((t) => t.toLowerCase() == 'chaos')
                                .length)
                        : 0,
                    onNext: _handleNextStep,
                  ),
                ],
              ),
              CombatCenterImpactOverlay(
                heroLabel: widget.adventure.hero.label,
                heroHp: widget.adventure.health,
                heroCp: widget.adventure.combatPoints,
                heroTokens: _currentDisplayHeroTokens,
                enemyLabel: enemy.label,
                enemyColor: enemy.rank.color,
                enemyHp: enemy.health,
                enemyCp: enemy.combatPoints,
                enemyTokens: _currentDisplayEnemyTokens,
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  List<String> _getCombatDuelTokens() {
    final result = <String>{};
    result.addAll(TokenCatalogRepository.heroTokens(widget.adventure.hero));
    result.addAll(widget.adventure.alterations);
    result.addAll(enemy.alterations);
    if (_secondaryEnemy != null) {
      result.addAll(_secondaryEnemy!.alterations);
    }
    final allTexts = [
      ...enemy.attacks,
      enemy.defense,
      for (final p in enemy.passives)
        '${p.text} ${(p.effect?.heroTokens ?? const []).join(' ')}',
      if (_secondaryEnemy != null) ...[
        ..._secondaryEnemy!.attacks,
        _secondaryEnemy!.defense,
        for (final p in _secondaryEnemy!.passives)
          '${p.text} ${(p.effect?.heroTokens ?? const []).join(' ')}',
      ],
    ].join(' ').toLowerCase();
    for (final rule in statusTokenRules) {
      final l = rule.label.toLowerCase();
      final fr = rule.frLabel.toLowerCase();
      if (allTexts.contains(l) || (fr.isNotEmpty && allTexts.contains(fr))) {
        result.add(rule.label);
      }
      for (final alias in rule.aliases) {
        if (allTexts.contains(alias.toLowerCase())) {
          result.add(rule.label);
        }
      }
    }
    return result.toList();
  }

  Future<void> _handleWebbedInfection(
    List<String> oldTokens,
    List<String> newTokens,
    bool isHero,
  ) async {
    final oldWebbedCount = oldTokens.where(_isWebbedToken).length;
    final newWebbedCount = newTokens.where(_isWebbedToken).length;

    if (newWebbedCount > oldWebbedCount) {
      final isSecond = oldWebbedCount >= 1;

      // Enforce max 1 physically in the list, but effectively handle the "gained" logic.
      final otherTokens = newTokens.where((t) => !_isWebbedToken(t)).toList();
      newTokens.clear();
      newTokens.addAll(otherTokens);
      newTokens.add('Webbed');

      // If a 2nd Webbed is applied, it resets the consumed flag so it stays for the NEXT attack.
      if (isSecond) {
        if (isHero) {
          if (_smokeBombUsed &&
              widget.adventure.alterations.any(
                (t) =>
                    _normalizeTokenKey(t).contains('smoke') ||
                    _normalizeTokenKey(t).contains('fumig'),
              )) {
            widget.adventure.alterations.removeWhere(
              (t) =>
                  _normalizeTokenKey(t).contains('smoke') ||
                  _normalizeTokenKey(t).contains('fumig'),
            );
            widget.adventure.log(
              '[TOKEN] Smoke Bomb expired at end of offensive turn.',
            );
            widget.onChanged();
          }
          _smokeBombSuccess = false;
          _smokeBombUsed = false;
          _windShearActive = false;
          _heroWebbedConsumedThisPhase = false;
        } else {
          if (_smokeBombUsed &&
              enemy.alterations.any(
                (t) =>
                    _normalizeTokenKey(t).contains('smoke') ||
                    _normalizeTokenKey(t).contains('fumig'),
              )) {
            enemy.alterations.removeWhere(
              (t) =>
                  _normalizeTokenKey(t).contains('smoke') ||
                  _normalizeTokenKey(t).contains('fumig'),
            );
            widget.adventure.log(
              '[TOKEN] Smoke Bomb expired at end of offensive turn.',
            );
            widget.onChanged();
          }
          _smokeBombSuccess = false;
          _smokeBombUsed = false;
          _windShearActive = false;
          _enemyWebbedConsumedThisPhase = false;
        }
      }

      final damage = 2;
      final int oldHealth;
      final int newHealth;
      if (isHero) {
        oldHealth = widget.adventure.health;
        widget.adventure.setHeroHealth(widget.adventure.health - damage);
        newHealth = widget.adventure.health;
      } else {
        oldHealth = enemy.health;
        enemy.health = (enemy.health - damage).clamp(0, 99);
        newHealth = enemy.health;
      }

      final msg =
          '[TOKEN] Webbed inflicted! Deals 2 DMG. ${isHero ? 'Hero' : enemy.label} HP $oldHealth âž” $newHealth.';
      widget.adventure.log(msg);

      final rule = TokenCatalogRepository.byLabel('Webbed');
      if (rule != null && mounted) {
        await TokenAnimationDialog.show(
          context,
          rule: rule,
          initialCount: isSecond ? 2 : 1,
          isMinion: !isHero,
          targetName: isHero ? widget.adventure.hero.label : enemy.label,
          currentHp: oldHealth,
          customMessage: isSecond
              ? 'A second Webbed was applied!\n\nThe first Webbed is replaced, dealing $damage undefendable damage to ${isHero ? 'the Hero' : enemy.label}.'
              : 'Webbed applied!\n\nDeals $damage undefendable damage to ${isHero ? 'the Hero' : enemy.label}.',
        );
      }
    }
  }

  Future<void> _handlePowderKegStacking(
    List<String> values,
    bool isHero,
  ) async {
    final kegs = values
        .where(
          (t) =>
              _normalizeTokenKey(t) == 'powderkeg' ||
              _normalizeTokenKey(t) == 'barildepoudre',
        )
        .toList();
    if (kegs.length > 1) {
      values.removeWhere(
        (t) =>
            _normalizeTokenKey(t) == 'powderkeg' ||
            _normalizeTokenKey(t) == 'barildepoudre',
      );
      values.add(kegs.first); // Keep only one

      final damage = 3;
      if (isHero) {
        widget.adventure.setHeroHealth(widget.adventure.health - damage);
        widget.adventure.log(
          '[TOKEN] Powder Keg stacking limit! The first Keg immediately blows up. Hero takes $damage undefendable dmg.',
        );
      } else {
        enemy.health = (enemy.health - damage).clamp(0, 99);
        widget.adventure.log(
          '[TOKEN] Powder Keg stacking limit! The first Keg immediately blows up. ${enemy.label} takes $damage undefendable dmg.',
        );
      }

      final rule = TokenCatalogRepository.byLabel('Powder Keg');
      if (rule != null && mounted) {
        await TokenAnimationDialog.show(
          context,
          rule: rule,
          initialCount: 2,
          isMinion: !isHero,
          targetName: isHero ? widget.adventure.hero.label : enemy.label,
          currentHp: isHero
              ? widget.adventure.health + damage
              : enemy.health + damage,
          customMessage:
              'A second Powder Keg was applied!\n\nThe first Keg immediately blows up, dealing $damage undefendable damage to ${isHero ? 'the Hero' : enemy.label}.',
        );
      }
    }
  }

  Future<void> _handleNanitesStacking(List<String> values, bool isHero) async {
    // Nanites stack up to max 3 without auto-detonation
  }

  Future<void> _editHeroTokens() async {
    final values = await showAlterationDialog(
      context,
      widget.adventure.alterations,
      duelTokens: _getCombatDuelTokens(),
    );
    if (values != null) {
      final oldTokens = List<String>.from(widget.adventure.alterations);
      await _handlePowderKegStacking(values, true);
      await _handleNanitesStacking(values, true);
      await _handleWebbedInfection(oldTokens, values, true);
      enforceTokenStackLimits(values);
      widget.adventure.setAlterations(values);
      final defensiveTokens = [
        'Agility',
        'Agilit\u00e9',
        'Chi',
        'Evasive',
        '\u00c9vitement',
        'Flight',
        'Vol',
        'Force field',
        'Champ de force',
        'Protect',
        'Protection',
        'Shadow',
        'Shadows',
        'Ombre',
        'Smoke bomb',
        'Bombe fumig\u00e8ne',
        'Wind shear',
        'Cisaillement du vent',
      ];
      for (final def in defensiveTokens) {
        final oldCount = oldTokens
            .where((t) => _normalizeTokenKey(t) == _normalizeTokenKey(def))
            .length;
        final newCount = values
            .where((t) => _normalizeTokenKey(t) == _normalizeTokenKey(def))
            .length;
        if (oldCount > newCount) {
          _checkParasiteDefensiveTrigger(isHero: true, tokenUsed: def);
        }
      }
      final added = values.where((t) => !oldTokens.contains(t)).toList();
      final removed = oldTokens.where((t) => !values.contains(t)).toList();
      for (final t in added) {
        widget.adventure.log('[TOKEN GAINED] Hero received token: $t');
      }
      for (final t in removed) {
        widget.adventure.log('[TOKEN REMOVED] Hero lost token: $t');
      }
      widget.onChanged();
      setState(() {});
    }
  }

  Future<void> _editEnemyTokens() async {
    final values = await showAlterationDialog(
      context,
      enemy.alterations,
      forMinion: true,
      duelTokens: _getCombatDuelTokens(),
    );
    if (values != null) {
      final oldTokens = List<String>.from(enemy.alterations);
      await _handlePowderKegStacking(values, false);
      await _handleNanitesStacking(values, false);
      await _handleWebbedInfection(oldTokens, values, false);
      enforceTokenStackLimits(values);
      enemy.alterations
        ..clear()
        ..addAll(values);
      final defensiveTokens = [
        'Agility',
        'Agilit\u00e9',
        'Chi',
        'Evasive',
        '\u00c9vitement',
        'Flight',
        'Vol',
        'Force field',
        'Champ de force',
        'Protect',
        'Protection',
        'Shadow',
        'Shadows',
        'Ombre',
        'Smoke bomb',
        'Bombe fumig\u00e8ne',
        'Wind shear',
        'Cisaillement du vent',
      ];
      for (final def in defensiveTokens) {
        final oldCount = oldTokens
            .where((t) => _normalizeTokenKey(t) == _normalizeTokenKey(def))
            .length;
        final newCount = values
            .where((t) => _normalizeTokenKey(t) == _normalizeTokenKey(def))
            .length;
        if (oldCount > newCount) {
          _checkParasiteDefensiveTrigger(isHero: false, tokenUsed: def);
        }
      }
      final added = values.where((t) => !oldTokens.contains(t)).toList();
      final removed = oldTokens.where((t) => !values.contains(t)).toList();
      for (final t in added) {
        widget.adventure.log(
          '[TOKEN GAINED] ${enemy.label} received token: $t',
        );
      }
      for (final t in removed) {
        widget.adventure.log('[TOKEN REMOVED] ${enemy.label} lost token: $t');
      }
      final currentKeys = values.map(_normalizeTokenKey).toSet();
      enemy.maskedPopinTokens.removeWhere((key) => !currentKeys.contains(key));
      _syncAfterTokensChanged();
    }
  }

  void _syncAfterTokensChanged() {
    if (_phase == CombatPhase.minionAttack &&
        _lastExtraDice != null &&
        _showAiExtraDicePhase) {
      _resolveExtraDicePhase(_lastExtraDice!);
    }
    widget.onChanged();
    setState(() {});
  }

  void _onHeroTokenRemoved(String token) {
    final key = _normalizeTokenKey(token);
    final idx = widget.adventure.alterations
        .indexWhere((t) => _normalizeTokenKey(t) == key);
    if (idx != -1) {
      widget.adventure.alterations.removeAt(idx);
    } else {
      final bIdx =
          _battleHeroTokens.indexWhere((t) => _normalizeTokenKey(t) == key);
      if (bIdx != -1) {
        _battleHeroTokens.removeAt(bIdx);
      }
    }
    final defensiveTokens = [
      'agility',
      'agilitÃ©',
      'chi',
      'evasive',
      'Ã©vitement',
      'flight',
      'vol',
      'force field',
      'champ de force',
      'protect',
      'protection',
      'shadow',
      'shadows',
      'ombre',
      'smoke bomb',
      'bombe fumigÃ¨ne',
      'wind shear',
      'cisaillement du vent',
    ];
    if (defensiveTokens.contains(token.toLowerCase())) {
      _checkParasiteDefensiveTrigger(
        isHero: true,
        tokenUsed: token,
      );
    }
    _syncAfterTokensChanged();
  }

  void _onHeroTokenAdded(String token) {
    widget.adventure.alterations.add(token);
    _syncAfterTokensChanged();
  }

  void _onEnemyTokenRemoved(String token) {
    final key = _normalizeTokenKey(token);
    final idx =
        enemy.alterations.indexWhere((t) => _normalizeTokenKey(t) == key);
    if (idx != -1) {
      enemy.alterations.removeAt(idx);
    } else {
      final bIdx =
          _battleMinionTokens.indexWhere((t) => _normalizeTokenKey(t) == key);
      if (bIdx != -1) {
        _battleMinionTokens.removeAt(bIdx);
      }
    }
    final defensiveTokens = [
      'agility',
      'agilitÃ©',
      'chi',
      'evasive',
      'Ã©vitement',
      'flight',
      'vol',
      'force field',
      'champ de force',
      'protect',
      'protection',
      'shadow',
      'shadows',
      'ombre',
      'smoke bomb',
      'bombe fumigÃ¨ne',
      'wind shear',
      'cisaillement du vent',
    ];
    if (defensiveTokens.contains(token.toLowerCase())) {
      _checkParasiteDefensiveTrigger(
        isHero: false,
        tokenUsed: token,
      );
    }
    _syncAfterTokensChanged();
  }

  void _onEnemyTokenAdded(String token) {
    enemy.alterations.add(token);
    _syncAfterTokensChanged();
  }

  void _rollDice() {
    if (_rollCount >= _maxRolls) {
      return;
    }
    if (_phase == CombatPhase.minionAttack &&
        _rollCount > 0 &&
        !_specialAttackMode &&
        enemy.alterations.any(_isBarbedVineToken) &&
        !_isNaraxus) {
      final oldHealth = enemy.health;
      enemy.health = (enemy.health - 1).clamp(0, 99);
      widget.adventure.log(
        '[TOKEN] Barbed Vine: ${enemy.label} HP $oldHealth âž” ${enemy.health} (1 counter damage for roll attempt ${_rollCount + 1}).',
      );
      if (enemy.health <= 0) {
        widget.adventure.log(
          '[TOKEN] Barbed Vine: ${enemy.label} has 0 HP (defeated by Barbed Vine counter damage)!',
        );
      }
    }
    if (_phase == CombatPhase.minionAttack &&
        _rollCount > 0 &&
        !_specialAttackMode &&
        enemy.alterations.any(_isConstrictToken) &&
        !_isNaraxus) {
      final oldCp = enemy.combatPoints;
      enemy.combatPoints = (enemy.combatPoints - 1).clamp(0, 99);
      widget.adventure.log(
        '[TOKEN] Constrict: ${enemy.label} CP $oldCp âž” ${enemy.combatPoints} (paid 1 CP for roll attempt ${_rollCount + 1}).',
      );
    }
    final rolledIds = <int>[];
    setState(() {
      final active = _activeDice;
      for (final die in _dice) {
        if (!active.contains(die)) {
          die.value = null;
          die.reserved = false;
          die.settled = true;
          die.isHexed = false;
          die.isLocked = false;
        }
      }
      final rollable = active.where((die) => !die.reserved).toList();
      _diceAnimationPending =
          combatDiceAnimationSeconds > 0 && rollable.isNotEmpty;
      for (final die in rollable) {
        die.value = _random.nextInt(6) + 1;
        die.settled = !_diceAnimationPending;
        die.rollTick++;
        die.isHexed =
            _phase == CombatPhase.minionAttack && _minionHexedThisAttack;
        rolledIds.add(die.id);
      }
      if (_isNaraxus) {
        final values = rollable
            .where((die) => die.value != null)
            .map((die) => die.value!)
            .join('/');
        if (values.isNotEmpty) {
          _naraxusRollHistory.add(values);
        }
      }
      _rollCount++;
      widget.adventure.log(
        'Roll $_rollCount: ${rollable.map((die) => die.value).join(', ')}.',
      );
      if (!_diceAnimationPending) {
        _finalizeRolledDice();
      }
      widget.onChanged();
    });
    if (_diceAnimationPending) {
      Future<void>.delayed(
        Duration(seconds: combatDiceAnimationSeconds.clamp(1, 5).toInt()),
        () {
          if (!mounted) {
            return;
          }
          setState(() {
            for (final die in _dice.where(
              (die) => rolledIds.contains(die.id),
            )) {
              die.settled = true;
            }
            _diceAnimationPending = _dice.any((die) => !die.settled);
            if (!_diceAnimationPending) {
              _finalizeRolledDice();
              widget.onChanged();
            }
          });
          if (_showAiExtraDicePhase) {
            _scrollToExtraDiceKey(_extraDicePhaseKey);
          }
        },
      );
    }
    if (_showAiExtraDicePhase) {
      _scrollToExtraDiceKey(_extraDicePhaseKey);
    }
  }

  void _finalizeRolledDice() {
    if (_phase == CombatPhase.minionAttack && _aiMode) {
      _applyMinionDiceStrategy();
    }

    if (_rollCount == 1) {
      final hasDiceCube = _phase == CombatPhase.hero
          ? widget.adventure.alterations.any(_isDiceCubeToken)
          : enemy.alterations.any(_isDiceCubeToken);
      if (hasDiceCube) {
        final count = _phase == CombatPhase.hero
            ? widget.adventure.alterations.where(_isDiceCubeToken).length
            : enemy.alterations.where(_isDiceCubeToken).length;
        final lockCount = min(2, count >= 2 ? 2 : 1);

        final sortedDice =
            _activeDice.where((d) => d.effectiveValue != null).toList()
              ..sort((a, b) => a.effectiveValue!.compareTo(b.effectiveValue!));

        for (int i = 0; i < min(lockCount, sortedDice.length); i++) {
          final d = sortedDice[i];
          d.isLocked = true;
        }
        widget.adventure.log(
          '[TOKEN] Dice cube locked ${min(lockCount, sortedDice.length)} lowest die/dice.',
        );
      }
    }

    _refreshBattleResolutionFromDice();
    if (_phase == CombatPhase.minionAttack &&
        enemy.alterations.any(_isBarbedVineToken) &&
        !_isNaraxus &&
        _rollCount >= 1 &&
        _hasValidMinionAttack) {
      widget.adventure.log(
        '[TOKEN] Barbed Vine: ${enemy.label} achieved a valid attack on roll $_rollCount and stops rolling.',
      );
    }
    if (_phase == CombatPhase.minionAttack &&
        enemy.alterations.any(_isConstrictToken) &&
        !_isNaraxus &&
        _rollCount >= 1) {
      if (enemy.combatPoints <= 0) {
        widget.adventure.log(
          '[TOKEN] Constrict: ${enemy.label} has 0 CP and stops rolling.',
        );
      } else if (_minionReachedMaxDamage(enemy, _dice)) {
        widget.adventure.log(
          '[TOKEN] Constrict: ${enemy.label} reached max damage on roll $_rollCount and stops rolling.',
        );
      }
    }
    if (_rollCount == _maxRolls) {
      _specialAttackReady = _shouldResolveSpecialAttack();
      if (_phase == CombatPhase.minionAttack &&
          !_specialAttackReady &&
          !_currentAttackGoalMet() &&
          _currentMinionAttackResult() == null) {
        final hadReserved = _dice.any((die) => die.reserved);
        for (final die in _dice) {
          die.reserved = false;
        }
        if (hadReserved) {
          widget.adventure.log(
            'After $_rollCount attack rolls, no valid attack combination: dice deselected.',
          );
        }
      }
    }

    if (_phase == CombatPhase.minionAttack &&
        _battleAttackValue > 0 &&
        _availableNinjitsuCount > 0 &&
        !_minionNinjitsuRolled &&
        _rollCount >= 1 &&
        (_rollCount == _maxRolls || _currentAttackGoalMet())) {
      _minionNinjitsuRolled = true;
      Future.delayed(const Duration(milliseconds: 600), () async {
        if (!mounted) return;
        while (_availableNinjitsuCount > 0 && mounted) {
          await _triggerNinjitsuAttempt();
          if (_availableNinjitsuCount > 0) {
            await Future.delayed(const Duration(milliseconds: 300));
          }
        }
      });
    }
    _recordTimelineEvent('dice_roll');
  }

  void _openAdventureDetails() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdventureDetailsPage(
          adventure: widget.adventure,
          combatEnemy: enemy,
          combatPhase: _phase,
          combatDice: _dice,
          aiMode: _aiMode,
          rollCount: _rollCount,
        ),
      ),
    );
  }

  Map<String, dynamic> _buildCombatExportMap() {
    final outcome = widget.adventure.health <= 0
        ? 'defeat'
        : (_battleEnemyFled ? 'fled' : (_allFightEnemiesDefeated || enemy.health <= 0 ? 'victory' : 'in_progress'));
    return {
      'exportVersion': 3,
      'createdAt': DateTime.now().toIso8601String(),
      'hasAiDeselectBug': _aiDeselectBugCount > 0,
      'deselectBugCount': _aiDeselectBugCount,
      'outcome': outcome,
      'run': {
        'hero': widget.adventure.hero.label,
        'mode': widget.adventure.config.mode.label,
        'score': widget.adventure.score,
        'targetScore': widget.adventure.targetScore,
        'elapsed': widget.adventure.elapsed.inSeconds,
        'rewards': widget.adventure.bonuses,
        'logs': widget.adventure.logs,
      },
      'heroState': {
        'hp': widget.adventure.health,
        'cp': widget.adventure.combatPoints,
        'tokens': widget.adventure.alterations,
      },
      'combat': {
        'phase': _phase.name,
        'aiMode': _aiMode,
        'rollCount': _rollCount,
        'enemy': {
          'id': enemy.id,
          'profileKey': enemy.profileKey,
          'name': enemy.label,
          'rank': enemy.rank.name,
          'hp': enemy.health,
          'cp': enemy.combatPoints,
          'tokens': enemy.alterations,
        },
        'dice': [
          for (final die in _dice)
            {'id': die.id, 'value': die.value, 'reserved': die.reserved},
        ],
      },
      'timeline': List<Map<String, dynamic>>.from(_combatTimeline),
    };
  }

  Future<void> _saveCombatRunLogToSupabase() async {
    final outcome = widget.adventure.health <= 0
        ? 'defeat'
        : (_battleEnemyFled ? 'fled' : 'victory');
    _recordTimelineEvent('combat_end', extra: {'outcome': outcome});
    final payload = _buildCombatExportMap();
    await SupabaseService.instance.saveCombatRunLog(
      hero: widget.adventure.hero.label,
      enemyKey: enemy.profileKey,
      enemyName: enemy.label,
      enemyRank: enemy.rank.name,
      mode: widget.adventure.config.mode.label,
      outcome: outcome,
      hasAiBug: _aiDeselectBugCount > 0,
      deselectCount: _aiDeselectBugCount,
      runLogJson: payload,
    );
  }

  Future<void> _openDeselectDieDialog() async {
    final visibleDice = _dice.take(_visibleDiceCount.clamp(0, 6)).toList();
    final ids = await DeselectDieDialog.show(
      context,
      dice: visibleDice,
      enemyColor: enemy.rank.color,
    );
    if (!mounted || ids == null || ids.isEmpty) {
      return;
    }
    final deselectedDetails = <Map<String, dynamic>>[];
    setState(() {
      for (final die in visibleDice) {
        if (ids.contains(die.id) && die.reserved) {
          die.reserved = false;
          deselectedDetails.add({'id': die.id + 1, 'value': die.value});
          widget.adventure.log(
            '[AI_DESELECT_BUG] User deselected AI-reserved die #${die.id + 1} (value: ${die.value}) during ${_phase.name} (roll $_rollCount/$_maxRolls) against ${enemy.label}.',
          );
        }
      }
      if (deselectedDetails.isNotEmpty) {
        _aiDeselectBugCount += deselectedDetails.length;
        _refreshBattleResolutionFromDice();
        _recordTimelineEvent(
          'ai_deselect_bug',
          extra: {'deselectedDice': deselectedDetails},
        );
        widget.onChanged();
      }
    });
  }

  void _openCombatExport() {
    final jsonText = const JsonEncoder.withIndent('  ').convert(
      _buildCombatExportMap(),
    );
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Combat export'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              jsonText,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: jsonText));
              Navigator.of(context).pop();
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copy'),
          ),
        ],
      ),
    );
  }

  void _tapDie(GameDie die) {
    setState(() {
      if (_editMode) {
        if (die.isLocked) {
          widget.adventure.log(
            '[TOKEN] Dice cube: Cannot alter locked die ${die.id + 1}.',
          );
          return;
        }
        _editingDieId = die.id;
        return;
      }
      if (_rerollOneMode) {
        if (die.isLocked) {
          widget.adventure.log(
            '[TOKEN] Dice cube: Cannot alter locked die ${die.id + 1}.',
          );
          return;
        }
        final oldValue = die.value;
        die.value = _random.nextInt(6) + 1;
        die.settled = true;
        die.rollTick++;
        die.isHexed =
            _phase == CombatPhase.minionAttack && _minionHexedThisAttack;
        _rerollOneMode = false;
        _refreshBattleResolutionFromDice();
        widget.adventure.log(
          'Special reroll for die ${die.id + 1}: ${die.value}.',
        );
        _recordTimelineEvent(
          'dice_reroll_one',
          extra: {
            'dieId': die.id + 1,
            'oldValue': oldValue,
            'newValue': die.value,
          },
        );
        widget.onChanged();
        return;
      }
      if (_rollCount > 0) {
        die.reserved = !die.reserved;
      }
    });
  }

  void _selectFace(GameDie die, int face) {
    setState(() {
      if (die.isLocked) {
        widget.adventure.log(
          '[TOKEN] Dice cube: Cannot alter locked die ${die.id + 1}.',
        );
        return;
      }
      final oldValue = die.value;
      die.value = face;
      die.settled = true;
      die.isHexed =
          _phase == CombatPhase.minionAttack && _minionHexedThisAttack;

      if (_phase == CombatPhase.minionAttack && _aiMode) {
        _applyMinionDiceStrategy();
      }

      _refreshBattleResolutionFromDice();
      widget.adventure.log('Die ${die.id + 1} changed to $face.');
      _recordTimelineEvent(
        'dice_edit',
        extra: {
          'dieId': die.id + 1,
          'oldValue': oldValue,
          'newValue': face,
        },
      );
      widget.onChanged();
    });
  }

  bool _heroBarbedVineUsed = false;
  int _heroBarbedVineDamagePending = 0;
  bool _heroConstrictUsed = false;

  void _setPhase(CombatPhase phase) {
    if (_allFightEnemiesDefeated ||
        widget.adventure.health <= 0 ||
        ((_isNaraxus || enemy.rank == EnemyRank.naraxus) && enemy.health <= 0)) {
      setState(() {
        _combatEnded = true;
      });
      return;
    }
    setState(() {
      if (_phase != phase &&
          phase != CombatPhase.heroUpkeep &&
          phase != CombatPhase.hero) {
        _heroUpkeepApplied = false;
        _heroCoalTriggered = false;
        _heroDisarmSkippedIncome = false;
        _heroKnockdownSkippedRoll = false;
      }
      if (phase != CombatPhase.minionUpkeep &&
          phase != CombatPhase.minionAttack) {
        _minionCoalTriggered = false;
        _minionDisarmSkippedIncome = false;
        _minionKnockdownSkippedRoll = false;
      }
      if (phase == CombatPhase.hero) {
        _heroBarbedVineUsed = false;
        _heroBarbedVineDamagePending = 0;
        _heroConstrictUsed = false;
        _heroTurnCount++;
        if (_heroShadowsCount > 0 && _shadowsGainedHeroTurnCount == null) {
          _shadowsGainedHeroTurnCount = _heroTurnCount;
        }
        _battleAttackUndefendableFromWebbed = enemy.alterations.any(
          _isWebbedToken,
        );
        _enemyWebbedConsumedThisPhase = _battleAttackUndefendableFromWebbed;
      } else if (phase == CombatPhase.minionAttack) {
        _battleAttackUndefendableFromWebbed = widget.adventure.alterations.any(
          _isWebbedToken,
        );
        _heroWebbedConsumedThisPhase = _battleAttackUndefendableFromWebbed;
      } else {
        _battleAttackUndefendableFromWebbed = false;
        if (_smokeBombUsed &&
            enemy.alterations.any(
              (t) =>
                  _normalizeTokenKey(t).contains('smoke') ||
                  _normalizeTokenKey(t).contains('fumig'),
            )) {
          enemy.alterations.removeWhere(
            (t) =>
                _normalizeTokenKey(t).contains('smoke') ||
                _normalizeTokenKey(t).contains('fumig'),
          );
          widget.adventure.log(
            '[TOKEN] Smoke Bomb expired at end of offensive turn.',
          );
          widget.onChanged();
        }
        _smokeBombSuccess = false;
        _smokeBombUsed = false;
        _windShearActive = false;
        _enemyWebbedConsumedThisPhase = false;
        if (_smokeBombUsed &&
            widget.adventure.alterations.any(
              (t) =>
                  _normalizeTokenKey(t).contains('smoke') ||
                  _normalizeTokenKey(t).contains('fumig'),
            )) {
          widget.adventure.alterations.removeWhere(
            (t) =>
                _normalizeTokenKey(t).contains('smoke') ||
                _normalizeTokenKey(t).contains('fumig'),
          );
          widget.adventure.log(
            '[TOKEN] Smoke Bomb expired at end of offensive turn.',
          );
          widget.onChanged();
        }
        _smokeBombSuccess = false;
        _smokeBombUsed = false;
        _windShearActive = false;
        _heroWebbedConsumedThisPhase = false;
      }
      _phase = phase;
      _upkeepApplied = false;
      _blindPopinTriggered = false;
      _blindRollResolved = false;
      _evasivePopinTriggered = false;
      _evasiveRollResolved = false;
      _flightPopinTriggered = false;
      _flightRollResolved = false;
      if (phase == CombatPhase.minionUpkeep) {
        _handOfTheKingUsedThisTurn = false;
        if (enemy.profileKey == 'vert-vert-014') {
          _druidFormRolledThisUpkeep = false;
        }
      }
      _specialAttackReady = false;
      _specialAttackMode = false;
      _influenceRollReduction = 0;
      _resetBattleResolution();
      _configureDiceForPhase(autoRollAttack: false);
      if (phase == CombatPhase.hero && enemy.defenseDice == 0) {
        _refreshBattleResolutionFromDice();
      }
    });
    final headerText = switch (phase) {
      CombatPhase.heroUpkeep =>
        '### UPKEEP PHASE - ${widget.adventure.hero.label.toUpperCase()}',
      CombatPhase.hero =>
        '### ROLL PHASE - ${widget.adventure.hero.label.toUpperCase()}',
      CombatPhase.minionUpkeep =>
        '### UPKEEP PHASE - ${enemy.label.toUpperCase()}',
      CombatPhase.minionAttack =>
        '### ROLL PHASE - ${enemy.label.toUpperCase()}',
      CombatPhase.intro => '### COMBAT START - ${enemy.label.toUpperCase()}',
    };
    widget.adventure.log(headerText);
    if (phase == CombatPhase.heroUpkeep) {
      _applyHeroUpkeep();
    } else if (phase == CombatPhase.minionUpkeep) {
      _applyUpkeep();
    } else if (phase == CombatPhase.hero) {
      _applyHeroRollStart();
    } else if (phase == CombatPhase.minionAttack) {
      _applyMinionRollStart();
    }
    _recordTimelineEvent('phase_change');
    if (phase == CombatPhase.heroUpkeep || phase == CombatPhase.minionUpkeep) {
      _scrollToTop();
    } else if (phase == CombatPhase.hero || phase == CombatPhase.minionAttack) {
      _scrollToDiceBottom();
    }
  }

  Future<void> _applyHeroRollStart() async {
    if (_heroKnockdownSkippedRoll) {
      _advancePhase();
      return;
    }
    final tokensToRemind = <String>[];
    if (enemy.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'targeted' ||
          _normalizeTokenKey(t) == 'prispourcible',
    )) {
      tokensToRemind.add('Targeted');
    }
    if (enemy.alterations.any(_isFocusFireToken)) {
      tokensToRemind.add('Focus Fire');
    }
    if (enemy.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'sun-marked' ||
          _normalizeTokenKey(t) == 'sun marked' ||
          _normalizeTokenKey(t) == 'sunmarked',
    )) {
      tokensToRemind.add('Sun-Marked');
    }

    if (tokensToRemind.isNotEmpty) {
      await _triggerTokenAnimationDialogs(
        tokensToRemind,
        targetName: enemy.label,
        currentHp: enemy.health,
        currentCp: enemy.combatPoints,
        isRollPhase: true,
        isDefenderRollTokens: true,
        maskedTokens: enemy.maskedPopinTokens,
      );
      if (!mounted) return;
    }

    final hasEntangle = widget.adventure.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'entangle' ||
          _normalizeTokenKey(t) == 'enchevetrement',
    );
    final hasHex = widget.adventure.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'hex' || _normalizeTokenKey(t) == 'malefice',
    );
    final hasBarbedVine = widget.adventure.alterations.any(_isBarbedVineToken);
    final hasConstrict = widget.adventure.alterations.any(_isConstrictToken);
    final hasDecrepify = widget.adventure.alterations.any(_isDecrepifyToken);
    final hasDiceCube = widget.adventure.alterations.any(_isDiceCubeToken);
    final hasInfluence = widget.adventure.alterations.any(
      (t) => _normalizeTokenKey(t) == 'influence',
    );
    final hasKnockdown = widget.adventure.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'knockdown' ||
          _normalizeTokenKey(t) == 'terre' ||
          _normalizeTokenKey(t) == 'aterre' ||
          _normalizeTokenKey(t) == 'Ã terre',
    );
    final hasRealityWarp = widget.adventure.alterations.any(
      _isRealityWarpToken,
    );
    final hasShame = widget.adventure.alterations.any(_isShameToken);
    final hasWither = widget.adventure.alterations.any(
      (t) =>
          _normalizeTokenKey(t).contains('wither') ||
          _normalizeTokenKey(t).contains('fletrissement'),
    );
    final hasParlay = widget.adventure.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'parlay' ||
          _normalizeTokenKey(t) == 'pourparlers',
    );
    final hasSilence = widget.adventure.alterations.any(
      (t) => _normalizeTokenKey(t) == 'silence',
    );
    final hasCrit = widget.adventure.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'crit' ||
          _normalizeTokenKey(t) == 'critique',
    );
    final hasGuardBreak = widget.adventure.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'guardbreak' ||
          _normalizeTokenKey(t) == 'brisegarde',
    );
    final hasAccuracy = widget.adventure.alterations.any(_isAccuracyToken);
    _heroHexedThisAttack = hasHex;
    if (hasEntangle ||
        hasHex ||
        hasBarbedVine ||
        hasConstrict ||
        hasDecrepify ||
        hasDiceCube ||
        hasInfluence ||
        hasKnockdown ||
        hasRealityWarp ||
        hasShame ||
        hasWither ||
        hasParlay ||
        hasSilence ||
        hasGuardBreak ||
        hasAccuracy ||
        hasCrit) {
      await _triggerTokenAnimationDialogs(
        widget.adventure.alterations,
        targetName: widget.adventure.hero.label,
        currentHp: widget.adventure.health,
        currentCp: widget.adventure.combatPoints,
        isRollPhase: true,
        maskedTokens: widget.adventure.maskedPopinTokens,
      );
      if (!mounted) return;
      if (_heroKnockdownSkippedRoll) {
        _advancePhase();
        return;
      }
      if (hasRealityWarp) {
        setState(() {
          _heroRealityWarpThisAttack = true;
          if (_dice.length > 4) {
            _dice[4].isScarletWitch = true;
          }
          widget.adventure.alterations.removeWhere(_isRealityWarpToken);
          widget.adventure.log(
            '[TOKEN] Hero Reality Warp: 1 die replaced by Scarlet Witch die for this turn.',
          );
          widget.onChanged();
        });
      }
      if (hasSilence) {
        setState(() {
          _heroSilenceThisAttack = true;
          widget.adventure.alterations.removeWhere(
            (t) => _normalizeTokenKey(t) == 'silence',
          );
          widget.adventure.log(
            '[TOKEN] Silence triggered: Hero cannot use Status Effects, roll phase actions, or play cards.',
          );
          widget.onChanged();
        });
      }
      if (hasEntangle) {
        setState(() {
          widget.adventure.alterations.removeWhere(
            (t) =>
                _normalizeTokenKey(t) == 'entangle' ||
                _normalizeTokenKey(t) == 'enchevetrement',
          );
          widget.adventure.log(
            '[TOKEN] Hero Entangle: -1 roll attempt during this offensive roll phase.',
          );
          widget.onChanged();
        });
      }
    }
  }

  Future<void> _applyMinionRollStart() async {
    if (_minionKnockdownSkippedRoll) {
      _advancePhase();
      return;
    }
    final tokensToRemind = <String>[];
    if (widget.adventure.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'targeted' ||
          _normalizeTokenKey(t) == 'prispourcible',
    )) {
      tokensToRemind.add('Targeted');
    }
    if (widget.adventure.alterations.any(_isFocusFireToken)) {
      tokensToRemind.add('Focus Fire');
    }
    if (widget.adventure.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'sun-marked' ||
          _normalizeTokenKey(t) == 'sun marked' ||
          _normalizeTokenKey(t) == 'sunmarked',
    )) {
      tokensToRemind.add('Sun-Marked');
    }

    if (tokensToRemind.isNotEmpty) {
      await _triggerTokenAnimationDialogs(
        tokensToRemind,
        targetName: widget.adventure.hero.label,
        currentHp: widget.adventure.health,
        currentCp: widget.adventure.combatPoints,
        isRollPhase: true,
        isDefenderRollTokens: true,
        maskedTokens: widget.adventure.maskedPopinTokens,
      );
      if (!mounted) return;
    }

    final hasEntangle = enemy.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'entangle' ||
          _normalizeTokenKey(t) == 'enchevetrement',
    );
    final hasHex = enemy.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'hex' || _normalizeTokenKey(t) == 'malefice',
    );
    setState(() {
      _minionEntangledThisAttack = hasEntangle && !_isNaraxus;
      _minionHexedThisAttack = hasHex;
      for (final die in _dice) {
        die.isHexed = _minionHexedThisAttack;
      }
    });
    final hasBarbedVine = enemy.alterations.any(_isBarbedVineToken);
    final hasConstrict = enemy.alterations.any(_isConstrictToken);
    final hasDecrepify = enemy.alterations.any(_isDecrepifyToken);
    final hasDiceCube = enemy.alterations.any(_isDiceCubeToken);
    final hasInfluence = enemy.alterations.any(
      (t) => _normalizeTokenKey(t) == 'influence',
    );
    final hasKnockdown = enemy.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'knockdown' ||
          _normalizeTokenKey(t) == 'terre' ||
          _normalizeTokenKey(t) == 'aterre' ||
          _normalizeTokenKey(t) == 'Ã terre',
    );
    final hasRealityWarp = enemy.alterations.any(_isRealityWarpToken);
    final hasShame = enemy.alterations.any(_isShameToken);
    final hasWither = enemy.alterations.any(
      (t) =>
          _normalizeTokenKey(t).contains('wither') ||
          _normalizeTokenKey(t).contains('fletrissement'),
    );
    final hasParlay = enemy.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'parlay' ||
          _normalizeTokenKey(t) == 'pourparlers',
    );
    final hasSilence = enemy.alterations.any(
      (t) => _normalizeTokenKey(t) == 'silence',
    );
    final hasCrit = enemy.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'crit' ||
          _normalizeTokenKey(t) == 'critique',
    );
    final hasGuardBreak = enemy.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'guardbreak' ||
          _normalizeTokenKey(t) == 'brisegarde',
    );
    final hasAccuracy = enemy.alterations.any(_isAccuracyToken);
    if (hasEntangle ||
        hasHex ||
        hasBarbedVine ||
        hasConstrict ||
        hasDecrepify ||
        hasDiceCube ||
        hasInfluence ||
        hasKnockdown ||
        hasRealityWarp ||
        hasShame ||
        hasWither ||
        hasParlay ||
        hasSilence ||
        hasGuardBreak ||
        hasAccuracy ||
        hasCrit) {
      await _triggerTokenAnimationDialogs(
        enemy.alterations,
        targetName: enemy.label,
        currentHp: enemy.health,
        currentCp: enemy.combatPoints,
        isRollPhase: true,
        maskedTokens: enemy.maskedPopinTokens,
      );
      if (!mounted) return;
      if (_minionKnockdownSkippedRoll) {
        _advancePhase();
        return;
      }
      if (hasRealityWarp) {
        setState(() {
          _minionRealityWarpThisAttack = true;
          if (_dice.length > 4) {
            _dice[4].isScarletWitch = true;
          }
          enemy.alterations.removeWhere(_isRealityWarpToken);
          widget.adventure.log(
            '[TOKEN] ${enemy.label} Reality Warp: 1 die replaced by Scarlet Witch die for this turn.',
          );
          widget.onChanged();
        });
      }
      if (hasSilence) {
        setState(() {
          _minionSilenceThisAttack = true;
          enemy.alterations.removeWhere(
            (t) => _normalizeTokenKey(t) == 'silence',
          );
          widget.adventure.log(
            '[TOKEN] Silence triggered: ${enemy.label} cannot use Status Effects, roll phase actions, or play cards.',
          );
          widget.onChanged();
        });
      }
      if (hasEntangle) {
        setState(() {
          enemy.alterations.removeWhere(
            (t) =>
                _normalizeTokenKey(t) == 'entangle' ||
                _normalizeTokenKey(t) == 'enchevetrement',
          );
          widget.adventure.log(
            '[TOKEN] ${enemy.label} Entangle: -1 roll attempt (2 rolls max).',
          );
          widget.onChanged();
        });
      }
    }
    final isBossRoll =
        _isNaraxus ||
        enemy.profileKey == 'ourokhor' ||
        enemy.rank == EnemyRank.naraxus;
    if (!isBossRoll &&
        _aiMode &&
        _phase == CombatPhase.minionAttack &&
        _rollCount < _maxRolls) {
      _rollDice();
    }
  }

  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_combatScrollController.hasClients) {
        return;
      }
      _combatScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  void _scrollToDiceBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _diceSectionKey.currentContext;
      if (context == null) {
        return;
      }
      Scrollable.ensureVisible(
        context,
        alignment: 1.0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  void _scrollToRulesKey(GlobalKey key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = key.currentContext;
      if (context == null) {
        return;
      }
      Scrollable.ensureVisible(
        context,
        alignment: 0.02,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  void _scrollToExtraDiceKey(GlobalKey key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = key.currentContext;
      if (context == null) {
        return;
      }
      Scrollable.ensureVisible(
        context,
        alignment: 0.95,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  void _handleNextStep() {
    if (_phase == CombatPhase.hero || _phase == CombatPhase.minionAttack) {
      return;
    }
    if (_needsDruidFormRoll) {
      _scrollToExtraDiceKey(_extraDicePhaseKey);
      return;
    }
    _captureStepUndo();
    if (_phase == CombatPhase.heroUpkeep && !_heroUpkeepApplied) {
      _applyHeroUpkeep(captureUndo: false);
    }
    if (_phase == CombatPhase.minionUpkeep && !_upkeepApplied) {
      _applyUpkeep(captureUndo: false);
    }
    if (_phase != CombatPhase.hero && _phase != CombatPhase.minionAttack) {
      _advancePhase(captureUndo: false);
    }
  }

  void _advancePhase({bool captureUndo = true}) {
    if (captureUndo) {
      _captureStepUndo();
    }
    final next = switch (_phase) {
      CombatPhase.intro => _firstCombatPhaseFor(enemy),
      CombatPhase.heroUpkeep => CombatPhase.hero,
      CombatPhase.hero => CombatPhase.minionUpkeep,
      CombatPhase.minionUpkeep => CombatPhase.minionAttack,
      CombatPhase.minionAttack => CombatPhase.heroUpkeep,
    };
    if (_phase == CombatPhase.hero) {
      if (widget.adventure.alterations.any(
        (t) =>
            _normalizeTokenKey(t) == 'hex' ||
            _normalizeTokenKey(t) == 'malefice',
      )) {
        widget.adventure.alterations.removeWhere(
          (t) =>
              _normalizeTokenKey(t) == 'hex' ||
              _normalizeTokenKey(t) == 'malefice',
        );
        widget.adventure.log(
          '[TOKEN] Hero Hex removed at end of offensive turn.',
        );
        widget.onChanged();
      }
      if (_enemyWebbedConsumedThisPhase &&
          enemy.alterations.any(_isWebbedToken)) {
        enemy.alterations.removeWhere(_isWebbedToken);
        widget.adventure.log(
          '[TOKEN] Webbed removed from ${enemy.label} at end of offensive turn.',
        );
        widget.onChanged();
      }
      if (_smokeBombUsed &&
          enemy.alterations.any(
            (t) =>
                _normalizeTokenKey(t).contains('smoke') ||
                _normalizeTokenKey(t).contains('fumig'),
          )) {
        enemy.alterations.removeWhere(
          (t) =>
              _normalizeTokenKey(t).contains('smoke') ||
              _normalizeTokenKey(t).contains('fumig'),
        );
        widget.adventure.log(
          '[TOKEN] Smoke Bomb expired at end of offensive turn.',
        );
        widget.onChanged();
      }
      _smokeBombSuccess = false;
      _smokeBombUsed = false;
      _windShearActive = false;
      _enemyWebbedConsumedThisPhase = false;
      _battleAttackUndefendableFromWebbed = false;
      _heroHexedThisAttack = false;
      _heroRealityWarpThisAttack = false;
      _heroSilenceThisAttack = false;
      for (final die in _dice) {
        die.isScarletWitch = false;
      }
      _activeEnemyId = _firstEnemyTurnId();
    } else if (_phase == CombatPhase.minionUpkeep && _isViseerNode(enemy)) {
      final nextEnemy = _nextEnemyTurnIdAfter(enemy.id);
      if (nextEnemy != null) {
        _activeEnemyId = nextEnemy;
        _setPhase(CombatPhase.minionUpkeep);
        return;
      }
      _activeEnemyId = _nextLivingEnemyId();
      _setPhase(CombatPhase.heroUpkeep);
      return;
    } else if (_phase == CombatPhase.minionAttack) {
      if (enemy.alterations.any(
        (t) =>
            _normalizeTokenKey(t) == 'hex' ||
            _normalizeTokenKey(t) == 'malefice',
      )) {
        enemy.alterations.removeWhere(
          (t) =>
              _normalizeTokenKey(t) == 'hex' ||
              _normalizeTokenKey(t) == 'malefice',
        );
        widget.adventure.log(
          '[TOKEN] ${enemy.label} Hex removed at end of offensive turn.',
        );
        widget.onChanged();
      }
      if (_heroWebbedConsumedThisPhase &&
          widget.adventure.alterations.any(_isWebbedToken)) {
        widget.adventure.alterations.removeWhere(_isWebbedToken);
        widget.adventure.log(
          '[TOKEN] Webbed removed from Hero at end of offensive turn.',
        );
        widget.onChanged();
      }
      if (_smokeBombUsed &&
          widget.adventure.alterations.any(
            (t) =>
                _normalizeTokenKey(t).contains('smoke') ||
                _normalizeTokenKey(t).contains('fumig'),
          )) {
        widget.adventure.alterations.removeWhere(
          (t) =>
              _normalizeTokenKey(t).contains('smoke') ||
              _normalizeTokenKey(t).contains('fumig'),
        );
        widget.adventure.log(
          '[TOKEN] Smoke Bomb expired at end of offensive turn.',
        );
        widget.onChanged();
      }
      _smokeBombSuccess = false;
      _smokeBombUsed = false;
      _windShearActive = false;
      _heroWebbedConsumedThisPhase = false;
      _battleAttackUndefendableFromWebbed = false;
      _minionHexedThisAttack = false;
      _minionEntangledThisAttack = false;
      _minionRealityWarpThisAttack = false;
      _minionSilenceThisAttack = false;
      for (final die in _dice) {
        die.isHexed = false;
        die.isScarletWitch = false;
      }
      final nextEnemy = _nextEnemyTurnIdAfter(enemy.id);
      if (nextEnemy != null) {
        _activeEnemyId = nextEnemy;
        _setPhase(CombatPhase.minionUpkeep);
        return;
      }
      _activeEnemyId = _nextLivingEnemyId();
    }
    _setPhase(next);
  }

  int _firstEnemyTurnId() {
    final secondary = _secondaryEnemy;
    if (secondary != null && secondary.health > 0) {
      return secondary.id;
    }
    return _primaryEnemy.id;
  }

  int? _nextEnemyTurnIdAfter(int currentId) {
    final secondary = _secondaryEnemy;
    if (secondary != null &&
        currentId == secondary.id &&
        _primaryEnemy.health > 0) {
      return _primaryEnemy.id;
    }
    return null;
  }

  int _nextLivingEnemyId() {
    final secondary = _secondaryEnemy;
    if (_primaryEnemy.health > 0) {
      return _primaryEnemy.id;
    }
    if (secondary != null && secondary.health > 0) {
      return secondary.id;
    }
    return _primaryEnemy.id;
  }

  void _selectDualEnemyTarget(EnemyNode target) {
    if (!_canSwitchHeroTarget || target.health <= 0) {
      return;
    }
    setState(() {
      _activeEnemyId = target.id;
      _resetBattleResolution();
      _configureDiceForPhase(autoRollAttack: false);
    });
  }

  void _captureStepUndo() {
    _stepUndo = _FightStepSnapshot(
      phase: _phase,
      upkeepApplied: _upkeepApplied,
      heroUpkeepApplied: _heroUpkeepApplied,
      heroHp: widget.adventure.health,
      heroCp: widget.adventure.combatPoints,
      heroTokens: List<String>.from(widget.adventure.alterations),
      enemyHp: enemy.health,
      enemyCp: enemy.combatPoints,
      enemyTokens: List<String>.from(enemy.alterations),
      attackValue: _battleAttackValue,
      defenseValue: _battleDefenseValue,
      attackUndefendable: _battleAttackUndefendable,
      returnDamage: _battleReturnDamage,
      returnDamageUndefendable: _battleReturnDamageUndefendable,
      lifeSteal: _battleLifeSteal,
      loseHp: _battleLoseHp,
      enemyHeal: _battleEnemyHeal,
      secondaryEnemyHeal: _battleSecondaryEnemyHeal,
      cpSteal: _battleCpSteal,
      battleDiscardCards: _battleDiscardCards,
      battleDiscardPositiveToken: _battleDiscardPositiveToken,
      heroAttackCount: _heroAttackCount,
      heroAttackTotal: _heroAttackTotal,
      lastHeroAttack: _lastHeroAttack,
      lastBattleOutcomeMessage: _lastBattleOutcomeMessage,
      extraDiceOutcomeMessage: _extraDiceOutcomeMessage,
      battleHeroTokens: List<String>.from(_battleHeroTokens),
      battleMinionTokens: List<String>.from(_battleMinionTokens),
      battleNotes: List<String>.from(_battleNotes),
      dice: _dice
          .map(
            (die) => _DieSnapshot(
              id: die.id,
              value: die.value,
              reserved: die.reserved,
              settled: die.settled,
              rollTick: die.rollTick,
            ),
          )
          .toList(),
      diceToRoll: _diceToRoll,
      rollCount: _rollCount,
      editMode: _editMode,
      rerollOneMode: _rerollOneMode,
      editingDieId: _editingDieId,
      specialAttackMode: _specialAttackMode,
      druidFormRolledThisUpkeep: _druidFormRolledThisUpkeep,
      heroRealityWarpThisAttack: _heroRealityWarpThisAttack,
      minionRealityWarpThisAttack: _minionRealityWarpThisAttack,
      heroSilenceThisAttack: _heroSilenceThisAttack,
      minionSilenceThisAttack: _minionSilenceThisAttack,
      ourokhorPoisonGauge: _ourokhorPoisonGauge,
      ourokhorTriggeredMilestones: Set<int>.from(_ourokhorTriggeredMilestones),
    );
  }

  void _undoStep() {
    final snapshot = _stepUndo;
    if (snapshot == null) {
      return;
    }
    setState(() {
      _phase = snapshot.phase;
      _upkeepApplied = snapshot.upkeepApplied;
      _heroUpkeepApplied = snapshot.heroUpkeepApplied;
      widget.adventure.setHeroHealth(snapshot.heroHp);
      widget.adventure.setHeroPc(snapshot.heroCp);
      widget.adventure.alterations
        ..clear()
        ..addAll(snapshot.heroTokens);
      enemy.health = snapshot.enemyHp;
      enemy.combatPoints = snapshot.enemyCp;
      enemy.alterations
        ..clear()
        ..addAll(snapshot.enemyTokens);
      _defenseGainedChaos = 0;
      _extraGainedChaos = 0;
      _battleAttackValue = snapshot.attackValue;
      _battleDefenseValue = snapshot.defenseValue;
      _battleAttackUndefendable = snapshot.attackUndefendable;
      _battleReturnDamage = snapshot.returnDamage;
      _battleReturnDamageUndefendable = snapshot.returnDamageUndefendable;
      _battleLifeSteal = snapshot.lifeSteal;
      _battleLoseHp = snapshot.loseHp;
      _battleEnemyHeal = snapshot.enemyHeal;
      _battleSecondaryEnemyHeal = snapshot.secondaryEnemyHeal;
      _battleCpSteal = snapshot.cpSteal;
      _battleDiscardCards = snapshot.battleDiscardCards;
      _battleDiscardPositiveToken = snapshot.battleDiscardPositiveToken;
      _heroAttackCount = snapshot.heroAttackCount;
      _heroAttackTotal = snapshot.heroAttackTotal;
      _lastHeroAttack = snapshot.lastHeroAttack;
      _lastBattleOutcomeMessage = snapshot.lastBattleOutcomeMessage;
      _extraDiceOutcomeMessage = snapshot.extraDiceOutcomeMessage;
      _battleHeroTokens
        ..clear()
        ..addAll(snapshot.battleHeroTokens);
      _battleMinionTokens
        ..clear()
        ..addAll(snapshot.battleMinionTokens);
      _battleNotes
        ..clear()
        ..addAll(snapshot.battleNotes);
      _dice
        ..clear()
        ..addAll(
          snapshot.dice.map(
            (saved) => GameDie(id: saved.id)
              ..value = saved.value
              ..reserved = saved.reserved
              ..settled = saved.settled
              ..rollTick = saved.rollTick,
          ),
        );
      _diceToRoll = snapshot.diceToRoll;
      _rollCount = snapshot.rollCount;
      _editMode = snapshot.editMode;
      _rerollOneMode = snapshot.rerollOneMode;
      _editingDieId = snapshot.editingDieId;
      _specialAttackMode = snapshot.specialAttackMode;
      _druidFormRolledThisUpkeep = snapshot.druidFormRolledThisUpkeep;
      _heroRealityWarpThisAttack = snapshot.heroRealityWarpThisAttack;
      _minionRealityWarpThisAttack = snapshot.minionRealityWarpThisAttack;
      _heroSilenceThisAttack = snapshot.heroSilenceThisAttack;
      _minionSilenceThisAttack = snapshot.minionSilenceThisAttack;
      _ourokhorPoisonGauge = snapshot.ourokhorPoisonGauge;
      _ourokhorTriggeredMilestones = Set<int>.from(snapshot.ourokhorTriggeredMilestones);
      _stepUndo = null;
    });
    widget.onChanged();
  }

  Future<void> _restartCombatFromSettings(EnemyRank rank) async {
    final selectedProfile = await Navigator.of(context).push<EnemyProfile>(
      MaterialPageRoute<EnemyProfile>(
        builder: (_) => RecipeEnemySelectionPage(enemy: enemy, rank: rank),
      ),
    );
    if (!mounted || selectedProfile == null) {
      return;
    }
    setState(() {
      enemy.applyProfile(selectedProfile);
      _phase = CombatPhase.intro;
      _upkeepApplied = false;
      _heroUpkeepApplied = false;
      _specialAttackReady = false;
      _specialAttackMode = false;
      _showManualExtraDicePhase = false;
      _heroAttackCount = 0;
      _heroAttackTotal = 0;
      _lastHeroAttack = 0;
      _lastBattleOutcomeMessage = '';
      _extraDiceOutcomeMessage = '';
      _druidFormRolledThisUpkeep = false;
      _ourokhorPoisonGauge = 0;
      _ourokhorTriggeredMilestones = <int>{};
      _stepUndo = null;
      _resetBattleResolution();
      _configureDiceForPhase(autoRollAttack: false);
    });
    widget.onChanged();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => EnemyIntroPage(
          adventure: widget.adventure,
          enemy: enemy,
          onNext: () async => Navigator.of(context).pop(),
        ),
      ),
    );
    if (mounted) {
      _scrollToTop();
    }
  }

  void _configureDiceForPhase({required bool autoRollAttack}) {
    _resetDice();
    if (_phase == CombatPhase.hero) {
      _diceToRoll =
          (_isNaraxus && _isNaraxusHard) ? 2 : enemy.defenseDice.clamp(0, 5);
    } else if (_phase == CombatPhase.intro ||
        _phase == CombatPhase.heroUpkeep ||
        _phase == CombatPhase.minionUpkeep) {
      _diceToRoll = 0;
    } else if (_phase == CombatPhase.minionAttack) {
      _diceToRoll = _isNaraxus ? (_isNaraxusHard ? 2 : 1) : (enemy.attackDice > 0 ? enemy.attackDice : 5);
      if (autoRollAttack) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              _phase == CombatPhase.minionAttack &&
              _rollCount == 0) {
            _rollDice();
          }
        });
      }
    }
  }

  void _resetDice() {
    _rollCount = 0;
    _diceAnimationPending = false;
    _editingDieId = null;
    _editMode = false;
    _rerollOneMode = false;
    _specialAttackReady = false;
    _specialAttackMode = false;
    _defenseGainedChaos = 0;
    for (final die in _dice) {
      die
        ..value = null
        ..settled = true
        ..reserved = false
        ..isHexed = false
        ..isLocked = false;
    }
  }

  int get _visibleDiceCount {
    if (_specialAttackMode) {
      return 1;
    }
    if (_phase == CombatPhase.minionAttack) {
      if (_isNaraxus) return _isNaraxusHard ? 2 : 1;
      return enemy.attackDice > 0 ? enemy.attackDice : 5;
    }
    return _diceToRoll.clamp(0, 5);
  }

  List<GameDie> get _activeDice => _dice.take(_visibleDiceCount).toList();

  bool get _hasCurrentActionExtraRoll {
    if (_phase != CombatPhase.minionAttack) return false;
    for (final goal in enemy.attackPlan.goals) {
      if (goal.effect?.extraRoll != null && _symbolGoalMet(goal)) {
        return true;
      }
    }
    if (enemy.attackPlan.style == MinionAttackStyle.suite) {
      final values = _activeDice
          .map((die) => die.effectiveValue)
          .whereType<int>()
          .toList();
      final len = _bestSuiteLength(values);
      for (var l = len; l >= 3; l--) {
        final effect = enemy.attackPlan.suiteEffects[l];
        if (effect?.extraRoll != null) {
          return true;
        }
      }
    }
    return false;
  }

  bool get _showAiExtraDicePhase {
    if (_diceAnimationPending) {
      return false;
    }
    final hasRolledOrEdited =
        _rollCount > 0 || _activeDice.any((die) => die.value != null);
    if (!_aiMode || !hasRolledOrEdited) {
      return false;
    }
    if (_phase == CombatPhase.hero) {
      return _isViseerNode(enemy) && _viseerDefensePassivePending;
    }
    if (_phase != CombatPhase.minionAttack) {
      return false;
    }
    if (_specialAttackReady || _shouldResolveSpecialAttack()) {
      return true;
    }
    if (_isNaraxus) {
      final value = _dice.first.value;
      if (value == 6 && _minionHexedThisAttack) {
        return false;
      }
      return value == 3 || value == 6;
    }
    if (enemy.profileKey == 'oni-delirant') {
      return _symbolGoalMet(const SymbolGoal(yellow: 4));
    }
    if (enemy.profileKey == 'vert-vert-012') {
      return _symbolGoalMet(const SymbolGoal(yellow: 4));
    }
    if (enemy.profileKey == 'vert-vert-015') {
      return _symbolGoalMet(const SymbolGoal(white: 2, yellow: 3));
    }
    if (enemy.profileKey == 'vert-vert-017') {
      return _symbolGoalMet(const SymbolGoal(white: 2, red: 1));
    }
    if (enemy.profileKey == 'vert-vert-021') {
      return _symbolGoalMet(const SymbolGoal(yellow: 2, red: 1));
    }
    if (enemy.profileKey == 'bleu-bleu-003') {
      return _symbolGoalMet(const SymbolGoal(yellow: 2, red: 1));
    }
    return _hasCurrentActionExtraRoll ||
        (_attackNeedsExtraDice(enemy) && _currentAttackGoalMet());
  }

  bool get _showDruidFormRollPanel => _needsDruidFormRoll;
  bool _blindPopinTriggered = false;
  bool _blindRollResolved = false;

  bool get _hasActiveBlindOnAttacker {
    if (_blindRollResolved) return false;
    if (_phase != CombatPhase.hero && _phase != CombatPhase.minionAttack) return false;
    if (_battleAttackValue <= 0) return false;
    final isMinionAttacker = _phase == CombatPhase.minionAttack;
    final targetList = isMinionAttacker
        ? enemy.alterations
        : widget.adventure.alterations;
    return targetList.any(
      (t) => t.toLowerCase() == 'blind' || t.toLowerCase() == 'éblouissement' || t.toLowerCase() == 'eblouissement',
    );
  }

  bool get _hasActiveParlayOnAttacker {
    final isMinionAttacker = _phase == CombatPhase.minionAttack;
    final targetList = isMinionAttacker
        ? enemy.alterations
        : widget.adventure.alterations;
    return targetList.any(
      (t) => t.toLowerCase() == 'parlay' || t.toLowerCase() == 'pourparlers',
    );
  }

  bool get _showBlindExtraDicePhase => false;

  Future<void> _checkAndTriggerBlindPopin() async {
    if (_blindPopinTriggered || !mounted) return;
    if (_phase != CombatPhase.hero && _phase != CombatPhase.minionAttack) return;
    if (_battleAttackValue <= 0) return;

    final isMinion = _phase == CombatPhase.minionAttack;
    final tokens = isMinion ? enemy.alterations : widget.adventure.alterations;

    final hasBlind = tokens.any(
      (t) => t.toLowerCase() == 'blind' || t.toLowerCase() == 'éblouissement' || t.toLowerCase() == 'eblouissement',
    );

    if (!hasBlind) return;

    final rule = TokenCatalogRepository.byLabel('Blind');
    if (rule == null) return;

    final targetName = isMinion ? enemy.label : widget.adventure.hero.label;

    _blindPopinTriggered = true;
    final blindRollResult = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: 1,
      targetName: targetName,
      currentHp: isMinion ? enemy.health : widget.adventure.health,
      currentCp: isMinion ? enemy.combatPoints : widget.adventure.combatPoints,
    );

    if (mounted) {
      if (blindRollResult == null) {
        _blindPopinTriggered = false;
        setState(() {});
        return;
      }

      final roll = blindRollResult.dieRoll ?? blindRollResult.count;
      final targetList = isMinion
          ? enemy.alterations
          : widget.adventure.alterations;

      targetList.removeWhere(
        (t) =>
            t.toLowerCase() == 'blind' || t.toLowerCase() == 'Ã©blouissement',
      );

      _blindRollResolved = true;

      setState(() {
        if (roll <= 2) {
          _battleAttackValue = 0;
          _battleAttackUndefendable = false;
          _battleDefenseValue = 0;
          _extraDiceOutcomeMessage =
              'Blind roll: $roll.\nAttack Fails! 0 damage dealt (no defense required).';
          widget.adventure.log(
            'Blind roll $roll: attack fails! 0 damage dealt.',
          );
        } else {
          _refreshBattleResolutionFromDice();
          _extraDiceOutcomeMessage =
              'Blind roll: $roll.\nAttack Touches! Proceeding with defense.';
          widget.adventure.log('Blind roll $roll: attack touches.');
        }
        widget.onChanged();
      });
    }
  }

  Future<void> _resolveBlindRoll(List<GameDie> dice) async {
    final rolled = dice.where((die) => die.value != null).toList();
    if (rolled.isEmpty) return;
    _markExtraDiceSelection(dice, [rolled.first.id]);
    final roll = rolled.first.value!;

    final isMinionAttacker = _phase == CombatPhase.minionAttack;
    final targetList = isMinionAttacker
        ? enemy.alterations
        : widget.adventure.alterations;

    setState(() {
      targetList.removeWhere(
        (t) =>
            t.toLowerCase() == 'blind' || t.toLowerCase() == 'Ã©blouissement',
      );
      _blindRollResolved = true;

      if (roll <= 2) {
        _battleAttackValue = 0;
        _battleAttackUndefendable = false;
        _battleDefenseValue = 0;
        _extraDiceOutcomeMessage =
            'Blind roll: $roll.\nAttack Fails! 0 damage dealt (no defense required).';
        widget.adventure.log('Blind roll $roll: attack fails! 0 damage dealt.');
      } else {
        _refreshBattleResolutionFromDice();
        _extraDiceOutcomeMessage =
            'Blind roll: $roll.\nAttack Touches! Proceeding with normal combat.';
        widget.adventure.log('Blind roll $roll: attack touches.');
      }
      widget.onChanged();
    });
  }

  int _heroTurnCount = 0;
  int? _shadowsGainedHeroTurnCount;

  bool _isShadowsToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'shadows' || k == 'shadow' || k == 'ombre';
  }

  int get _heroShadowsCount =>
      widget.adventure.alterations.where(_isShadowsToken).length;

  int get _minionShadowsCount =>
      enemy.alterations.where(_isShadowsToken).length;

  bool get _shadowsActive =>
      _phase == CombatPhase.minionAttack &&
      _heroShadowsCount > 0 &&
      !_heroShadowsUsed;

  bool get _minionShadowsActive =>
      _phase == CombatPhase.hero &&
      (_minionShadowsCount > 0 || _battleMinionTokens.any(_isShadowsToken)) &&
      !_minionShadowsUsed;

  bool get _hasActiveShadowsOnHeroDefender {
    if (_phase != CombatPhase.minionAttack) return false;
    return widget.adventure.alterations.any(_isShadowsToken);
  }

  void _triggerHeroShadowsAttempt() {
    // Shadows is automatic and non-persistent.
  }

  void _triggerMinionShadowsAttempt() {
    // Shadows is automatic and non-persistent.
  }

  Future<void> _triggerShadowsPopin() async {
    final rule =
        TokenCatalogRepository.byLabel('Shadows') ??
        TokenCatalogRepository.byLabel('Ombre');
    if (rule == null) return;
    final currentCount = _heroShadowsCount;
    await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: currentCount,
      targetName: widget.adventure.hero.label,
      currentHp: widget.adventure.health,
      currentCp: widget.adventure.combatPoints,
      customMessage: 'Shadows triggered!',
    );
    if (mounted) {
      setState(() {});
    }
  }

  bool _evasivePopinTriggered = false;
  bool _evasiveRollResolved = false;
  bool _heroEvasiveAvoided = false;
  bool _minionEvasiveAvoided = false;

  bool _flightPopinTriggered = false;
  bool _flightRollResolved = false;
  bool _flightAvoided = false;
  bool _flightUndefendable = false;

  bool _isEvasiveToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'evasive' || k == 'evitement';
  }

  bool _isFlightToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'flight' || k == 'vol';
  }

  int get _heroFlightCount =>
      widget.adventure.alterations.where(_isFlightToken).length;

  int get _minionFlightCount => enemy.alterations.where(_isFlightToken).length;

  Future<void> _triggerHeroFlightAttempt() async {
    final rule =
        TokenCatalogRepository.byLabel('Flight') ??
        TokenCatalogRepository.byLabel('Vol');
    if (rule == null) return;

    final count = _heroFlightCount;
    if (count <= 0) return;

    final flightResult = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: count,
      targetName: widget.adventure.hero.label,
      currentHp: widget.adventure.health,
      currentCp: widget.adventure.combatPoints,
    );

    if (!mounted || flightResult == null) return;

    final success = flightResult.dieRoll == 6;
    final spent = flightResult.spentCount.clamp(1, count);

    for (var i = 0; i < spent; i++) {
      final idx = widget.adventure.alterations.indexWhere(_isFlightToken);
      if (idx != -1) widget.adventure.alterations.removeAt(idx);
    }

    if (success) {
      setState(() {
        if (_phase == CombatPhase.hero) {
          _flightUndefendable = true;
          _battleAttackUndefendable = true;
        } else if (_phase == CombatPhase.minionAttack) {
          _flightAvoided = true;
          _checkParasiteDefensiveTrigger(isHero: true, tokenUsed: 'Flight');
          _battleAttackValue = 0;
          _battleDefenseValue = 0;
        }
        _extraDiceOutcomeMessage =
            'Flight succeeded (tentatives: $spent).\n${_phase == CombatPhase.hero ? 'Attack becomes undefendable!' : 'Attack Avoided!'}';
        widget.adventure.log(
          '[TOKEN] ${widget.adventure.hero.label} spent $spent Flight: Success! -> ${_phase == CombatPhase.hero ? 'Undefendable attack' : 'Attack avoided'}.',
        );
        widget.onChanged();
      });
    } else {
      setState(() {
        _extraDiceOutcomeMessage =
            'Flight failed (tentatives: $spent).\nNormal rules apply.';
        widget.adventure.log(
          '[TOKEN] ${widget.adventure.hero.label} spent $spent Flight: Failed.',
        );
        widget.onChanged();
      });
    }
  }

  Future<bool> _checkAndTriggerFlightPopinOnEnemy() async {
    if (_flightPopinTriggered || _flightRollResolved || !mounted) return false;
    if (_phase != CombatPhase.hero) return false;

    final rule =
        TokenCatalogRepository.byLabel('Flight') ??
        TokenCatalogRepository.byLabel('Vol');
    if (rule == null) return false;

    final currentFlightCount = _minionFlightCount;
    if (currentFlightCount <= 0) return false;

    final currentEffectiveAttack = _battleAttackValue + _battleAttackModifier;
    final effectiveDefense = _isDefenderStunned ? 0 : _battleDefenseValue;
    final netDamage = max(0, currentEffectiveAttack - effectiveDefense);
    final willKill = (enemy.health - netDamage) <= 0;
    final isMajorDamage = netDamage >= 6; // Naxarus logic heuristic
    if (!willKill && !isMajorDamage) return false;
    if (netDamage <= 0) return false;

    _flightPopinTriggered = true;

    final flightResult = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: currentFlightCount,
      targetName: enemy.label,
      currentHp: enemy.health,
      currentCp: enemy.combatPoints,
    );

    if (!mounted || flightResult == null) {
      if (mounted) {
        setState(() {
          _flightPopinTriggered = false;
        });
      }
      return false;
    }

    final success = flightResult.dieRoll == 6;
    final spent = flightResult.spentCount.clamp(1, currentFlightCount);

    for (var i = 0; i < spent; i++) {
      final idx = enemy.alterations.indexWhere(_isFlightToken);
      if (idx != -1) enemy.alterations.removeAt(idx);
    }

    if (success) {
      setState(() {
        _battleAttackValue = 0;
        _battleDefenseValue = 0;
        _flightAvoided = true;
        _checkParasiteDefensiveTrigger(isHero: false, tokenUsed: 'Flight');
        _extraDiceOutcomeMessage =
            'Flight succeeded (tentatives: $spent).\nAttack Avoided! 0 damage dealt to ${enemy.label}.';
        widget.adventure.log(
          '[TOKEN] ${enemy.label} spent $spent Flight: Success! -> Attack avoided.',
        );
        widget.onChanged();
      });
    } else {
      setState(() {
        _extraDiceOutcomeMessage =
            'Flight failed (tentatives: $spent).\nNormal damage applies.';
        widget.adventure.log(
          '[TOKEN] ${enemy.label} spent $spent Flight: Failed.',
        );
        widget.onChanged();
      });
    }

    if (mounted) {
      setState(() {
        _flightPopinTriggered = false;
        _flightRollResolved = true;
      });
    }

    return true;
  }

  bool _isParasiteToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'parasite';
  }

  void _checkParasiteDefensiveTrigger({
    required bool isHero,
    required String tokenUsed,
  }) {
    final hasParasite = isHero
        ? widget.adventure.alterations.any(_isParasiteToken)
        : enemy.alterations.any(_isParasiteToken);

    if (hasParasite) {
      if (isHero) {
        widget.adventure.alterations.removeWhere(_isParasiteToken);
        widget.adventure.setHeroHealth(widget.adventure.health - 3);
        widget.adventure.log(
          '[TOKEN] $tokenUsed used defensively. Parasite detonates for 3 undefendable dmg on Hero.',
        );
      } else {
        enemy.alterations.removeWhere(_isParasiteToken);
        enemy.health = (enemy.health - 3).clamp(0, enemy.maxHealth);
        widget.adventure.log(
          '[TOKEN] $tokenUsed used defensively. Parasite detonates for 3 undefendable dmg on Minion.',
        );
      }

      final usedTokenRule = TokenCatalogRepository.byLabel(tokenUsed);
      final usedTokenImg = usedTokenRule?.imageAsset;
      final parasiteRule = TokenCatalogRepository.byLabel('Parasite');
      final parasiteImg = parasiteRule?.imageAsset;

      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xff181424),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xff8f43ff), width: 2),
          ),
          title: Row(
            children: [
              if (parasiteImg != null)
                Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: Image.asset(parasiteImg, width: 32, height: 32),
                ),
              const Expanded(
                child: Text(
                  'Parasite triggered',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${isHero ? widget.adventure.hero.label : enemy.label} spent a positive status effect ($tokenUsed) to prevent damage.',
                style: const TextStyle(color: Colors.white70),
              ),
              if (usedTokenImg != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12.0),
                  child: Image.asset(usedTokenImg, width: 48, height: 48),
                ),
              const Text(
                'Parasite is removed and deals 3 undefendable damage.',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text(
                'OK',
                style: TextStyle(color: Color(0xff8f43ff)),
              ),
            ),
          ],
        ),
      );
    }
  }

  String _formatTokensWithCounts(List<String> tokens) {
    final counts = <String, int>{};
    for (final t in tokens) {
      counts[t] = (counts[t] ?? 0) + 1;
    }
    return counts.entries
        .map((e) => e.value > 1 ? '${e.value}x ${e.key}' : e.key)
        .join(', ');
  }

  bool _isBleedToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'bleed' || k == 'hemorragie' || k == 'saignement';
  }

  bool _isTimeBomb1(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'timebomb1' ||
        k == 'bombearetardement1' ||
        k == 'bombeÃ retardement1';
  }

  bool _isTimeBomb2(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'timebomb2' ||
        k == 'bombearetardement2' ||
        k == 'bombeÃ retardement2' ||
        ((k == 'timebomb' ||
                k == 'bombearetardement' ||
                k == 'bombeÃ retardement') &&
            !k.contains('1'));
  }

  bool _isTimeBombToken(String t) {
    return _isTimeBomb1(t) || _isTimeBomb2(t);
  }

  bool _heroShadowsUsed = false;
  bool _minionShadowsUsed = false;

  bool _heroSneakAttackActive = false;
  int _heroSneakAttackBonus = 0;
  bool _minionSneakAttackActive = false;
  int _minionSneakAttackBonus = 0;

  int _preyUsedCount = 0;
  int _preyBonus = 0;
  int _honorDamageBonus = 0;
  int _honorTokensSpentThisTurn = 0;
  int _ninjitsuDamageBonus = 0;
  bool _ninjitsuUndefendable = false;
  bool _minionNinjitsuRolled = false;
  bool _protectUsed = false;
  bool _retributionUsed = false;

  bool _accuracyUsed = false;
  bool _critUsed = false;
  bool _guardBreakResolved = false;
  bool _guardBreakUsed = false;
  bool _guardBreakSuccess = false;
  List<int> _usedDamageBonusTokens = [];

  int get _availableProtectCount {
    final targetList = _phase == CombatPhase.hero
        ? enemy.alterations
        : widget.adventure.alterations;
    return targetList.where((t) => _normalizeTokenKey(t) == 'protect').length;
  }

  int get _availableRetributionCount {
    final targetList = _phase == CombatPhase.hero
        ? enemy.alterations
        : widget.adventure.alterations;
    return targetList
        .where((t) => _normalizeTokenKey(t) == 'retribution')
        .length;
  }

  bool get _minionAutoProtect {
    return _phase == CombatPhase.hero &&
        _battleAttackValue > 0 &&
        _availableProtectCount > 0;
  }

  bool get _minionAutoRetribution {
    int def = _battleDefenseValue;
    if (_minionAutoProtect) def += (_battleAttackValue / 2.0).ceil();
    return _phase == CombatPhase.hero &&
        (_battleAttackValue - def) > 0 &&
        _availableRetributionCount > 0;
  }

  int get _availableSalveCount {
    if (_phase == CombatPhase.heroUpkeep)
      return widget.adventure.alterations
          .where((t) => _normalizeTokenKey(t) == 'salve')
          .length;
    if (_phase == CombatPhase.minionUpkeep)
      return enemy.alterations
          .where((t) => _normalizeTokenKey(t) == 'salve')
          .length;
    return 0;
  }

  int get _availableNinjitsuCount {
    final targetList = _phase == CombatPhase.hero
        ? widget.adventure.alterations
        : enemy.alterations;
    return targetList
        .where(
          (t) =>
              _normalizeTokenKey(t) == 'ninjitsu' ||
              _normalizeTokenKey(t) == 'ninjutsu',
        )
        .length;
  }

  int get _availableHonorCount {
    final targetList = _phase == CombatPhase.hero
        ? widget.adventure.alterations
        : enemy.alterations;
    return targetList
        .where(
          (t) =>
              _normalizeTokenKey(t) == 'honor' ||
              _normalizeTokenKey(t) == 'honneur',
        )
        .length;
  }

  int get _minionAutoHonorBonus {
    if (_phase != CombatPhase.minionAttack || _battleAttackValue <= 0) return 0;
    final count = _availableHonorCount;
    if (count >= 2) return 3;
    if (count == 1) return 1;
    return 0;
  }

  int get _minionAutoHonorTokensToSpend {
    if (_phase != CombatPhase.minionAttack || _battleAttackValue <= 0) return 0;
    final count = _availableHonorCount;
    if (count >= 2) return 2;
    if (count == 1) return 1;
    return 0;
  }

  List<int> get _availableDamageBonusTokens {
    final targetList = _phase == CombatPhase.hero
        ? widget.adventure.alterations
        : enemy.alterations;
    final tokens = <int>[];
    for (final t in targetList) {
      final k = _normalizeTokenKey(t);
      if (k == 'damagebonus1' || k == 'degatbonus1') {
        tokens.add(1);
      } else if (k == 'damagebonus2' || k == 'degatbonus2')
        tokens.add(2);
      else if (k == 'damagebonus3' || k == 'degatbonus3')
        tokens.add(3);
      else if (k == 'damagebonus4' || k == 'degatbonus4')
        tokens.add(4);
    }
    return tokens;
  }

  bool _isCritToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'crit' || k == 'critique';
  }

  int get _attackerCritCount {
    final targetList = _phase == CombatPhase.hero
        ? widget.adventure.alterations
        : enemy.alterations;
    return targetList.where(_isCritToken).length;
  }

  bool _isSneakAttackToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'sneakattack' || k == 'attaquefurtive';
  }

  int get _heroSneakAttackCount =>
      widget.adventure.alterations.where(_isSneakAttackToken).length;

  int get _minionSneakAttackCount =>
      enemy.alterations.where(_isSneakAttackToken).length;

  bool _isGuardBreakToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'guardbreak' || k == 'brisegarde';
  }

  int get _heroGuardBreakCount =>
      widget.adventure.alterations.where(_isGuardBreakToken).length;

  int get _minionGuardBreakCount =>
      enemy.alterations.where(_isGuardBreakToken).length;

  bool _isPreyToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'prey' || k == 'proie';
  }

  int get _defenderPreyCount {
    final targetList = _phase == CombatPhase.hero
        ? enemy.alterations
        : widget.adventure.alterations;
    return targetList.where(_isPreyToken).length;
  }

  bool _isAccuracyToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'accuracy' || k == 'prÃ©cision' || k == 'precision';
  }

  int get _attackerAccuracyCount {
    final targetList = _phase == CombatPhase.hero
        ? widget.adventure.alterations
        : enemy.alterations;
    return targetList.where(_isAccuracyToken).length;
  }

  bool _isBarbedVineToken(String t) => _isBarbedVineAlteration(t);

  int get _heroBarbedVineCount =>
      widget.adventure.alterations.where(_isBarbedVineToken).length;

  int get _minionBarbedVineCount =>
      enemy.alterations.where(_isBarbedVineToken).length;

  bool _isConstrictToken(String t) => _isConstrictAlteration(t);
  bool _isDecrepifyToken(String t) => _isDecrepifyAlteration(t);
  bool _isDiceCubeToken(String t) => _isDiceCubeAlteration(t);
  bool _isEntangleToken(String t) => _isEntangleAlteration(t);

  int get _heroConstrictCount =>
      widget.adventure.alterations.where(_isConstrictToken).length;

  int get _minionConstrictCount =>
      enemy.alterations.where(_isConstrictToken).length;

  bool _isWellspringToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'wellspring' || k == 'source';
  }

  int get _heroWellspringCount =>
      widget.adventure.alterations.where(_isWellspringToken).length;

  int get _minionWellspringCount =>
      enemy.alterations.where(_isWellspringToken).length;

  bool _isBlindingLightToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'blindinglight' || k == 'lumiereaveuglante';
  }

  bool _blindingLightResolved = false;
  int? _blindingLightRoll;
  int _blindingLightReducedDamage = 0;
  int _blindingLightBaseAttack = 0;
  bool _blindingLightZeroDamage = false;
  int _defenseGainedChaos = 0;
  int _extraGainedChaos = 0;

  bool get _hasActiveBlindingLightOnAttacker {
    if (_blindingLightResolved) return false;
    final isMinionAttacker = _phase == CombatPhase.minionAttack;
    final isHeroAttacker = _phase == CombatPhase.hero;
    if (!isMinionAttacker && !isHeroAttacker) return false;
    final targetList = isMinionAttacker
        ? enemy.alterations
        : widget.adventure.alterations;
    return targetList.any(_isBlindingLightToken);
  }

  Future<void> _triggerHeroWellspringAttempt() async {
    final rule = TokenCatalogRepository.byLabel('Wellspring');
    if (rule == null) return;
    final result = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: 1,
      targetName: widget.adventure.hero.label,
      currentHp: widget.adventure.health,
      currentCp: widget.adventure.combatPoints,
    );
    if (result == null || result.dieRoll == null) return;
    final roll = result.dieRoll!;
    final heal = (roll / 2.0).ceil();
    setState(() {
      final oldHp = widget.adventure.health;
      widget.adventure.setHeroHealth(oldHp + heal, source: 'Wellspring');
      final idx = widget.adventure.alterations.indexWhere(_isWellspringToken);
      if (idx >= 0) widget.adventure.alterations.removeAt(idx);
      widget.adventure.log(
        '[TOKEN] Wellspring: ${widget.adventure.hero.label} rolled $roll -> +$heal HP ($oldHp âž” ${widget.adventure.health}).',
      );
      widget.onChanged();
    });
  }

  Future<void> _triggerMinionWellspringAttempt() async {
    final rule = TokenCatalogRepository.byLabel('Wellspring');
    if (rule == null) return;
    final result = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: 1,
      targetName: enemy.label,
      currentHp: enemy.health,
      currentCp: enemy.combatPoints,
    );
    if (result == null || result.dieRoll == null) return;
    final roll = result.dieRoll!;
    final heal = (roll / 2.0).ceil();
    setState(() {
      final oldHp = enemy.health;
      enemy.health = (enemy.health + heal).clamp(0, enemy.maxHealth);
      final idx = enemy.alterations.indexWhere(_isWellspringToken);
      if (idx >= 0) enemy.alterations.removeAt(idx);
      widget.adventure.log(
        '[TOKEN] Wellspring: ${enemy.label} rolled $roll -> +$heal HP ($oldHp âž” ${enemy.health}).',
      );
      widget.onChanged();
    });
  }

  Future<void> _checkAndTriggerBlindingLightPopin() async {
    final isMinion = _phase == CombatPhase.minionAttack;
    final targetList = isMinion
        ? enemy.alterations
        : widget.adventure.alterations;
    if (!targetList.any(_isBlindingLightToken)) return;

    final rule = TokenCatalogRepository.byLabel('Blinding Light');
    if (rule == null) return;

    final targetName = isMinion ? enemy.label : widget.adventure.hero.label;

    final result = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: 1,
      targetName: targetName,
      currentHp: isMinion ? enemy.health : widget.adventure.health,
      currentCp: isMinion ? enemy.combatPoints : widget.adventure.combatPoints,
    );

    if (result == null || result.dieRoll == null) return;

    final roll = result.dieRoll!;
    _blindingLightRoll = roll;
    _blindingLightResolved = true;

    targetList.removeWhere(_isBlindingLightToken);

    setState(() {
      _blindingLightBaseAttack = _battleAttackValue;
      if (roll == 1) {
        _blindingLightZeroDamage = true;
        _blindingLightReducedDamage = _battleAttackValue;
        _battleAttackValue = 0;
        _battleAttackUndefendable = false;
        widget.adventure.log(
          '[TOKEN] Blinding Light roll 1: Offensive Ability fails! 0 damage dealt (cannot be modified).',
        );
      } else if (roll == 2 || roll == 3) {
        final initialAtk = _battleAttackValue;
        final reduction = (initialAtk / 2.0).ceil();
        _blindingLightReducedDamage = reduction;
        _battleAttackValue = (initialAtk - reduction).clamp(0, 99);
        widget.adventure.log(
          '[TOKEN] Blinding Light roll $roll: Attack damage reduced by half (-$reduction). Net ATK: $_battleAttackValue.',
        );
      } else {
        _blindingLightReducedDamage = 0;
        widget.adventure.log(
          '[TOKEN] Blinding Light roll $roll: Full attack damage applies normally ($_battleAttackValue).',
        );
      }
      widget.onChanged();
    });
  }

  bool get _hasValidMinionAttack {
    if (_isNaraxus) return true;
    if (_shouldResolveSpecialAttack()) return true;
    if (_currentMinionAttackResult() != null) return true;
    if (_currentAttackGoalMet()) return true;
    if (_battleAttackValue > 0) return true;
    return false;
  }

  bool get _canUseAttackerGuardBreak {
    if (_guardBreakSuccess) return false;
    if (_phase == CombatPhase.hero) {
      if (_heroGuardBreakCount <= 0) return false;
      if (_battleAttackValue <= 0) return false;
      return true;
    } else if (_phase == CombatPhase.minionAttack) {
      if (_minionGuardBreakCount <= 0) return false;
      if (_battleAttackValue <= 0) return false;
      return true;
    }
    return false;
  }

  bool get _canUseAttackerSneakAttack {
    if (_phase == CombatPhase.hero) {
      if (_heroSneakAttackActive) return false;
      if (_heroSneakAttackCount <= 0) return false;
      if (_battleAttackValue <= 0) return false;
      if (_minionEvasiveAvoided || _minionAgilityAvoided) return false;
      final effectiveDefense =
          (_isDefenderStunned || _isCurrentAttackUndefendable)
          ? 0
          : (_battleDefenseValue + _battleDefenseModifier);
      final targetedMod = enemy.alterations.any(_isTargetedToken) ? 2 : 0;
      final focusFireMod = enemy.alterations.where(_isFocusFireToken).length;
      final currentDamage = max(
        0,
        (_battleAttackValue + targetedMod + focusFireMod) - effectiveDefense,
      );
      return currentDamage > 0;
    } else if (_phase == CombatPhase.minionAttack) {
      if (_minionSneakAttackActive) return false;
      if (_minionSneakAttackCount <= 0) return false;
      if (_battleAttackValue <= 0) return false;
      if (_heroEvasiveAvoided) return false;
      if (_shadowsActive) return false;
      if (_heroAgilityActive && _heroAgilitySuccesses >= 2) return false;
      final effectiveDefense =
          (_isDefenderStunned || _isCurrentAttackUndefendable)
          ? 0
          : (_battleDefenseValue + _battleDefenseModifier);
      final targetedMod = widget.adventure.alterations.any(_isTargetedToken)
          ? 2
          : 0;
      final focusFireMod = widget.adventure.alterations
          .where(_isFocusFireToken)
          .length;
      final currentDamage = max(
        0,
        (_battleAttackValue + targetedMod + focusFireMod) - effectiveDefense,
      );
      return currentDamage > 0;
    }
    return false;
  }

  bool get _canUseAccuracy {
    if (_accuracyUsed) return false;
    if (_attackerAccuracyCount == 0) return false;
    if (_battleAttackValue <= 0) return false;
    // Cannot use if already undefendable natively or from other sources
    if (_battleAttackUndefendable || _battleAttackUndefendableFromWebbed) {
      return false;
    }
    return true;
  }

  bool get _canUseCrit {
    if (_critUsed) return false;
    if (_attackerCritCount == 0) return false;
    if (_battleAttackValue <= 0) return false;
    return true;
  }

  bool get _canUsePrey {
    if (_defenderPreyCount <= _preyUsedCount) return false;
    if (_battleAttackValue <= 0) return false;

    if (_phase == CombatPhase.hero) {
      if (_minionEvasiveAvoided || _minionAgilityAvoided) return false;
      final effectiveDefense =
          (_isDefenderStunned || _isCurrentAttackUndefendable)
          ? 0
          : (_battleDefenseValue + _battleDefenseModifier);
      final targetedMod = enemy.alterations.any(_isTargetedToken) ? 2 : 0;
      final focusFireMod = enemy.alterations.where(_isFocusFireToken).length;
      final currentDamage = max(
        0,
        (_battleAttackValue + targetedMod + focusFireMod) - effectiveDefense,
      );
      return currentDamage > 0;
    } else if (_phase == CombatPhase.minionAttack) {
      if (_heroEvasiveAvoided) return false;
      if (_shadowsActive) return false;
      if (_heroAgilityActive && _heroAgilitySuccesses >= 2) return false;
      final effectiveDefense =
          (_isDefenderStunned || _isCurrentAttackUndefendable)
          ? 0
          : (_battleDefenseValue + _battleDefenseModifier);
      final targetedMod = widget.adventure.alterations.any(_isTargetedToken)
          ? 2
          : 0;
      final focusFireMod = widget.adventure.alterations
          .where(_isFocusFireToken)
          .length;
      final currentDamage = max(
        0,
        (_battleAttackValue + targetedMod + focusFireMod) - effectiveDefense,
      );
      return currentDamage > 0;
    }
    return false;
  }

  Future<void> _triggerHeroSneakAttackAttempt() async {
    final rule =
        TokenCatalogRepository.byLabel('Sneak Attack') ??
        TokenCatalogRepository.byLabel('Attaque furtive');
    if (rule == null) return;
    final count = _heroSneakAttackCount;
    if (count <= 0) return;

    final result = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: count,
      targetName: widget.adventure.hero.label,
      currentHp: widget.adventure.health,
      currentCp: widget.adventure.combatPoints,
    );

    if (!mounted || result == null) return;

    final roll = result.dieRoll;
    if (roll == null) return;

    final bonus = roll;

    final idx = widget.adventure.alterations.indexWhere(_isSneakAttackToken);
    if (idx != -1) {
      widget.adventure.alterations.removeAt(idx);
    }

    setState(() {
      _heroSneakAttackActive = true;
      _heroSneakAttackBonus = bonus;
      _extraDiceOutcomeMessage =
          'Sneak Attack roll: $roll -> +$bonus Attack Modifier!';
      widget.adventure.log(
        '[TOKEN] ${widget.adventure.hero.label} spent Sneak Attack: rolled $roll -> +$bonus Attack Modifier.',
      );
      widget.onChanged();
    });
  }

  Future<void> _triggerMinionSneakAttackAttempt() async {
    final rule =
        TokenCatalogRepository.byLabel('Sneak Attack') ??
        TokenCatalogRepository.byLabel('Attaque furtive');
    if (rule == null) return;
    final count = _minionSneakAttackCount;
    if (count <= 0) return;

    final result = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: count,
      targetName: enemy.label,
      currentHp: enemy.health,
      currentCp: enemy.combatPoints,
    );

    if (!mounted || result == null) return;

    final roll = result.dieRoll;
    if (roll == null) return;

    final bonus = roll;

    final idx = enemy.alterations.indexWhere(_isSneakAttackToken);
    if (idx != -1) {
      enemy.alterations.removeAt(idx);
    }

    setState(() {
      _minionSneakAttackActive = true;
      _minionSneakAttackBonus = bonus;
      _extraDiceOutcomeMessage =
          'Sneak Attack roll: $roll -> +$bonus Attack Modifier!';
      widget.adventure.log(
        '[TOKEN] ${enemy.label} spent Sneak Attack: rolled $roll -> +$bonus Attack Modifier.',
      );
      widget.onChanged();
    });
  }

  Future<void> _triggerHeroGuardBreakAttempt() async {
    final rule =
        TokenCatalogRepository.byLabel('Guard Break') ??
        TokenCatalogRepository.byLabel('Brise garde') ??
        TokenCatalogRepository.byLabel('Brisegarde');
    if (rule == null) return;
    final count = _heroGuardBreakCount;
    if (count <= 0) return;

    final result = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: count,
      targetName: widget.adventure.hero.label,
      currentHp: widget.adventure.health,
      currentCp: widget.adventure.combatPoints,
    );

    if (!mounted || result == null) return;

    final roll = result.dieRoll;
    if (roll == null) return;

    final idx = widget.adventure.alterations.indexWhere(_isGuardBreakToken);
    if (idx != -1) {
      widget.adventure.alterations.removeAt(idx);
    }

    final success = (roll == 4 || roll == 5);

    setState(() {
      _guardBreakResolved = true;
      _guardBreakUsed = true;
      _guardBreakSuccess = success;
      _extraDiceOutcomeMessage = success
          ? 'Guard Break roll: $roll -> Success! Attack becomes undefendable.'
          : 'Guard Break roll: $roll -> Failed.';
      widget.adventure.log(
        '[TOKEN] ${widget.adventure.hero.label} spent Guard Break: rolled $roll -> ${success ? "Success" : "Failed"}.',
      );
      widget.onChanged();
    });
  }

  Future<void> _triggerMinionGuardBreakAttempt() async {
    final rule =
        TokenCatalogRepository.byLabel('Guard Break') ??
        TokenCatalogRepository.byLabel('Brise garde') ??
        TokenCatalogRepository.byLabel('Brisegarde');
    if (rule == null) return;
    final count = _minionGuardBreakCount;
    if (count <= 0) return;

    final result = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: count,
      targetName: enemy.label,
      isMinion: true,
      currentHp: enemy.health,
      currentCp: enemy.combatPoints,
    );

    if (!mounted || result == null) return;

    final roll = result.dieRoll;
    if (roll == null) return;

    final idx = enemy.alterations.indexWhere(_isGuardBreakToken);
    if (idx != -1) {
      enemy.alterations.removeAt(idx);
    }

    final success = (roll == 4 || roll == 5);

    setState(() {
      _guardBreakResolved = true;
      _guardBreakUsed = true;
      _guardBreakSuccess = success;
      _extraDiceOutcomeMessage = success
          ? 'Guard Break roll: $roll -> Success! Attack becomes undefendable.'
          : 'Guard Break roll: $roll -> Failed.';
      widget.adventure.log(
        '[TOKEN] ${enemy.label} spent Guard Break: rolled $roll -> ${success ? "Success" : "Failed"}.',
      );
      widget.onChanged();
    });
  }

  void _triggerBarbedVine(int rolls) {
    setState(() {
      final dmg = (rolls - 1) > 0 ? (rolls - 1) * 1 : 0;
      _heroBarbedVineDamagePending = dmg;
      // On ne l'applique plus tout de suite, on l'appliquera a la fin (bouton OK)
      _heroBarbedVineUsed = true;
      widget.onChanged();
    });
  }

  void _triggerConstrict(int rolls) {
    setState(() {
      final cpLoss = (rolls - 1) > 0 ? (rolls - 1) * 1 : 0;
      if (cpLoss > 0) {
        widget.adventure.combatPoints = (widget.adventure.combatPoints - cpLoss)
            .clamp(0, 99);
        widget.adventure.log(
          '[TOKEN:Constrict] Hero lost $cpLoss CP immediately for roll attempt $rolls.',
        );
      }
      _heroConstrictUsed = true;
      widget.onChanged();
    });
  }

  void _triggerAccuracyAttempt() {
    final targetList = _phase == CombatPhase.hero
        ? widget.adventure.alterations
        : enemy.alterations;
    final idx = targetList.indexWhere(_isAccuracyToken);
    if (idx != -1) {
      targetList.removeAt(idx);
    }
    setState(() {
      _accuracyUsed = true;
    });
    final targetName = _phase == CombatPhase.hero
        ? widget.adventure.hero.label
        : enemy.label;
    widget.adventure.log(
      '[TOKEN] Accuracy used by $targetName: attack becomes undefendable.',
    );
    widget.onChanged();
  }

  void _triggerCritAttempt() {
    final targetList = _phase == CombatPhase.hero
        ? widget.adventure.alterations
        : enemy.alterations;
    final idx = targetList.indexWhere(_isCritToken);
    if (idx != -1) {
      targetList.removeAt(idx);
    }
    setState(() {
      _critUsed = true;
    });
    final targetName = _phase == CombatPhase.hero
        ? widget.adventure.hero.label
        : enemy.label;
    widget.adventure.log('[TOKEN] Crit used by $targetName: +4 damage.');
    widget.onChanged();
  }

  Future<int> _promptNinjitsuChoice() async {
    if (_phase == CombatPhase.minionAttack) {
      if (!_ninjitsuUndefendable && !_battleAttackUndefendable) {
        return 3; // Make undefendable
      }
      return 1; // +2 DMG
    }
    return await NinjitsuChoiceDialog.show(context);
  }

  void _triggerProtectAttempt() {
    final targetList = _phase == CombatPhase.hero
        ? enemy.alterations
        : widget.adventure.alterations;
    final idx = targetList.indexWhere(
      (t) => _normalizeTokenKey(t) == 'protect',
    );
    if (idx == -1) return;

    setState(() {
      targetList.removeAt(idx);
      _protectUsed = true;
      _battleDefenseValue += (_battleAttackValue / 2.0).ceil();
      widget.adventure.log(
        '[TOKEN] Protect used: Gained ${(_battleAttackValue / 2.0).ceil()} defense.',
      );
    });
    widget.onChanged();
  }

  void _triggerRetributionAttempt() {
    final targetList = _phase == CombatPhase.hero
        ? enemy.alterations
        : widget.adventure.alterations;
    final idx = targetList.indexWhere(
      (t) => _normalizeTokenKey(t) == 'retribution',
    );
    if (idx == -1) return;

    setState(() {
      targetList.removeAt(idx);
      _retributionUsed = true;
      widget.adventure.log('[TOKEN] Retribution used.');
    });
    widget.onChanged();
  }

  Future<void> _triggerNinjitsuAttempt() async {
    final targetList = _phase == CombatPhase.hero
        ? widget.adventure.alterations
        : enemy.alterations;
    final idx = targetList.indexWhere(
      (t) =>
          _normalizeTokenKey(t) == 'ninjitsu' ||
          _normalizeTokenKey(t) == 'ninjutsu',
    );
    if (idx == -1) return;
    final rule =
        TokenCatalogRepository.byLabel('Ninjitsu') ??
        TokenCatalogRepository.byLabel('Ninjutsu');
    if (rule == null) return;

    final result = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: 1,
      targetName: _phase == CombatPhase.hero
          ? widget.adventure.hero.label
          : enemy.label,
    );

    if (result != null && result.dieRoll != null && mounted) {
      targetList.removeAt(idx);
      final r = result.dieRoll!;
      if (r <= 3) {
        setState(() {
          _ninjitsuDamageBonus += 1;
        });
        widget.adventure.log('[TOKEN] Ninjitsu rolled $r: +1 DMG.');
      } else if (r <= 5) {
        setState(() {
          _ninjitsuDamageBonus += 2;
        });
        widget.adventure.log('[TOKEN] Ninjitsu rolled $r: +2 DMG.');
      } else {
        final choice = await _promptNinjitsuChoice();
        if (choice == 1) {
          setState(() {
            _ninjitsuDamageBonus += 2;
          });
          widget.adventure.log('[TOKEN] Ninjitsu rolled 6: Chose +2 DMG.');
        } else if (choice == 2) {
          final def = _phase == CombatPhase.hero
              ? enemy.alterations
              : widget.adventure.alterations;
          def.add('Delayed Poison');
          widget.adventure.log(
            '[TOKEN] Ninjitsu rolled 6: Chose Delayed Poison.',
          );
        } else if (choice == 3) {
          setState(() {
            _ninjitsuUndefendable = true;
          });
          widget.adventure.log(
            '[TOKEN] Ninjitsu rolled 6: Chose Undefendable.',
          );
        }
      }
      widget.onChanged();
    }
  }

  int get _availableSmokeBombCount {
    final targetList = _phase == CombatPhase.hero
        ? enemy.alterations
        : widget.adventure.alterations;
    return targetList
        .where(
          (t) =>
              _normalizeTokenKey(t).contains('smoke') ||
              _normalizeTokenKey(t).contains('fumig'),
        )
        .length;
  }

  bool get _canUseSmokeBomb {
    if (_smokeBombUsed && _smokeBombSuccess) return false;
    if (_phase == CombatPhase.hero) {
      if (_availableSmokeBombCount <= 0) return false;
      if (_battleAttackValue <= 0) return false;
      if (_battleAttackUndefendable) return false;
      return true;
    } else if (_phase == CombatPhase.minionAttack) {
      if (_availableSmokeBombCount <= 0) return false;
      if (_battleAttackValue <= 0) return false;
      if (_battleAttackUndefendable) return false;
      if (_battleAttackUndefendableFromWebbed) return false;
      return true;
    }
    return false;
  }

  Future<void> _triggerSmokeBombAttempt() async {
    final targetList = _phase == CombatPhase.hero
        ? enemy.alterations
        : widget.adventure.alterations;
    final idx = targetList.indexWhere(
      (t) =>
          _normalizeTokenKey(t).contains('smoke') ||
          _normalizeTokenKey(t).contains('fumig'),
    );
    if (idx == -1) return;
    final rule =
        TokenCatalogRepository.byLabel('Smoke Bomb') ??
        TokenCatalogRepository.byLabel('Bombe fumigÃ¨ne') ??
        TokenCatalogRepository.byLabel('Bombe fumigene');
    if (rule == null) return;

    final result = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: 1,
      targetName: _phase == CombatPhase.hero
          ? enemy.label
          : widget.adventure.hero.label,
    );

    if (result != null && result.dieRoll != null && mounted) {
      final r = result.dieRoll!;
      if (r <= 3) {
        setState(() {
          _smokeBombSuccess = true;
          _smokeBombUsed = true;
        });
        widget.adventure.log(
          '[TOKEN] Smoke Bomb rolled $r: Success! Damage cancelled.',
        );
      } else {
        targetList.removeAt(idx);
        setState(() {
          _smokeBombUsed = true;
        });
        widget.adventure.log('[TOKEN] Smoke Bomb rolled $r: Failed.');
      }
      widget.onChanged();
    }
  }

  Future<void> _triggerSalveAttempt() async {
    final isHero =
        _phase == CombatPhase.hero || _phase == CombatPhase.heroUpkeep;
    final targetList = isHero
        ? widget.adventure.alterations
        : enemy.alterations;
    final idx = targetList.indexWhere((t) => _normalizeTokenKey(t) == 'salve');
    if (idx == -1) return;

    final rule = TokenCatalogRepository.byLabel('Salve');
    if (rule != null && mounted) {
      final oldHp = isHero ? widget.adventure.health : enemy.health;
      final res = await TokenAnimationDialog.show(
        context,
        rule: rule,
        initialCount: 1,
        isMinion: !isHero,
        targetName: isHero ? widget.adventure.hero.label : enemy.label,
        currentHp: oldHp,
        currentCp: isHero ? widget.adventure.combatPoints : enemy.combatPoints,
      );
      if (res == null) return;
    }

    targetList.removeAt(idx);

    if (isHero) {
      widget.adventure.setHeroHealth(
        (widget.adventure.health + 6).clamp(0, 999),
        source: 'Salve',
      );
      widget.adventure.log('[TOKEN] Hero used Salve: +6 HP.');
    } else {
      enemy.health = (enemy.health + 6).clamp(0, 999);
      widget.adventure.log('[TOKEN] Enemy used Salve: +6 HP.');
    }
    setState(() {});
    widget.onChanged();
  }

  Future<void> _triggerHonorAttempt() async {
    final targetList = _phase == CombatPhase.hero
        ? widget.adventure.alterations
        : enemy.alterations;
    final count = targetList
        .where(
          (t) =>
              _normalizeTokenKey(t) == 'honor' ||
              _normalizeTokenKey(t) == 'honneur',
        )
        .length;
    if (count == 0) return;

    final result = await showDialog<int>(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: const Color(0xff181424),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xff8f43ff), width: 2),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/token/honor.png',
                      width: 48,
                      height: 48,
                      errorBuilder: (ctx, err, stack) => const Icon(
                        Icons.warning,
                        color: Colors.orange,
                        size: 48,
                      ),
                    ),
                    const SizedBox(width: 16),
                    const Text(
                      'Honor',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const Text(
                  'How many Honor tokens do you want to spend?',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Colors.white70),
                ),
                const SizedBox(height: 32),
                if (count >= 1) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xff8f43ff),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(1),
                      child: const Text(
                        'Spend 1 (+1 DMG)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (count >= 2) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xff8f43ff),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(2),
                      child: const Text(
                        'Spend 2 (+3 DMG)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextButton(
                  onPressed: () => Navigator.of(context).pop(0),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Colors.white54, fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (result != null && result > 0 && mounted) {
      setState(() {
        int removed = 0;
        targetList.removeWhere((t) {
          if (removed >= result) return false;
          if (_normalizeTokenKey(t) == 'honor' ||
              _normalizeTokenKey(t) == 'honneur') {
            removed++;
            return true;
          }
          return false;
        });
        _honorTokensSpentThisTurn += result;
        _honorDamageBonus = _honorTokensSpentThisTurn >= 2 ? 3 : 1;
      });
      final targetName = _phase == CombatPhase.hero
          ? widget.adventure.hero.label
          : enemy.label;
      final addedBonus = _honorTokensSpentThisTurn >= 2 ? 3 : 1;
      widget.adventure.log(
        '[TOKEN] $targetName spent $result Honor token(s) (Total spent this turn: $_honorTokensSpentThisTurn for +$addedBonus damage).',
      );
      widget.onChanged();
    }
  }

  void _triggerDamageBonusAttempt(int value) {
    setState(() {
      _usedDamageBonusTokens.add(value);
    });
    final targetName = _phase == CombatPhase.hero
        ? widget.adventure.hero.label
        : enemy.label;
    widget.adventure.log(
      '[TOKEN] Damage bonus $value used by $targetName: +$value damage.',
    );
    widget.onChanged();
  }

  int get _minionHandOfTheKingCount =>
      enemy.alterations.where(_isHandOfTheKingToken).length;

  Future<void> _triggerHandOfTheKingUltimateDefense() async {
    final tokenIdx = enemy.alterations.indexWhere(_isHandOfTheKingToken);
    if (tokenIdx < 0) return;
    setState(() {
      enemy.alterations.removeAt(tokenIdx);
    });
    widget.adventure.log(
      '[TOKEN] Hand of the King: Spent 1 token to defend against Ultimate.',
    );
    final success = await HandOfTheKingDialog.show(
      context,
      enemy: enemy,
      isDifficult: widget.adventure.config.isHandOfTheKingDifficult,
      isUltimateDefense: true,
    );
    if (!mounted) return;
    if (success) {
      widget.adventure.log(
        '[TOKEN] Hand of the King: SUCCESS! Hero must re-roll 1 die of their Ultimate.',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Hand of the King SUCCESS: Hero must re-roll 1 die of their Ultimate!',
          ),
          backgroundColor: Color(0xff182b49),
          duration: Duration(seconds: 4),
        ),
      );
    } else {
      widget.adventure.log(
        '[TOKEN] Hand of the King: FAILURE. Ultimate proceeds unmodified.',
      );
    }
    setState(() {});
    widget.onChanged();
  }

  Future<void> _triggerPreyAttempt() async {
    final rule =
        TokenCatalogRepository.byLabel('Prey') ??
        TokenCatalogRepository.byLabel('Proie');
    if (rule == null) return;

    final targetList = _phase == CombatPhase.hero
        ? enemy.alterations
        : widget.adventure.alterations;
    final targetName = _phase == CombatPhase.hero
        ? enemy.label
        : widget.adventure.hero.label;
    final currentHp = _phase == CombatPhase.hero
        ? enemy.health
        : widget.adventure.health;
    final currentCp = _phase == CombatPhase.hero
        ? enemy.combatPoints
        : widget.adventure.combatPoints;

    final result = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: targetList.where(_isPreyToken).length,
      targetName: targetName,
      currentHp: currentHp,
      currentCp: currentCp,
    );

    if (!mounted || result == null) return;

    final roll = result.dieRoll;
    if (roll == null) return;

    final bonus = result.preyBonus ?? 0;

    if (roll == 1) {
      final idx = targetList.indexWhere(_isPreyToken);
      if (idx != -1) {
        targetList.removeAt(idx);
      }
    }

    setState(() {
      _preyUsedCount++;
      _preyBonus += bonus;
      _extraDiceOutcomeMessage = 'Prey roll: $roll -> +$bonus Damage!';
      widget.adventure.log(
        '[TOKEN] Prey triggered on $targetName: rolled $roll -> +$bonus Damage.',
      );
      widget.onChanged();
    });
  }

  bool _isTargetedToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'targeted' || k == 'prispourcible';
  }

  bool _isWebbedToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'webbed' || k == 'entoile' || k == 'entoilÃ©';
  }

  bool _isFocusFireToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'focusfire' || k == 'tirciblÃ©' || k == 'tircible';
  }

  int get _battleAttackModifier {
    if (_battleAttackValue <= 0) return 0;
    var mod = 0;
    if (_critUsed || _minionAutoCrit) mod += 4;
    mod += _honorDamageBonus;
    mod += _ninjitsuDamageBonus;
    mod += _minionAutoHonorBonus;

    // Chaos token bonus: +1 per Chaos for Mage Lézard & Mage de l'Entropie, +3 per Chaos for Hydre Féroce
    if (_phase == CombatPhase.minionAttack) {
      if (enemy.profileKey == 'vert-vert-021' ||
          enemy.profileKey == 'bleu-bleu-003') {
        final chaosCount = enemy.alterations
            .where((t) => t.toLowerCase() == 'chaos')
            .length;
        mod += chaosCount;
      } else if (isHydraEnemy(enemy)) {
        mod += calculateHydraAttackBonus(enemy);
      }
    }

    // Auto-apply damage bonus for minion
    final usedDamageBonus = _phase == CombatPhase.hero
        ? _usedDamageBonusTokens
        : _availableDamageBonusTokens;
    for (final v in usedDamageBonus) {
      mod += v;
    }

    final defenderHasTargeted = _phase == CombatPhase.hero
        ? enemy.alterations.any(_isTargetedToken)
        : widget.adventure.alterations.any(_isTargetedToken);

    final defenderFocusFireCount = _phase == CombatPhase.hero
        ? enemy.alterations.where(_isFocusFireToken).length
        : widget.adventure.alterations.where(_isFocusFireToken).length;

    final attackerHasDecrepify = _phase == CombatPhase.hero
        ? widget.adventure.alterations.any(_isDecrepifyToken)
        : enemy.alterations.any(_isDecrepifyToken);

    final attackerHasShame = _phase == CombatPhase.hero
        ? widget.adventure.alterations.any(_isShameToken)
        : enemy.alterations.any(_isShameToken);

    final attackerWitherCount = _phase == CombatPhase.hero
        ? widget.adventure.alterations
              .where(
                (t) =>
                    _normalizeTokenKey(t).contains('wither') ||
                    _normalizeTokenKey(t).contains('flÃ©trissement') ||
                    _normalizeTokenKey(t).contains('fletrissement'),
              )
              .length
        : enemy.alterations
              .where(
                (t) =>
                    _normalizeTokenKey(t).contains('wither') ||
                    _normalizeTokenKey(t).contains('flÃ©trissement') ||
                    _normalizeTokenKey(t).contains('fletrissement'),
              )
              .length;

    mod += defenderHasTargeted ? 2 : 0;
    mod += defenderFocusFireCount;
    if (attackerHasDecrepify) mod -= 1;
    if (attackerHasShame) mod -= 1;
    mod -= attackerWitherCount;

    mod += _preyBonus;

    if (_phase == CombatPhase.hero && _heroSneakAttackActive) {
      mod += _heroSneakAttackBonus;
    } else if (_phase == CombatPhase.minionAttack && _minionSneakAttackActive) {
      mod += _minionSneakAttackBonus;
    }
    if (_phase == CombatPhase.minionAttack && _heroAgilityDamagePrevented > 0) {
      mod -= _heroAgilityDamagePrevented;
    }
    return mod;
  }

  int get _battleDefenseModifier {
    if (_phase == CombatPhase.minionAttack && _heroAgilityActive) {
      final incoming = _battleAttackValue + _battleAttackModifier;
      final baseDef = _isDefenderStunned ? 0 : _battleDefenseValue;
      final remainder = max(0, incoming - baseDef);
      if (_heroAgilitySuccesses >= 2) {
        return remainder;
      } else if (_heroAgilitySuccesses == 1) {
        return (remainder / 2).ceil();
      }
      return 0;
    }
    return 0;
  }

  int get _heroEvasiveCount =>
      widget.adventure.alterations.where((t) => _isEvasiveToken(t)).length;

  bool get _hasActiveEvasiveOnMinionDefender {
    if (_evasiveRollResolved) return false;
    if (_phase != CombatPhase.hero) return false;
    return enemy.alterations.any((t) => _isEvasiveToken(t));
  }

  bool get _hasActiveFlightOnMinionDefender {
    if (_flightRollResolved) return false;
    if (_phase != CombatPhase.hero) return false;
    return enemy.alterations.any((t) => _isFlightToken(t));
  }

  Future<void> _triggerHeroEvasiveAttempt() async {
    final rule =
        TokenCatalogRepository.byLabel('Evasive') ??
        TokenCatalogRepository.byLabel('Ã‰vitement');
    if (rule == null) return;

    final count = _heroEvasiveCount;
    if (count <= 0) return;

    final evasiveResult = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: count,
      targetName: widget.adventure.hero.label,
      currentHp: widget.adventure.health,
      currentCp: widget.adventure.combatPoints,
    );

    if (!mounted || evasiveResult == null) return;

    final roll = evasiveResult.dieRoll ?? evasiveResult.count;
    final spent = evasiveResult.spentCount.clamp(1, count);

    // Remove spent Evasive tokens
    for (var i = 0; i < spent; i++) {
      final idx = widget.adventure.alterations.indexWhere(
        (t) => _isEvasiveToken(t),
      );
      if (idx != -1) {
        widget.adventure.alterations.removeAt(idx);
      }
    }

    if (roll <= 2) {
      setState(() {
        _heroEvasiveAvoided = true;
        _checkParasiteDefensiveTrigger(isHero: true, tokenUsed: 'Evasive');
        _battleAttackValue = 0;
        _battleDefenseValue = 0;
        _extraDiceOutcomeMessage =
            'Evasive roll: $roll (tentatives: $spent).\nAttack Avoided! 0 damage taken by ${widget.adventure.hero.label}.';
        widget.adventure.log(
          '[TOKEN] ${widget.adventure.hero.label} spent $spent Evasive: rolled $roll -> 0 damage taken.',
        );
        widget.onChanged();
      });
    } else {
      setState(() {
        _extraDiceOutcomeMessage =
            'Evasive roll: $roll (tentatives: $spent).\nEvasive Failed! Normal damage applies.';
        widget.adventure.log(
          '[TOKEN] ${widget.adventure.hero.label} spent $spent Evasive: rolled $roll -> failed ($roll).',
        );
        widget.onChanged();
      });
    }
  }

  Future<bool> _checkAndTriggerEvasivePopin() async {
    if (_evasivePopinTriggered || _evasiveRollResolved || !mounted) {
      return false;
    }
    if (_phase != CombatPhase.hero) return false;

    final rule =
        TokenCatalogRepository.byLabel('Evasive') ??
        TokenCatalogRepository.byLabel('Ã‰vitement');
    if (rule == null) return false;

    final currentEvasiveCount = enemy.alterations
        .where((t) => _isEvasiveToken(t))
        .length;
    if (currentEvasiveCount <= 0) return false;

    final currentEffectiveAttack = _battleAttackValue + _battleAttackModifier;
    final effectiveDefense = _isDefenderStunned ? 0 : _battleDefenseValue;
    final netDamage = max(0, currentEffectiveAttack - effectiveDefense);
    final willKill = (enemy.health - netDamage) <= 0;
    final isMajorDamage = netDamage >= 9;
    if (!willKill && !isMajorDamage) return false;
    if (netDamage <= 0) return false;

    _evasivePopinTriggered = true;

    final evasiveResult = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: currentEvasiveCount,
      targetName: enemy.label,
      currentHp: enemy.health,
      currentCp: enemy.combatPoints,
    );

    if (!mounted || evasiveResult == null) {
      if (mounted) {
        setState(() {
          _evasivePopinTriggered = false;
        });
      }
      return false;
    }

    final roll = evasiveResult.dieRoll ?? evasiveResult.count;
    final spent = evasiveResult.spentCount.clamp(1, currentEvasiveCount);

    // Remove spent Evasive tokens
    for (var i = 0; i < spent; i++) {
      final idx = enemy.alterations.indexWhere((t) => _isEvasiveToken(t));
      if (idx != -1) {
        enemy.alterations.removeAt(idx);
      }
    }

    if (roll <= 2) {
      setState(() {
        _battleAttackValue = 0;
        _battleDefenseValue = 0;
        _minionEvasiveAvoided = true;
        _checkParasiteDefensiveTrigger(isHero: false, tokenUsed: 'Evasive');
        _extraDiceOutcomeMessage =
            'Evasive roll: $roll (tentatives: $spent).\nAttack Avoided! 0 damage dealt to ${enemy.label}.';
        widget.adventure.log(
          '[TOKEN] ${enemy.label} spent $spent Evasive: rolled $roll -> 0 damage taken.',
        );
        widget.onChanged();
      });
    } else {
      setState(() {
        _extraDiceOutcomeMessage =
            'Evasive roll: $roll (tentatives: $spent).\nEvasive Failed! ($spent token(s) used)';
        widget.adventure.log(
          '[TOKEN] ${enemy.label} spent $spent Evasive: rolled $roll -> failed, normal damage applies.',
        );
        widget.onChanged();
      });
    }

    if (mounted) {
      setState(() {
        _evasivePopinTriggered = false;
        _evasiveRollResolved = true;
      });
    }

    return true;
  }

  bool _agilityPopinTriggered = false;
  bool _agilityRollResolved = false;
  bool _heroAgilityActive = false;
  int _heroAgilitySuccesses = 0;
  int _heroAgilityDamagePrevented = 0;
  bool _minionAgilityAvoided = false;

  bool _isAgilityToken(String t) {
    final k = _normalizeTokenKey(t);
    return k == 'agility' || k == 'agilite' || k == 'agilitÃ©';
  }

  int get _heroAgilityCount =>
      widget.adventure.alterations.where((t) => _isAgilityToken(t)).length;

  bool get _hasActiveAgilityOnMinionDefender {
    if (_agilityRollResolved) return false;
    if (_phase != CombatPhase.hero) return false;
    return enemy.alterations.any((t) => _isAgilityToken(t));
  }

  Future<void> _triggerHeroAgilityAttempt() async {
    final rule =
        TokenCatalogRepository.byLabel('Agility') ??
        TokenCatalogRepository.byLabel('AgilitÃ©');
    if (rule == null) return;

    final count = _heroAgilityCount;
    if (count <= 0) return;

    final agilityResult = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: count,
      targetName: widget.adventure.hero.label,
      currentHp: widget.adventure.health,
      currentCp: widget.adventure.combatPoints,
    );

    if (!mounted || agilityResult == null) return;

    final spent = agilityResult.spentCount.clamp(1, count);
    final newSuccesses =
        agilityResult.agilitySuccessCount ??
        ((agilityResult.dieRoll != null && agilityResult.dieRoll! <= 3)
            ? 1
            : 0);

    // Remove spent Agility tokens
    for (var i = 0; i < spent; i++) {
      final idx = widget.adventure.alterations.indexWhere(
        (t) => _isAgilityToken(t),
      );
      if (idx != -1) {
        widget.adventure.alterations.removeAt(idx);
      }
    }

    setState(() {
      _heroAgilityActive = true;
      _heroAgilitySuccesses = (_heroAgilitySuccesses + newSuccesses).clamp(
        0,
        2,
      );

      final incomingDamage = _battleAttackValue + _battleAttackModifier;
      final effectiveDefense = _isDefenderStunned ? 0 : _battleDefenseValue;
      final remainder = max(0, incomingDamage - effectiveDefense);

      if (_heroAgilitySuccesses >= 2) {
        _heroAgilityDamagePrevented = remainder;
        _checkParasiteDefensiveTrigger(isHero: true, tokenUsed: 'Agility');
        _extraDiceOutcomeMessage =
            'Agility (2/2 rÃ©ussis) :\nAttaque totalement annulÃ©e ! 0 dÃ©gÃ¢t subi par ${widget.adventure.hero.label}.';
        widget.adventure.log(
          '[TOKEN] ${widget.adventure.hero.label} spent $spent Agility: 2 successes -> 0 damage taken.',
        );
      } else if (_heroAgilitySuccesses == 1) {
        final prevented = (remainder / 2).ceil();
        _heroAgilityDamagePrevented = prevented;
        _checkParasiteDefensiveTrigger(isHero: true, tokenUsed: 'Agility');
        _extraDiceOutcomeMessage =
            'Agility (1/2 rÃ©ussi) :\nDÃ©gÃ¢ts divisÃ©s par 2 (-$prevented dÃ©gÃ¢ts reÃ§us).';
        widget.adventure.log(
          '[TOKEN] ${widget.adventure.hero.label} spent $spent Agility: 1 success -> prevented $prevented dmg.',
        );
      } else {
        _heroAgilityDamagePrevented = 0;
        _extraDiceOutcomeMessage =
            'Agility (0/$spent rÃ©ussi) :\nÃ‰chec ! DÃ©gÃ¢ts normaux appliquÃ©s.';
        widget.adventure.log(
          '[TOKEN] ${widget.adventure.hero.label} spent $spent Agility: failed -> normal damage applies.',
        );
      }
      widget.onChanged();
    });
  }

  Future<bool> _checkAndTriggerSmokeBombPopinOnEnemy() async {
    if (_smokeBombUsed || !mounted) return false;
    if (_phase != CombatPhase.hero) return false;
    if (_battleAttackUndefendable) return false;

    final idx = enemy.alterations.indexWhere(
      (t) =>
          _normalizeTokenKey(t).contains('smoke') ||
          _normalizeTokenKey(t).contains('fumig'),
    );
    if (idx == -1) return false;

    final rule =
        TokenCatalogRepository.byLabel('Smoke Bomb') ??
        TokenCatalogRepository.byLabel('Bombe fumigÃ¨ne') ??
        TokenCatalogRepository.byLabel('Bombe fumigene');
    if (rule == null) return false;

    final result = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: 1,
      targetName: enemy.label,
    );

    if (result != null && result.dieRoll != null && mounted) {
      final r = result.dieRoll!;
      if (r <= 3) {
        setState(() {
          _smokeBombSuccess = true;
          _smokeBombUsed = true;
        });
        widget.adventure.log(
          '[TOKEN] Minion Smoke Bomb rolled $r: Success! Damage cancelled.',
        );
      } else {
        enemy.alterations.removeAt(idx);
        setState(() {
          _smokeBombUsed = true;
        });
        widget.adventure.log('[TOKEN] Minion Smoke Bomb rolled $r: Failed.');
      }
      widget.onChanged();
      return true;
    }
    return false;
  }

  Future<bool> _checkAndTriggerAgilityPopinOnEnemy() async {
    if (_agilityPopinTriggered || _agilityRollResolved || !mounted) {
      return false;
    }
    if (_phase != CombatPhase.hero) return false;

    final rule =
        TokenCatalogRepository.byLabel('Agility') ??
        TokenCatalogRepository.byLabel('AgilitÃ©');
    if (rule == null) return false;

    final currentAgilityCount = enemy.alterations
        .where((t) => _isAgilityToken(t))
        .length;
    if (currentAgilityCount <= 0) return false;

    final currentEffectiveAttack = _battleAttackValue + _battleAttackModifier;
    final effectiveDefense = _isDefenderStunned ? 0 : _battleDefenseValue;
    final netDamage = max(0, currentEffectiveAttack - effectiveDefense);
    if (netDamage <= 0) return false;

    _agilityPopinTriggered = true;

    final agilityResult = await TokenAnimationDialog.show(
      context,
      rule: rule,
      initialCount: currentAgilityCount,
      targetName: enemy.label,
      currentHp: enemy.health,
      currentCp: enemy.combatPoints,
    );

    if (!mounted || agilityResult == null) {
      if (mounted) {
        setState(() {
          _agilityPopinTriggered = false;
        });
      }
      return false;
    }

    final spent = agilityResult.spentCount.clamp(1, currentAgilityCount);
    final successes =
        agilityResult.agilitySuccessCount ??
        ((agilityResult.dieRoll != null && agilityResult.dieRoll! <= 3)
            ? 1
            : 0);

    // Remove spent Agility tokens
    for (var i = 0; i < spent; i++) {
      final idx = enemy.alterations.indexWhere((t) => _isAgilityToken(t));
      if (idx != -1) {
        enemy.alterations.removeAt(idx);
      }
    }

    if (successes >= 2) {
      setState(() {
        _battleAttackValue = 0;
        _battleDefenseValue = 0;
        _minionAgilityAvoided = true;
        _checkParasiteDefensiveTrigger(isHero: false, tokenUsed: 'Agility');
        _extraDiceOutcomeMessage =
            'Agility (2/2 rÃ©ussis) :\nAttaque totalement annulÃ©e ! 0 dÃ©gÃ¢t infligÃ© Ã  ${enemy.label}.';
        widget.adventure.log(
          '[TOKEN] ${enemy.label} spent $spent Agility: 2 successes -> 0 damage taken.',
        );
        widget.onChanged();
      });
    } else if (successes == 1) {
      final prevented = (netDamage / 2).ceil();
      setState(() {
        _battleAttackValue = max(0, _battleAttackValue - prevented);
        _extraDiceOutcomeMessage =
            'Agility (1/2 rÃ©ussi) :\nDÃ©gÃ¢ts divisÃ©s par 2 (-$prevented dÃ©gÃ¢ts infligÃ©s).';
        widget.adventure.log(
          '[TOKEN] ${enemy.label} spent $spent Agility: 1 success -> prevented $prevented dmg.',
        );
        widget.onChanged();
      });
    } else {
      setState(() {
        _extraDiceOutcomeMessage =
            'Agility (0/$spent rÃ©ussi) :\nÃ‰chec ! DÃ©gÃ¢ts normaux appliquÃ©s.';
        widget.adventure.log(
          '[TOKEN] ${enemy.label} spent $spent Agility: failed -> normal damage applies.',
        );
        widget.onChanged();
      });
    }

    if (mounted) {
      setState(() {
        _agilityPopinTriggered = false;
        _agilityRollResolved = true;
      });
    }

    return true;
  }

  bool get _needsDruidFormRoll =>
      _aiMode &&
      enemy.profileKey == 'vert-vert-014' &&
      _phase == CombatPhase.minionUpkeep &&
      !_upkeepApplied &&
      !_druidFormRolledThisUpkeep;

  void _resolveDruidFormRoll(List<GameDie> dice) {
    final rolled = dice.where((die) => die.value != null).toList();
    if (rolled.isEmpty) {
      return;
    }
    _markExtraDiceSelection(dice, [rolled.first.id]);
    final roll = rolled.first.value!;
    final form = roll <= 3 ? 'Forme Ours' : 'Forme Elan';
    setState(() {
      enemy.alterations.removeWhere(
        (token) => token == 'Forme Ours' || token == 'Forme Elan',
      );
      enemy.alterations.add(form);
      _druidFormRolledThisUpkeep = true;
      _extraDiceOutcomeMessage =
          'Druid form roll: $roll.\n'
          '${form == 'Forme Ours' ? 'Bear Form' : 'Elk Form'} is active until the next Druid upkeep.';
      widget.adventure.log(
        '${enemy.label} form roll $roll: ${form == 'Forme Ours' ? 'Bear Form' : 'Elk Form'}.',
      );
      widget.onChanged();
    });
  }

  int get _extraDiceCount {
    if (_phase == CombatPhase.hero &&
        _isViseerNode(enemy) &&
        _viseerDefensePassivePending) {
      return 1;
    }
    if (_isNaraxus && _dice.first.value == 3) {
      return 4;
    }
    if (_isNaraxus && _dice.first.value == 6) {
      return 1;
    }
    if (enemy.profileKey == 'vert-vert-012') {
      return 2;
    }
    if (enemy.profileKey == 'vert-vert-015') {
      return 1;
    }
    if (enemy.profileKey == 'vert-vert-017') {
      return 1;
    }
    if (enemy.profileKey == 'vert-vert-021') {
      return 1;
    }
    if (enemy.profileKey == 'bleu-bleu-003') {
      return 1;
    }
    if (enemy.profileKey == 'oni-delirant') {
      return 1;
    }
    if (enemy.profileKey == 'orange-orange-007') {
      final chaosCount = enemy.alterations
          .where((t) => _normalizeTokenKey(t) == 'chaos')
          .length;
      return (2 + chaosCount).clamp(2, 5);
    }
    for (final goal in enemy.attackPlan.goals) {
      final extraRoll = goal.effect?.extraRoll;
      if (extraRoll != null && _symbolGoalMet(goal)) {
        if (enemy.profileKey == 'orange-orange-007') {
          final chaosCount = enemy.alterations
              .where((t) => _normalizeTokenKey(t) == 'chaos')
              .length;
          return (2 + chaosCount).clamp(2, 5);
        }
        return extraRoll.dice;
      }
    }
    if (enemy.attackPlan.style == MinionAttackStyle.suite) {
      final values = _activeDice
          .map((die) => die.effectiveValue)
          .whereType<int>()
          .toList();
      final len = _bestSuiteLength(values);
      for (var l = len; l >= 3; l--) {
        final effect = enemy.attackPlan.suiteEffects[l];
        if (effect?.extraRoll != null) {
          return effect!.extraRoll!.dice;
        }
      }
    }
    return _extraDiceCountFor(enemy);
  }

  String get _extraDicePhaseTitle {
    if (_phase == CombatPhase.hero &&
        _isViseerNode(enemy) &&
        _viseerDefensePassivePending) {
      return 'Viseer passive extra roll';
    }
    if (_isNaraxus && _dice.first.value == 3) {
      return enemy.profileKey == 'ourokhor'
          ? 'Corrosive Maw extra roll'
          : 'Gashing Bite extra roll';
    }
    if (_isNaraxus && _dice.first.value == 6) {
      return enemy.profileKey == 'ourokhor'
          ? 'Apocalyptic Surge extra roll'
          : "Dragon's Might extra roll";
    }
    if (enemy.profileKey == 'oni-delirant') {
      return 'Onisima extra roll';
    }
    if (enemy.profileKey == 'vert-vert-012') {
      return 'Rocalanche extra roll';
    }
    if (enemy.profileKey == 'vert-vert-015') {
      return 'Abnegation extra roll';
    }
    if (enemy.profileKey == 'vert-vert-017') {
      return 'Claquement de Crocs extra roll';
    }
    if (enemy.profileKey == 'vert-vert-021') {
      return 'Sorcellerie Ophique extra roll';
    }
    if (enemy.profileKey == 'bleu-bleu-003') {
      return 'Sorcellerie Chaotique extra roll';
    }
    for (final goal in enemy.attackPlan.goals) {
      final extraRoll = goal.effect?.extraRoll;
      if (extraRoll != null && _symbolGoalMet(goal)) {
        final label = goal.effect?.label ?? '';
        if (label.isNotEmpty) return '$label extra roll';
      }
    }
    if (enemy.attackPlan.style == MinionAttackStyle.suite) {
      final values = _activeDice
          .map((die) => die.effectiveValue)
          .whereType<int>()
          .toList();
      final len = _bestSuiteLength(values);
      for (var l = len; l >= 3; l--) {
        final effect = enemy.attackPlan.suiteEffects[l];
        if (effect?.extraRoll != null) {
          final label = effect!.label ?? '';
          if (label.isNotEmpty) return '$label extra roll';
        }
      }
    }
    return '${enemy.label} extra roll';
  }

  int get _diceMenuMax {
    if (_phase == CombatPhase.hero) {
      return 5;
    }
    return _visibleDiceCount.clamp(0, 5);
  }

  bool _minionReachedMaxDamage(EnemyNode enemy, List<GameDie> dice) {
    if (enemy.attackPlan.style == MinionAttackStyle.suite) {
      final values = dice
          .map((die) => die.effectiveValue)
          .whereType<int>()
          .toList();
      if (_isMinionSilenced) {
        return _bestSuiteLength(values) >= 3;
      }
      return _bestSuiteLength(values) >= 5;
    }
    if (enemy.attackPlan.style == MinionAttackStyle.symbols) {
      final current = _currentMinionAttackResult()?.value ?? 0;
      if (current <= 0) return false;
      var maxDamage = 0;
      for (final goal in enemy.attackPlan.goals) {
        final dmg = _damageForSymbolGoal(enemy, goal)?.value ?? 0;
        if (dmg > maxDamage) maxDamage = dmg;
      }
      return current >= maxDamage;
    }
    return true;
  }

  int get _maxRolls {
    if (_phase == CombatPhase.hero) {
      if (_heroKnockdownSkippedRoll) return 0;
      if (_influenceRollReduction >= 3) return 0;
      return 1;
    }
    if (_isNaraxus || enemy.profileKey == 'ourokhor') return 1;
    if (_phase == CombatPhase.minionAttack) {
      if (_minionKnockdownSkippedRoll) return 0;
      if (enemy.alterations.any(_isBarbedVineToken) &&
          _rollCount >= 1 &&
          _hasValidMinionAttack) {
        return _rollCount;
      }
      if (enemy.alterations.any(_isConstrictToken) &&
          _rollCount >= 1 &&
          !_isNaraxus) {
        if (enemy.combatPoints <= 0) {
          return _rollCount;
        }
        if (_minionReachedMaxDamage(enemy, _dice)) {
          return _rollCount;
        }
      }
      if (_minionEntangledThisAttack) {
        return max(0, 2 - _influenceRollReduction);
      }
    }
    return _phase == CombatPhase.minionAttack
        ? max(0, 3 - _influenceRollReduction)
        : 3;
  }

  bool get _isBattlePhase =>
      _phase == CombatPhase.hero || _phase == CombatPhase.minionAttack;

  void _resetBattleResolution() {
    _battleAttackValue = 0;
    _battleDefenseValue = 0;
    _battleAttackUndefendable = false;
    _defenseOnlyCardsUnlocked = false;
    _battleReturnDamage = 0;
    _battleReturnDamageUndefendable = false;
    _battleLifeSteal = 0;
    _battleLoseHp = 0;
    _battleEnemyHeal = 0;
    _battleCpSteal = 0;
    _battleDiscardCards = 0;
    _battleAttackFailedCompletely = false;
    _battleEnemyFled = false;
    _discipleSummonLevel3 = false;
    _battleHeroTokens.clear();
    _battleMinionTokens.clear();
    _battleNotes.clear();
    _extraDiceOutcomeMessage = '';
    _lastExtraDice = null;
    _blindPopinTriggered = false;
    _blindRollResolved = false;
    _viseerDefensePassivePending = false;
    _heroEvasiveAvoided = false;
    _minionEvasiveAvoided = false;
    _evasivePopinTriggered = false;
    _evasiveRollResolved = false;
    _flightAvoided = false;
    _flightUndefendable = false;
    _flightPopinTriggered = false;
    _flightRollResolved = false;
    _heroAgilityActive = false;
    _heroAgilitySuccesses = 0;
    _heroAgilityDamagePrevented = 0;
    _minionAgilityAvoided = false;
    _agilityPopinTriggered = false;
    _agilityRollResolved = false;
    _heroSneakAttackActive = false;
    _heroSneakAttackBonus = 0;
    _minionSneakAttackActive = false;
    _minionSneakAttackBonus = 0;
    _preyUsedCount = 0;
    _preyBonus = 0;
    _honorDamageBonus = 0;
    _honorTokensSpentThisTurn = 0;
    _ninjitsuDamageBonus = 0;
    _ninjitsuUndefendable = false;
    _minionNinjitsuRolled = false;
    _protectUsed = false;
    _retributionUsed = false;
    _accuracyUsed = false;
    _critUsed = false;
    _guardBreakResolved = false;
    _guardBreakUsed = false;
    _guardBreakSuccess = false;
    _usedDamageBonusTokens = [];
    _blindingLightResolved = false;
    _blindingLightRoll = null;
    _blindingLightReducedDamage = 0;
    _blindingLightBaseAttack = 0;
    _blindingLightZeroDamage = false;
    _defenseGainedChaos = 0;
    _extraGainedChaos = 0;
  }

  void _refreshBattleResolutionFromDice() {
    if (_phase == CombatPhase.hero) {
      _resolveMinionDefenseFromDice();
    } else if (_phase == CombatPhase.minionAttack) {
      _resolveMinionAttackFromDice();
      _specialAttackReady = _shouldResolveSpecialAttack();
    }
  }

  void _resolveMinionDefenseFromDice() {
    final rolled = _activeDice.where((die) => die.value != null).toList();
    if (rolled.isEmpty && enemy.defenseDice > 0) {
      return;
    }
    final counts = _symbolCounts();
    final white = counts[DieSymbol.white] ?? 0;
    final yellow = counts[DieSymbol.yellow] ?? 0;
    final red = counts[DieSymbol.red] ?? 0;
    var prevented = 0;
    var returnDamage = 0;
    var returnDamageUndefendable = false;
    var lifeSteal = 0;
    var loseHp = 0;
    var enemyHeal = 0;
    var secondaryEnemyHeal = 0;
    var cpSteal = 0;
    var ignoreAllDamage = false;
    final notes = <String>[];
    final heroTokens = <String>[];
    final minionTokens = <String>[];

    switch (enemy.profileKey) {
      case 'naraxus':
        final value = (_isNaraxusHard && rolled.length > 1)
            ? rolled.map((d) => d.value ?? 0).reduce(max)
            : (rolled.first.value ?? 0);
        prevented = switch (value) {
          1 => 1,
          6 => 5,
          _ => 3,
        };
        if (_isNaraxusHard && rolled.length > 1) {
          notes.add(
            'Naxarus defense (Difficult): rolled ${rolled.map((d) => d.value).join(", ")}, kept $value (prevents $prevented damage).',
          );
        } else {
          notes.add('Naxarus defense: D6 $value prevents $prevented damage.');
        }
      case 'fee':
        if (yellow >= 2) {
          prevented = 3;
          notes.add('Defense: 2 orange symbols prevent 3 damage.');
        }
      case 'ronin-vagabond':
        final value = rolled.first.value ?? 0;
        returnDamage = (value / 2).ceil();
        returnDamageUndefendable = returnDamage > 0;
        notes.add('Defense: returns $returnDamage undefendable damage.');
      case 'enchanteur-gobelin':
        if (yellow > 0) {
          returnDamage = 1;
          returnDamageUndefendable = true;
          notes.add('Defense: orange symbol returns 1 undefendable damage.');
        }
        if (red > 0) {
          heroTokens.add('Poison');
          notes.add('Defense: red symbol gives Poison to the hero.');
        }
      case 'archer-de-lombre':
        if (yellow > 0) {
          prevented = 3;
          notes.add('Defense: orange symbol prevents 3 damage.');
        }
      case 'ombre-feline':
        if (white > 0) {
          heroTokens.add('HÃ©morragie');
          notes.add('Defense: white symbol gives Hemorragie to the hero.');
        }
      case 'epeiste-egare':
        prevented = yellow;
        returnDamage = white + red;
        returnDamageUndefendable = returnDamage > 0;
        if (prevented > 0) {
          notes.add('Defense: prevents $prevented damage.');
        }
        if (returnDamage > 0) {
          notes.add('Defense: returns $returnDamage undefendable damage.');
        }
      case 'elfe-du-chaos':
        if (yellow >= 2) {
          prevented = (_battleAttackValue / 2).ceil();
          notes.add('Defense: 2 orange symbols prevent half the damage.');
        }
      case 'oni-delirant':
        lifeSteal = yellow;
        if (lifeSteal > 0) {
          notes.add('Defense: steals $lifeSteal HP.');
        }
      case 'vert-vert-011':
        if (yellow > 0) {
          prevented = (_battleAttackValue / 2).ceil();
          notes.add('Defense: orange prevents half the damage.');
        }
      case 'vert-vert-012':
      case 'vert-vert-016':
        prevented = yellow;
        if (prevented > 0) {
          notes.add('Defense: prevents $prevented damage.');
        }
      case 'vert-vert-013':
        if (red > 0) {
          heroTokens.add('Poison');
          notes.add('Defense: red gives Poison to the hero.');
        }
      case 'vert-vert-014':
        if (_isDruidBearForm(enemy)) {
          returnDamage = yellow + red * 2;
          returnDamageUndefendable = returnDamage > 0;
          if (returnDamage > 0) {
            notes.add(
              'Bear Form defense: returns $returnDamage undefendable damage.',
            );
          }
        } else {
          prevented = yellow + red * 2;
          if (prevented > 0) {
            notes.add('Elk Form defense: prevents $prevented damage.');
          }
        }
      case 'vert-vert-015':
        if (red > 0) {
          returnDamage = (_battleAttackValue / 2).ceil();
          notes.add('Defense: red returns half the damage.');
        }
      case 'vert-vert-017':
        if (white > 0) {
          returnDamage = 2;
          returnDamageUndefendable = true;
          notes.add('Defense: white returns 2 imparable damage.');
        }
      case 'vert-vert-018':
        if (yellow > 0) {
          heroTokens.add('Ã€ Terre');
          notes.add('Defense: orange gives Ã€ Terre to the hero.');
        }
        if (red > 0) {
          prevented = 2;
          notes.add('Defense: red prevents 2 damage.');
        }
      case 'vert-vert-019':
        if (red > 0) {
          prevented = 3;
          notes.add('Defense: red prevents 3 damage.');
        }
      case 'vert-vert-020':
        returnDamage = white > 0 ? 1 : 0;
        returnDamageUndefendable = returnDamage > 0;
        prevented = yellow + red;
        if (returnDamage > 0) {
          notes.add('Defense: white returns 1 imparable damage.');
        }
        if (prevented > 0) {
          notes.add('Defense: prevents $prevented damage.');
        }
      case 'vert-vert-021':
        final gainedChaos = yellow;
        if (gainedChaos != _defenseGainedChaos) {
          for (int i = 0; i < _defenseGainedChaos; i++) {
            final idx =
                enemy.alterations.indexWhere((t) => t.toLowerCase() == 'chaos');
            if (idx != -1) enemy.alterations.removeAt(idx);
          }
          for (int i = 0; i < gainedChaos; i++) {
            enemy.alterations.add('Chaos');
          }
          _defenseGainedChaos = gainedChaos;
        }
        final totalChaos = _tokenCount(enemy.alterations, 'Chaos');
        returnDamage = totalChaos;
        returnDamageUndefendable = returnDamage > 0;
        if (gainedChaos > 0) {
          notes.add('Defense: gains $gainedChaos Chaos during the roll.');
        }
        if (returnDamage > 0) {
          final newHp = max(0, widget.adventure.health - returnDamage);
          notes.add(
            'Defense: $totalChaos Chaos returns $returnDamage undefendable damage (${widget.adventure.health} ➔ $newHp HP).',
          );
        }
      case 'rat-de-la-rue':
        if (yellow >= 2) {
          cpSteal = 1;
          notes.add('Defense: 2 orange symbols steal 1 CP.');
        }
        if (red >= 2) {
          prevented = _battleAttackValue;
          _battleAttackUndefendable = false;
          notes.add('Defense: 2 red symbols ignore all incoming damage.');
        }
      case 'bleu-vert-022':
        if (yellow > 0) {
          prevented = 2;
          notes.add('Defense: orange prevents 2 damage.');
        }
        if (red > 0) {
          heroTokens.add('Parasite');
          notes.add('Defense: red gives Parasite to the hero.');
        }
      case 'bleu-vert-023':
        lifeSteal = red > 0 ? 1 : 0;
        if (lifeSteal > 0) {
          notes.add('Defense: steals $lifeSteal HP.');
        }
      case 'bleu-bleu-001':
        prevented = yellow;
        if (prevented > 0) {
          notes.add('Defense: prevents $prevented damage.');
        }
      case 'bleu-bleu-002':
        if (yellow >= 2) {
          prevented = 4;
          notes.add('Defense: 2 orange symbols prevent 4 damage.');
        }
      case 'bleu-bleu-003':
        final gainedChaos = yellow;
        if (gainedChaos != _defenseGainedChaos) {
          for (int i = 0; i < _defenseGainedChaos; i++) {
            final idx =
                enemy.alterations.indexWhere((t) => t.toLowerCase() == 'chaos');
            if (idx != -1) enemy.alterations.removeAt(idx);
          }
          for (int i = 0; i < gainedChaos; i++) {
            enemy.alterations.add('Chaos');
          }
          _defenseGainedChaos = gainedChaos;
        }
        final totalChaos = _tokenCount(enemy.alterations, 'Chaos');
        returnDamage = totalChaos;
        returnDamageUndefendable = returnDamage > 0;
        if (gainedChaos > 0) {
          notes.add('Defense: gains $gainedChaos Chaos during the roll.');
        }
        if (returnDamage > 0) {
          final newHp = max(0, widget.adventure.health - returnDamage);
          notes.add(
            'Defense: $totalChaos Chaos returns $returnDamage undefendable damage (${widget.adventure.health} ➔ $newHp HP).',
          );
        }
      case 'bleu-bleu-004':
        lifeSteal = yellow;
        if (lifeSteal > 0) {
          notes.add('Defense: steals $lifeSteal HP.');
        }
        if (red > 0) {
          minionTokens.add('Chaos');
          notes.add('Defense: red symbol gives Blood Mage 1 Chaos.');
        }
      case 'bleu-bleu-005':
        lifeSteal = yellow;
        if (lifeSteal > 0) {
          notes.add('Defense: steals $lifeSteal HP.');
        }
        if (red > 0) {
          for (var i = 0; i < red; i++) {
            heroTokens.add('Hémorragie');
          }
          notes.add(
            'Defense: $red red symbol${red > 1 ? 's give' : ' gives'} Bleed to the hero.',
          );
        }
      case 'viseer':
        _viseerDefensePassivePending = red > 0;
        if (red > 0) {
          notes.add(
            'Viseer defense: red symbol activates passive ability. Roll 1 extra die.',
          );
        }
      default:
        if (enemy.defenseEffects.isNotEmpty) {
          final matchedEffects = <MatchedDefenseEffect>[];
          for (final eff in enemy.defenseEffects) {
            bool matches = false;
            int count = 1;
            if (eff.white > 0 || eff.orange > 0 || eff.red > 0) {
              if (eff.orWhiteOrange && (eff.white > 0 || eff.orange > 0)) {
                final matchW = eff.white > 0 && white >= eff.white;
                final matchO = eff.orange > 0 && yellow >= eff.orange;
                final matchR = eff.red == 0 || red >= eff.red;
                if ((matchW || matchO) && matchR) {
                  matches = true;
                  if (eff.repeat) {
                    final wCount = eff.white > 0 ? white ~/ eff.white : 0;
                    final oCount = eff.orange > 0 ? yellow ~/ eff.orange : 0;
                    count = (wCount + oCount).clamp(1, 99);
                  }
                }
              } else if (eff.orOrangeRed && (eff.orange > 0 || eff.red > 0)) {
                final matchO = eff.orange > 0 && yellow >= eff.orange;
                final matchR = eff.red > 0 && red >= eff.red;
                final matchW = eff.white == 0 || white >= eff.white;
                if ((matchO || matchR) && matchW) {
                  matches = true;
                  if (eff.repeat) {
                    final oCount = eff.orange > 0 ? yellow ~/ eff.orange : 0;
                    final rCount = eff.red > 0 ? red ~/ eff.red : 0;
                    count = (oCount + rCount).clamp(1, 99);
                  }
                }
              } else if (white >= eff.white && yellow >= eff.orange && red >= eff.red) {
                matches = true;
                if (eff.repeat) {
                  final factors = <int>[];
                  if (eff.orange > 0) factors.add(yellow ~/ eff.orange);
                  if (eff.red > 0) factors.add(red ~/ eff.red);
                  if (eff.white > 0) factors.add(white ~/ eff.white);
                  count = factors.isEmpty ? 1 : factors.reduce(min);
                }
              }
            } else if (eff.prevent > 0 ||
                eff.returnDamage > 0 ||
                eff.stealHp > 0 ||
                eff.loseHp > 0 ||
                eff.stealCp > 0 ||
                eff.heal > 0 ||
                eff.tokens.isNotEmpty ||
                eff.formulas.isNotEmpty) {
              matches = true;
            }

            if (matches && count > 0) {
              matchedEffects.add(MatchedDefenseEffect(effect: eff, count: count));
            }
          }

          final activeEffects = filterActiveDefenseEffects(matchedEffects);
          for (final matched in activeEffects) {
            final eff = matched.effect;
            final count = matched.count;
            if (eff.prevent > 0) {
              prevented += eff.prevent * count;
              notes.add('Defense: ${eff.prevent * count} damage prevented.');
            }
            if (eff.returnDamage > 0) {
              returnDamage += eff.returnDamage * count;
              if (eff.undefendable) returnDamageUndefendable = true;
              notes.add('Defense: ${eff.returnDamage * count} damage returned.');
            }
            if (eff.stealHp > 0) {
              lifeSteal += eff.stealHp * count;
              notes.add('Defense: steals ${eff.stealHp * count} HP.');
            }
            if (eff.loseHp > 0) {
              loseHp += eff.loseHp * count;
              notes.add('Defense: hero loses ${eff.loseHp * count} HP.');
            }
            if (eff.stealCp > 0) {
              cpSteal += eff.stealCp * count;
              notes.add('Defense: steals ${eff.stealCp * count} CP.');
            }
            for (final t in eff.tokens) {
              final isMinion = t.toLowerCase() == 'chaos' ||
                  TokenCatalogRepository.byLabel(t)?.kind == StatusTokenKind.positive;
              for (var i = 0; i < count; i++) {
                if (isMinion) {
                  minionTokens.add(t);
                } else {
                  heroTokens.add(t);
                }
              }
              if (isMinion) {
                notes.add('Defense: ${enemy.label} gains $t${count > 1 ? ' ($count)' : ''}.');
              } else {
                notes.add('Defense: gives $t to the hero.');
              }
            }
            if (eff.heal > 0) {
              enemyHeal += eff.heal * count;
              notes.add('Defense: ${eff.heal * count} HP healed.');
            }
            if (eff.formulas.isNotEmpty) {
              final formRes = evaluateDefenseFormulas(
                formulas: eff.formulas,
                incomingDamage: _battleAttackValue,
                count: count,
                firstDieValue: rolled.isNotEmpty ? (rolled.first.value ?? 0) : 0,
                hasDualEnemies: _hasDualEnemies,
                heroTokens: widget.adventure.alterations,
                enemyTokens: [...enemy.alterations, ...minionTokens],
                rollD6: () => _random.nextInt(6) + 1,
              );
              if (formRes.matched) {
                prevented += formRes.prevented;
                returnDamage += formRes.returnDamage;
                if (formRes.returnDamageUndefendable) {
                  returnDamageUndefendable = true;
                }
                if (formRes.ignoreAllIncomingDamage) {
                  ignoreAllDamage = true;
                }
                if (formRes.attackFailed) {
                  _battleAttackFailedCompletely = true;
                  ignoreAllDamage = true;
                }
                if (formRes.enemyFled) {
                  _battleEnemyFled = true;
                  _battleAttackFailedCompletely = true;
                  ignoreAllDamage = true;
                }
                if (formRes.activatePassive) {
                  _viseerDefensePassivePending = true;
                }
                cpSteal += formRes.stealCp;
                enemyHeal += formRes.enemyHeal;
                secondaryEnemyHeal += formRes.secondaryEnemyHeal;
                heroTokens.addAll(formRes.grantedHeroTokens);
                minionTokens.addAll(formRes.grantedEnemyTokens);
                notes.addAll(formRes.notes);
              }
            }
          }
        } else {
          notes.add('Defense rolled. Check the minion card for exact effects.');
        }
    }

    if (ignoreAllDamage) {
      _battleAttackUndefendable = false;
      prevented = _battleAttackValue;
    }

    if (prevented == 0 &&
        returnDamage == 0 &&
        lifeSteal == 0 &&
        loseHp == 0 &&
        enemyHeal == 0 &&
        secondaryEnemyHeal == 0 &&
        heroTokens.isEmpty &&
        minionTokens.isEmpty &&
        !ignoreAllDamage &&
        !(enemy.profileKey == 'viseer' && red > 0)) {
      notes.add('Defense roll failed.');
    }

    _markExtraDiceSelection(
      _dice,
      _defenseSelectionIds(
        enemy: enemy,
        rolled: rolled,
        prevented: prevented,
        returnDamage: returnDamage,
        lifeSteal: lifeSteal,
        cpSteal: cpSteal,
        heroTokens: heroTokens,
        minionTokens: minionTokens,
        ignoreAllDamage: ignoreAllDamage,
      ),
    );

    if (enemy.profileKey == 'orange-orange-008' && heroTokens.any(_isPoisonToken)) {
      final currentPoison = widget.adventure.alterations.where(_isPoisonToken).length;
      final addedPoison = heroTokens.where(_isPoisonToken).length;
      final overflow = (currentPoison + addedPoison) - 3;
      if (overflow > 0) {
        final overflowDmg = overflow * 2;
        returnDamage += overflowDmg;
        returnDamageUndefendable = true;
        notes.add('Toxic Overflow: Poison limit reached ($currentPoison/3) -> defense returns $overflowDmg undefendable damage.');
      }
    }

    _battleDefenseValue = prevented.clamp(0, 99);
    _battleReturnDamage = returnDamage.clamp(0, 99);

    if (_windShearActive) {
      _battleDefenseValue = (_battleDefenseValue + 2).clamp(0, 99);
      _battleReturnDamage += 2;
      _battleReturnDamageUndefendable = true;
    }

    _battleReturnDamageUndefendable =
        _battleReturnDamage > 0 && returnDamageUndefendable;
    _battleLifeSteal = lifeSteal.clamp(0, 99);
    _battleLoseHp = loseHp.clamp(0, 99);
    _battleEnemyHeal = enemyHeal.clamp(0, 99);
    _battleSecondaryEnemyHeal = secondaryEnemyHeal.clamp(0, 99);
    _battleCpSteal = cpSteal.clamp(0, 99);
    _battleHeroTokens
      ..clear()
      ..addAll(heroTokens);
    _battleMinionTokens
      ..clear()
      ..addAll(minionTokens);
    _battleNotes
      ..clear()
      ..addAll(notes);

    final netDamage = max(0, _battleAttackValue - _battleDefenseValue);
    final willKill = (enemy.health - netDamage) <= 0;
    final isMajorDamage = netDamage >= 9;
    if ((willKill || isMajorDamage) && _hasActiveEvasiveOnMinionDefender) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _checkAndTriggerEvasivePopin();
        }
      });
    }
    if (netDamage > 0 && _hasActiveAgilityOnMinionDefender) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _checkAndTriggerAgilityPopinOnEnemy();
        }
      });
    }
  }

  Iterable<int> _defenseSelectionIds({
    required EnemyNode enemy,
    required List<GameDie> rolled,
    required int prevented,
    required int returnDamage,
    required int lifeSteal,
    required int cpSteal,
    required List<String> heroTokens,
    required List<String> minionTokens,
    bool ignoreAllDamage = false,
  }) {
    final hasEffect =
        prevented > 0 ||
        returnDamage > 0 ||
        lifeSteal > 0 ||
        cpSteal > 0 ||
        heroTokens.isNotEmpty ||
        minionTokens.isNotEmpty ||
        ignoreAllDamage ||
        (enemy.profileKey == 'viseer' &&
            rolled.any((die) => die.symbol == DieSymbol.red));
    if (!hasEffect) {
      return const <int>[];
    }

    Iterable<int> firstSymbols(DieSymbol symbol, [int count = 1]) => rolled
        .where((die) => die.symbol == symbol)
        .take(count)
        .map((die) => die.id);

    Iterable<int> allSymbols(DieSymbol symbol) =>
        rolled.where((die) => die.symbol == symbol).map((die) => die.id);

    switch (enemy.profileKey) {
      case 'naraxus':
        if (_isNaraxusHard && rolled.length > 1) {
          final maxVal = rolled.map((d) => d.value ?? 0).reduce(max);
          final bestDie = rolled.firstWhere(
            (d) => (d.value ?? 0) == maxVal,
            orElse: () => rolled.first,
          );
          return [bestDie.id];
        }
        return rolled.take(1).map((die) => die.id);
      case 'ronin-vagabond':
        return rolled.take(1).map((die) => die.id);
      case 'fee':
      case 'elfe-du-chaos':
      case 'bleu-bleu-002':
        return firstSymbols(DieSymbol.yellow, 2);
      case 'enchanteur-gobelin':
        return [
          ...firstSymbols(DieSymbol.yellow),
          ...firstSymbols(DieSymbol.red),
        ];
      case 'archer-de-lombre':
      case 'oni-delirant':
      case 'vert-vert-011':
      case 'vert-vert-012':
      case 'vert-vert-016':
      case 'bleu-bleu-001':
      case 'bleu-bleu-004':
        return allSymbols(DieSymbol.yellow);
      case 'ombre-feline':
      case 'vert-vert-017':
        return firstSymbols(DieSymbol.white);
      case 'epeiste-egare':
      case 'vert-vert-014':
      case 'vert-vert-020':
        return [
          ...allSymbols(DieSymbol.white),
          ...allSymbols(DieSymbol.yellow),
          ...allSymbols(DieSymbol.red),
        ];
      case 'vert-vert-013':
      case 'vert-vert-019':
      case 'bleu-vert-023':
        return allSymbols(DieSymbol.red);
      case 'vert-vert-015':
        return firstSymbols(DieSymbol.red);
      case 'vert-vert-018':
      case 'bleu-vert-022':
      case 'bleu-bleu-005':
        return [...allSymbols(DieSymbol.yellow), ...allSymbols(DieSymbol.red)];
      case 'vert-vert-021':
      case 'bleu-bleu-003':
        return allSymbols(DieSymbol.yellow);
      case 'rat-de-la-rue':
        return [
          ...firstSymbols(DieSymbol.yellow, 2),
          ...firstSymbols(DieSymbol.red, 2),
        ];
      case 'viseer':
        return allSymbols(DieSymbol.red);
      default:
        if (enemy.defenseEffects.isNotEmpty) {
          final matchedEffects = <MatchedDefenseEffect>[];
          final counts = _symbolCounts();
          final white = counts[DieSymbol.white] ?? 0;
          final yellow = counts[DieSymbol.yellow] ?? 0;
          final red = counts[DieSymbol.red] ?? 0;
          for (final eff in enemy.defenseEffects) {
            bool matches = false;
            int count = 1;
            if (eff.white > 0 || eff.orange > 0 || eff.red > 0) {
              if (eff.orWhiteOrange && (eff.white > 0 || eff.orange > 0)) {
                final matchW = eff.white > 0 && white >= eff.white;
                final matchO = eff.orange > 0 && yellow >= eff.orange;
                final matchR = eff.red == 0 || red >= eff.red;
                if ((matchW || matchO) && matchR) {
                  matches = true;
                  if (eff.repeat) {
                    final wCount = eff.white > 0 ? white ~/ eff.white : 0;
                    final oCount = eff.orange > 0 ? yellow ~/ eff.orange : 0;
                    count = (wCount + oCount).clamp(1, 99);
                  }
                }
              } else if (eff.orOrangeRed && (eff.orange > 0 || eff.red > 0)) {
                final matchO = eff.orange > 0 && yellow >= eff.orange;
                final matchR = eff.red > 0 && red >= eff.red;
                final matchW = eff.white == 0 || white >= eff.white;
                if ((matchO || matchR) && matchW) {
                  matches = true;
                  if (eff.repeat) {
                    final oCount = eff.orange > 0 ? yellow ~/ eff.orange : 0;
                    final rCount = eff.red > 0 ? red ~/ eff.red : 0;
                    count = (oCount + rCount).clamp(1, 99);
                  }
                }
              } else if (white >= eff.white && yellow >= eff.orange && red >= eff.red) {
                matches = true;
                if (eff.repeat) {
                  final factors = <int>[];
                  if (eff.orange > 0) factors.add(yellow ~/ eff.orange);
                  if (eff.red > 0) factors.add(red ~/ eff.red);
                  if (eff.white > 0) factors.add(white ~/ eff.white);
                  count = factors.isEmpty ? 1 : factors.reduce(min);
                }
              }
            } else if (eff.prevent > 0 ||
                eff.returnDamage > 0 ||
                eff.stealHp > 0 ||
                eff.loseHp > 0 ||
                eff.stealCp > 0 ||
                eff.heal > 0 ||
                eff.tokens.isNotEmpty ||
                eff.formulas.isNotEmpty) {
              matches = true;
            }

            if (matches && count > 0) {
              matchedEffects.add(MatchedDefenseEffect(effect: eff, count: count));
            }
          }

          final activeEffects = filterActiveDefenseEffects(matchedEffects);
          final selected = <int>{};
          for (final matched in activeEffects) {
            final eff = matched.effect;
            final count = matched.count;
            if (eff.white > 0) {
              final needed = eff.white * (eff.repeat ? count : 1);
              selected.addAll(firstSymbols(DieSymbol.white, needed));
            }
            if (eff.orange > 0) {
              final needed = eff.orange * (eff.repeat ? count : 1);
              selected.addAll(firstSymbols(DieSymbol.yellow, needed));
            }
            if (eff.red > 0) {
              final needed = eff.red * (eff.repeat ? count : 1);
              selected.addAll(firstSymbols(DieSymbol.red, needed));
            }
          }
          if (selected.isNotEmpty) {
            return selected;
          }
        }
        return rolled.map((die) => die.id);
    }
  }

  void _resolveMinionAttackFromDice() {
    if (_isNaraxus) {
      _resolveNaraxusAttackFromDice();
      return;
    }
    final result = _currentMinionAttackResult();
    final notes = <String>[];
    final heroTokens = <String>[];
    final minionTokens = <String>[];
    var attack = result?.value ?? 0;
    var attackUndefendable = result?.imparable ?? false;
    var lifeSteal = 0;
    var loseHp = 0;
    var cpSteal = 0;
    var discardCards = 0;
    var enemyHeal = 0;

    if (enemy.attackPlan.style == MinionAttackStyle.symbols) {
      final goal = _currentMinionSymbolGoal();
      final eff = goal?.effect;
      if (eff != null) {
        enemyHeal += eff.heal;
        lifeSteal += eff.stealHp;
        loseHp += eff.loseHp;
        cpSteal += eff.stealCp;
        discardCards += eff.discardCards;
        heroTokens.addAll(eff.heroTokens);
        minionTokens.addAll(eff.minionTokens);
        final hasDiscardPosToken = eff.formulas.any((f) => f.toLowerCase().contains('discardpositivetoken')) ||
            eff.notes.any((n) => n.toLowerCase().contains('discard a random positive status token')) ||
            enemy.profileKey == 'bleu-bleu-015';
        if (hasDiscardPosToken) {
          notes.add('Attack: hero must discard a random positive status token.');
        }
        if (eff.heal > 0) {
          notes.add('Attack: heals ${eff.heal} HP.');
        }
        if (eff.stealHp > 0) {
          notes.add('Attack: steals ${eff.stealHp} HP.');
        }
        if (eff.loseHp > 0) {
          notes.add('Attack: hero loses ${eff.loseHp} HP.');
        }
        if (eff.stealCp > 0) {
          notes.add('Attack: steals ${eff.stealCp} CP.');
        }
        for (final t in eff.heroTokens) {
          notes.add('Attack: gives $t to the hero.');
        }
        for (final t in eff.minionTokens) {
          notes.add('Attack: gives $t to minion.');
        }
      }
    } else if (enemy.attackPlan.style == MinionAttackStyle.suite) {
      final values = _activeDice
          .map((die) => die.effectiveValue)
          .whereType<int>()
          .toList();
      final rawLen = _isMinionSilenced ? 3 : _bestSuiteLength(values);
      final eff = enemy.attackPlan.suiteEffects[rawLen];
      if (eff != null) {
        enemyHeal += eff.heal;
        lifeSteal += eff.stealHp;
        loseHp += eff.loseHp;
        cpSteal += eff.stealCp;
        discardCards += eff.discardCards;
        heroTokens.addAll(eff.heroTokens);
        minionTokens.addAll(eff.minionTokens);
        if (eff.heal > 0) {
          notes.add('Attack: heals ${eff.heal} HP.');
        }
        if (eff.stealHp > 0) {
          notes.add('Attack: steals ${eff.stealHp} HP.');
        }
        if (eff.loseHp > 0) {
          notes.add('Attack: hero loses ${eff.loseHp} HP.');
        }
        if (eff.stealCp > 0) {
          notes.add('Attack: steals ${eff.stealCp} CP.');
        }
        final heroTokenCounts = <String, int>{};
        for (final t in eff.heroTokens) {
          heroTokenCounts[t] = (heroTokenCounts[t] ?? 0) + 1;
        }
        for (final entry in heroTokenCounts.entries) {
          if (entry.value > 1) {
            notes.add('Attack: gives ${entry.value}x ${entry.key} to the hero.');
          } else {
            notes.add('Attack: gives ${entry.key} to the hero.');
          }
        }
        for (final t in eff.minionTokens) {
          notes.add('Attack: gives $t to minion.');
        }
        final bleedFormula = eff.formulas.firstWhere(
          (f) => f.toLowerCase().contains('bleed on hero'),
          orElse: () => '',
        );
        final hasBleedBonus = rawLen >= 4 &&
            (bleedFormula.isNotEmpty ||
                enemy.profileKey == 'orange-orange-009' ||
                eff.notes.any((n) => n.toLowerCase().contains('bleed')));
        if (hasBleedBonus) {
          final existingBleeds = widget.adventure.alterations.where(_isBleedToken).length;
          final newBleeds = heroTokens.where(_isBleedToken).length;
          final totalBleeds = existingBleeds + newBleeds;
          final multiplier = bleedFormula.contains('+2') ||
                  rawLen >= 5 ||
                  eff.notes.any((n) => n.contains('{damage:2}') || n.contains('+2'))
              ? 2
              : 1;
          final bonus = totalBleeds * multiplier;
          attack = eff.damage + bonus;
          if (bonus > 0) {
            notes.add('Leeching Strike: +$bonus damage from $totalBleeds Bleed on hero board.');
          }
        }
      }
    }

    if (enemy.profileKey == 'vert-vert-012' &&
        _symbolGoalMet(const SymbolGoal(yellow: 4))) {
      attack = 0;
      notes.add('Rocalanche: roll 2 {die:any} and deal their total value.');
    } else if (enemy.profileKey == 'vert-vert-015' &&
        _symbolGoalMet(const SymbolGoal(white: 2, yellow: 3))) {
      attack = 5;
      attackUndefendable = true;
      notes.add('Abnegation: 5 undefendable damage.');
      notes.add('Abnegation: roll 1 {die:any} to resolve the extra effect.');
    } else if (enemy.profileKey == 'vert-vert-017' &&
        _symbolGoalMet(const SymbolGoal(white: 2, red: 1))) {
      attack = 0;
      notes.add(
        'Claquement de Crocs: roll 1 {die:any}; the value becomes damage and hero receives Ã€ Terre.',
      );
    } else if (enemy.profileKey == 'vert-vert-021' &&
        _symbolGoalMet(const SymbolGoal(yellow: 2, red: 1))) {
      attack = 0;
      notes.add(
        'Sorcellerie Ophique: roll 1 {die:any}; then deal 6 damage plus current Chaos.',
      );
    } else if (enemy.profileKey == 'bleu-bleu-003' &&
        _symbolGoalMet(const SymbolGoal(yellow: 2, red: 1))) {
      attack = 0;
      notes.add(
        'Sorcellerie Chaotique: roll 1 {die:any}; then deal 7 damage plus current Chaos.',
      );
    } else if (_attackNeedsExtraDice(enemy) && _currentAttackGoalMet()) {
      notes.add('Attack ready: resolve the extra dice phase before applying.');
    } else if (enemy.profileKey == 'oni-delirant' &&
        _symbolGoalMet(const SymbolGoal(yellow: 4))) {
      notes.add('Attack ready: roll 1 {die:any} to choose the Oni effect.');
    } else if (enemy.profileKey == 'rat-de-la-rue') {
      final suite = _bestSuiteLength(
        _activeDice.map((die) => die.effectiveValue).whereType<int>().toList(),
      );
      if (suite >= 3) {
        notes.add('Chapardage: suite validated.');
      } else if (_rollCount > 0) {
        notes.add('No valid attack yet.');
      }
    } else if (result != null) {
      notes.add(
        result.imparable
            ? 'Attack result: deals ${result.value} undefendable damage.'
            : 'Attack result: deals ${result.value} damage.',
      );
    } else if (_isMinionSilenced &&
        enemy.attackPlan.style == MinionAttackStyle.suite) {
      final values = _activeDice
          .map((die) => die.effectiveValue)
          .whereType<int>()
          .toList();
      final suiteLen = _bestSuiteLength(values);
      if (suiteLen >= 4) {
        notes.add(
          'Silence is active: Small/Large suite blocked (micro suite allowed).',
        );
      } else if (_rollCount > 0) {
        notes.add('No valid attack yet.');
      }
    } else if (_rollCount > 0) {
      notes.add('No valid attack yet.');
    }

    final values = _activeDice
        .map((die) => die.effectiveValue)
        .whereType<int>()
        .toList();
    final symbols = _activeDice
        .map((die) => die.symbol)
        .whereType<DieSymbol>()
        .toList();
    final hasThreeSameValue = _hasRepeatedValue(values, 3);
    final hasFourSameSymbol = _hasRepeatedSymbol(symbols, 4);

    final acc = _ConditionalAccumulators(
      result: result,
      values: values,
      symbols: symbols,
      attack: attack,
      attackUndefendable: attackUndefendable,
      lifeSteal: lifeSteal,
      loseHp: loseHp,
      cpSteal: cpSteal,
      discardCards: discardCards,
      enemyHeal: enemyHeal,
      heroTokens: heroTokens,
      minionTokens: minionTokens,
      notes: notes,
    );

    // Generic data-driven conditional rules take precedence when authored;
    // otherwise fall back to the legacy per-profile switch below.
    if (enemy.attackPlan.conditionalRules.isNotEmpty) {
      _applyConditionalRules(acc);
    } else {
      _applyLegacyConditionalSwitch(acc, hasThreeSameValue, hasFourSameSymbol);
    }

    final heroHasTargeted = widget.adventure.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'targeted' ||
          _normalizeTokenKey(t) == 'prispourcible',
    );
    if (heroHasTargeted && acc.attack > 0) {
      acc.notes.add('Targeted: +2 damage on hero.');
    }

    if (enemy.profileKey == 'orange-orange-008') {
      final currentPoison = widget.adventure.alterations.where(_isPoisonToken).length;
      final addedPoison = acc.heroTokens.where(_isPoisonToken).length;
      final overflow = (currentPoison + addedPoison) - 3;
      if (overflow > 0) {
        final extraUndef = overflow * 2;
        acc.attack += extraUndef;
        acc.attackUndefendable = true;
        acc.notes.add('Toxic Overflow: Poison limit reached ($currentPoison/3) -> +$extraUndef undefendable damage.');
      }
    }

    if (enemy.profileKey == 'orange-orange-006') {
      final currentNeg = widget.adventure.alterations.where((t) {
        final r = TokenCatalogRepository.byLabel(t);
        return r != null && r.kind == StatusTokenKind.negative;
      }).length;
      final addedNeg = acc.heroTokens.where((t) {
        final r = TokenCatalogRepository.byLabel(t);
        return r != null && r.kind == StatusTokenKind.negative;
      }).length;
      final totalNeg = currentNeg + addedNeg;
      if (totalNeg > 0) {
        acc.notes.add('Cobra Venom: deals $totalNeg undefendable damage at end of turn ($totalNeg negative token${totalNeg > 1 ? 's' : ''} on hero).');
      }
    }

    _battleAttackValue = acc.attack.clamp(0, 99);
    _battleAttackUndefendable = acc.attackUndefendable;
    _battleLifeSteal = acc.lifeSteal.clamp(0, 99);
    _battleLoseHp = acc.loseHp.clamp(0, 99);
    _battleEnemyHeal = acc.enemyHeal.clamp(0, 99);
    _battleCpSteal = acc.cpSteal.clamp(0, 99);
    _battleDiscardCards = acc.discardCards.clamp(0, 99);
    final hasValidAttack =
        _currentAttackGoalMet() ||
        (acc.result != null && acc.result!.value > 0) ||
        acc.attack > 0 ||
        _showAiExtraDicePhase;
    final hasDiscardPosToken = enemy.profileKey == 'bleu-bleu-015' ||
        (_currentMinionSymbolGoal()?.effect?.formulas.any((f) => f.toLowerCase().contains('discardpositivetoken')) ?? false);
    _battleDiscardPositiveToken = hasValidAttack && hasDiscardPosToken;
    _battleHeroTokens
      ..clear()
      ..addAll(acc.heroTokens);
    _battleMinionTokens
      ..clear()
      ..addAll(acc.minionTokens);
    _battleNotes
      ..clear()
      ..addAll(acc.notes);

    if (!hasValidAttack && _rollCount >= _maxRolls) {
      final failOutcome = MinionPassiveResolver.resolveOffensiveFailure(
        enemy: enemy,
        hasValidAttack: false,
        rollPhaseFinished: true,
        poisonGauge: _ourokhorPoisonGauge,
      );
      if (failOutcome.triggered) {
        if (failOutcome.damage > 0) {
          _battleAttackValue = failOutcome.damage.clamp(0, 99);
          _battleAttackUndefendable = failOutcome.undefendable;
        }
        if (failOutcome.heal > 0) {
          _battleEnemyHeal = failOutcome.heal.clamp(0, 99);
        }
        if (failOutcome.lifeSteal > 0) {
          _battleLifeSteal = failOutcome.lifeSteal.clamp(0, 99);
        }
        if (failOutcome.loseHp > 0) {
          _battleLoseHp = failOutcome.loseHp.clamp(0, 99);
        }
        if (failOutcome.cpSteal > 0) {
          _battleCpSteal = failOutcome.cpSteal.clamp(0, 99);
        }
        _battleHeroTokens.addAll(failOutcome.heroTokens);
        _battleMinionTokens.addAll(failOutcome.minionTokens);
        _battleNotes.addAll(failOutcome.notes);
        if (failOutcome.removeHeroPositiveTokens) {
          _battleNotes.add('Passive: heals ${failOutcome.heal} HP and removes all positive status effects from hero.');
        }
      }
    }
  }

  /// Legacy per-profile conditional switch, preserved as a fallback when no
  /// authored `conditionalRules` are declared. Kept verbatim so behavior is
  /// identical to the pre-generic-runtime implementation for any enemy not
  /// yet migrated to the data-driven rules.
  void _applyLegacyConditionalSwitch(
    _ConditionalAccumulators acc,
    bool hasThreeSameValue,
    bool hasFourSameSymbol,
  ) {
    final values = acc.values;
    switch (enemy.profileKey) {
      case 'fee':
        if (!_isMinionSilenced && _bestSuiteLength(values) >= 5) {
          acc.cpSteal = 1;
          acc.notes.add('Large suite: steal 1 CP.');
        }
      case 'archer-de-lombre':
        if (hasThreeSameValue) {
          acc.heroTokens.add('Silence');
          acc.notes.add('3 identical values: hero receives Silence.');
        }
      case 'bleu-bleu-002':
        if (acc.result != null && hasThreeSameValue) {
          acc.heroTokens.add('Blind');
          acc.notes.add(
            'Successful attack and 3 identical values: hero receives Blind.',
          );
        }
      case 'ombre-feline':
        if (hasThreeSameValue) {
          acc.heroTokens.add('HÃ©morragie');
          acc.notes.add('3 identical values: hero receives Hemorragie.');
        }
      case 'ronin-vagabond':
        if (hasFourSameSymbol) {
          acc.minionTokens.add('Riposte');
          acc.notes.add('4 identical symbols: minion gains Riposte.');
        }
      case 'enchanteur-gobelin':
        if (_symbolGoalMet(const SymbolGoal(white: 1, yellow: 2, red: 1))) {
          acc.notes.add('Validated attack: hero discards 1 random card.');
          acc.discardCards = 1;
        }
      case 'oni-delirant':
        if (_symbolGoalMet(const SymbolGoal(yellow: 4))) {
          acc.attack = 0;
          acc.lifeSteal = 0;
        }
      case 'vert-vert-012':
        if (!_symbolGoalMet(const SymbolGoal(yellow: 4)) && _rollCount >= 3) {
          acc.attack = 1;
          acc.attackUndefendable = true;
          acc.notes.add(
            'Passive: failed offensive roll, Roc deals 1 undefendable damage.',
          );
        }
      case 'vert-vert-013':
        if (_symbolGoalMet(const SymbolGoal(white: 3, red: 1))) {
          acc.heroTokens.add('Poison');
          acc.notes.add('Validated attack: hero receives Poison.');
        }
      case 'vert-vert-014':
        if (_symbolGoalMet(const SymbolGoal(yellow: 3))) {
          if (_isDruidBearForm(enemy)) {
            acc.heroTokens.add('Ã€ Terre');
            acc.notes.add('Bear Form: hero receives Ã€ Terre.');
          } else {
            acc.heroTokens.add('Ronces');
            acc.notes.add('Elk Form: hero receives Ronces.');
          }
        }
      case 'vert-vert-018':
        if (_symbolGoalMet(const SymbolGoal(white: 2, yellow: 1))) {
          acc.heroTokens.add('EnchevÃªtrement');
          acc.notes.add('Validated attack: hero receives EnchevÃªtrement.');
        }
      case 'vert-vert-019':
        if (_symbolGoalMet(const SymbolGoal(red: 2))) {
          acc.notes.add('Validated attack: hero discards 1 random card.');
          acc.discardCards = 1;
        }
      case 'vert-vert-020':
        if (_bestSuiteLength(values) >= 5) {
          acc.heroTokens.add('Ã€ Terre');
          acc.notes.add('Large suite: hero receives Ã€ Terre.');
        }
      case 'bleu-vert-022':
        if (_symbolGoalMet(const SymbolGoal(white: 2, yellow: 2, red: 1))) {
          acc.heroTokens.add('Poison');
          acc.notes.add('Validated attack: hero receives Poison.');
        } else if (_symbolGoalMet(const SymbolGoal(white: 2, yellow: 2))) {
          acc.heroTokens.add('Parasite');
          acc.notes.add('Validated attack: hero receives Parasite.');
        }
      case 'bleu-vert-023':
        if (_symbolGoalMet(const SymbolGoal(white: 2, yellow: 1, red: 1))) {
          acc.attack = 0;
          acc.lifeSteal = 2;
          acc.notes.add('Validated attack: steals 2 HP.');
        }
      case 'bleu-bleu-003':
        if (_symbolGoalMet(const SymbolGoal(yellow: 2, red: 1))) {
          acc.attack = 0;
          acc.notes.add(
            'Sorcellerie Chaotique: roll 1 {die:any}; then deal 7 damage plus current Chaos.',
          );
        }
      case 'bleu-bleu-004':
        if (_symbolGoalMet(const SymbolGoal(yellow: 5))) {
          acc.attack = 0;
          acc.lifeSteal = 5;
          acc.notes.add('Hemo-Siphon: steals 5 health.');
        } else if (_symbolGoalMet(const SymbolGoal(yellow: 4))) {
          acc.attack = 0;
          acc.lifeSteal = 4;
          acc.notes.add('Hemo-Siphon: steals 4 health.');
        } else if (_symbolGoalMet(const SymbolGoal(yellow: 3))) {
          acc.attack = 0;
          acc.lifeSteal = 3;
          acc.notes.add('Hemo-Siphon: steals 3 health.');
        }
      case 'rat-de-la-rue':
        final suite = _bestSuiteLength(values);
        if (suite >= 5) {
          acc.cpSteal = 2;
          acc.attack = (enemy.combatPoints + acc.cpSteal).clamp(0, 99);
          acc.attackUndefendable = false;
          acc.notes.add(
            'Large suite: Rat steals 2 CP, then deals damage equal to its CP (${acc.attack}).',
          );
        } else if (suite >= 4) {
          acc.cpSteal = 1;
          acc.attack = (enemy.combatPoints + acc.cpSteal).clamp(0, 99);
          acc.attackUndefendable = false;
          acc.notes.add(
            'Small suite: Rat steals 1 CP, then deals damage equal to its CP (${acc.attack}).',
          );
        } else if (suite >= 3) {
          acc.cpSteal = 1;
          acc.attack = 0;
          acc.attackUndefendable = false;
          acc.notes.add('Micro suite: Rat steals 1 CP.');
        }
    }
  }

  /// Applies the authored [ConditionalRule]s from the attack plan, replacing
  /// the legacy per-profile switch when rules are declared. Rules are
  /// evaluated in order; the first matching [ConditionalRule.exclusive]
  /// rule wins (the rest are skipped) â€” this models `if / else if`
  /// cascades (Rat de la Rue, Hemo-Siphon, Plague Bearer). Non-exclusive
  /// rules all fire. `text` rules are display-only and never auto-apply.
  void _applyConditionalRules(_ConditionalAccumulators acc) {
    final rules = enemy.attackPlan.conditionalRules;
    if (rules.isEmpty) return;
    for (final rule in rules) {
      if (rule.minRollCount > 0 && _rollCount < rule.minRollCount) {
        continue;
      }
      if (!_conditionalRuleMatches(rule, acc)) continue;
      _applyConditionalEffect(rule.effect, acc);
      if (rule.exclusive) break;
    }
  }

  /// Returns true when [rule]'s condition matches the current roll state,
  /// honoring `negate` and `and` conjunctions.
  bool _conditionalRuleMatches(
    ConditionalRule rule,
    _ConditionalAccumulators acc,
  ) {
    final primary = _conditionMatches(rule.condition, acc);
    if (!primary) return false;
    for (final extra in rule.condition.and) {
      if (!_conditionMatches(extra, acc)) return false;
    }
    return true;
  }

  /// Evaluates a single [ConditionalCondition] predicate against the roll
  /// state, applying `negate`. `text` conditions never match (display-only).
  bool _conditionMatches(
    ConditionalCondition condition,
    _ConditionalAccumulators acc,
  ) {
    bool matched;
    switch (condition.type) {
      case ConditionalConditionType.sameValue:
        matched = _hasRepeatedValue(acc.values, condition.count);
      case ConditionalConditionType.sameSymbol:
        matched = _hasRepeatedSymbol(acc.symbols, condition.count);
      case ConditionalConditionType.suite:
        matched = (_isMinionSilenced && condition.minLength >= 4)
            ? false
            : _bestSuiteLength(acc.values) >= condition.minLength;
      case ConditionalConditionType.symbols:
        matched = _symbolGoalMet(
          SymbolGoal(
            white: condition.white,
            yellow: condition.orange,
            red: condition.red,
          ),
        );
      case ConditionalConditionType.attackSucceededAnd:
        final inner = condition.inner;
        matched =
            acc.result != null &&
            (inner == null || _conditionMatches(inner, acc));
      case ConditionalConditionType.alteration:
        final alterations = enemy.alterations;
        matched =
            condition.present.every((p) => alterations.any((a) => _normalizeTokenKey(a) == _normalizeTokenKey(p))) &&
            !condition.absent.any((p) => alterations.any((a) => _normalizeTokenKey(a) == _normalizeTokenKey(p)));
      case ConditionalConditionType.text:
        matched = false;
    }
    return condition.negate ? !matched : matched;
  }

  /// Applies a [ConditionalEffect] to the accumulators: tokens, damage
  /// override (literal or formula), undefendable flag, lifeSteal, cpSteal,
  /// and note.
  void _applyConditionalEffect(
    ConditionalEffect effect,
    _ConditionalAccumulators acc,
  ) {
    acc.heroTokens.addAll(effect.heroTokens);
    acc.minionTokens.addAll(effect.minionTokens);
    if (effect.damageFormula != null) {
      acc.attack = _resolveDamageFormula(effect.damageFormula!, acc);
    } else if (effect.damage != null) {
      acc.attack = effect.damage!;
    }
    if (effect.undefendable) {
      acc.attackUndefendable = true;
    }
    if (effect.lifeSteal != 0) {
      acc.lifeSteal = effect.lifeSteal;
    }
    if (effect.loseHp != 0) {
      acc.loseHp = effect.loseHp;
    }
    if (effect.cpSteal != 0) {
      acc.cpSteal = effect.cpSteal;
    }
    if (effect.note != null && effect.note!.isNotEmpty) {
      acc.notes.add(effect.note!);
    }
  }

  /// Resolves a state-dependent damage formula. Supports `cp` (minion's
  /// current CP), `cp+cpSteal` (CP plus the cpSteal applied by this
  /// rule), and `+X` (additive damage to the current attack).
  int _resolveDamageFormula(String formula, _ConditionalAccumulators acc) {
    final clean = formula.trim().toLowerCase();
    if (clean.startsWith('+')) {
      final extra = int.tryParse(clean.substring(1).trim()) ?? 0;
      return acc.attack > 0 ? (acc.attack + extra) : 0;
    }
    switch (clean) {
      case 'cp':
        return enemy.combatPoints.clamp(0, 99).toInt();
      case 'cp+cpsteal':
        return (enemy.combatPoints + acc.cpSteal).clamp(0, 99).toInt();
      default:
        return acc.attack;
    }
  }

  void _resolveNaraxusAttackFromDice() {
    final rolled = _activeDice.where((die) => die.value != null).toList();
    if (rolled.isEmpty) {
      return;
    }
    final bestDie = (_isNaraxusHard && rolled.length > 1)
        ? (rolled.toList()..sort((a, b) => b.value!.compareTo(a.value!))).first
        : rolled.first;
    final first = bestDie.value!;
    _markExtraDiceSelection(_dice, [bestDie.id]);
    _extraDiceOutcomeMessage = '';
    final notes = <String>[];
    if (_isNaraxusHard && rolled.length > 1) {
      notes.add(
        'Naxarus attack (Difficult): rolled ${rolled.map((d) => d.value).join(", ")}, kept highest ($first).',
      );
    }
    var attack = 0;
    var enemyHeal = 0;
    final heroTokens = <String>[];

    final isOurokhor = enemy.profileKey == 'ourokhor';

    switch (first) {
      case 1:
        if (isOurokhor) {
          attack = 4;
          _battleAttackUndefendable = true;
          heroTokens.add('Poison');
          notes.add('Venomous Spit: 4 undefendable damage.');
          notes.add('Venomous Spit: hero receives 1 Poison.');
        } else {
          attack = 3;
          _battleAttackUndefendable = true;
          enemyHeal = 4;
          _removeRandomEnemyToken();
          notes.add('Swoop: Naxarus removes 1 random token and heals 4 HP.');
          notes.add('Swoop: 3 undefendable damage.');
        }
      case 2:
        if (isOurokhor) {
          attack = 7;
          _battleAttackUndefendable = false;
          heroTokens.addAll(['Poison', 'Poison']);
          notes.add('Toxic Miasma: hero receives 2x Poison.');
          notes.add('Toxic Miasma: 7 damage.');
        } else {
          attack = 8;
          _battleAttackUndefendable = false;
          notes.add('Ember Spark: hero moves top 3 deck cards to discard.');
          notes.add('Ember Spark: 8 damage.');
        }
      case 3:
        attack = 0;
        _battleAttackUndefendable = false;
        if (isOurokhor) {
          notes.add(
            'Corrosive Maw: the player rolls 4 dice in the extra dice phase.',
          );
          notes.add(
            'Damage will equal the 2 highest dice, and Ourokhor heals 3 HP.',
          );
        } else {
          notes.add(
            'Gashing Bite: the player rolls 4 dice in the extra dice phase.',
          );
          notes.add(
            'Damage will equal the 2 highest dice after hero interactions.',
          );
        }
      case 4:
        if (isOurokhor) {
          final heroPoisoned = widget.adventure.alterations.any(
            (t) => _normalizeTokenKey(t) == 'poison',
          );
          attack = heroPoisoned ? 10 : 8;
          _battleAttackUndefendable = false;
          _battleCpSteal = 1;
          notes.add('Constricting Coil: hero loses 1 CP.');
          notes.add(
            heroPoisoned
                ? 'Constricting Coil: 10 damage (hero is Poisoned).'
                : 'Constricting Coil: 8 damage.',
          );
        } else {
          attack = 9;
          _battleAttackUndefendable = false;
          heroTokens.add('Hoarding');
          notes.add('Hoarding: hero loses 1 die on the next battle roll.');
          notes.add('Hoarding: 9 damage.');
        }
      case 5:
        if (isOurokhor) {
          attack = 4;
          _battleAttackUndefendable = true;
          enemyHeal = 6;
          _removeRandomEnemyToken();
          notes.add('Shedding & Slough: Ourokhor removes 1 negative token and heals 6 HP.');
          notes.add('Shedding & Slough: 4 undefendable damage.');
        } else {
          attack = 8;
          _battleAttackUndefendable = true;
          notes.add('Thundering Roar: hero discards 1 card.');
          notes.add('Thundering Roar: 8 undefendable damage.');
        }
      case 6:
        if (_minionHexedThisAttack) {
          attack = 0;
          _battleAttackUndefendable = false;
          notes.add(
            isOurokhor
                ? 'Apocalyptic Surge: canceled by Hex token (0 damage, no effect).'
                : "Dragon's Might: canceled by Hex token (0 damage, no effect).",
          );
        } else if (isOurokhor) {
          attack = 10;
          _battleAttackUndefendable = false;
          heroTokens.add('Poison');
          notes.add('Apocalyptic Surge: 10 damage and 1 Poison.');
          notes.add(
            'Apocalyptic Surge: the player rolls 1 die in the extra dice phase; on 5-6, Shedding & Slough also triggers.',
          );
        } else {
          attack = 10;
          _battleAttackUndefendable = false;
          notes.add("Dragon's Might: 10 damage.");
          notes.add(
            "Dragon's Might: the player rolls 1 die in the extra dice phase; on 5-6, Swoop also triggers.",
          );
        }
    }

    final heroHasTargeted = widget.adventure.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'targeted' ||
          _normalizeTokenKey(t) == 'prispourcible',
    );
    if (heroHasTargeted && attack > 0) {
      notes.add('Targeted: +2 damage on hero.');
    }

    _battleAttackValue = attack.clamp(0, 99);
    _battleLifeSteal = 0;
    _battleEnemyHeal = enemyHeal.clamp(0, 99);
    _battleCpSteal = (isOurokhor && first == 4 ? 1 : 0);
    _battleDiscardCards = (first == 5 && !isOurokhor ? 1 : 0);
    _battleHeroTokens
      ..clear()
      ..addAll(heroTokens);
    _battleMinionTokens.clear();
    _battleNotes
      ..clear()
      ..addAll(notes);
  }

  void _resolveExtraDicePhase(List<GameDie> extraDice) {
    final rolledValues = extraDice
        .where((die) => die.value != null)
        .map((die) => die.value!)
        .toList();
    if (rolledValues.isNotEmpty) {
      widget.adventure.log(
        '[EXTRA DICE] Extra roll result: [${rolledValues.join(', ')}] (${enemy.label})',
      );
    }
    if (_phase == CombatPhase.hero &&
        _isViseerNode(enemy) &&
        _viseerDefensePassivePending) {
      final rolled = extraDice.where((die) => die.value != null).toList();
      if (rolled.isEmpty) {
        return;
      }
      _markExtraDiceSelection(extraDice, [rolled.first.id]);
      final message = _resolveViseerPassiveRoll(
        rolled.first.value!,
        source: 'Viseer defense passive',
      );
      setState(() {
        _viseerDefensePassivePending = false;
        _extraDiceOutcomeMessage = message;
        _battleNotes.add(message);
      });
      widget.adventure.log(message);
      widget.onChanged();
      return;
    }
    if (_phase != CombatPhase.minionAttack) {
      return;
    }
    // Generic resolver for attacks with extraRoll in attackPlan.actions
    const customExtraRollProfiles = {
      'vert-vert-012',
      'vert-vert-015',
      'vert-vert-017',
      'vert-vert-021',
      'bleu-bleu-003',
      'oni-delirant',
      'violet-violet-012',
    };
    final currentGoal = _currentMinionSymbolGoal() ?? _extraRollGoalFor(enemy);
    final extraRoll = currentGoal?.effect?.extraRoll ?? _extraRollFor(enemy);
    if (extraRoll != null &&
        (extraRoll.mode == ExtraRollMode.simple || extraRoll.outcomes.isEmpty) &&
        !customExtraRollProfiles.contains(enemy.profileKey) &&
        !_isNaraxus) {
      final rolled = extraDice.where((die) => die.value != null).toList();
      if (rolled.isEmpty) return;
      _lastExtraDice = extraDice;
      _markExtraDiceSelection(extraDice, rolled.map((d) => d.id).toList());

      final rollSum = rolled.fold<int>(0, (sum, die) => sum + die.value!);
      final baseDamage = currentGoal?.effect?.damage ??
          (_extraRollDirectDamageFor(enemy)?.value ?? 0);
      final totalDamage = (baseDamage + rollSum).clamp(0, 99);
      final isUndef = currentGoal?.effect?.undefendable ?? false;
      final extraHeal = currentGoal?.effect?.heal ?? 0;
      final extraLifeSteal = currentGoal?.effect?.stealHp ?? 0;
      final extraLoseHp = currentGoal?.effect?.loseHp ?? 0;
      final extraCpSteal = currentGoal?.effect?.stealCp ?? 0;
      final extraDiscard = currentGoal?.effect?.discardCards ?? 0;
      final addedHeroTokens = <String>[
        ...(currentGoal?.effect?.heroTokens ?? const [])
      ];
      final addedMinionTokens = <String>[
        ...(currentGoal?.effect?.minionTokens ?? const [])
      ];
      if (enemy.profileKey == 'violet-violet-006' && rollSum < 6) {
        addedHeroTokens.add('Parasite');
      }
      if (enemy.profileKey == 'violet-violet-010' && rollSum < 7) {
        addedHeroTokens.add('Concussion');
      }

      setState(() {
        final actionLabel = currentGoal?.effect?.label?.isNotEmpty == true
            ? currentGoal!.effect!.label!
            : enemy.label;
        _battleAttackValue = totalDamage;
        _battleAttackUndefendable = isUndef;
        _battleLifeSteal = extraLifeSteal;
        _battleLoseHp = extraLoseHp;
        _battleEnemyHeal = extraHeal.clamp(0, 99);
        _battleCpSteal = extraCpSteal;
        _battleDiscardCards = extraDiscard;
        _battleHeroTokens
          ..clear()
          ..addAll(addedHeroTokens);
        _battleMinionTokens
          ..clear()
          ..addAll(addedMinionTokens);

        _battleNotes.clear();
        final diceDetails = rolled.length > 1
            ? '${rolled.map((d) => d.value).join(' + ')} = $rollSum'
            : '$rollSum';
        _battleNotes.add(
          '$actionLabel extra die ($diceDetails): '
          'deals $baseDamage base + $rollSum extra = $totalDamage damage.',
        );
        _extraDiceOutcomeMessage =
            '$actionLabel extra roll: ${rolled.map((d) => d.value).join('/')}.\n'
            '${enemy.label} inflicts $baseDamage + $rollSum = $totalDamage damage.';
        if (enemy.profileKey == 'violet-violet-006' && rollSum < 6) {
          _battleNotes.add('Corpse Wave: roll ($rollSum) < 6 -> hero receives Parasite.');
          _extraDiceOutcomeMessage = '$_extraDiceOutcomeMessage\nTotal < 6: hero receives Parasite.';
        }
        if (enemy.profileKey == 'violet-violet-010' && rollSum < 7) {
          _battleNotes.add('Castagne: roll ($rollSum) < 7 -> hero receives Concussion.');
          _extraDiceOutcomeMessage = '$_extraDiceOutcomeMessage\nTotal < 7: hero receives Concussion.';
        }
      });
      return;
    }
    if (extraRoll != null &&
        extraRoll.outcomes.isNotEmpty &&
        !customExtraRollProfiles.contains(enemy.profileKey) &&
        !_isNaraxus) {
      final rolled = extraDice.where((die) => die.value != null).toList();
      if (rolled.isEmpty) return;
      _lastExtraDice = extraDice;
      _markExtraDiceSelection(extraDice, rolled.map((d) => d.id).toList());

      var extraDamage = 0;
      var isUndef = currentGoal?.effect?.undefendable ?? false;
      var extraHeal = currentGoal?.effect?.heal ?? 0;
      var extraLifeSteal = currentGoal?.effect?.stealHp ?? 0;
      var extraLoseHp = currentGoal?.effect?.loseHp ?? 0;
      var extraCpSteal = currentGoal?.effect?.stealCp ?? 0;
      var extraDiscard = currentGoal?.effect?.discardCards ?? 0;
      final addedHeroTokens = <String>[...(currentGoal?.effect?.heroTokens ?? const [])];
      final addedMinionTokens = <String>[...(currentGoal?.effect?.minionTokens ?? const [])];
      final outcomeLines = <String>[];

      for (final die in rolled) {
        final roll = die.value!;
        final symbol = _symbolForFace(roll);
        final outcomeFace = switch (symbol) {
          DieSymbol.white => ExtraRollFace.white,
          DieSymbol.yellow => ExtraRollFace.yellow,
          DieSymbol.red => ExtraRollFace.red,
        };

        ExtraRollOutcome? matchedOutcome;
        if (enemy.profileKey == 'violet-violet-014' ||
            enemy.label.toLowerCase().contains('chim')) {
          final outcomeIndex = roll <= 2 ? 0 : (roll <= 4 ? 1 : 2);
          if (outcomeIndex < extraRoll.outcomes.length) {
            matchedOutcome = extraRoll.outcomes[outcomeIndex];
          }
        } else {
          for (final out in extraRoll.outcomes) {
            if (out.face == outcomeFace || out.face == ExtraRollFace.any) {
              matchedOutcome = out;
              break;
            }
          }
        }

        if (matchedOutcome != null) {
          extraDamage += matchedOutcome.damage;
          if (matchedOutcome.undefendable) isUndef = true;
          extraHeal += matchedOutcome.heal;
          extraLifeSteal += matchedOutcome.stealHp;
          extraLoseHp += matchedOutcome.loseHp;
          extraCpSteal += matchedOutcome.stealCp;
          if (matchedOutcome.discardCards > 0) {
            extraDiscard += matchedOutcome.discardCards;
          } else if (matchedOutcome.label?.toLowerCase().contains('discard') ?? false) {
            extraDiscard += 1;
          }
          for (final t in matchedOutcome.tokens) {
            final isMinion = t.toLowerCase() == 'chaos' ||
                TokenCatalogRepository.byLabel(t)?.kind == StatusTokenKind.positive;
            final rule = TokenCatalogRepository.byLabel(t);
            final maxStack = rule?.maxStack ?? 99;
            final key = _normalizeTokenKey(t);

            if (isMinion) {
              final currentTotal = enemy.alterations.where((x) => _normalizeTokenKey(x) == key).length +
                  addedMinionTokens.where((x) => _normalizeTokenKey(x) == key).length;
              if (currentTotal < maxStack) {
                addedMinionTokens.add(t);
              }
            } else {
              final currentTotal = widget.adventure.alterations.where((x) => _normalizeTokenKey(x) == key).length +
                  addedHeroTokens.where((x) => _normalizeTokenKey(x) == key).length;
              if (currentTotal < maxStack) {
                addedHeroTokens.add(t);
              }
            }
          }
          final desc = matchedOutcome.label?.isNotEmpty == true
              ? matchedOutcome.label!
              : [
                  if (matchedOutcome.damage > 0) '+${matchedOutcome.damage} dmg',
                  if (matchedOutcome.heal > 0) '+${matchedOutcome.heal} heal',
                  if (matchedOutcome.stealHp > 0) '+${matchedOutcome.stealHp} steal HP',
                  if (matchedOutcome.tokens.isNotEmpty) matchedOutcome.tokens.join(', '),
                ].join(', ');
          outcomeLines.add('Die $roll (${symbol.name}): ${desc.isNotEmpty ? desc : '${symbol.name} face'}');
        }
      }

      // Bonus de degats par Chaos (Devin de Mort / formulas / finalText)
      if (enemy.profileKey == 'violet-violet-008' ||
          (currentGoal?.effect?.formulas.any((f) => f.contains('Chaos')) ?? false) ||
          (extraRoll.finalText?.toLowerCase().contains('chaos') ?? false)) {
        final currentChaos = enemy.alterations.where((t) => t.toLowerCase() == 'chaos').length +
            addedMinionTokens.where((t) => t.toLowerCase() == 'chaos').length;
        extraDamage += currentChaos;
        if (currentChaos > 0) {
          outcomeLines.add('+$currentChaos damage from Chaos');
        }
      }

      setState(() {
        final baseDamage = currentGoal?.effect?.damage ?? 0;
        _battleAttackValue = (baseDamage + extraDamage).clamp(0, 99);
        _battleAttackUndefendable = isUndef;
        _battleLifeSteal = extraLifeSteal;
        _battleLoseHp = extraLoseHp;
        _battleEnemyHeal = extraHeal.clamp(0, 99);
        _battleCpSteal = extraCpSteal;
        _battleDiscardCards = extraDiscard;
        _battleHeroTokens.clear();
        _battleHeroTokens.addAll(addedHeroTokens);
        _battleMinionTokens.clear();
        _battleMinionTokens.addAll(addedMinionTokens);

        _battleNotes.clear();
        final actionLabel = currentGoal?.effect?.label ?? enemy.label;
        for (final line in outcomeLines) {
          _battleNotes.add('$actionLabel: $line');
        }
        _extraDiceOutcomeMessage =
            '$actionLabel extra roll:\n${outcomeLines.join('\n')}\n'
            '${enemy.label} inflicts $_battleAttackValue damage.';
      });
      return;
    }

    if (enemy.profileKey == 'vert-vert-012') {
      final values = extraDice
          .where((die) => die.value != null)
          .map((die) => die.value!)
          .toList();
      if (values.isEmpty) {
        return;
      }
      _markExtraDiceSelection(
        extraDice,
        extraDice.where((die) => die.value != null).map((die) => die.id),
      );
      final damage = values.fold<int>(0, (sum, value) => sum + value);
      setState(() {
        _battleAttackValue = damage.clamp(0, 99);
        _battleAttackUndefendable = false;
        _battleLifeSteal = 0;
        _battleEnemyHeal = 0;
        _battleCpSteal = 0;
        _battleHeroTokens.clear();
        _battleMinionTokens.clear();
        _battleNotes
          ..clear()
          ..add('Rocalanche: ${values.join(' + ')} deals $damage damage.');
        _extraDiceOutcomeMessage =
            'Rocalanche extra roll: ${values.join('/')}.\n'
            'Roc inflicts $damage damage, equal to the total roll value.';
      });
      return;
    }
    if (enemy.profileKey == 'vert-vert-015') {
      final rolled = extraDice.where((die) => die.value != null).toList();
      if (rolled.isEmpty) {
        return;
      }
      _markExtraDiceSelection(extraDice, [rolled.first.id]);
      final roll = rolled.first.value!;
      final symbol = _symbolForFace(roll);
      setState(() {
        _battleAttackValue = 5;
        _battleAttackUndefendable = true;
        _battleLifeSteal = 0;
        _battleEnemyHeal = 0;
        _battleCpSteal = 0;
        _discipleSummonLevel3 = false;
        _battleHeroTokens.clear();
        _battleMinionTokens.clear();
        _battleNotes.clear();
        if (symbol == DieSymbol.white) {
          _battleNotes.add('Abnegation extra die $roll: no extra effect.');
          _extraDiceOutcomeMessage =
              'Abnegation extra die: $roll.\n'
              'White symbol: no extra effect.';
        } else if (symbol == DieSymbol.yellow) {
          _battleCpSteal = 1;
          _battleNotes.add('Abnegation extra die $roll: steals 1 CP.');
          _extraDiceOutcomeMessage =
              'Abnegation extra die: $roll.\n'
              'Orange symbol: Disciple steals 1 CP.';
        } else {
          _discipleSummonLevel3 = true;
          _battleNotes.add(
            'Abnegation extra die $roll: after OK, this combat ends and a random level 3 minion engages.',
          );
          _extraDiceOutcomeMessage =
              'Abnegation extra die: $roll.\n'
              'Red symbol: after OK, Disciple leaves and a random level 3 minion engages.';
        }
      });
      return;
    }
    if (enemy.profileKey == 'vert-vert-017') {
      final rolled = extraDice.where((die) => die.value != null).toList();
      if (rolled.isEmpty) {
        return;
      }
      _markExtraDiceSelection(extraDice, [rolled.first.id]);
      final roll = rolled.first.value!;
      setState(() {
        _battleAttackValue = roll.clamp(0, 99);
        _battleAttackUndefendable = false;
        _battleLifeSteal = 0;
        _battleEnemyHeal = 0;
        _battleCpSteal = 0;
        _battleHeroTokens
          ..clear()
          ..add('Ã€ Terre');
        _battleMinionTokens.clear();
        _battleNotes
          ..clear()
          ..add(
            'Claquement de Crocs extra die $roll: deals $roll damage and gives Ã€ Terre.',
          );
        _extraDiceOutcomeMessage =
            'Claquement de Crocs extra die: $roll.\n'
            'Homme Lezard inflicts $roll damage and gives Ã€ Terre.';
      });
      return;
    }
    if (enemy.profileKey == 'vert-vert-021') {
      final rolled = extraDice.where((die) => die.value != null).toList();
      if (rolled.isEmpty) {
        return;
      }
      _markExtraDiceSelection(extraDice, [rolled.first.id]);
      final roll = rolled.first.value!;
      final symbol = _symbolForFace(roll);
      final gainedChaos = symbol == DieSymbol.white ? 2 : 0;
      if (gainedChaos != _extraGainedChaos) {
        for (int i = 0; i < _extraGainedChaos; i++) {
          final idx =
              enemy.alterations.indexWhere((t) => t.toLowerCase() == 'chaos');
          if (idx != -1) enemy.alterations.removeAt(idx);
        }
        for (int i = 0; i < gainedChaos; i++) {
          enemy.alterations.add('Chaos');
        }
        _extraGainedChaos = gainedChaos;
      }
      final totalChaos = _tokenCount(enemy.alterations, 'Chaos');
      setState(() {
        _battleAttackValue = 6;
        _battleAttackUndefendable = false;
        _battleLifeSteal = 0;
        _battleEnemyHeal = 0;
        _battleCpSteal = 0;
        _battleHeroTokens.clear();
        _battleMinionTokens.clear();
        _battleNotes.clear();
        if (symbol == DieSymbol.white) {
          _battleNotes.add(
            'Sorcellerie Ophique extra die $roll: Mage Lezard gains 2 Chaos immediately.',
          );
        } else if (symbol == DieSymbol.yellow) {
          _battleHeroTokens.add('Blind');
          _battleNotes.add(
            'Sorcellerie Ophique extra die $roll: hero receives Blind after OK.',
          );
        } else {
          _battleNotes.add(
            'Sorcellerie Ophique extra die $roll: red symbol adds no extra effect.',
          );
        }
        _battleNotes.add(
          'Sorcellerie Ophique: 6 base damage + $totalChaos Chaos = ${6 + totalChaos} damage.',
        );
        _extraDiceOutcomeMessage =
            'Sorcellerie Ophique extra die: $roll.\n'
            '${symbol == DieSymbol.white
                ? 'White symbol: Mage Lezard gains 2 Chaos immediately for this attack.\n'
                : symbol == DieSymbol.yellow
                ? 'Orange symbol: hero receives Blind after OK.\n'
                : 'Red symbol: no extra effect.\n'}'
            'Mage Lezard inflicts 6 + $totalChaos Chaos = ${6 + totalChaos} damage.';
      });
      return;
    }
    if (enemy.profileKey == 'bleu-bleu-003') {
      final rolled = extraDice.where((die) => die.value != null).toList();
      if (rolled.isEmpty) {
        return;
      }
      _markExtraDiceSelection(extraDice, [rolled.first.id]);
      final roll = rolled.first.value!;
      final symbol = _symbolForFace(roll);
      final gainedChaos = symbol == DieSymbol.white ? 2 : 0;
      if (gainedChaos != _extraGainedChaos) {
        for (int i = 0; i < _extraGainedChaos; i++) {
          final idx =
              enemy.alterations.indexWhere((t) => t.toLowerCase() == 'chaos');
          if (idx != -1) enemy.alterations.removeAt(idx);
        }
        for (int i = 0; i < gainedChaos; i++) {
          enemy.alterations.add('Chaos');
        }
        _extraGainedChaos = gainedChaos;
      }
      final totalChaos = _tokenCount(enemy.alterations, 'Chaos');
      setState(() {
        _battleAttackValue = 7;
        _battleAttackUndefendable = false;
        _battleLifeSteal = 0;
        _battleEnemyHeal = 0;
        _battleCpSteal = 0;
        _battleHeroTokens.clear();
        _battleMinionTokens.clear();
        _battleNotes.clear();
        if (symbol == DieSymbol.white) {
          _battleNotes.add(
            'Sorcellerie Chaotique extra die $roll: Mage de l Entropie gains 2 Chaos immediately.',
          );
        } else if (symbol == DieSymbol.yellow) {
          _battleHeroTokens.add('Hex');
          _battleNotes.add(
            'Sorcellerie Chaotique extra die $roll: hero receives Hex after OK.',
          );
        }
        _battleNotes.add(
          'Sorcellerie Chaotique: 7 base damage + $totalChaos Chaos = ${7 + totalChaos} damage.',
        );
        _extraDiceOutcomeMessage =
            'Sorcellerie Chaotique extra die: $roll.\n'
            '${symbol == DieSymbol.white
                ? 'White symbol: Mage de l Entropie gains 2 Chaos immediately for this attack.\n'
                : symbol == DieSymbol.yellow
                ? 'Orange symbol: hero receives Hex after OK.\n'
                : 'Red symbol: no extra effect.\n'}'
            'Mage de l Entropie inflicts 7 + $totalChaos Chaos = ${7 + totalChaos} damage.';
      });
      return;
    }
    if (enemy.profileKey == 'oni-delirant') {
      final rolled = extraDice.where((die) => die.value != null).toList();
      if (rolled.isEmpty) {
        return;
      }
      _markExtraDiceSelection(extraDice, [rolled.first.id]);
      final roll = rolled.first.value!;
      final symbol = _symbolForFace(roll);
      setState(() {
        _battleEnemyHeal = 0;
        _battleCpSteal = 0;
        _battleHeroTokens.clear();
        _battleMinionTokens.clear();
        _battleNotes.clear();
        if (symbol == DieSymbol.white) {
          _battleAttackValue = 5;
          _battleAttackUndefendable = true;
          _battleLifeSteal = 0;
          _battleNotes.add(
            'Onisima extra die $roll: deals 5 undefendable damage.',
          );
          _extraDiceOutcomeMessage =
              'Onisima extra die: $roll.\n'
              'White symbol: Oni inflicts 5 undefendable damage.';
        } else if (symbol == DieSymbol.yellow) {
          _battleAttackValue = 6;
          _battleAttackUndefendable = true;
          _battleLifeSteal = 0;
          _battleNotes.add(
            'Onisima extra die $roll: deals 6 undefendable damage.',
          );
          _extraDiceOutcomeMessage =
              'Onisima extra die: $roll.\n'
              'Orange symbol: Oni inflicts 6 undefendable damage.';
        } else {
          _battleAttackValue = 0;
          _battleAttackUndefendable = false;
          _battleLifeSteal = 4;
          _battleNotes.add('Onisima extra die $roll: steals 4 health.');
          _extraDiceOutcomeMessage =
              'Onisima extra die: $roll.\n'
              'Red symbol: Oni steals 4 health.';
        }
      });
      return;
    }
    if (enemy.profileKey == 'violet-violet-012') {
      final rolled = extraDice.where((die) => die.value != null).toList();
      if (rolled.isEmpty) {
        return;
      }
      _markExtraDiceSelection(extraDice, [rolled.first.id]);
      final roll = rolled.first.value!;
      setState(() {
        _battleEnemyHeal = 0;
        _battleLifeSteal = 0;
        _battleCpSteal = 0;
        _battleHeroTokens.clear();
        _battleMinionTokens.clear();
        _battleNotes.clear();
        if (roll <= 3) {
          _battleAttackValue = 4;
          _battleAttackUndefendable = true;
          _battleEnemyFled = false;
          _battleNotes.add(
            'La Rixe ou la Fuite extra die $roll: deals 4 undefendable damage.',
          );
          _extraDiceOutcomeMessage =
              'La Rixe ou la Fuite extra die: $roll.\n'
              'Result 1-3: Pillard Gobelin inflicts 4 undefendable damage.';
        } else {
          _battleAttackValue = 0;
          _battleAttackUndefendable = false;
          _battleEnemyFled = true;
          _battleAttackFailedCompletely = true;
          _battleNotes.add(
            'La Rixe ou la Fuite extra die $roll: Pillard Gobelin flees the battle!',
          );
          _extraDiceOutcomeMessage =
              'La Rixe ou la Fuite extra die: $roll.\n'
              'Result 4-6: Pillard Gobelin flees the battle!';
        }
      });
      return;
    }
    if (!_isNaraxus) {
      return;
    }
    final baseAttack = _dice.first.value;
    final rolledDice = extraDice.where((die) => die.value != null).toList()
      ..sort((a, b) => b.value!.compareTo(a.value!));
    if (rolledDice.isEmpty) {
      return;
    }
    setState(() {
      final isOurokhor = enemy.profileKey == 'ourokhor';
      if (baseAttack == 3) {
        final topTwoDice = rolledDice.take(2).toList();
        final topTwo = topTwoDice.map((die) => die.value!).toList();
        _markExtraDiceSelection(extraDice, topTwoDice.map((die) => die.id));
        final damage = topTwo.fold<int>(0, (sum, value) => sum + value);
        _battleAttackValue = damage.clamp(0, 99);
        _battleAttackUndefendable = false;
        final heal = isOurokhor ? 3 : 0;
        _battleEnemyHeal = heal;
        _battleHeroTokens.clear();
        final attackName = isOurokhor ? 'Corrosive Maw' : 'Gashing Bite';
        _battleNotes
          ..clear()
          ..add(
            '$attackName: top dice ${topTwo.join(' + ')} deal $damage damage${heal > 0 ? ' and Ourokhor heals $heal HP' : ''}.',
          );
        _extraDiceOutcomeMessage =
            '$attackName extra roll: ${rolledDice.map((die) => die.value!).toList().reversed.join('/')}.\n'
            '${enemy.label} inflicts $damage damage with the 2 highest dice (${topTwo.join(' + ')})${heal > 0 ? ' and heals $heal HP' : ''}.';
      } else if (baseAttack == 6) {
        final extraDie = rolledDice.first;
        _markExtraDiceSelection(extraDice, [extraDie.id]);
        final extra = extraDie.value!;
        var damage = 10;
        var heal = 0;
        final mainName = isOurokhor ? 'Apocalyptic Surge' : "Dragon's Might";
        final subName = isOurokhor ? 'Shedding & Slough' : 'Swoop';
        final notes = <String>['$mainName: 10 damage.'];
        if (extra >= 5) {
          final addedDmg = isOurokhor ? 4 : 3;
          final addedHeal = isOurokhor ? 6 : 4;
          damage += addedDmg;
          heal = addedHeal;
          if (isOurokhor) {
            _removeRandomEnemyToken();
          }
          notes.add('Extra die $extra: $subName is added.');
          notes.add(
            '$subName: ${enemy.label} heals $addedHeal HP and deals $addedDmg undefendable damage.',
          );
        } else {
          notes.add('Extra die $extra: no $subName added.');
        }
        _battleAttackValue = damage.clamp(0, 99);
        _battleAttackUndefendable = false;
        _battleEnemyHeal = heal;
        _battleHeroTokens.clear();
        if (isOurokhor) {
          _battleHeroTokens.add('Poison');
        }
        _battleNotes
          ..clear()
          ..addAll(notes);
        _extraDiceOutcomeMessage = extra >= 5
            ? "$mainName extra die: $extra.\n"
                  '$subName is added: ${enemy.label} inflicts $damage damage and heals $heal HP.'
            : "$mainName extra die: $extra.\n"
                  'No $subName: ${enemy.label} inflicts 10 defendable damage.';
      }
    });
  }

  void _markExtraDiceSelection(
    Iterable<GameDie> dice,
    Iterable<int> selectedIds,
  ) {
    final selected = selectedIds.toSet();
    for (final die in dice) {
      die.reserved = selected.contains(die.id);
    }
  }

  void _removeRandomEnemyToken() {
    if (enemy.alterations.isEmpty) {
      return;
    }
    enemy.alterations.removeAt(_random.nextInt(enemy.alterations.length));
  }

  SymbolGoal? _currentMinionSymbolGoal({bool includeFallbackZero = false}) {
    if (enemy.attackPlan.style != MinionAttackStyle.symbols) return null;
    SymbolGoal? bestGoal;
    for (final goal in enemy.attackPlan.goals) {
      if (!includeFallbackZero && (goal.white + goal.yellow + goal.red == 0)) {
        continue;
      }
      if (_symbolGoalMet(goal)) {
        if (bestGoal == null) {
          bestGoal = goal;
        } else {
          final bestCount = bestGoal.white + bestGoal.yellow + bestGoal.red;
          final candCount = goal.white + goal.yellow + goal.red;
          if (candCount > bestCount) {
            bestGoal = goal;
          } else if (candCount == bestCount) {
            final bestDmg = _damageForSymbolGoal(enemy, bestGoal)?.value ?? 0;
            final candDmg = _damageForSymbolGoal(enemy, goal)?.value ?? 0;
            if (candDmg >= bestDmg) {
              bestGoal = goal;
            }
          }
        }
      }
    }
    if (bestGoal == null && includeFallbackZero) {
      for (final goal in enemy.attackPlan.goals) {
        if (goal.white + goal.yellow + goal.red == 0 && _symbolGoalMet(goal)) {
          return goal;
        }
      }
    }
    return bestGoal;
  }

  _AttackDamage? _currentMinionAttackResult() {
    switch (enemy.attackPlan.style) {
      case MinionAttackStyle.symbols:
        final goal = _currentMinionSymbolGoal(
          includeFallbackZero: _rollCount >= _maxRolls,
        );
        return goal != null ? _damageForSymbolGoal(enemy, goal) : null;
      case MinionAttackStyle.suite:
        final values = _activeDice
            .map((die) => die.effectiveValue)
            .whereType<int>()
            .toList();
        final rawLength = _bestSuiteLength(values);
        if (_isMinionSilenced) {
          // Silence blocks Small Straight (4) and Large Straight (5), but allows Micro Suite (3).
          return rawLength >= 3 ? _suiteDamage(enemy, 3) : null;
        }
        return _suiteDamage(enemy, rawLength);
      case MinionAttackStyle.none:
        return null;
    }
  }

  bool _currentAttackGoalMet() {
    switch (enemy.attackPlan.style) {
      case MinionAttackStyle.symbols:
        return enemy.attackPlan.goals.any(
          (g) => (g.white + g.yellow + g.red > 0) && _symbolGoalMet(g),
        );
      case MinionAttackStyle.suite:
        final values = _activeDice
            .map((die) => die.effectiveValue)
            .whereType<int>()
            .toList();
        final best = _bestSuiteLength(values);
        if (_isMinionSilenced) {
          return best >= 3 && _suiteDamage(enemy, 3) != null;
        }
        return _suiteDamage(enemy, best) != null;
      case MinionAttackStyle.none:
        return false;
    }
  }

  bool _hasRepeatedValue(List<int> values, int count) {
    final counts = <int, int>{};
    for (final value in values) {
      counts[value] = (counts[value] ?? 0) + 1;
    }
    return counts.values.any((value) => value >= count);
  }

  bool _hasRepeatedSymbol(List<DieSymbol> symbols, int count) {
    final counts = <DieSymbol, int>{};
    for (final symbol in symbols) {
      counts[symbol] = (counts[symbol] ?? 0) + 1;
    }
    return counts.values.any((value) => value >= count);
  }

  int _tokenCount(List<String> tokens, String label) {
    return tokens.where((token) => token == label).length;
  }

  Future<void> _applyBattleResolution() async {
    if (!_isBattlePhase) {
      return;
    }
    final oldEnemyHealthBeforeBattle = enemy.health;
    final oldHeroHealthBeforeBattle = widget.adventure.health;

    // AI heuristics for auto-triggering defensive tokens
    final currentEffectiveAttack = _battleAttackValue + _battleAttackModifier;

    if (_phase == CombatPhase.hero &&
        !_isDefenderStunned &&
        _hasActiveEvasiveOnMinionDefender) {
      final effectiveDefense = _battleDefenseValue;
      final netDamage = max(0, currentEffectiveAttack - effectiveDefense);
      final willKill = (enemy.health - netDamage) <= 0;
      final isMajorDamage = netDamage >= 9;
      if (willKill || isMajorDamage) {
        await _checkAndTriggerEvasivePopin();
      }
    }
    if (_phase == CombatPhase.hero &&
        !_isDefenderStunned &&
        !_minionEvasiveAvoided &&
        _hasActiveFlightOnMinionDefender) {
      final effectiveDefense = _battleDefenseValue;
      final netDamage = max(0, currentEffectiveAttack - effectiveDefense);
      final willKill = (enemy.health - netDamage) <= 0;
      final isMajorDamage = netDamage >= 6;
      if (willKill || isMajorDamage) {
        await _checkAndTriggerFlightPopinOnEnemy();
      }
    }
    if (_phase == CombatPhase.hero &&
        !_isDefenderStunned &&
        !_minionEvasiveAvoided &&
        !_flightAvoided) {
      _checkAndTriggerWindShearOnEnemy();
      if (_hasActiveAgilityOnMinionDefender) {
        final effectiveDefense = _battleDefenseValue;
        final netDamage = max(0, currentEffectiveAttack - effectiveDefense);
        if (netDamage > 0) {
          final smokeTriggered = await _checkAndTriggerSmokeBombPopinOnEnemy();
          if (!smokeTriggered && _hasActiveAgilityOnMinionDefender) {
            await _checkAndTriggerAgilityPopinOnEnemy();
          }
        }
      }
    }
    if (_phase == CombatPhase.minionAttack && _shadowsActive) {
      widget.adventure.log(
        '[TOKEN] Hero Shadows active: negating incoming attack damage.',
      );
    }
    if (_phase == CombatPhase.minionAttack && !_hasValidMinionAttack) {
      if (enemy.profileKey == 'violet-violet-014' ||
          enemy.label.toLowerCase().contains('chim')) {
        final restart = await ChimeraFailureRollDialog.show(context, enemy);
        if (restart && mounted) {
          setState(() {
            _rollCount = 0;
            for (final die in _dice) {
              die.reserved = false;
              die.isLocked = false;
              die.value = null;
              die.settled = true;
            }
            _resetBattleResolution();
            _configureDiceForPhase(autoRollAttack: false);
          });
          widget.adventure.log(
            '[PASSIVE] ${enemy.label}: Offensive Roll Phase failed. Rolled extra die (White face 1-3). Restarting Offensive Roll Phase!',
          );
          return;
        }
      }
      if (enemy.alterations.any(_isHandOfTheKingToken) &&
          !_handOfTheKingUsedThisTurn) {
        _handOfTheKingUsedThisTurn = true;
        final tokenIdx = enemy.alterations.indexWhere(_isHandOfTheKingToken);
        if (tokenIdx >= 0) {
          enemy.alterations.removeAt(tokenIdx);
        }
        widget.adventure.log(
          '[TOKEN] Hand of the King triggered: 1 token spent on offensive failure.',
        );
        final success = await HandOfTheKingDialog.show(
          context,
          enemy: enemy,
          isDifficult: widget.adventure.config.isHandOfTheKingDifficult,
          isUltimateDefense: false,
        );
        if (success && mounted) {
          setState(() {
            _rollCount = 0;
            for (final die in _dice) {
              die.reserved = false;
              die.isLocked = false;
              die.value = null;
              die.settled = true;
            }
            _resetBattleResolution();
            _configureDiceForPhase(autoRollAttack: false);
          });
          widget.adventure.log(
            '[TOKEN] Hand of the King: SUCCESS! Restarting Offensive Roll Phase for ${enemy.label}.',
          );
          return;
        } else if (mounted) {
          widget.adventure.log(
            '[TOKEN] Hand of the King: FAILURE. Attack remains failed.',
          );
        }
      }
    }
    _captureStepUndo();
    final currentBattlePhase = _phase;
    final wasDefenderStunned = _isDefenderStunned;
    late final CombatPhase nextPhase;
    int riposteDamage = 0;
    setState(() {
      if (_phase == CombatPhase.minionAttack && !_hasValidMinionAttack) {
        final failOutcome = MinionPassiveResolver.resolveOffensiveFailure(
          enemy: enemy,
          hasValidAttack: false,
          rollPhaseFinished: true,
          poisonGauge: _ourokhorPoisonGauge,
        );
        if (failOutcome.triggered) {
          if (failOutcome.damage > 0 && _battleAttackValue == 0) {
            _battleAttackValue = failOutcome.damage.clamp(0, 99);
            _battleAttackUndefendable = failOutcome.undefendable;
          }
          if (failOutcome.heal > 0 && _battleEnemyHeal == 0) {
            _battleEnemyHeal = failOutcome.heal.clamp(0, 99);
          }
          if (failOutcome.lifeSteal > 0 && _battleLifeSteal == 0) {
            _battleLifeSteal = failOutcome.lifeSteal.clamp(0, 99);
          }
          if (failOutcome.loseHp > 0 && _battleLoseHp == 0) {
            _battleLoseHp = failOutcome.loseHp.clamp(0, 99);
          }
          if (failOutcome.cpSteal > 0 && _battleCpSteal == 0) {
            _battleCpSteal = failOutcome.cpSteal.clamp(0, 99);
          }
          for (final tok in failOutcome.heroTokens) {
            if (!_battleHeroTokens.contains(tok)) {
              _battleHeroTokens.add(tok);
            }
          }
          for (final tok in failOutcome.minionTokens) {
            if (!_battleMinionTokens.contains(tok)) {
              _battleMinionTokens.add(tok);
            }
          }
          if (failOutcome.removeHeroPositiveTokens) {
            widget.adventure.alterations.removeWhere((t) {
              final r = TokenCatalogRepository.byLabel(t);
              return r != null && r.kind == StatusTokenKind.positive;
            });
            widget.adventure.log('[PASSIVE] ${enemy.label}: removed all positive status effects from hero.');
          }
        }
      }
      var effectiveAttack = _battleAttackValue + _battleAttackModifier;
      if (_accuracyUsed || _minionAutoAccuracy) {
        final targetList = (_phase == CombatPhase.minionAttack)
            ? enemy.alterations
            : widget.adventure.alterations;
        final idx = targetList.indexWhere(_isAccuracyToken);
        if (idx != -1) {
          targetList.removeAt(idx);
          widget.adventure.log(
            '[TOKEN] Accuracy consumed: attack was undefendable.',
          );
        }
      }
      if (_critUsed || _minionAutoCrit) {
        final targetList = (_phase == CombatPhase.minionAttack)
            ? enemy.alterations
            : widget.adventure.alterations;
        final idx = targetList.indexWhere(_isCritToken);
        if (idx != -1) {
          targetList.removeAt(idx);
          widget.adventure.log('[TOKEN] Crit consumed: +4 damage.');
        }
      }
      if (_phase == CombatPhase.minionAttack) {
        final toSpend = _minionAutoHonorTokensToSpend;
        if (toSpend > 0) {
          int removed = 0;
          enemy.alterations.removeWhere((t) {
            if (removed >= toSpend) return false;
            if (_normalizeTokenKey(t) == 'honor' ||
                _normalizeTokenKey(t) == 'honneur') {
              removed++;
              return true;
            }
            return false;
          });
          widget.adventure.log(
            '[TOKEN] Minion spent $toSpend Honor token(s) for +$_minionAutoHonorBonus damage.',
          );
        }
      }
      final usedDb = _phase == CombatPhase.hero
          ? _usedDamageBonusTokens
          : _availableDamageBonusTokens;
      if (usedDb.isNotEmpty) {
        final targetList = (_phase == CombatPhase.minionAttack)
            ? enemy.alterations
            : widget.adventure.alterations;
        for (final v in usedDb) {
          final idx = targetList.indexWhere(
            (t) =>
                _normalizeTokenKey(t) == 'damagebonus$v' ||
                _normalizeTokenKey(t) == 'degatbonus$v',
          );
          if (idx != -1) {
            targetList.removeAt(idx);
            widget.adventure.log(
              '[TOKEN] Damage bonus $v consumed: +$v damage.',
            );
          }
        }
      }
      if (_guardBreakUsed) {
        final targetList = (_phase == CombatPhase.minionAttack)
            ? enemy.alterations
            : widget.adventure.alterations;
        final idx = targetList.indexWhere(
          (t) =>
              _normalizeTokenKey(t) == 'guardbreak' ||
              _normalizeTokenKey(t) == 'brisegarde',
        );
        if (idx != -1) {
          targetList.removeAt(idx);
          widget.adventure.log('[TOKEN] Guard Break consumed.');
        }
      }
      if (_hasActiveParlayOnAttacker) {
        effectiveAttack = 0;
        final targetList = (_phase == CombatPhase.minionAttack)
            ? enemy.alterations
            : widget.adventure.alterations;
        targetList.removeWhere(
          (t) =>
              t.toLowerCase() == 'parlay' || t.toLowerCase() == 'pourparlers',
        );
        widget.adventure.log(
          '[TOKEN] Parlay negated all attack damage and was removed.',
        );
      }

      if (_minionAutoProtect) {
        final idx = enemy.alterations.indexWhere(
          (t) => _normalizeTokenKey(t) == 'protect',
        );
        if (idx != -1) {
          enemy.alterations.removeAt(idx);
          _battleDefenseValue += (effectiveAttack / 2.0).ceil();
          widget.adventure.log(
            '[TOKEN] Minion Protect auto-triggered: gained ${(effectiveAttack / 2.0).ceil()} defense.',
          );
        }
      }

      if (_retributionUsed) {
        _battleReturnDamage += (effectiveAttack / 2.0).ceil();
      } else if (_minionAutoRetribution) {
        final idx = enemy.alterations.indexWhere(
          (t) => _normalizeTokenKey(t) == 'retribution',
        );
        if (idx != -1) {
          enemy.alterations.removeAt(idx);
          _battleReturnDamage += (effectiveAttack / 2.0).ceil();
          widget.adventure.log(
            '[TOKEN] Minion Retribution auto-triggered: will return ${(effectiveAttack / 2.0).ceil()} damage.',
          );
        }
      }

      final effectiveDefense = wasDefenderStunned
          ? 0
          : (_battleDefenseValue + _battleDefenseModifier);
      final rawDamage = max(0, effectiveAttack - effectiveDefense);
      final netDamage =
          ((_phase == CombatPhase.minionAttack && _shadowsActive) ||
              (_phase == CombatPhase.hero && _minionShadowsActive) ||
              _smokeBombSuccess ||
              _battleAttackFailedCompletely ||
              _battleEnemyFled)
          ? 0
          : rawDamage;
      riposteDamage = netDamage;
      if (_phase == CombatPhase.hero) {
        if (_battleAttackFailedCompletely || _battleEnemyFled) {
          _battleHeroTokens.clear();
          _battleMinionTokens.clear();
        } else {
          for (final eff in enemy.defenseEffects) {
            for (final formula in eff.formulas) {
              if (isGainTokenIfDamagedFormula(formula)) {
                final token = parseGainTokenName(formula);
                if (netDamage >= 1) {
                  if (!_battleMinionTokens.contains(token)) {
                    _battleMinionTokens.add(token);
                  }
                } else {
                  _battleMinionTokens.remove(token);
                }
              }
            }
          }
        }
        final oldEnemyHealth = enemy.health;
        final netEnemyHealthRaw =
            oldEnemyHealth - netDamage + _battleEnemyHeal + _battleLifeSteal;
        enemy.health = netEnemyHealthRaw <= 0
            ? 0
            : netEnemyHealthRaw.clamp(0, enemy.maxHealth);
        bool hydraRevived = false;
        if (enemy.health <= 0 && isHydraEnemy(enemy)) {
          hydraRevived = checkAndApplyHydraRevival(
            enemy,
            onLog: (msg) {
              widget.adventure.log(msg);
            },
          );
        }

        final buffer = StringBuffer();
        buffer.writeln('### Hero Roll Phase');
        buffer.writeln('ATK: $effectiveAttack [ATK]');
        if (_battleEnemyFled) {
          buffer.writeln('[DEF] ${enemy.label} fled: battle ends without loot or victory points!');
        } else if (_battleAttackFailedCompletely) {
          buffer.writeln('[DEF] Attack failed completely: defense roll negated all damage and tokens!');
        }
        if (_heroSneakAttackActive) {
          buffer.writeln(
            '[TOKEN] Sneak Attack modifier: +$_heroSneakAttackBonus',
          );
        }
        if (_minionShadowsActive) {
          _minionShadowsUsed = true;
          buffer.writeln(
            '[TOKEN:Shadows] Minion Shadows consumed (remains until end of turn).',
          );
          _checkParasiteDefensiveTrigger(isHero: false, tokenUsed: 'Shadows');
        }
        if (wasDefenderStunned) {
          buffer.writeln('DEF blocked: 0 (Enemy was stunned)');
        } else if (effectiveDefense > 0) {
          buffer.writeln('DEF blocked: $effectiveDefense [DEF]');
        }
        buffer.writeln('Damage taken by enemy: $netDamage');
        if (_battleEnemyHeal > 0) {
          buffer.writeln('[HP] Enemy defense heal: +$_battleEnemyHeal HP');
        }
        if (oldEnemyHealth != enemy.health) {
          buffer.writeln('[HP] Enemy HP: $oldEnemyHealth ➔ ${enemy.health}');
        }

        if (_battleCpSteal > 0) {
          widget.adventure.setHeroPc(
            widget.adventure.combatPoints - _battleCpSteal,
            source: 'CP Steal',
          );
          final oldEnemyCp = enemy.combatPoints;
          enemy.combatPoints = (enemy.combatPoints + _battleCpSteal).clamp(
            0,
            99,
          );
          buffer.writeln(
            '[CP] Enemy CP: $oldEnemyCp ➔ ${enemy.combatPoints} (Stolen from hero)',
          );
        }

        final hasSunMarked = enemy.alterations.any(
          (t) =>
              _normalizeTokenKey(t).contains('sun-marked') ||
              _normalizeTokenKey(t).contains('sun marked') ||
              _normalizeTokenKey(t).contains('sunmarked'),
        );
        final sunMarkedHeal = (_battleAttackValue > 0 && hasSunMarked) ? 2 : 0;
        final barbedVineDmg = _heroBarbedVineDamagePending;
        _heroBarbedVineDamagePending = 0;
        final totalHeroDamage =
            barbedVineDmg + _battleReturnDamage + _battleLifeSteal + _battleLoseHp;
        final oldHeroHp = widget.adventure.health;
        final netHeroHpRaw = oldHeroHp - totalHeroDamage + sunMarkedHeal;
        final finalHeroHp = netHeroHpRaw <= 0
            ? 0
            : netHeroHpRaw.clamp(0, widget.adventure.maxHealth);
        widget.adventure.setHeroHealth(finalHeroHp, source: 'Roll phase');

        if (barbedVineDmg > 0) {
          buffer.writeln(
            '[TOKEN:Barbed Vine] Hero took $barbedVineDmg damage after their rolls.',
          );
        }
        if (_battleReturnDamage > 0) {
          buffer.writeln(
            '[HP] Hero loses $_battleReturnDamage HP (Return damage)',
          );
        }
        if (_battleLifeSteal > 0) {
          buffer.writeln(
            '[HP] Hero loses $_battleLifeSteal HP (Lifesteal)',
          );
        }
        if (_battleLoseHp > 0) {
          buffer.writeln(
            '[HP] Hero loses $_battleLoseHp HP (Life loss from defense)',
          );
        }
        if (sunMarkedHeal > 0) {
          buffer.writeln(
            '[TOKEN:Sun-Marked] Hero heals 2 HP from Sun-Marked on ${enemy.label}.',
          );
          widget.adventure.log(
            '[TOKEN] Hero heals 2 HP from Sun-Marked on ${enemy.label}.',
          );
        }
        if (_battleSecondaryEnemyHeal > 0 &&
            _secondaryEnemy != null &&
            _secondaryEnemy!.health > 0) {
          final oldSecHealth = _secondaryEnemy!.health;
          _secondaryEnemy!.health = (_secondaryEnemy!.health +
                  _battleSecondaryEnemyHeal)
              .clamp(0, _secondaryEnemy!.maxHealth);
          buffer.writeln(
            '[HP] ${_secondaryEnemy!.label} HP: $oldSecHealth ➔ ${_secondaryEnemy!.health} (Heal +$_battleSecondaryEnemyHeal)',
          );
        }

        addTokensWithStackLimit(enemy.alterations, _battleMinionTokens);
        addTokensWithStackLimit(widget.adventure.alterations, _battleHeroTokens);

        for (final token in _battleMinionTokens) {
          buffer.writeln('[TOKEN:$token] applied to enemy');
        }
        for (final token in _battleHeroTokens) {
          buffer.writeln('[TOKEN:$token] applied to hero');
        }

        if (wasDefenderStunned) {
          enemy.alterations.removeWhere((t) => _isStunToken(t));
          buffer.writeln('[TOKEN:Stun] Enemy Stun removed after attack.');
        }

        if (_isGuivreNoire(enemy) && enemy.health > 0 && enemy.health < 5) {
          _battleEnemyFled = true;
          buffer.writeln('[FLEE] ${enemy.label} has less than 5 HP (${enemy.health} HP) and flees the battle!');
        }

        widget.adventure.log(buffer.toString().trim());

        if (_battleEnemyFled) {
          _lastBattleOutcomeMessage = _isGuivreNoire(enemy)
              ? '${enemy.label} has less than 5 HP and fled the battle!\n❤️ ${enemy.label} HP: ${enemy.health} (Combat ended without loot or victory)'
              : '${enemy.label} fled the battle!\n❤️ ${enemy.label} HP: $oldEnemyHealthBeforeBattle (no damage taken)';
        } else if (_battleAttackFailedCompletely) {
          _lastBattleOutcomeMessage =
              '${widget.adventure.hero.label} attack failed completely (dodged by ${enemy.label}).\n'
              '❤️ ${enemy.label} HP: $oldEnemyHealthBeforeBattle ➔ ${enemy.health}';
        } else if (effectiveAttack == 0) {
          _lastBattleOutcomeMessage =
               '${widget.adventure.hero.label} attack failed.';
        } else {
          _lastBattleOutcomeMessage =
              '${widget.adventure.hero.label} dealt $effectiveAttack damage. '
              '${_battleAttackUndefendable ? 'This attack is undefendable. ' : ''}${wasDefenderStunned ? '${enemy.label} was stunned and could not defend.\n' : '${enemy.label} prevented $effectiveDefense damage.\n'}'
              'Net damage: deals $netDamage damage.'
              '${_battleEnemyHeal > 0 ? ' ${enemy.label} heals $_battleEnemyHeal HP.' : ''}'
              '${_battleReturnDamage > 0 ? ' Return damage: $_battleReturnDamage.' : ''}'
              '${_battleLifeSteal > 0 ? ' Steals $_battleLifeSteal health.' : ''}'
              '${_battleLoseHp > 0 ? ' Hero loses $_battleLoseHp health.' : ''}'
              '${_battleHeroTokens.isNotEmpty ? ' Hero receives ${_formatTokensWithCounts(_battleHeroTokens)}.' : ''}'
              '${_battleMinionTokens.isNotEmpty ? ' ${enemy.label} receives ${_formatTokensWithCounts(_battleMinionTokens)}.' : ''}'
              '${_battleCpSteal > 0 ? ' ${enemy.label} steals $_battleCpSteal CP.' : ''}'
              '\n❤️ ${enemy.label} HP: $oldEnemyHealthBeforeBattle ➔ ${enemy.health}';
        }
        if (hydraRevived) {
          final heads = getHydraChaosCount(enemy);
          _lastBattleOutcomeMessage =
              '${_lastBattleOutcomeMessage ?? ''}\n🐉 ${enemy.label}: A head was severed! Revives with 8 HP ($heads head(s) remaining).';
        }
        _heroAttackCount++;
        _heroAttackTotal += _battleAttackValue;
        _lastHeroAttack = _battleAttackValue;
        if (enemy.health <= 0) {
          _grantViseerRewardIfNeeded(enemy);
        }
        if (widget.adventure.alterations.remove('Hoarding')) {
          widget.adventure.log('Hoarding expired after hero battle phase.');
          _lastBattleOutcomeMessage =
              '$_lastBattleOutcomeMessage Hoarding expires.';
        }
        if (widget.adventure.alterations.any(
          (t) =>
              _normalizeTokenKey(t) == 'hex' ||
              _normalizeTokenKey(t) == 'malefice',
        )) {
          widget.adventure.alterations.removeWhere(
            (t) =>
                _normalizeTokenKey(t) == 'hex' ||
                _normalizeTokenKey(t) == 'malefice',
          );
          widget.adventure.log(
            '[TOKEN] Hero Hex removed at end of offensive turn.',
          );
        }
        _heroHexedThisAttack = false;

        if (widget.adventure.alterations.any(_isEntangleAlteration)) {
          widget.adventure.alterations.removeWhere(_isEntangleAlteration);
          widget.adventure.log(
            '[TOKEN] Hero Entangle removed at end of offensive turn.',
          );
          widget.onChanged();
        }
        if (_enemyWebbedConsumedThisPhase &&
            enemy.alterations.any(_isWebbedToken)) {
          enemy.alterations.removeWhere(_isWebbedToken);
          widget.adventure.log(
            '[TOKEN] Webbed removed from ${enemy.label} at end of offensive turn.',
          );
        }
        if (_smokeBombUsed &&
            enemy.alterations.any(
              (t) =>
                  _normalizeTokenKey(t).contains('smoke') ||
                  _normalizeTokenKey(t).contains('fumig'),
            )) {
          enemy.alterations.removeWhere(
            (t) =>
                _normalizeTokenKey(t).contains('smoke') ||
                _normalizeTokenKey(t).contains('fumig'),
          );
          widget.adventure.log(
            '[TOKEN] Smoke Bomb expired at end of offensive turn.',
          );
          widget.onChanged();
        }
        _smokeBombSuccess = false;
        _smokeBombUsed = false;
        _windShearActive = false;
        _enemyWebbedConsumedThisPhase = false;
        _battleAttackUndefendableFromWebbed = false;
        _heroRealityWarpThisAttack = false;
        _heroSilenceThisAttack = false;
        for (final die in _dice) {
          die.isScarletWitch = false;
        }

        if (_heroShadowsCount > 0) {
          if (_shadowsGainedHeroTurnCount == null) {
            _shadowsGainedHeroTurnCount = _heroTurnCount;
          } else if (_shadowsGainedHeroTurnCount! < _heroTurnCount) {
            widget.adventure.alterations.removeWhere(_isShadowsToken);
            _shadowsGainedHeroTurnCount = null;
            widget.adventure.log(
              '[TOKEN] Hero Shadows expired at the end of the turn.',
            );
            buffer.writeln(
              '[TOKEN:Shadows] Hero Shadows expired at end of turn.',
            );
          }
        }

        if (widget.adventure.alterations.any(_isBarbedVineToken)) {
          widget.adventure.alterations.removeWhere(_isBarbedVineToken);
          widget.adventure.log(
            '[TOKEN] Hero Barbed Vine removed at end of offensive roll phase.',
          );
          buffer.writeln(
            '[TOKEN:Barbed Vine] Hero Barbed Vine removed at end of offensive roll phase.',
          );
        }

        if (widget.adventure.alterations.any(_isConstrictToken)) {
          widget.adventure.alterations.removeWhere(_isConstrictToken);
          widget.adventure.log(
            '[TOKEN] Hero Constrict removed at end of offensive roll phase.',
          );
          buffer.writeln(
            '[TOKEN:Constrict] Hero Constrict removed at end of offensive roll phase.',
          );
        }
        if (widget.adventure.alterations.any(_isDecrepifyToken)) {
          widget.adventure.alterations.removeWhere(_isDecrepifyToken);
          widget.adventure.log(
            '[TOKEN] Hero Decrep-ify removed at end of offensive roll phase.',
          );
          buffer.writeln(
            '[TOKEN:Decrep-ify] Hero Decrep-ify removed at end of offensive roll phase.',
          );
        }
        if (_battleAttackValue > 0 &&
            widget.adventure.alterations.any(_isShameToken)) {
          widget.adventure.alterations.removeWhere(_isShameToken);
          widget.adventure.log(
            '[TOKEN] Hero Shame activated (-1 damage) and removed.',
          );
          buffer.writeln(
            '[TOKEN:Shame] Hero Shame activated (-1 damage) and removed.',
          );
        }


        if (widget.adventure.alterations.any(_isDiceCubeToken)) {
          widget.adventure.alterations.removeWhere(_isDiceCubeToken);
          widget.adventure.log(
            '[TOKEN] Hero Dice cube removed at end of offensive roll phase.',
          );
          buffer.writeln(
            '[TOKEN:Dice cube] Hero Dice cube removed at end of offensive roll phase.',
          );
        }
        if (widget.adventure.alterations.any(_isEntangleToken)) {
          widget.adventure.alterations.removeWhere(_isEntangleToken);
          widget.adventure.log(
            '[TOKEN] Hero Entangle removed at end of offensive roll phase.',
          );
          buffer.writeln(
            '[TOKEN:Entangle] Hero Entangle removed at end of offensive roll phase.',
          );
        }

        final enemySurvived = enemy.health > 0;
        if (wasDefenderStunned && enemySurvived) {
          nextPhase = CombatPhase.hero;
        } else {
          _activeEnemyId = _firstEnemyTurnId();
          nextPhase = CombatPhase.minionUpkeep;
        }
      } else {
        final shouldSummonLevel3 = _discipleSummonLevel3;

        final buffer = StringBuffer();
        buffer.writeln('### Enemy Roll Phase (${enemy.label})');
        buffer.writeln('ATK: $effectiveAttack [ATK]');
        if (_minionSneakAttackActive) {
          buffer.writeln(
            '[TOKEN] Sneak Attack modifier: +$_minionSneakAttackBonus',
          );
        }
        if (wasDefenderStunned) {
          buffer.writeln('DEF blocked: 0 (Hero was stunned)');
        } else if (effectiveDefense > 0) {
          buffer.writeln('DEF blocked: $effectiveDefense [DEF]');
        }
        buffer.writeln(
          (_phase == CombatPhase.minionAttack && _shadowsActive)
              ? 'Damage taken by hero: 0 (Negated by Shadows)'
              : 'Damage taken by hero: $netDamage',
        );

        widget.adventure.setHeroHealth(
          widget.adventure.health - netDamage,
          source: 'Enemy damage',
        );
        if (_battleLifeSteal > 0) {
          if (!_shadowsActive) {
            widget.adventure.setHeroHealth(
              widget.adventure.health - _battleLifeSteal,
              source: 'Lifesteal',
            );
          }
          final oldEnemyHealth = enemy.health;
          enemy.health = (enemy.health + _battleLifeSteal).clamp(
            0,
            enemy.maxHealth,
          );
          buffer.writeln(
            '[HP] Enemy HP: $oldEnemyHealth ➔ ${enemy.health} (Lifesteal)',
          );
        }
        if (_battleLoseHp > 0) {
          widget.adventure.setHeroHealth(
            widget.adventure.health - _battleLoseHp,
            source: 'Life loss',
          );
          buffer.writeln(
            '[HP] Hero loses $_battleLoseHp HP (Life loss)',
          );
        }
        if (_battleEnemyHeal > 0) {
          final oldEnemyHealth = enemy.health;
          enemy.health = (enemy.health + _battleEnemyHeal).clamp(
            0,
            enemy.maxHealth,
          );
          buffer.writeln(
            '[HP] Enemy HP: $oldEnemyHealth ➔ ${enemy.health} (Heal)',
          );
        }
        if (_battleSecondaryEnemyHeal > 0 &&
            _secondaryEnemy != null &&
            _secondaryEnemy!.health > 0) {
          final oldSecHealth = _secondaryEnemy!.health;
          _secondaryEnemy!.health = (_secondaryEnemy!.health +
                  _battleSecondaryEnemyHeal)
              .clamp(0, _secondaryEnemy!.maxHealth);
          buffer.writeln(
            '[HP] ${_secondaryEnemy!.label} HP: $oldSecHealth ➔ ${_secondaryEnemy!.health} (Heal +$_battleSecondaryEnemyHeal)',
          );
        }
        if (_battleCpSteal > 0) {
          widget.adventure.setHeroPc(
            widget.adventure.combatPoints - _battleCpSteal,
            source: 'CP Steal',
          );
          final oldEnemyCp = enemy.combatPoints;
          enemy.combatPoints = (enemy.combatPoints + _battleCpSteal).clamp(
            0,
            99,
          );
          buffer.writeln(
            '[CP] Enemy CP: $oldEnemyCp âž” ${enemy.combatPoints} (CP Steal)',
          );
        }
        addTokensWithStackLimit(widget.adventure.alterations, _battleHeroTokens);
        addTokensWithStackLimit(enemy.alterations, _battleMinionTokens);

        for (final token in _battleMinionTokens) {
          buffer.writeln('[TOKEN:$token] applied to enemy');
        }
        for (final token in _battleHeroTokens) {
          buffer.writeln('[TOKEN:$token] applied to hero');
        }

        if (wasDefenderStunned) {
          widget.adventure.alterations.removeWhere((t) => _isStunToken(t));
          buffer.writeln('[TOKEN:Stun] Hero Stun removed after attack.');
        }

        if (enemy.profileKey == 'orange-orange-006' && enemy.health > 0) {
          final negTokens = widget.adventure.alterations.where((t) {
            final rule = TokenCatalogRepository.byLabel(t);
            return rule != null && rule.kind == StatusTokenKind.negative;
          }).length;
          if (negTokens > 0) {
            final oldHeroHp = widget.adventure.health;
            final newHeroHp = (oldHeroHp - negTokens).clamp(0, 99);
            widget.adventure.setHeroHealth(newHeroHp, source: 'Empereur Cobra Passive');
            buffer.writeln(
              '[PASSIVE] Empereur Cobra: deals $negTokens undefendable damage ($negTokens negative token${negTokens > 1 ? 's' : ''} on hero). Hero HP: $oldHeroHp ➔ $newHeroHp',
            );
          }
        }

        final shadowsWasActive = _shadowsActive;
        if (shadowsWasActive) {
          _heroShadowsUsed = true;
          buffer.writeln(
            '[TOKEN:Shadows] Hero Shadows consumed (remains until end of turn).',
          );
          _checkParasiteDefensiveTrigger(isHero: true, tokenUsed: 'Shadows');
        }

        if (enemy.alterations.any(_isBarbedVineToken)) {
          enemy.alterations.removeWhere(_isBarbedVineToken);
          buffer.writeln(
            '[TOKEN:Barbed Vine] Minion Barbed Vine removed after offensive roll phase.',
          );
        }

        if (enemy.alterations.any(_isConstrictToken)) {
          enemy.alterations.removeWhere(_isConstrictToken);
          buffer.writeln(
            '[TOKEN:Constrict] Minion Constrict removed after offensive roll phase.',
          );
        }
        if (enemy.alterations.any(_isDecrepifyToken)) {
          enemy.alterations.removeWhere(_isDecrepifyToken);
          buffer.writeln(
            '[TOKEN:Decrep-ify] Minion Decrep-ify removed after offensive roll phase.',
          );
        }
        if (enemy.alterations.any(_isDiceCubeToken)) {
          enemy.alterations.removeWhere(_isDiceCubeToken);
          buffer.writeln(
            '[TOKEN:Dice cube] Minion Dice cube removed after offensive roll phase.',
          );
        }
        if (enemy.alterations.any(_isEntangleToken)) {
          enemy.alterations.removeWhere(_isEntangleToken);
          buffer.writeln(
            '[TOKEN:Entangle] Minion Entangle removed after offensive roll phase.',
          );
        }
        if (_battleAttackValue > 0 && enemy.alterations.any(_isShameToken)) {
          enemy.alterations.removeWhere(_isShameToken);
          buffer.writeln(
            '[TOKEN:Shame] ${enemy.label} Shame activated (-1 damage) and removed.',
          );
          widget.adventure.log(
            '[TOKEN] ${enemy.label} Shame activated (-1 damage) and removed.',
          );
        }
        if (_battleAttackValue > 0 &&
            widget.adventure.alterations.any(
              (t) =>
                  _normalizeTokenKey(t).contains('sun-marked') ||
                  _normalizeTokenKey(t).contains('sun marked') ||
                  _normalizeTokenKey(t).contains('sunmarked'),
            )) {
          final oldEnemyHealthAfterDamage = enemy.health;
          enemy.health = (enemy.health + 2).clamp(0, enemy.maxHealth);
          buffer.writeln(
            '[TOKEN:Sun-Marked] ${enemy.label} heals 2 HP ($oldEnemyHealthAfterDamage âž” ${enemy.health}) from Sun-Marked on Hero.',
          );
          widget.adventure.log(
            '[TOKEN] ${enemy.label} heals 2 HP from Sun-Marked on Hero.',
          );
        }

        widget.adventure.log(buffer.toString().trim());

        _lastBattleOutcomeMessage = _battleEnemyFled
            ? '${enemy.label} fled the battle!'
            : '${enemy.label} dealt $effectiveAttack damage. '
            '${_battleAttackUndefendable ? 'This attack is undefendable. ' : ''}${wasDefenderStunned ? '${widget.adventure.hero.label} was stunned and could not defend.\n' : '${widget.adventure.hero.label} prevented $effectiveDefense damage.\n'}'
            '${shadowsWasActive ? 'Net damage: 0 damage (Absorbed by Shadows).' : 'Net damage: deals $netDamage damage.'}'
            '${_battleHeroTokens.isNotEmpty ? ' ${widget.adventure.hero.label} receives ${_formatTokensWithCounts(_battleHeroTokens)}.' : ''}'
            '${_battleMinionTokens.isNotEmpty ? ' ${enemy.label} receives ${_formatTokensWithCounts(_battleMinionTokens)}.' : ''}'
            '${_battleEnemyHeal > 0 ? ' ${enemy.label} heals $_battleEnemyHeal HP.' : ''}'
            '${_battleLifeSteal > 0 ? ' ${enemy.label} steals $_battleLifeSteal health.' : ''}'
            '${_battleLoseHp > 0 ? ' ${widget.adventure.hero.label} loses $_battleLoseHp health.' : ''}'
            '${_battleCpSteal > 0 ? ' ${enemy.label} steals $_battleCpSteal CP.' : ''}'
            '${shouldSummonLevel3 ? ' Disciple leaves: a random level 3 minion engages.' : ''}'
            '\n❤️ ${widget.adventure.hero.label} HP: $oldHeroHealthBeforeBattle ➔ ${widget.adventure.health}';
        if (enemy.profileKey == 'orange-orange-006' && enemy.health > 0) {
          final negTokens = widget.adventure.alterations.where((t) {
            final rule = TokenCatalogRepository.byLabel(t);
            return rule != null && rule.kind == StatusTokenKind.negative;
          }).length;
          if (negTokens > 0) {
            _lastBattleOutcomeMessage = '$_lastBattleOutcomeMessage\nEmpereur Cobra passive: $negTokens undefendable damage ($negTokens negative tokens).';
          }
        }
        if (enemy.health <= 0) {
          _grantViseerRewardIfNeeded(enemy);
        }
        final heroSurvived = widget.adventure.health > 0;
        if (shouldSummonLevel3) {
          _replaceCurrentEnemyWithRandomLevel3();
          nextPhase = CombatPhase.intro;
        } else if (wasDefenderStunned && heroSurvived) {
          nextPhase = CombatPhase.minionAttack;
        } else {
          final nextEnemy = _nextEnemyTurnIdAfter(enemy.id);
          if (nextEnemy != null) {
            _activeEnemyId = nextEnemy;
            nextPhase = CombatPhase.minionUpkeep;
          } else {
            _activeEnemyId = _nextLivingEnemyId();
            nextPhase = CombatPhase.heroUpkeep;
          }
        }
        if (enemy.alterations.any(
          (t) =>
              _normalizeTokenKey(t) == 'hex' ||
              _normalizeTokenKey(t) == 'malefice',
        )) {
          enemy.alterations.removeWhere(
            (t) =>
                _normalizeTokenKey(t) == 'hex' ||
                _normalizeTokenKey(t) == 'malefice',
          );
          widget.adventure.log(
            '[TOKEN] ${enemy.label} Hex removed at end of offensive turn.',
          );
        }
        _minionHexedThisAttack = false;
        _minionEntangledThisAttack = false;
        if (enemy.alterations.any(_isEntangleAlteration)) {
          enemy.alterations.removeWhere(_isEntangleAlteration);
          widget.adventure.log(
            '[TOKEN] ${enemy.label} Entangle removed at end of offensive turn.',
          );
          widget.onChanged();
        }
        if (_heroWebbedConsumedThisPhase &&
            widget.adventure.alterations.any(_isWebbedToken)) {
          widget.adventure.alterations.removeWhere(_isWebbedToken);
          widget.adventure.log(
            '[TOKEN] Webbed removed from Hero at end of offensive turn.',
          );
        }
        if (_smokeBombUsed &&
            widget.adventure.alterations.any(
              (t) =>
                  _normalizeTokenKey(t).contains('smoke') ||
                  _normalizeTokenKey(t).contains('fumig'),
            )) {
          widget.adventure.alterations.removeWhere(
            (t) =>
                _normalizeTokenKey(t).contains('smoke') ||
                _normalizeTokenKey(t).contains('fumig'),
          );
          widget.adventure.log(
            '[TOKEN] Smoke Bomb expired at end of offensive turn.',
          );
          widget.onChanged();
        }
        _smokeBombSuccess = false;
        _smokeBombUsed = false;
        _windShearActive = false;
        _heroWebbedConsumedThisPhase = false;
        _battleAttackUndefendableFromWebbed = false;
        _minionRealityWarpThisAttack = false;
        _minionSilenceThisAttack = false;

        if (_minionShadowsCount > 0) {
          enemy.alterations.removeWhere(_isShadowsToken);
          buffer.writeln(
            '[TOKEN:Shadows] Minion Shadows expired at end of turn.',
          );
        }
        _minionShadowsUsed = false;
        for (final die in _dice) {
          die.isHexed = false;
          die.isScarletWitch = false;
        }
      }
      _blindingLightResolved = false;
      _blindingLightRoll = null;
      _blindingLightReducedDamage = 0;
      _blindingLightBaseAttack = 0;
      _blindingLightZeroDamage = false;
      widget.onChanged();
    });

    final defenderSurvived = currentBattlePhase == CombatPhase.hero
        ? enemy.health > 0
        : widget.adventure.health > 0;

    if (wasDefenderStunned && defenderSurvived) {
      await _triggerStunPopin(
        targetName: currentBattlePhase == CombatPhase.hero
            ? enemy.label
            : widget.adventure.hero.label,
      );
    }

    if (currentBattlePhase == CombatPhase.hero) {
      _defenseGainedChaos = 0;
      if (!wasDefenderStunned || enemy.health <= 0) {
        await _checkAndTriggerRipostePopin(
          isHeroDefender: false,
          incomingDamage: riposteDamage,
        );
        await _triggerDelayedPoisonIfNeeded(forHero: true);
      }
    } else if (currentBattlePhase == CombatPhase.minionAttack) {
      _extraGainedChaos = 0;
      if (!wasDefenderStunned || widget.adventure.health <= 0) {
        await _checkAndTriggerRipostePopin(
          isHeroDefender: true,
          incomingDamage: riposteDamage,
        );
        await _triggerDelayedPoisonIfNeeded(forHero: false);
      }
      if (!_isResolutionMode && isHydraEnemy(enemy) && enemy.health > 0) {
        await _triggerHydraRegrowthPopin(enemy);
      }
      if (!_isResolutionMode && _battleDiscardCards > 0 && widget.adventure.health > 0) {
        final toDiscard = _battleDiscardCards;
        _battleDiscardCards = 0;
        await _triggerDiscardCardPopin(
          count: toDiscard,
          enemyName: enemy.label,
        );
      }
      if (!_isResolutionMode && _battleDiscardPositiveToken && widget.adventure.health > 0) {
        _battleDiscardPositiveToken = false;
        await _triggerDiscardPositiveTokenPopin(enemy.label);
      }
    }
    if (_isResolutionMode) {
      return;
    }
    _setPhase(nextPhase);
  }

  Future<void> _triggerDiscardCardPopin({
    required int count,
    String? enemyName,
  }) async {
    if (!mounted) return;
    await DiscardCardDialog.show(
      context,
      count: count,
      enemyName: enemyName,
    );
    widget.adventure.log(
      '🃏 [DISCARD] ${widget.adventure.hero.label} discarded $count card(s) ($enemyName).',
    );
  }

  Future<void> _triggerDiscardPositiveTokenPopin(String enemyName) async {
    if (!mounted) return;
    final positiveTokens = widget.adventure.alterations.where((t) {
      final r = TokenCatalogRepository.byLabel(t);
      return r != null && r.kind == StatusTokenKind.positive;
    }).toList();

    String? tokenToDiscard;
    if (positiveTokens.isNotEmpty) {
      tokenToDiscard = positiveTokens[Random().nextInt(positiveTokens.length)];
      widget.adventure.alterations.remove(tokenToDiscard);
      widget.adventure.log(
        '✨ [DISCARD TOKEN] ${widget.adventure.hero.label} discarded positive token: $tokenToDiscard ($enemyName).',
      );
    } else {
      widget.adventure.log(
        '✨ [DISCARD TOKEN] ${widget.adventure.hero.label} has no positive token to discard ($enemyName).',
      );
    }

    await DiscardPositiveTokenDialog.show(
      context,
      enemyName: enemyName,
      discardedToken: tokenToDiscard,
    );
    if (mounted) setState(() {});
  }

  Future<void> _triggerHydraRegrowthPopin(EnemyNode hydra) async {
    final headGrown = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => HydraRegrowthDialog(
        enemy: hydra,
        adventure: widget.adventure,
      ),
    );

    if (headGrown == true) {
      setState(() {
        hydra.alterations.add('Chaos');
        final totalHeads = getHydraChaosCount(hydra);
        widget.adventure.log(
          '🐉 [FIERCE HYDRA] Regrowth Passive: rolled 6! The Hydra regrows 1 head (+1 Chaos token, total: $totalHeads heads).',
        );
        widget.onChanged();
      });
    } else {
      widget.adventure.log(
        '🐉 [FIERCE HYDRA] Regrowth Passive: did not roll a 6, no head regrows this turn.',
      );
    }
  }

  bool _isStunToken(String label) {
    final k = _normalizeTokenKey(label);
    return k == 'stun' || k == 'etourdissement';
  }

  bool get _isDefenderStunned {
    if (_phase == CombatPhase.hero) {
      return enemy.alterations.any((t) => _isStunToken(t)) ||
          _battleMinionTokens.any((t) => _isStunToken(t));
    } else if (_phase == CombatPhase.minionAttack) {
      return widget.adventure.alterations.any((t) => _isStunToken(t)) ||
          _battleHeroTokens.any((t) => _isStunToken(t));
    }
    return false;
  }

  Future<void> _triggerStunPopin({required String targetName}) async {
    if (!mounted) return;
    final rule =
        TokenCatalogRepository.byLabel('Stun') ??
        TokenCatalogRepository.byLabel('Ã‰tourdissement') ??
        TokenCatalogRepository.rules.firstWhere(
          (r) => _isStunToken(r.label),
          orElse: () => const StatusTokenRule(
            label: 'Stun',
            frLabel: 'Ã‰tourdissement',
            kind: StatusTokenKind.negative,
            maxStack: 1,
            persistent: false,
            persistence: TokenPersistence.nonPersistent,
            removable: true,
            appSupported: true,
            imageAsset: 'assets/token/stun.png',
            description:
                'A player afflicted with this token may take no actions of any kind (i.e. no cards may be played, no defense may be made, no status tokens or passive abilities may be used, etc). After the attack concludes, the player who inflicted Stun removes the token and then immediately targets the same opponent with an additional Offensive Roll Phase.',
            aliases: ['Stun', 'Ã‰tourdissement'],
            appDetails:
                "Bloque toutes les actions du joueur et accorde une phase de roll supplÃ©mentaire Ã  l'attaquant.",
            appAnimation: true,
            minionAllowed: true,
            editorVisible: true,
          ),
        );

    await TokenAnimationDialog.show(
      context,
      rule: rule,
      targetName: targetName,
      initialCount: 1,
    );
  }

  bool _isDelayedPoisonToken(String label) {
    final k = _normalizeTokenKey(label);
    return k == 'delayedpoison' ||
        k == 'poisonlatent' ||
        k == 'poisonretarde' ||
        k == 'poisondiffere';
  }

  Future<void> _triggerDelayedPoisonIfNeeded({required bool forHero}) async {
    final tokens = forHero ? widget.adventure.alterations : enemy.alterations;
    final delayedCount = tokens.where((t) => _isDelayedPoisonToken(t)).length;
    if (delayedCount <= 0 || !mounted) return;

    final rule =
        TokenCatalogRepository.byLabel('Delayed Poison') ??
        TokenCatalogRepository.byLabel('Poison latent') ??
        TokenCatalogRepository.rules.firstWhere(
          (r) => _isDelayedPoisonToken(r.label),
          orElse: () => const StatusTokenRule(
            label: 'Delayed Poison',
            frLabel: 'Poison latent',
            kind: StatusTokenKind.negative,
            maxStack: 2,
            persistent: false,
            persistence: TokenPersistence.nonPersistent,
            removable: true,
            appSupported: true,
            imageAsset: 'assets/token/Delayed-Poison.png',
            description:
                'A player inflicted with this token removes it at the conclusion of their turn and receives 3 dmg per token.',
            aliases: [
              'Delayed Poison',
              'Poison latent',
              'Poison retardÃ©',
              'Poison diffÃ©rÃ©',
            ],
            appDetails:
                'GÃ©rÃ© automatiquement en fin de tour (-3 PV par cumul + retrait des cumuls).',
            appAnimation: true,
            minionAllowed: true,
            editorVisible: true,
          ),
        );

    final targetName = forHero ? widget.adventure.hero.label : enemy.label;
    final currentHp = forHero ? widget.adventure.health : enemy.health;
    final currentCp = forHero
        ? widget.adventure.combatPoints
        : enemy.combatPoints;

    final result = await TokenAnimationDialog.show(
      context,
      rule: rule,
      targetName: targetName,
      initialCount: delayedCount,
      currentHp: currentHp,
      currentCp: currentCp,
    );

    if (!mounted) return;
    final finalCount = result?.count ?? delayedCount;
    final damage = finalCount * 3;

    setState(() {
      tokens.removeWhere((t) => _isDelayedPoisonToken(t));
      if (forHero) {
        widget.adventure.setHeroHealth(
          widget.adventure.health - damage,
          source: 'Delayed Poison',
        );
        widget.adventure.log(
          '[TOKEN] ${widget.adventure.hero.label} took $damage dmg from Delayed Poison, token(s) removed.',
        );
        if (enemy.profileKey == 'ourokhor' && damage > 0) {
          _advanceOurokhorPoisonGauge(damage, reason: 'Delayed Poison ($damage dmg)');
        }
      } else {
        enemy.health = (enemy.health - damage).clamp(0, 99);
        widget.adventure.log(
          '[TOKEN] ${enemy.label} took $damage dmg from Delayed Poison, token(s) removed.',
        );
      }
      widget.onChanged();
    });
  }

  bool _isRiposteToken(String label) {
    final k = _normalizeTokenKey(label);
    return k == 'riposte' || k == 'backstrike' || k == 'back strike';
  }

  Future<void> _checkAndTriggerRipostePopin({
    required bool isHeroDefender,
    required int incomingDamage,
  }) async {
    if (incomingDamage <= 0) return;
    final tokens = isHeroDefender
        ? widget.adventure.alterations
        : enemy.alterations;
    final hasRiposte = tokens.any(_isRiposteToken);
    if (!hasRiposte || !mounted) return;

    final rule =
        TokenCatalogRepository.byLabel('Back Strike') ??
        TokenCatalogRepository.byLabel('Riposte');
    if (rule == null) return;

    final targetName = isHeroDefender
        ? widget.adventure.hero.label
        : enemy.label;
    final currentHp = isHeroDefender ? widget.adventure.health : enemy.health;
    final currentCp = isHeroDefender
        ? widget.adventure.combatPoints
        : enemy.combatPoints;

    final result = await TokenAnimationDialog.show(
      context,
      rule: rule,
      targetName: targetName,
      initialCount: 1,
      currentHp: currentHp,
      currentCp: currentCp,
    );

    if (!mounted || result == null) return;

    // The user clicked Use and rolled the die.
    if (result.dieRoll != null) {
      final roll = result.dieRoll!;
      final damageToAttacker = (roll / 2.0).ceil();
      setState(() {
        final idx = tokens.indexWhere(_isRiposteToken);
        if (idx >= 0) tokens.removeAt(idx);

        if (isHeroDefender) {
          // Hero defended, so deal damage to enemy (attacker)
          enemy.health = (enemy.health - damageToAttacker).clamp(0, 99);
          widget.adventure.log(
            '[TOKEN] Hero used Riposte! Rolled $roll, dealt $damageToAttacker dmg to ${enemy.label}.',
          );
        } else {
          // Minion defended, so deal damage to hero (attacker)
          widget.adventure.setHeroHealth(
            widget.adventure.health - damageToAttacker,
            source: 'Riposte',
          );
          widget.adventure.log(
            '[TOKEN] ${enemy.label} used Riposte! Rolled $roll, dealt $damageToAttacker dmg to Hero.',
          );
        }
        widget.onChanged();
      });
    }
  }

  void _replaceCurrentEnemyWithRandomLevel3() {
    final profiles = _profilesForRank(EnemyRank.violet, validatedOnly: true);
    if (profiles.isEmpty) {
      widget.adventure.log(
        'Disciple red effect failed: no level 3 profiles available.',
      );
      return;
    }
    final previous = enemy;
    final profile = profiles[_random.nextInt(profiles.length)];
    final replacement = EnemyNode(
      id: previous.id,
      label: profile.name,
      rank: EnemyRank.violet,
      maxHealth: profile.maxHealth,
      cp: profile.cp,
      attacks: profile.attacks,
      defense: profile.defense,
      defenseDice: profile.defenseDice,
      attackDice: profile.attackDice,
      attackPlan: profile.attackPlan,
      cardAsset: profile.cardAsset,
      profileKey: profile.key,
      initialTokens: profile.initialTokens,
      rewardChests: profile.rewardChests,
      rewardRank: profile.rewardRank ?? profile.rank,
      rewardRanks: profile.rewardRanks,
      passives: profile.passives,
      defenseDisplayRows: profile.defenseDisplayRows,
      passiveDisplayRows: profile.passiveDisplayRows,
      defenseEffects: profile.defenseEffects,
      branch: previous.branch,
      step: previous.step,
    )..current = true;
    final index = widget.adventure.enemies.indexWhere(
      (node) => node.id == previous.id,
    );
    if (index >= 0) {
      widget.adventure.enemies[index] = replacement;
    }
    widget.adventure.log(
      'Disciple red effect: ${previous.label} leaves, ${profile.name} engages.',
    );
    _resetBattleResolution();
    _resetDice();
  }

  Future<Set<String>> _triggerTokenAnimationDialogs(
    List<String> tokens, {
    required String targetName,
    required int currentHp,
    required int currentCp,
    bool isRollPhase = false,
    bool isDefenderRollTokens = false,
    Set<String>? maskedTokens,
  }) async {
    final resolvedTokenKeys = <String>{};
    if (tokens.isEmpty || !mounted) return resolvedTokenKeys;

    final rulesToShow = <StatusTokenRule>[];
    final processedLabels = <String>{};
    for (final tokenLabel in List<String>.from(tokens)) {
      final rule = TokenCatalogRepository.byLabel(tokenLabel);
      if (rule == null || !rule.appAnimation) {
        continue;
      }
      final tokenKey = _normalizeTokenKey(rule.label);
      if (tokenKey == 'parasite') {
        final hasPositive = tokens.any((t) {
          final r = TokenCatalogRepository.byLabel(t);
          return r != null && r.kind == StatusTokenKind.positive;
        });
        if (!hasPositive) continue;
      }
      final l = rule.label.toLowerCase();
      final isCoal = l == 'coal' || l == 'charbon';
      final isUnitary =
          !isRollPhase &&
          !isCoal &&
          !l.contains('cosmic flare') &&
          !l.contains('lueur cosmique');
      if (!isUnitary && processedLabels.contains(rule.label)) {
        continue;
      }
      if (maskedTokens != null && maskedTokens.contains(tokenKey)) {
        if (isCoal && tokens.where(_isCoalToken).length >= 4) {
          // Force show Coal popin when there are 4+ tokens
        } else {
          continue;
        }
      }
      if (l == 'blind' ||
          l == 'Ã©blouissement' ||
          l == 'evasive' ||
          l == 'evitement' ||
          l == 'agility' ||
          l == 'agilitÃ©' ||
          l == 'agilite' ||
          l == 'prey' ||
          l == 'proie' ||
          l == 'riposte' ||
          l == 'back strike' ||
          l == 'backstrike' ||
          tokenLabel.toLowerCase() == 'Ã©blouissement' ||
          tokenLabel.toLowerCase() == 'evitement' ||
          tokenLabel.toLowerCase() == 'agility' ||
          tokenLabel.toLowerCase() == 'agilitÃ©' ||
          tokenLabel.toLowerCase() == 'agilite' ||
          tokenLabel.toLowerCase() == 'prey' ||
          tokenLabel.toLowerCase() == 'proie' ||
          tokenLabel.toLowerCase() == 'riposte' ||
          l == 'flight' ||
          l == 'vol' ||
          l == 'honor' ||
          l == 'honneur' ||
          l.contains('guard break') ||
          l.contains('brisegarde') ||
          l.contains('brise garde')) {
        continue;
      }
      if (l.contains('delayed poison') ||
          l.contains('poison latent') ||
          l.contains('poison retardÃ©') ||
          l.contains('poison diffÃ©rÃ©')) {
        continue;
      }
      if (l.contains('blinding light') ||
          l.contains('lumiÃ¨re aveuglante') ||
          l.contains('lumiere aveuglante')) {
        continue;
      }
      final isBlindToken = l == 'blind' ||
          l == 'éblouissement' ||
          l == 'eblouissement' ||
          (l.contains('blind') && !l.contains('blinding light')) ||
          l.contains('éblouissement') ||
          l.contains('eblouissement');
      if (isBlindToken) {
        continue;
      }
      if (l == 'parlay' || l == 'pourparlers') {
        continue;
      }
      if (l == 'wellspring' || l == 'source') {
        continue;
      }
      if (l.contains('ninjitsu') || l.contains('ninjutsu')) {
        continue;
      }
      if (isCoal) {
        if (targetName != widget.adventure.hero.label && _isNaraxus) {
          continue;
        }
        if (targetName == widget.adventure.hero.label && currentCp >= 15) {
          continue;
        }
      }
      final isKnockdown = l.contains('knockdown') || l.contains('terre');
      if (isKnockdown &&
          targetName != widget.adventure.hero.label &&
          _isNaraxus) {
        continue;
      }
      final isFirstStrike =
          l.contains('first strike') ||
          l.contains('premiÃ¨re frappe') ||
          l.contains('premiere frappe') ||
          l.contains('1st frappe') ||
          l.contains('1er frappe');
      if (isFirstStrike && targetName == widget.adventure.hero.label) {
        continue;
      }
      final isEntangle = l.contains('entangle') || l.contains('enchevetrement');
      final isHex = l.contains('hex') || l.contains('malefice');
      final isTargeted = l.contains('targeted') || l.contains('prispourcible');
      final isFocusFire =
          l.contains('focus fire') ||
          l.contains('tir ciblÃ©') ||
          l.contains('tir cible');
      final isBarbedVine = l.contains('barbed vine') || l.contains('ronces');
      final isConstrict = l.contains('constrict') || l.contains('compression');
      final isDecrepify =
          l.contains('decrepify') ||
          l.contains('decrepitude') ||
          l.contains('decrep-ify');
      final isDiceCube = l.contains('dice cube') || l.contains('cube');
      final isInfluence = l == 'influence';
      final isRealityWarp = _isRealityWarpToken(l);
      final isShame = _isShameToken(l);
      final isAccuracy =
          l.contains('accuracy') ||
          l.contains('prÃ©cision') ||
          l.contains('precision');
      final isWither =
          l.contains('wither') ||
          l.contains('flÃ©trissement') ||
          l.contains('fletrissement');
      final isSunMarked =
          l.contains('sun-marked') ||
          l.contains('sun marked') ||
          l.contains('sunmarked');
      final isWebbed =
          l.contains('webbed') ||
          l.contains('entoilÃ©') ||
          l.contains('entoile');
      final isSilence = l.contains('silence');

      final isDefenderRollToken =
          isTargeted || isFocusFire || isSunMarked || isWebbed;
      final isAttackerRollToken =
          isKnockdown ||
          isEntangle ||
          isHex ||
          isBarbedVine ||
          isConstrict ||
          isDecrepify ||
          isDiceCube ||
          isInfluence ||
          isRealityWarp ||
          isShame ||
          isAccuracy ||
          isSilence ||
          isWither;

      // Bleed (Hémorragie) must strictly ONLY trigger in upkeep phase, never in roll phase
      if (isRollPhase && (_isBleedToken(rule.label) || _isBleedToken(tokenLabel))) {
        continue;
      }

      if (!isRollPhase) {
        if (isDefenderRollToken || isAttackerRollToken) {
          continue;
        }
      } else {
        if (isDefenderRollTokens) {
          if (!isDefenderRollToken) continue;
        } else {
          if (!isAttackerRollToken) continue;
        }
      }
      processedLabels.add(rule.label);
      rulesToShow.add(rule);
    }

    if (rulesToShow.isEmpty || !mounted) return resolvedTokenKeys;

    List<StatusTokenRule> executionOrder = rulesToShow;
    final hasMultipleDistinctTokens =
        rulesToShow.map((r) => _normalizeTokenKey(r.label)).toSet().length > 1;
    if (rulesToShow.length > 1 && hasMultipleDistinctTokens) {
      final ordered = await TokenOrderingDialog.show(
        context,
        rules: rulesToShow,
        targetName: targetName,
        isRollPhase: isRollPhase,
      );
      if (!mounted) return resolvedTokenKeys;
      if (ordered != null && ordered.isNotEmpty) {
        executionOrder = ordered;
      }
    }

    var runningHp = currentHp;
    var runningCp = currentCp;
    var unresolvedBleeds = tokens.where((t) => _isBleedToken(t)).length;
    var unresolvedTimeBomb1 = tokens.where((t) => _isTimeBomb1(t)).length;
    var unresolvedTimeBomb2 = tokens.where((t) => _isTimeBomb2(t)).length;
    var unresolvedNanites = tokens
        .where(
          (t) =>
              _normalizeTokenKey(t) == 'nanites' ||
              _normalizeTokenKey(t) == 'nanite',
        )
        .length;

    final isUnitary = !isRollPhase;

    for (final rule in executionOrder) {
      final tokenKey = _normalizeTokenKey(rule.label);
      final isBleed = _isBleedToken(rule.label);
      final isTb1 = _isTimeBomb1(rule.label);
      final isTb2 = _isTimeBomb2(rule.label);
      final isCoal = _isCoalToken(rule.label);
      final isInfluence = tokenKey == 'influence';
      final isNanite = tokenKey == 'nanites' || tokenKey == 'nanite';
      final isWound = tokenKey == 'wound';
      final isKnockdown =
          tokenKey == 'knockdown' ||
          tokenKey == 'aterre' ||
          tokenKey == 'Ã terre';
      final isCosmicFlare =
          tokenKey == 'cosmicflare' || tokenKey == 'lueurcosmique';

      if (isBleed && unresolvedBleeds <= 0) {
        continue;
      }
      if (isTb1 && unresolvedTimeBomb1 <= 0) {
        continue;
      }
      if (isTb2 && unresolvedTimeBomb2 <= 0) {
        continue;
      }
      if (isNanite && unresolvedNanites <= 0) {
        continue;
      }
      if (tokenKey == 'parasite' && !isRollPhase) {
        final hasPositive = tokens.any((t) {
          final r = TokenCatalogRepository.byLabel(t);
          return r != null && r.kind == StatusTokenKind.positive;
        });
        if (!hasPositive) {
          continue;
        }
      }

      final initialCount = isCoal
          ? tokens.where(_isCoalToken).length
          : (isInfluence
                ? tokens
                      .where((t) => _normalizeTokenKey(t) == 'influence')
                      .length
                : ((isUnitary && !isCosmicFlare)
                      ? 1
                      : (isBleed
                            ? unresolvedBleeds
                            : isTb1
                            ? unresolvedTimeBomb1
                            : isTb2
                            ? unresolvedTimeBomb2
                            : isNanite
                            ? unresolvedNanites
                            : tokens.where((t) {
                                final r = TokenCatalogRepository.byLabel(t);
                                return r?.label == rule.label ||
                                    t.toLowerCase() == rule.label.toLowerCase();
                              }).length)));

      String? customMessage;
      Widget? customMessageWidget;
      if (tokenKey == 'parasite' && !isRollPhase) {
        final positiveTokens = tokens.where((t) {
          final r = TokenCatalogRepository.byLabel(t);
          return r != null && r.kind == StatusTokenKind.positive;
        }).toList();
        if (positiveTokens.isNotEmpty) {
          customMessage =
              "Parasite triggered by positive token(s):\n(1 undefendable damage)";
          customMessageWidget = Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: positiveTokens.map((t) {
              final r = TokenCatalogRepository.byLabel(t);
              final img = r?.imageAsset;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (img != null) Image.asset(img, width: 32, height: 32),
                  Text(
                    t,
                    style: const TextStyle(color: Colors.white, fontSize: 10),
                  ),
                ],
              );
            }).toList(),
          );
        }
      }

      int? displayHp = runningHp;
      if (isCosmicFlare && !isRollPhase) {
        displayHp = targetName == widget.adventure.hero.label
            ? enemy.health
            : widget.adventure.health;
      }

      final result = await TokenAnimationDialog.show(
        context,
        rule: rule,
        initialCount: initialCount,
        targetName: targetName,
        isMinion: targetName != widget.adventure.hero.label,
        currentHp: displayHp,
        currentCp: runningCp,
        customMessage: customMessage,
        customMessageWidget: customMessageWidget,
      );
      if (!mounted) return resolvedTokenKeys;

      if (result != null && result.dontShowAgain && maskedTokens != null) {
        maskedTokens.add(tokenKey);
      }

      int deltaHp = 0;
      int deltaCp = 0;
      final l = rule.label.toLowerCase();
      if (l.contains('delayed poison') ||
          l.contains('poison latent') ||
          l.contains('poison retardÃ©') ||
          l.contains('poison diffÃ©rÃ©')) {
        deltaHp = -initialCount * 3;
      } else if (l.contains('poison')) {
        deltaHp = -initialCount;
      } else if (l.contains('brÃ»lure') ||
          l.contains('brulure') ||
          l.contains('burn')) {
        deltaHp = initialCount > 0 ? -2 : 0;
      } else if (l.contains('powder keg') || l.contains('baril de poudre')) {
        final r = result?.dieRoll;
        if (r != null && r <= 2) {
          deltaHp = -3;
        }
      } else if (l == 'regenerate 2' || l == 'rÃ©gÃ©nÃ©ration 2') {
        deltaHp = initialCount * 2;
      } else if (l == 'regenerate' || l == 'rÃ©gÃ©nÃ©ration') {
        deltaHp = initialCount * 1;
      } else if (isBleed) {
        final rolls =
            result?.allDiceRolls ??
            (result?.dieRoll != null ? [result!.dieRoll!] : <int>[]);
        deltaHp = -rolls.where((r) => r <= 4).length;
      } else if (tokenKey == 'parasite' && !isRollPhase) {
        deltaHp = -1;
      } else if (isWound) {
        deltaHp = -initialCount;
      } else if (isTb2) {
        final rolls =
            result?.allDiceRolls ??
            (result?.dieRoll != null ? [result!.dieRoll!] : <int>[]);
        deltaHp = -rolls.where((r) => r <= 5).length * 4;
      } else if (l.contains('cosmic flare') || l.contains('lueur cosmique')) {
        setState(() {
          if (targetName == widget.adventure.hero.label) {
            enemy.health = max(
              0,
              enemy.health - (result?.spentCount ?? initialCount),
            );
            widget.adventure.log(
              '[TOKEN] Cosmic Flare: $targetName deals ${result?.spentCount ?? initialCount} damage to ${enemy.label}.',
            );
          } else {
            widget.adventure.setHeroHealth(
              widget.adventure.health - (result?.spentCount ?? initialCount),
            );
            widget.adventure.log(
              '[TOKEN] Cosmic Flare: $targetName deals ${result?.spentCount ?? initialCount} damage to ${widget.adventure.hero.label}.',
            );
          }
          widget.onChanged();
        });
      } else if (l.contains('charged gem') ||
          l.contains('gemme chargÃ©e') ||
          l.contains('gemme chargee')) {
        final r = result?.dieRoll;
        if (r != null) {
          setState(() {
            if (r <= 2) {
              deltaCp = 1;
              if (targetName == widget.adventure.hero.label) {
                widget.adventure.setHeroPc(
                  min(15, widget.adventure.combatPoints + 1),
                );
              } else {
                final targetEnemy = widget.adventure.enemies.firstWhere(
                  (e) => e.label == targetName,
                  orElse: () => enemy,
                );
                targetEnemy.combatPoints = min(
                  15,
                  targetEnemy.combatPoints + 1,
                );
              }
              widget.adventure.log(
                '[TOKEN] $targetName gained 1 CP from Charged Gem.',
              );
            } else if (r <= 4) {
              if (targetName == widget.adventure.hero.label) {
                enemy.health = max(0, enemy.health - 2);
                widget.adventure.log(
                  '[TOKEN] Charged Gem: $targetName deals 2 undefendable damage to ${enemy.label}.',
                );
              } else {
                widget.adventure.setHeroHealth(widget.adventure.health - 2);
                widget.adventure.log(
                  '[TOKEN] Charged Gem: $targetName deals 2 undefendable damage to ${widget.adventure.hero.label}.',
                );
              }
            } else {
              deltaCp = 1;
              if (targetName == widget.adventure.hero.label) {
                widget.adventure.setHeroPc(
                  min(15, widget.adventure.combatPoints + 1),
                );
                enemy.health = max(0, enemy.health - 2);
                widget.adventure.log(
                  '[TOKEN] Charged Gem: $targetName gained 1 CP and deals 2 undefendable damage to ${enemy.label}.',
                );
              } else {
                final targetEnemy = widget.adventure.enemies.firstWhere(
                  (e) => e.label == targetName,
                  orElse: () => enemy,
                );
                targetEnemy.combatPoints = min(
                  15,
                  targetEnemy.combatPoints + 1,
                );
                widget.adventure.setHeroHealth(widget.adventure.health - 2);
                widget.adventure.log(
                  '[TOKEN] Charged Gem: $targetName gained 1 CP and deals 2 undefendable damage to ${widget.adventure.hero.label}.',
                );
              }
            }
            widget.onChanged();
          });
        }
      } else if (l.contains('bag of tricks') ||
          l.contains('sac Ã  malice') ||
          l.contains('sac a malice')) {
        final r = result?.dieRoll;
        String finalTarget = targetName;
        if (result?.customAction == 'receive_2_undefendable') {
          final chosen = await showDialog<String>(
            context: context,
            barrierDismissible: false,
            builder: (context) {
              return AlertDialog(
                backgroundColor: const Color(0xff1f1a2e),
                title: const Text(
                  'Choose Target',
                  style: TextStyle(color: Colors.white),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xff8f43ff),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 40),
                      ),
                      onPressed: () => Navigator.of(
                        context,
                      ).pop(widget.adventure.hero.label),
                      child: Text(widget.adventure.hero.label),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade700,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 40),
                        ),
                        onPressed: () => Navigator.of(context).pop(enemy.label),
                        child: Text(enemy.label),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
          if (chosen != null) {
            finalTarget = chosen;
          }
        }
        if (r != null || result?.customAction != null) {
          setState(() {
            if (r == 1) {
              deltaCp = -1;
              if (targetName == widget.adventure.hero.label) {
                widget.adventure.setHeroPc(
                  max(0, widget.adventure.combatPoints - 1),
                );
              } else {
                final targetEnemy = widget.adventure.enemies.firstWhere(
                  (e) => e.label == targetName,
                  orElse: () => enemy,
                );
                targetEnemy.combatPoints = max(0, targetEnemy.combatPoints - 1);
              }
              widget.adventure.log(
                '[TOKEN] $targetName lost 1 CP from Bag of Tricks.',
              );
            } else if (r == 6) {
              deltaCp = 2;
              if (targetName == widget.adventure.hero.label) {
                widget.adventure.setHeroPc(
                  min(15, widget.adventure.combatPoints + 2),
                );
              } else {
                final targetEnemy = widget.adventure.enemies.firstWhere(
                  (e) => e.label == targetName,
                  orElse: () => enemy,
                );
                targetEnemy.combatPoints = min(
                  15,
                  targetEnemy.combatPoints + 2,
                );
              }
              widget.adventure.log(
                '[TOKEN] $targetName gained 2 CP from Bag of Tricks.',
              );
            } else {
              if (result?.customAction == 'heal_2') {
                deltaHp = 2;
                if (targetName == widget.adventure.hero.label) {
                  widget.adventure.setHeroHealth(widget.adventure.health + 2);
                } else {
                  final targetEnemy = widget.adventure.enemies.firstWhere(
                    (e) => e.label == targetName,
                    orElse: () => enemy,
                  );
                  targetEnemy.health = min(
                    targetEnemy.maxHealth,
                    targetEnemy.health + 2,
                  );
                }
                widget.adventure.log(
                  '[TOKEN] Loki chose to heal $targetName for 2 HP (Bag of Tricks).',
                );
              } else if (result?.customAction == 'gain_1_cp') {
                deltaCp = 1;
                if (targetName == widget.adventure.hero.label) {
                  widget.adventure.setHeroPc(
                    min(15, widget.adventure.combatPoints + 1),
                  );
                } else {
                  final targetEnemy = widget.adventure.enemies.firstWhere(
                    (e) => e.label == targetName,
                    orElse: () => enemy,
                  );
                  targetEnemy.combatPoints = min(
                    15,
                    targetEnemy.combatPoints + 1,
                  );
                }
                widget.adventure.log(
                  '[TOKEN] Loki chose to give $targetName 1 CP (Bag of Tricks).',
                );
              } else if (result?.customAction == 'receive_2_undefendable') {
                deltaHp = -2;
                if (finalTarget == widget.adventure.hero.label) {
                  widget.adventure.setHeroHealth(widget.adventure.health - 2);
                } else {
                  final targetEnemy = widget.adventure.enemies.firstWhere(
                    (e) => e.label == finalTarget,
                    orElse: () => enemy,
                  );
                  targetEnemy.health = max(0, targetEnemy.health - 2);
                }
                widget.adventure.log(
                  '[TOKEN] Loki chose to deal 2 undefendable damage to $finalTarget (Bag of Tricks).',
                );
              }
            }
            widget.onChanged();
          });
        }
      } else if (l.contains('disruption') || l.contains('perturbation')) {
        resolvedTokenKeys.add('disruption');
        if (result?.customAction == 'lose_cp') {
          deltaCp = -1;
          setState(() {
            if (targetName == widget.adventure.hero.label) {
              widget.adventure.setHeroPc(
                max(0, widget.adventure.combatPoints - 1),
              );
            } else {
              final EnemyNode targetEnemy = widget.adventure.enemies.firstWhere(
                (e) => e.label == targetName,
                orElse: () => enemy,
              );
              targetEnemy.combatPoints = max(0, targetEnemy.combatPoints - 1);
            }
            widget.adventure.log(
              '[TOKEN] $targetName lost 1 CP from Disruption.',
            );
            widget.onChanged();
          });
        } else if (result?.customAction == 'damage') {
          deltaHp = -2;
          setState(() {
            if (targetName == widget.adventure.hero.label) {
              widget.adventure.setHeroHealth(
                widget.adventure.health - 2,
                source: 'Disruption',
              );
            } else {
              final EnemyNode targetEnemy = widget.adventure.enemies.firstWhere(
                (e) => e.label == targetName,
                orElse: () => enemy,
              );
              targetEnemy.health = (targetEnemy.health - 2).clamp(0, 999);
            }
            widget.adventure.log(
              '[TOKEN] $targetName took 2 dmg from Disruption.',
            );
            widget.onChanged();
          });
        }
      } else if (l.contains('disarm') ||
          l.contains('dÃ©sarmement') ||
          l.contains('desarmement')) {
        if (result?.customAction == 'discard') {
          widget.adventure.log(
            '[TOKEN] $targetName discarded a card (Disarm).',
          );
        } else if (result?.customAction == 'skip_income') {
          setState(() {
            if (targetName == widget.adventure.hero.label) {
              _heroDisarmSkippedIncome = true;
            } else {
              _minionDisarmSkippedIncome = true;
            }
          });
          widget.adventure.log(
            '[TOKEN] $targetName skips Income Phase (Disarm).',
          );
        }
      }

      if (isKnockdown) {
        if (result?.customAction == 'spend_2_cp') {
          deltaCp = -2;
          setState(() {
            if (targetName == widget.adventure.hero.label) {
              widget.adventure.setHeroPc(
                max(0, widget.adventure.combatPoints - 2),
              );
            } else {
              final targetEnemy = widget.adventure.enemies.firstWhere(
                (e) => e.label == targetName,
                orElse: () => enemy,
              );
              targetEnemy.combatPoints = max(0, targetEnemy.combatPoints - 2);
            }
          });
          widget.adventure.log(
            '[TOKEN] $targetName spent 2 CP to remove Knockdown.',
          );
        } else if (result?.customAction == 'skip_roll') {
          setState(() {
            if (targetName == widget.adventure.hero.label) {
              _heroKnockdownSkippedRoll = true;
            } else {
              _minionKnockdownSkippedRoll = true;
            }
          });
          widget.adventure.log(
            '[TOKEN] $targetName skips Offensive Roll Phase (Knockdown).',
          );
        }
        setState(() {
          tokens.removeWhere(
            (t) =>
                _normalizeTokenKey(t) == 'knockdown' ||
                _normalizeTokenKey(t) == 'terre' ||
                _normalizeTokenKey(t) == 'aterre' ||
                _normalizeTokenKey(t) == 'Ã terre',
          );
          widget.onChanged();
        });
        if (result?.customAction == 'skip_roll') {
          break; // Stop processing further roll-phase tokens!
        }
      }

      runningHp = (runningHp + deltaHp).clamp(0, 99);
      runningCp = (runningCp + deltaCp).clamp(0, 99);

      if (isCoal && initialCount >= 4 && mounted) {
        resolvedTokenKeys.add('coal');
        setState(() {
          var removed = 0;
          for (final t in List<String>.from(tokens)) {
            if (removed >= 4) break;
            if (_isCoalToken(t)) {
              tokens.remove(t);
              removed++;
            }
          }
          if (targetName == widget.adventure.hero.label) {
            _heroCoalTriggered = true;
          } else {
            _minionCoalTriggered = true;
          }
          widget.adventure.log(
            '[TOKEN] $targetName: 4 Coal tokens removed, upkeep CP gain reduced by 1.',
          );
          widget.onChanged();
        });
      }

      if (result != null && result.dieRoll != null && mounted) {
        final roll = result.dieRoll!;
        final isTimeBomb1 = _isTimeBomb1(rule.label);
        final isTimeBomb2 = _isTimeBomb2(rule.label);

        if (isTimeBomb1) {
          resolvedTokenKeys.add('timebomb1');
          final rolls = result.allDiceRolls ?? [roll];
          unresolvedTimeBomb1 -= rolls.length;
          setState(() {
            for (final r in rolls) {
              final removeIdx = tokens.indexWhere((t) => _isTimeBomb1(t));
              if (removeIdx >= 0) {
                tokens.removeAt(removeIdx);
              }
              if (r <= 5) {
                tokens.add('Time bomb 2');
                widget.adventure.log(
                  '[TOKEN] $targetName rolled $r for Time Bomb 1: transforms into Time Bomb 2.',
                );
              } else {
                if (targetName == widget.adventure.hero.label) {
                  enemy.alterations.add('Time bomb 1');
                  widget.adventure.log(
                    '[TOKEN] $targetName rolled 6 for Time Bomb 1: transferred to ${enemy.label}.',
                  );
                } else {
                  widget.adventure.alterations.add('Time bomb 1');
                  widget.adventure.log(
                    '[TOKEN] $targetName rolled 6 for Time Bomb 1: transferred to ${widget.adventure.hero.label}.',
                  );
                }
              }
            }
            widget.onChanged();
          });
          continue;
        } else if (isTimeBomb2) {
          resolvedTokenKeys.add('timebomb2');
          final rolls = result.allDiceRolls ?? [roll];
          unresolvedTimeBomb2 -= rolls.length;
          setState(() {
            for (final r in rolls) {
              final removeIdx = tokens.indexWhere((t) => _isTimeBomb2(t));
              if (removeIdx >= 0) {
                tokens.removeAt(removeIdx);
              }
              if (r <= 5) {
                widget.adventure.log(
                  '[TOKEN] $targetName rolled $r for Time Bomb 2: explodes for 4 undefendable dmg.',
                );
                if (targetName == widget.adventure.hero.label) {
                  widget.adventure.setHeroHealth(
                    widget.adventure.health - 4,
                    source: 'Time bomb 2',
                  );
                } else {
                  final EnemyNode targetEnemy = widget.adventure.enemies
                      .firstWhere(
                        (e) => e.label == targetName,
                        orElse: () => enemy,
                      );
                  targetEnemy.health = (targetEnemy.health - 4).clamp(0, 999);
                }
              } else {
                if (targetName == widget.adventure.hero.label) {
                  enemy.alterations.add('Time bomb 2');
                  widget.adventure.log(
                    '[TOKEN] $targetName rolled 6 for Time Bomb 2: transferred to ${enemy.label}.',
                  );
                } else {
                  widget.adventure.alterations.add('Time bomb 2');
                  widget.adventure.log(
                    '[TOKEN] $targetName rolled 6 for Time Bomb 2: transferred to ${widget.adventure.hero.label}.',
                  );
                }
              }
            }
            widget.onChanged();
          });
          continue;
        } else if (l.contains('powder keg') || l.contains('baril de poudre')) {
          resolvedTokenKeys.add('powderkeg');
          if (roll <= 2) {
            setState(() {
              if (targetName == widget.adventure.hero.label) {
                widget.adventure.setHeroHealth(
                  widget.adventure.health - 3,
                  source: 'Powder Keg',
                );
              } else {
                final targetEnemy = widget.adventure.enemies.firstWhere(
                  (e) => e.label == targetName,
                  orElse: () => enemy,
                );
                targetEnemy.health = (targetEnemy.health - 3).clamp(0, 999);
              }
              widget.adventure.log(
                '[TOKEN] Powder Keg exploded! 3 undefendable damage to $targetName.',
              );
              widget.onChanged();
            });
          } else if (roll == 6) {
            setState(() {
              final removeIdx = tokens.indexWhere(
                (t) =>
                    _normalizeTokenKey(t) == 'powderkeg' ||
                    _normalizeTokenKey(t) == 'barildepoudre',
              );
              if (removeIdx >= 0) {
                tokens.removeAt(removeIdx);
              }
              if (targetName == widget.adventure.hero.label) {
                enemy.alterations.add('Powder Keg');
                widget.adventure.log(
                  '[TOKEN] $targetName rolled 6 for Powder Keg: transferred to ${enemy.label}.',
                );
                _handlePowderKegStacking(enemy.alterations, false);
              } else {
                widget.adventure.alterations.add('Powder Keg');
                widget.adventure.log(
                  '[TOKEN] $targetName rolled 6 for Powder Keg: transferred to ${widget.adventure.hero.label}.',
                );
                _handlePowderKegStacking(widget.adventure.alterations, true);
              }
              widget.onChanged();
            });
          }
          continue;
        } else if (tokenKey == 'phoenixburn' ||
            tokenKey == 'brÃ»lureduphÃ©nix' ||
            tokenKey == 'brulureduphenix') {
          resolvedTokenKeys.add('phoenixburn');
          setState(() {
            if (targetName == widget.adventure.hero.label) {
              widget.adventure.setHeroHealth(
                widget.adventure.health - 2,
                source: 'Phoenix Burn',
              );
            } else {
              final targetEnemy = widget.adventure.enemies.firstWhere(
                (e) => e.label == targetName,
                orElse: () => enemy,
              );
              targetEnemy.health = (targetEnemy.health - 2).clamp(0, 999);
            }
            widget.adventure.log(
              '[TOKEN] Phoenix Burn dealt 2 undefendable damage to $targetName.',
            );
            widget.onChanged();
          });
          continue;
        } else if (isBleed) {
          resolvedTokenKeys.add('bleed');
          final rolls = result.allDiceRolls ?? [roll];
          if (rolls.isNotEmpty) {
            unresolvedBleeds -= rolls.length;
            setState(() {
              var totalDmg = 0;
              var removedCount = 0;
              for (final r in rolls) {
                if (r <= 4) {
                  totalDmg += 1;
                } else {
                  removedCount += 1;
                  final removeIdx = tokens.indexWhere((t) => _isBleedToken(t));
                  if (removeIdx >= 0) {
                    tokens.removeAt(removeIdx);
                  }
                }
              }
              if (totalDmg > 0) {
                if (targetName == widget.adventure.hero.label) {
                  widget.adventure.setHeroHealth(
                    widget.adventure.health - totalDmg,
                    source: 'Bleed',
                  );
                } else {
                  final EnemyNode targetEnemy = widget.adventure.enemies
                      .firstWhere(
                        (e) => e.label == targetName,
                        orElse: () => enemy,
                      );
                  targetEnemy.health = (targetEnemy.health - totalDmg).clamp(
                    0,
                    999,
                  );
                }
              }
              final rollSummary = rolls.length == 1
                  ? 'rolled ${rolls.first}'
                  : 'rolls $rolls';
              final effectSummary = [
                if (totalDmg > 0) '$totalDmg dmg taken',
                if (removedCount > 0) '$removedCount Bleed removed',
              ].join(', ');
              widget.adventure.log(
                '[TOKEN] $targetName $rollSummary for Bleed -> ${effectSummary.isEmpty ? "no damage, token remains" : effectSummary}.',
              );
              widget.onChanged();
            });
          }
          continue;
        } else if (isInfluence) {
          resolvedTokenKeys.add('influence');
          final rolls = result.allDiceRolls ?? [roll];
          if (rolls.isNotEmpty) {
            setState(() {
              var successes = 0;
              for (final r in rolls) {
                if (r <= 3) {
                  successes += 1;
                }
                final removeIdx = tokens.indexWhere(
                  (t) => _normalizeTokenKey(t) == 'influence',
                );
                if (removeIdx >= 0) {
                  tokens.removeAt(removeIdx);
                }
              }
              _influenceRollReduction += successes;
              final rollSummary = rolls.length == 1
                  ? 'rolled ${rolls.first}'
                  : 'rolls $rolls';
              widget.adventure.log(
                '[TOKEN] $targetName $rollSummary for Influence -> $successes successes (-$successes roll attempts).',
              );
              widget.onChanged();
            });
          }
          continue;
        } else if (isWound) {
          resolvedTokenKeys.add('wound');
          final rolls = result.allDiceRolls ?? [roll];
          if (rolls.isNotEmpty) {
            setState(() {
              var removedCount = 0;
              for (final r in rolls) {
                if (r >= 4) {
                  removedCount += 1;
                  final removeIdx = tokens.indexWhere(
                    (t) => _normalizeTokenKey(t) == 'wound',
                  );
                  if (removeIdx >= 0) {
                    tokens.removeAt(removeIdx);
                  }
                }
              }
              final totalDmg = initialCount;
              if (totalDmg > 0) {
                if (targetName == widget.adventure.hero.label) {
                  widget.adventure.setHeroHealth(
                    widget.adventure.health - totalDmg,
                    source: 'Wound',
                  );
                } else {
                  final EnemyNode targetEnemy = widget.adventure.enemies
                      .firstWhere(
                        (e) => e.label == targetName,
                        orElse: () => enemy,
                      );
                  targetEnemy.health = (targetEnemy.health - totalDmg).clamp(
                    0,
                    999,
                  );
                }
              }
              final rollSummary = rolls.length == 1
                  ? 'rolled ${rolls.first}'
                  : 'rolls $rolls';
              widget.adventure.log(
                '[TOKEN] $targetName $rollSummary for Wound -> $totalDmg dmg taken, ${removedCount > 0 ? "$removedCount Wound removed" : "Wound stays"}.',
              );
              widget.onChanged();
            });
          }
          continue;
        } else if (isNanite) {
          resolvedTokenKeys.add('nanite');
          final rolls = result.allDiceRolls ?? [roll];
          if (rolls.isNotEmpty) {
            unresolvedNanites -= rolls.length;
            setState(() {
              var removedCount = 0;
              for (final r in rolls) {
                if (r == 6) {
                  removedCount += 1;
                  final removeIdx = tokens.indexWhere(
                    (t) =>
                        _normalizeTokenKey(t) == 'nanites' ||
                        _normalizeTokenKey(t) == 'nanite',
                  );
                  if (removeIdx >= 0) {
                    tokens.removeAt(removeIdx);
                  }
                }
              }
              final rollSummary = rolls.length == 1
                  ? 'rolled ${rolls.first}'
                  : 'rolls $rolls';
              widget.adventure.log(
                '[TOKEN] $targetName $rollSummary for Nanite(s) -> ${removedCount > 0 ? "$removedCount Nanite(s) removed (rolled 6)" : "no 6 rolled, Nanite(s) stay"}.',
              );
              widget.onChanged();
            });
          }
          continue;
        }
      }

      if (result != null && result.count != initialCount && mounted) {
        setState(() {
          tokens.removeWhere((t) {
            final r = TokenCatalogRepository.byLabel(t);
            return r?.label == rule.label ||
                t.toLowerCase() == rule.label.toLowerCase();
          });
          for (var i = 0; i < result.count; i++) {
            tokens.add(rule.label);
          }
          widget.onChanged();
        });
      }
    }
    return resolvedTokenKeys;
  }

  Future<void> _applyHeroUpkeep({bool captureUndo = true}) async {
    if (!mounted || _heroUpkeepApplied || _isApplyingHeroUpkeep || _phase != CombatPhase.heroUpkeep) {
      return;
    }
    _isApplyingHeroUpkeep = true;
    try {

    final enemyNanitesCount = enemy.alterations
        .where(
          (t) =>
              _normalizeTokenKey(t) == 'nanites' ||
              _normalizeTokenKey(t) == 'nanite',
        )
        .length;
    if (enemyNanitesCount > 0) {
      final explode = await showDialog<bool>(
        context: context,
        builder: (context) {
          return _NanobotDetonationDialog(
            enemyNanitesCount: enemyNanitesCount,
            enemyLabel: enemy.label,
            currentHp: enemy.health,
            adventure: widget.adventure,
          );
        },
      );
      if (explode == true && mounted) {
        setState(() {
          final dmg = enemyNanitesCount == 1
              ? 1
              : (enemyNanitesCount == 2 ? 3 : 5);
          enemy.alterations.removeWhere(
            (t) =>
                _normalizeTokenKey(t) == 'nanites' ||
                _normalizeTokenKey(t) == 'nanite',
          );
          enemy.health = (enemy.health - dmg).clamp(0, enemy.maxHealth);
          widget.adventure.log(
            '[TOKEN] Hero detonated $enemyNanitesCount Nanite(s)! ${enemy.label} takes $dmg undefendable dmg.',
          );
        });
      }
    }

    final resolvedInPopin = await _triggerTokenAnimationDialogs(
      widget.adventure.alterations,
      targetName: widget.adventure.hero.label,
      currentHp: widget.adventure.health,
      currentCp: widget.adventure.combatPoints,
      maskedTokens: widget.adventure.maskedPopinTokens,
    );
    if (!mounted) return;

    if (resolvedInPopin.isNotEmpty) {
      await Future.delayed(const Duration(milliseconds: 1500));
      if (!mounted) return;
    }

    if (captureUndo) {
      _captureStepUndo();
    }
    UpkeepOutcome? heroOutcome;
    setState(() {
      _heroUpkeepApplied = true;
      final skip = <String>{};
      if (resolvedInPopin.contains('bleed')) {
        skip.addAll({'Bleed', 'bleed', 'Hémorragie', 'hémorragie', 'HÃ©morragie', 'Hemorragie', 'hemorragie', 'Saignement', 'saignement'});
      }
      if (resolvedInPopin.contains('timebomb1')) {
        skip.addAll({
          'Time bomb 1',
          'time bomb 1',
          'Bombe à retardement 1',
          'bombe à retardement 1',
          'Bombe Ã  retardement 1',
          'bombe a retardement 1',
        });
      }
      if (resolvedInPopin.contains('timebomb2')) {
        skip.addAll({
          'Time bomb 2',
          'time bomb 2',
          'Time bomb',
          'time bomb',
          'Bombe à retardement 2',
          'bombe à retardement 2',
          'Bombe Ã  retardement 2',
          'bombe a retardement 2',
          'Bombe à retardement',
          'bombe à retardement',
        });
      }
      if (resolvedInPopin.contains('coal') || _heroCoalTriggered) {
        skip.addAll({'Coal', 'Charbon', 'coal', 'charbon'});
      }
      if (resolvedInPopin.contains('nanite')) {
        skip.addAll({'Nanite', 'Nanites', 'nanite', 'nanites'});
      }
      if (resolvedInPopin.contains('influence')) {
        skip.addAll({'Influence', 'influence'});
      }
      if (resolvedInPopin.contains('wound')) {
        skip.addAll({'Wound', 'wound', 'Blessure', 'blessure'});
      }
      if (resolvedInPopin.contains('phoenixburn')) {
        skip.addAll({
          'Phoenix Burn',
          'Phoenix burn',
          'Brûlure du phénix',
          'brûlure du phénix',
          'Brulure du phenix',
          'brulure du phenix',
          'BrÃ»lure du phÃ©nix',
        });
      }
      if (resolvedInPopin.contains('powderkeg')) {
        skip.addAll({'Powder Keg', 'Baril de poudre'});
      }
      skip.addAll({'Knockdown', 'A terre', 'À terre', 'à terre', 'Ã€ terre', 'aterre', 'Ã terre'});
      heroOutcome = GameEngine.heroUpkeep(
        tokens: widget.adventure.alterations,
        rollD6: () => _random.nextInt(6) + 1,
        currentCp: widget.adventure.combatPoints,
        skipTokens: skip,
      );
      final heroCpDelta =
          (resolvedInPopin.contains('coal') ||
              _heroCoalTriggered ||
              _heroDisarmSkippedIncome)
          ? 0
          : heroOutcome!.cpDelta;
      widget.adventure.setHeroPc(widget.adventure.combatPoints + heroCpDelta);
      widget.adventure.setHeroHealth(
        widget.adventure.health + heroOutcome!.healthDelta,
      );
      for (final t in heroOutcome!.removedTokens) {
        widget.adventure.alterations.remove(t);
      }
      widget.adventure.alterations.addAll(heroOutcome!.addedTokens);
      if (heroOutcome != null && heroOutcome!.logParts.isNotEmpty) {
        for (final part in heroOutcome!.logParts) {
          widget.adventure.log('[TOKEN] ${widget.adventure.hero.label}: $part');
        }
      }
      if (enemy.profileKey == 'ourokhor') {
        final poisonDmg = widget.adventure.alterations.where((t) => _isPoisonToken(t)).length;
        if (poisonDmg > 0) {
          _advanceOurokhorPoisonGauge(poisonDmg, reason: 'Poison upkeep ($poisonDmg dmg)');
        }
      }
      widget.onChanged();
    });
    if (heroOutcome != null && heroOutcome!.notes.isNotEmpty) {
      for (final note in heroOutcome!.notes) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(note), duration: const Duration(seconds: 5)),
        );
      }
    }
    _heroUpkeepApplied = true;
    } finally {
      _isApplyingHeroUpkeep = false;
    }
  }

  Future<void> _applyUpkeep({bool captureUndo = true}) async {
    if (!mounted || _upkeepApplied || _isApplyingUpkeep || _phase != CombatPhase.minionUpkeep) {
      return;
    }
    _isApplyingUpkeep = true;
    try {
      if (_isGuivreNoire(enemy) && enemy.health > 0 && enemy.health < 5) {
        setState(() {
          _battleEnemyFled = true;
          _lastBattleOutcomeMessage = '${enemy.label} has less than 5 HP and flees the battle!\nCombat ends without victory or loot.';
        });
        widget.adventure.log('[FLEE] ${enemy.label} has less than 5 HP and flees the battle.');
        return;
      }
      if (enemy.profileKey == 'vert-vert-014' && !_druidFormRolledThisUpkeep) {
        final chosenForm = await DruidFormRollDialog.show(context, enemy);
        if (!mounted) return;
        if (chosenForm != null) {
          enemy.alterations.removeWhere(
            (token) => token == 'Forme Ours' || token == 'Forme Elan',
          );
          enemy.alterations.add(chosenForm);
          _druidFormRolledThisUpkeep = true;
          widget.adventure.log('Druid shapeshifted into $chosenForm.');
          setState(() {});
        }
      }
      final resolvedInPopin = await _triggerTokenAnimationDialogs(
      enemy.alterations,
      targetName: enemy.label,
      currentHp: enemy.health,
      currentCp: enemy.combatPoints,
      maskedTokens: enemy.maskedPopinTokens,
    );
    if (!mounted) return;

    if (resolvedInPopin.isNotEmpty) {
      await Future.delayed(const Duration(milliseconds: 1500));
      if (!mounted) return;
    }

    if (captureUndo) {
      _captureStepUndo();
    }
    setState(() {
      var passiveLog = '';
      if (enemy.profileKey == 'vert-vert-014') {
        passiveLog = _isDruidBearForm(enemy)
            ? 'Druid form: Bear Form is active'
            : 'Druid form: Elk Form is active';
      }
      final upkeepRes = MinionPassiveResolver.resolveMinionUpkeep(
        enemy: enemy,
        adventure: widget.adventure,
      );
      if (upkeepRes.triggered) {
        passiveLog = upkeepRes.log;
        if (upkeepRes.heroDamage > 0) {
          widget.adventure.setHeroHealth(
            widget.adventure.health - upkeepRes.heroDamage,
            source: 'Minion upkeep passive',
          );
        }
        if (upkeepRes.minionHeal > 0) {
          enemy.health = (enemy.health + upkeepRes.minionHeal).clamp(
            0,
            enemy.maxHealth,
          );
        }
      }
      if (_isViseerNode(enemy)) {
        passiveLog = _resolveViseerPassive(source: 'Viseer upkeep');
      }
      final skip = <String>{};
      if (resolvedInPopin.contains('bleed')) {
        skip.addAll({'Bleed', 'bleed', 'Hémorragie', 'hémorragie', 'HÃ©morragie', 'Hemorragie', 'hemorragie', 'Saignement', 'saignement'});
      }
      if (resolvedInPopin.contains('timebomb1')) {
        skip.addAll({
          'Time bomb 1',
          'time bomb 1',
          'Bombe à retardement 1',
          'bombe à retardement 1',
          'Bombe Ã  retardement 1',
          'bombe a retardement 1',
        });
      }
      if (resolvedInPopin.contains('timebomb2')) {
        skip.addAll({
          'Time bomb 2',
          'time bomb 2',
          'Time bomb',
          'time bomb',
          'Bombe à retardement 2',
          'bombe à retardement 2',
          'Bombe Ã  retardement 2',
          'bombe a retardement 2',
          'Bombe à retardement',
          'bombe à retardement',
        });
      }
      if (resolvedInPopin.contains('coal') || _minionCoalTriggered) {
        skip.addAll({'Coal', 'Charbon', 'coal', 'charbon'});
      }
      if (resolvedInPopin.contains('nanite')) {
        skip.addAll({'Nanite', 'Nanites', 'nanite', 'nanites'});
      }
      if (resolvedInPopin.contains('influence')) {
        skip.addAll({'Influence', 'influence'});
      }
      if (resolvedInPopin.contains('wound')) {
        skip.addAll({'Wound', 'wound', 'Blessure', 'blessure'});
      }
      if (resolvedInPopin.contains('phoenixburn')) {
        skip.addAll({
          'Phoenix Burn',
          'Phoenix burn',
          'Brûlure du phénix',
          'brûlure du phénix',
          'Brulure du phenix',
          'brulure du phenix',
          'BrÃ»lure du phÃ©nix',
        });
      }
      if (resolvedInPopin.contains('powderkeg')) {
        skip.addAll({'Powder Keg', 'Baril de poudre'});
      }
      skip.addAll({'Knockdown', 'A terre', 'À terre', 'à terre', 'Ã€ terre', 'aterre', 'Ã terre'});
      final outcome = GameEngine.minionUpkeep(
        tokens: enemy.alterations,
        rollD6: () => _random.nextInt(6) + 1,
        currentCp: enemy.combatPoints,
        isNaxarus: _isNaraxus,
        skipTokens: skip,
      );
      final hadCoal =
          resolvedInPopin.contains('coal') ||
          outcome.coalActive ||
          _minionCoalTriggered ||
          _minionDisarmSkippedIncome;
      final naturalGain = (_isNaraxus || _enemyHasInfiniteCp(enemy) || hadCoal)
          ? 0
          : 1;
      final cpDelta = _enemyHasInfiniteCp(enemy) ? 0 : outcome.cpDelta;
      enemy.combatPoints = (enemy.combatPoints + naturalGain + cpDelta).clamp(
        0,
        99,
      );
      enemy.health = (enemy.health + outcome.healthDelta).clamp(
        0,
        enemy.maxHealth,
      );
      for (final token in outcome.removedTokens) {
        enemy.alterations.remove(token);
      }
      enemy.alterations.addAll(outcome.addedTokens);
      _upkeepApplied = true;
      if (passiveLog.isNotEmpty) {
        widget.adventure.log('${enemy.label} passive: $passiveLog.');
      }
      if (outcome.logParts.isNotEmpty) {
        for (final part in outcome.logParts) {
          widget.adventure.log('[TOKEN] ${enemy.label}: $part');
        }
      }
      if (_isViseerNode(enemy) && passiveLog.trim() != '') {
        _lastBattleOutcomeMessage = _lastBattleOutcomeMessage.trim() == ''
            ? passiveLog
            : '\n\n';
      }
      widget.onChanged();
    });
    if (enemy.health <= 0) {
      if (!_isNaraxus) {
      } else {}
    }
    if (enemy.alterations.any(_isWellspringToken) &&
        enemy.health > 0 &&
        mounted) {
      await _triggerMinionWellspringAttempt();
    }
    _upkeepApplied = true;
    } finally {
      _isApplyingUpkeep = false;
    }
  }

  String _naxarusUpkeepLog(UpkeepOutcome outcome) {
    final parts = <String>[];
    if (outcome.healthDelta != 0) {
      parts.add('${outcome.healthDelta} HP');
    }
    if (outcome.removedTokens.isNotEmpty) {
      parts.add('removed ${outcome.removedTokens.join(', ')}');
    }
    if (outcome.addedTokens.isNotEmpty) {
      parts.add('added ${outcome.addedTokens.join(', ')}');
    }
    return parts.join(', ');
  }

  String _resolveViseerPassive({required String source}) {
    final roll = _random.nextInt(6) + 1;
    return _resolveViseerPassiveRoll(roll, source: source);
  }

  String _resolveViseerPassiveRoll(int roll, {required String source}) {
    final symbol = _symbolForFace(roll);
    final boss = _primaryEnemy;
    switch (symbol) {
      case DieSymbol.white:
        return '$source: Viseer rolls $roll (white). No effect.';
      case DieSymbol.yellow:
        boss.combatPoints = (boss.combatPoints + 1).clamp(0, 99);
        final negativeTokens = boss.alterations
            .where(
              (token) =>
                  _tokenRuleFromTag(token).kind == StatusTokenKind.negative,
            )
            .toList();
        String removedText;
        if (negativeTokens.isEmpty) {
          removedText = 'no negative token to remove';
        } else {
          final removed =
              negativeTokens[_random.nextInt(negativeTokens.length)];
          boss.alterations.remove(removed);
          removedText = 'removes $removed';
        }
        return '$source: Viseer rolls $roll (orange). ${boss.label} gains 1 CP and $removedText.';
      case DieSymbol.red:
        boss.alterations.add('Main du roi');
        return '$source: Viseer rolls $roll (red). ${boss.label} gains Main du roi.';
    }
  }

  void _grantViseerRewardIfNeeded(EnemyNode defeated) {
    if (!_isViseerNode(defeated) || _viseerRewardGranted) {
      return;
    }
    _viseerRewardGranted = true;
    widget.adventure.bonuses.add('Draw 3 cards');
    widget.adventure.alterations.add('Salve');
    final message =
        '${widget.adventure.hero.label} defeated Viseer: draw 3 cards and gain Salve.';
    widget.adventure.log(message);
    _lastBattleOutcomeMessage = _lastBattleOutcomeMessage.isEmpty
        ? message
        : '$_lastBattleOutcomeMessage\n$message';
  }

  void _checkAndTriggerOurokhorMilestones() {
    if (enemy.profileKey != 'ourokhor' || enemy.health <= 0) return;
    final toTrigger = OurokhorLogic.evaluateMilestonesToTrigger(
      gauge: _ourokhorPoisonGauge,
      alreadyTriggered: _ourokhorTriggeredMilestones,
    );
    if (toTrigger.isEmpty) return;
    for (final m in toTrigger) {
      _ourokhorTriggeredMilestones.add(m.threshold);
      widget.adventure.addAlteration(m.token);
      widget.adventure.log(
        '[VENOM GAUGE] Milestone ${m.threshold} reached: Inflicted ${m.token} on ${widget.adventure.hero.label}.',
      );
    }
    _syncAfterTokensChanged();
  }

  void _advanceOurokhorPoisonGauge(int amount, {String reason = ''}) {
    if (enemy.profileKey != 'ourokhor' || amount <= 0 || enemy.health <= 0) return;
    final oldGauge = _ourokhorPoisonGauge;
    _ourokhorPoisonGauge = OurokhorLogic.advanceGauge(
      currentGauge: _ourokhorPoisonGauge,
      poisonDamage: amount,
    );
    widget.adventure.log(
      '[VENOM GAUGE] +$amount from $reason -> Venom Gauge: $_ourokhorPoisonGauge/24 (was $oldGauge).',
    );
    _checkAndTriggerOurokhorMilestones();
    widget.onChanged();
  }

  void _applyMinionDiceStrategy() {
    switch (enemy.attackPlan.style) {
      case MinionAttackStyle.suite:
        _reserveBestSuite();
      case MinionAttackStyle.symbols:
        _reserveSymbolGoal();
      case MinionAttackStyle.none:
        break;
    }

    if (_rollCount >= 1 && enemy.alterations.any(_isDecrepifyToken)) {
      final active = _activeDice;
      final unreserved = active.where((d) => !d.reserved).toList();
      if (unreserved.length > 2) {
        unreserved.sort(
          (a, b) => (b.effectiveValue ?? 0).compareTo(a.effectiveValue ?? 0),
        );
        for (int i = 0; i < unreserved.length - 2; i++) {
          unreserved[i].reserved = true;
        }
        widget.adventure.log(
          '[TOKEN] Decrep-ify: Minion is limited to rerolling 2 dice.',
        );
      }
    }
  }

  void _reserveBestSuite() {
    final active = _activeDice;
    final hasMicro = _suiteDamage(enemy, 3) != null;
    final decision = MinionDiceEngine.chooseSuiteHold(
      active,
      limitTo3: _isMinionSilenced,
      minLength: hasMicro ? 3 : 4,
    );
    final needed = <int, int>{for (final value in decision.values) value: 1};
    for (final die in _dice) {
      if (!active.contains(die)) {
        die.reserved = false;
        continue;
      }
      final value = die.effectiveValue;
      if (value == null || (needed[value] ?? 0) <= 0) {
        die.reserved = false;
      } else {
        die.reserved = true;
        needed[value] = needed[value]! - 1;
      }
    }
  }

  void _reserveSymbolGoal() {
    final active = _activeDice;
    final decision = MinionDiceEngineSymbols.chooseSymbolHold(
      dice: active,
      goals: enemy.attackPlan.goals,
      enemy: enemy,
    );
    for (final die in _dice) {
      if (!active.contains(die)) {
        die.reserved = false;
        continue;
      }
      die.reserved = decision.reservedDieIds.contains(die.id);
    }
  }

  bool _symbolGoalMet(SymbolGoal goal) {
    final counts = _symbolCounts();
    final w = counts[DieSymbol.white] ?? 0;
    final y = counts[DieSymbol.yellow] ?? 0;
    final r = counts[DieSymbol.red] ?? 0;
    final eff = goal.effect;
    if (eff != null && eff.orWhiteOrange && (goal.white > 0 || goal.yellow > 0)) {
      final matchW = goal.white > 0 && w >= goal.white;
      final matchY = goal.yellow > 0 && y >= goal.yellow;
      final matchR = goal.red == 0 || r >= goal.red;
      return (matchW || matchY) && matchR;
    }
    if (eff != null && eff.orOrangeRed && (goal.yellow > 0 || goal.red > 0)) {
      final matchY = goal.yellow > 0 && y >= goal.yellow;
      final matchR = goal.red > 0 && r >= goal.red;
      final matchW = goal.white == 0 || w >= goal.white;
      return (matchY || matchR) && matchW;
    }
    return w >= goal.white && y >= goal.yellow && r >= goal.red;
  }

  Map<DieSymbol, int> _symbolCounts() {
    final counts = <DieSymbol, int>{};
    for (final die in _activeDice) {
      final symbol = die.symbol;
      if (symbol != null) {
        counts[symbol] = (counts[symbol] ?? 0) + 1;
      }
    }
    return counts;
  }

  bool _shouldResolveSpecialAttack() {
    if (_phase != CombatPhase.minionAttack) {
      return false;
    }
    if (enemy.profileKey == 'oni-delirant') {
      return _symbolGoalMet(const SymbolGoal(yellow: 4));
    }
    return _hasCurrentActionExtraRoll;
  }

  Future<void> _resolveSpecialAttack() async {
    final proceed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Attack choice'),
        content: const Text(
          'The minion attack succeeded. Continue to the single die roll?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Not yet'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Roll'),
          ),
        ],
      ),
    );
    if (proceed != true || !mounted) {
      return;
    }

    final roll = _random.nextInt(6) + 1;
    final symbol = _symbolForFace(roll);
    final effect = switch (symbol) {
      DieSymbol.white => '5 imparable damage to the hero',
      DieSymbol.yellow => '6 imparable damage to the hero',
      DieSymbol.red => 'steal 4 HP',
    };
    setState(() {
      _specialAttackMode = true;
      _specialAttackReady = false;
      _rollCount = 1;
      _diceToRoll = 1;
      for (final die in _dice) {
        die
          ..value = null
          ..settled = true
          ..reserved = true;
      }
      _dice.first
        ..value = roll
        ..settled = true
        ..reserved = false;
    });

    final apply = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('D6 $roll'),
        content: Text(effect),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (apply != true || !mounted) {
      return;
    }
    setState(() {
      if (symbol == DieSymbol.white) {
        widget.adventure.setHeroHealth(widget.adventure.health - 5);
      } else if (symbol == DieSymbol.yellow) {
        widget.adventure.setHeroHealth(widget.adventure.health - 6);
      } else {
        widget.adventure.setHeroHealth(widget.adventure.health - 4);
        enemy.health = (enemy.health + 4).clamp(0, enemy.maxHealth);
      }
      widget.adventure.log('Oni attack choice: D6 $roll, $effect.');
      widget.onChanged();
    });
  }

  void _openEnemyCard() {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4,
                  child: Center(child: Image.asset(enemy.cardAsset)),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton.filled(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    var restartRank = enemy.rank;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xff111111),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Combat settings',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 4,
                      child: GestureDetector(
                        onTap: () {
                          Navigator.of(context).pop();
                          _openEnemyCard();
                        },
                        child: AspectRatio(
                          aspectRatio: 3 / 2,
                          child: Container(
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: Image.asset(
                              enemy.cardAsset,
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 5,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _SettingsActionTile(
                            icon: Icons.menu_book,
                            label: 'Rulebooks',
                            color: const Color(0xff8ab4f8),
                            onTap: () {
                              Navigator.of(context).pop();
                              showRulebooksDialog(
                                context,
                                isNaraxus: _isNaraxus || enemy.rank == EnemyRank.naraxus,
                              );
                            },
                          ),
                          _SettingsActionTile(
                            icon: Icons.receipt_long,
                            label: 'Run log',
                            color: heroAccent,
                            onTap: () {
                              Navigator.of(context).pop();
                              _openAdventureDetails();
                            },
                          ),
                          if (_developerMode)
                            _SettingsActionTile(
                              icon: Icons.ios_share,
                              label: 'Export log',
                              color: Colors.white,
                              onTap: () {
                                Navigator.of(context).pop();
                                _openCombatExport();
                              },
                            ),
                          _SettingsActionTile(
                            icon: Icons.power_settings_new,
                            label: 'Quit',
                            color: Colors.redAccent,
                            onTap: () {
                              Navigator.of(context).pop();
                              _openPauseDialog();
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_developerMode && enemy.profileKey != 'naraxus') ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Restart recipe combat',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 6),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 380;
                      final picker = _RecipeRankPicker(
                        selected: restartRank,
                        onChanged: (value) =>
                            setSheetState(() => restartRank = value),
                      );
                      final okButton = SizedBox(
                        height: 48,
                        width: compact ? double.infinity : 62,
                        child: FilledButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            _restartCombatFromSettings(restartRank);
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xff8f43ff),
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.zero,
                          ),
                          child: const Text(
                            'OK',
                            style: TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                      );
                      if (compact) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            picker,
                            const SizedBox(height: 8),
                            okButton,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: picker),
                          const SizedBox(width: 10),
                          okButton,
                        ],
                      );
                    },
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onLongPress: () async {
                          await AppSettings.instance.setDeveloperMode(
                            !AppSettings.instance.developerMode,
                          );
                          if (context.mounted) {
                            setSheetState(() {});
                          }
                        },
                        child: Text(
                          'Dice Throne Solo${EnemyProfileRepository.jsonVersion.isNotEmpty ? ' • JSON v${EnemyProfileRepository.jsonVersion}' : ''}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.25),
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                    if (_developerMode) ...[
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                        ),
                        icon: const Icon(Icons.power_settings_new),
                        onPressed: () async {
                          await AppSettings.instance.setDeveloperMode(false);
                          if (context.mounted) {
                            Navigator.of(context).pop();
                            _openPauseDialog();
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openPauseDialog() async {
    final action = await showDialog<_PauseAction>(
      context: context,
      builder: (context) => PauseRunDialog(
        enemiesDefeated: widget.adventure.defeatedEnemies.length,
      ),
    );
    if (!mounted || action == null) {
      return;
    }
    if (action == _PauseAction.resumeLater) {
      widget.onPauseExit();
    } else {
      widget.onAbandon();
    }
  }
}

enum _GameOverAction { history, homepage }

String _battleChatText(String aiMessage, List<String> effects) {
  final lines = [
    if (aiMessage.trim().isNotEmpty) aiMessage.trim(),
    if (effects.isNotEmpty) effects.join('\n'),
  ];
  return lines.isEmpty ? 'Manual battle resolution.' : lines.join('\n');
}

List<InlineSpan> _chatSpans(
  String value, {
  required String heroName,
  required String enemyName,
  required Color enemyColor,
}) {
  final spans = <InlineSpan>[];
  final pattern = RegExp(
    '(${RegExp.escape(heroName)}|${RegExp.escape(enemyName)}|\\{[a-zA-Z]+:[^}]+\\}|\\*\\*[^*]+\\*\\*|_[^_]+_|prevents? \\d+ damage|prevented \\d+ damage|prÃ©vents? \\d+ damage|prÃ©vient \\d+ damage|returns? \\d+ undefendable damage|returned \\d+ undefendable damage|deals? \\d+ undefendable damage|dealt \\d+ undefendable damage|inflicts? \\d+ undefendable damage|inflige \\d+ undefendable damage|returns? \\d+ damage|returned \\d+ damage|deals? \\d+ defendable damage|dealt \\d+ defendable damage|inflicts? \\d+ defendable damage|inflige \\d+ defendable damage|deals? \\d+ damage|dealt \\d+ damage|inflicts? \\d+ damage|inflige \\d+ damage|heals? \\d+\\s*HP|healed \\d+\\s*HP|\\d+\\s*(?:HP|CP|pv|pc)\\b|\\b[1-6](?:/[1-6])+\\b(?!\\s*(?:damage|dmg|rÃ©ussi|reussi|r\\u00e9ussi|hp|cp|pv|pc))|rolled [1-6]\\b(?!\\s*(?:hp|cp|pv|pc))|d6: [1-6]\\b(?!\\s*(?:hp|cp|pv|pc))|blind roll: [1-6]\\b(?!\\s*(?:hp|cp|pv|pc))|keep [1-6]\\b(?!\\s*(?:hp|cp|pv|pc))|validated with [1-6]\\b(?!\\s*(?:hp|cp|pv|pc))|❤|❤️)',
    caseSensitive: false,
  );
  var index = 0;
  for (final match in pattern.allMatches(value)) {
    if (match.start > index) {
      spans.add(TextSpan(text: value.substring(index, match.start)));
    }
    final token = match.group(0)!;
    if (token.startsWith('**')) {
      spans.add(
        TextSpan(
          text: token.substring(2, token.length - 2),
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
      );
    } else {
      final visual = _chatVisualSpan(token, enemyColor: enemyColor);
      if (visual != null) {
        spans.add(visual);
      } else if (token.toLowerCase() == heroName.toLowerCase()) {
        spans.add(
          TextSpan(
            text: token,
            style: const TextStyle(
              color: Color(0xffb45309),
              fontWeight: FontWeight.w900,
              shadows: [
                Shadow(
                  color: Color(0x28000000),
                  offset: Offset(0, 0.5),
                  blurRadius: 1,
                ),
              ],
            ),
          ),
        );
      } else if (token.toLowerCase() == enemyName.toLowerCase()) {
        spans.add(
          TextSpan(
            text: token,
            style: TextStyle(color: enemyColor, fontWeight: FontWeight.w900),
          ),
        );
      } else if (token.startsWith('_') && token.endsWith('_')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      } else {
        spans.add(TextSpan(text: token));
      }
    }
    index = match.end;
  }
  if (index < value.length) {
    spans.add(TextSpan(text: value.substring(index)));
  }
  return spans;
}

InlineSpan? _chatVisualSpan(String token, {required Color enemyColor}) {
  if (token.startsWith('_')) {
    return null;
  }
  final tagMatch = RegExp(r'^\{([a-zA-Z]+):([^}]+)\}$').firstMatch(token);
  if (tagMatch != null) {
    return _chatTagVisualSpan(
      tagMatch.group(1)!.toLowerCase(),
      tagMatch.group(2)!.trim(),
      enemyColor: enemyColor,
    );
  }
  if (token == '❤' || token == '❤️') {
    return const TextSpan(
      text: '❤️',
      style: TextStyle(color: Colors.redAccent),
    );
  }
  final number = RegExp(r'\d+').firstMatch(token)?.group(0);
  if (number == null) {
    return null;
  }
  final lower = token.toLowerCase();
  if (lower.startsWith('rolled ') ||
      lower.startsWith('d6: ') ||
      lower.startsWith('blind roll: ')) {
    final faceValue = int.tryParse(number);
    if (faceValue != null && faceValue >= 1 && faceValue <= 6) {
      final prefix = lower.startsWith('rolled')
          ? 'rolled '
          : lower.startsWith('blind roll:')
              ? 'Blind roll: '
              : 'D6: ';
      return TextSpan(
        children: [
          TextSpan(text: prefix),
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Image.asset(
                'assets/dice_faces/face_$faceValue.webp',
                width: 20,
                height: 20,
              ),
            ),
          ),
        ],
      );
    }
  }
  if (lower.startsWith('keep ') || lower.startsWith('validated with ')) {
    final faceValue = int.tryParse(number);
    if (faceValue != null && faceValue >= 1 && faceValue <= 6) {
      final prefix = lower.startsWith('keep') ? 'keep ' : 'validated with ';
      return TextSpan(
        children: [
          TextSpan(text: prefix),
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Image.asset(
                'assets/dice_faces/face_$faceValue.webp',
                width: 20,
                height: 20,
              ),
            ),
          ),
        ],
      );
    }
  }
  if (lower.contains('/')) {
    final digits = lower.split('/');
    final allDice = digits.isNotEmpty &&
        digits.every((d) {
          final val = int.tryParse(d.trim());
          return val != null && val >= 1 && val <= 6;
        });
    if (!allDice) {
      return null;
    }
    final spans = <InlineSpan>[];
    for (var i = 0; i < digits.length; i++) {
      final faceValue = int.tryParse(digits[i].trim())!;
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: Image.asset(
              'assets/dice_faces/face_$faceValue.webp',
              width: 20,
              height: 20,
            ),
          ),
        ),
      );
      if (i < digits.length - 1) {
        spans.add(const TextSpan(text: '/'));
      }
    }
    return TextSpan(children: spans);
  }
  if (lower.contains('prevent') || lower.contains('prÃ©vient')) {
    return TextSpan(
      children: [
        TextSpan(
          text: lower.contains('prÃ©vient') ? 'prÃ©vient ' : 'prevents ',
        ),
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _InlineChatBadge(label: number, color: Colors.blueAccent),
        ),
      ],
    );
  }
  if (lower.contains('undefendable')) {
    final verb = lower.contains('inflige')
        ? 'inflige '
        : lower.contains('inflict')
        ? 'inflicts '
        : lower.contains('dealt')
        ? 'dealt '
        : lower.contains('return')
        ? 'returns '
        : 'deals ';
    return TextSpan(
      children: [
        TextSpan(text: verb),
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _InlineChatBadge(label: number, color: Colors.redAccent),
        ),
      ],
    );
  }
  if (lower.contains('steal') && lower.contains('health')) {
    return TextSpan(
      children: [
        const TextSpan(text: 'steals '),
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _InlineChatBadge(label: number, color: Colors.greenAccent),
        ),
      ],
    );
  }
  if (lower.contains('damage') || lower.contains('dÃ©gÃ¢t')) {
    final verb = lower.contains('inflige')
        ? 'inflige '
        : lower.contains('inflict')
        ? 'inflicts '
        : lower.contains('dealt')
        ? 'dealt '
        : lower.contains('return')
        ? 'returns '
        : 'deals ';
    return TextSpan(
      children: [
        TextSpan(text: verb),
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _InlineChatBadge(label: number, color: Colors.white),
        ),
      ],
    );
  }
  if (lower.contains('hp') || lower.contains('cp') || lower.contains('pv') || lower.contains('pc')) {
    if (!lower.contains('heal')) {
      return null;
    }
    final verb = lower.contains('heal')
        ? lower.contains('healed')
              ? 'healed '
              : 'heals '
        : '';
    return TextSpan(
      children: [
        if (verb.isNotEmpty) TextSpan(text: verb),
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _InlineChatBadge(
            label: number,
            color: Colors.greenAccent,
          ),
        ),
      ],
    );
  }
  return null;
}

InlineSpan? _chatTagVisualSpan(
  String tag,
  String value, {
  required Color enemyColor,
}) {
  final normalized = value.toLowerCase().trim();
  if (tag == 'video') {
    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Builder(
        builder: (context) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => showHowToPlayVideoDialog(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xffc4302b), Color(0xff8f1d19)],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x55c4302b),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(
                    Icons.play_circle_fill_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Watch Video: How to Play',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
  if (tag == 'die' || tag == 'dice') {
    if (normalized == 'any' || normalized == 'd6') {
      return const WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 2),
          child: _CubeIcon(size: 24),
        ),
      );
    }
    final symbol = switch (normalized) {
      'white' || 'blanc' => DieSymbol.white,
      'orange' || 'yellow' || 'jaune' => DieSymbol.yellow,
      'red' || 'rouge' => DieSymbol.red,
      _ => null,
    };
    if (symbol == null) {
      return null;
    }
    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Transform.scale(
          scale: 0.72,
          child: DieSymbolMark(symbol: symbol),
        ),
      ),
    );
  }
  if (tag == 'token') {
    final rule = _tokenRuleFromTag(value);
    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Tooltip(
          message: rule.label,
          child: TokenBadge(label: rule.label, color: enemyColor),
        ),
      ),
    );
  }
  final amount = int.tryParse(value);
  if (amount == null) {
    return null;
  }
  return WidgetSpan(
    alignment: PlaceholderAlignment.middle,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: switch (tag) {
        'damage' || 'dmg' => _InlineChatBadge(
          label: amount.toString(),
          color: Colors.white,
        ),
        'undef' || 'imparable' => _InlineChatBadge(
          label: amount.toString(),
          color: Colors.redAccent,
        ),
        'prevent' || 'block' => _InlineChatBadge(
          label: amount.toString(),
          color: Colors.blueAccent,
        ),
        'heal' => _InlineChatBadge(
          label: amount.toString(),
          color: Colors.greenAccent,
        ),
        _ => _InlineChatBadge(label: amount.toString(), color: Colors.white),
      },
    ),
  );
}

class _InlineChatBadge extends StatelessWidget {
  const _InlineChatBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: _EffectImageBadge(
        value: label,
        asset: _effectAssetForColor(color),
        textColor: Colors.white,
        size: 25,
        fontSize: 10,
      ),
    );
  }
}

String _effectAssetForColor(Color color) {
  if (color == Colors.blueAccent) {
    return 'assets/illustration/bouclier.webp';
  }
  if (color == Colors.redAccent) {
    return 'assets/illustration/degat-imp.webp';
  }
  if (color == Colors.greenAccent) {
    return 'assets/illustration/soin.webp';
  }
  return 'assets/illustration/degat.webp';
}

class _BattleCounter extends StatelessWidget {
  const _BattleCounter({
    required this.label,
    required this.value,
    required this.color,
    required this.onChanged,
    this.modifier,
    this.isLocked = false,
    this.canIncrement = true,
  });

  final String label;
  final int value;
  final int? modifier;
  final Color color;
  final ValueChanged<int> onChanged;
  final bool isLocked;
  final bool canIncrement;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: panelBorderGrey, width: 2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (!isLocked)
            _CompactRoundIconButton(
              icon: Icons.remove,
              tooltip: 'Remove',
              color: color,
              onPressed: () => onChanged(-1),
            )
          else
            const SizedBox(width: 28),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        value.toString(),
                        style: TextStyle(
                          color: color,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (modifier != null && modifier != 0) ...[
                        const SizedBox(width: 3),
                        Text(
                          modifier! > 0 ? '+$modifier' : '$modifier',
                          style: const TextStyle(
                            color: Color(0xff8f43ff),
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!isLocked && canIncrement)
            _CompactRoundIconButton(
              icon: Icons.add,
              tooltip: 'Add',
              color: color,
              onPressed: () => onChanged(1),
            )
          else if (!isLocked && !canIncrement)
            _CompactRoundIconButton(
              icon: Icons.add,
              tooltip: 'Plafond atteint',
              color: Colors.grey,
              onPressed: null,
            )
          else
            const SizedBox(width: 28),
        ],
      ),
    );
  }
}

class _HeroQuickVitalsLine extends StatefulWidget {
  const _HeroQuickVitalsLine({
    required this.adventure,
    required this.onChanged,
  });

  final AdventureState adventure;
  final VoidCallback onChanged;

  @override
  State<_HeroQuickVitalsLine> createState() => _HeroQuickVitalsLineState();
}

class _HeroQuickVitalsLineState extends State<_HeroQuickVitalsLine> {
  late int _hp = widget.adventure.health;
  late int _cp = widget.adventure.combatPoints;

  @override
  void didUpdateWidget(covariant _HeroQuickVitalsLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.adventure.health != widget.adventure.health) {
      _hp = widget.adventure.health;
    }
    if (oldWidget.adventure.combatPoints != widget.adventure.combatPoints) {
      _cp = widget.adventure.combatPoints;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _BattleCounter(
            label: 'HP',
            value: _hp,
            color: heroAccent,
            onChanged: (delta) =>
                setState(() => _hp = (_hp + delta).clamp(0, 99)),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _BattleCounter(
            label: 'CP',
            value: _cp,
            color: heroAccent,
            onChanged: (delta) =>
                setState(() => _cp = (_cp + delta).clamp(0, 99)),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 56,
          height: 52,
          child: FilledButton(
            onPressed: () {
              widget.adventure.setHeroHealth(_hp);
              widget.adventure.setHeroPc(_cp);
              widget.onChanged();
            },
            style: FilledButton.styleFrom(
              backgroundColor: heroAccent,
              foregroundColor: Colors.black,
              padding: EdgeInsets.zero,
            ),
            child: const Text(
              'OK',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ],
    );
  }
}

class _DiceBackgroundBand extends StatelessWidget {
  const _DiceBackgroundBand({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      decoration: BoxDecoration(
        color: const Color(0xff202020),
        border: Border.all(color: panelBorderGrey),
        borderRadius: BorderRadius.circular(10),
      ),
      child: child,
    );
  }
}

class MinionAiPanel extends StatelessWidget {
  const MinionAiPanel({
    required this.enemy,
    required this.phase,
    required this.dice,
    required this.adventure,
    required this.rollCount,
    required this.diceToRoll,
    required this.visibleDiceCount,
    required this.maxRolls,
    required this.editMode,
    required this.rerollOneMode,
    required this.editingDieId,
    required this.onRoll,
    required this.onTapDie,
    required this.onSelectFace,
    required this.onValidateEdit,
    required this.onToggleEdit,
    required this.onToggleRerollOne,
    this.hasBlindOnAttacker = false,
    this.hasActiveAttack = false,
    this.onBlindPressed,
    this.onDeselectDie,
    this.aiIntentMessage,
    super.key,
  });

  final EnemyNode enemy;
  final CombatPhase phase;
  final List<GameDie> dice;
  final AdventureState adventure;
  final int rollCount;
  final int diceToRoll;
  final int visibleDiceCount;
  final int maxRolls;
  final bool editMode;
  final bool rerollOneMode;
  final int? editingDieId;
  final VoidCallback onRoll;
  final ValueChanged<GameDie> onTapDie;
  final void Function(GameDie die, int face) onSelectFace;
  final VoidCallback onValidateEdit;
  final VoidCallback onToggleEdit;
  final VoidCallback onToggleRerollOne;
  final bool hasBlindOnAttacker;
  final bool hasActiveAttack;
  final VoidCallback? onBlindPressed;
  final VoidCallback? onDeselectDie;
  final String? aiIntentMessage;

  @override
  Widget build(BuildContext context) {
    final visibleDice = dice.take(visibleDiceCount.clamp(0, 5)).toList();
    final hasRollingDice = visibleDice.any((die) => !die.settled);
    if (!hasRollingDice) {
      visibleDice.sort(_compareDice);
    }
    final hasReservedSettled =
        !hasRollingDice && visibleDice.any((d) => d.settled && d.reserved);
    final editingDie = editingDieId == null
        ? null
        : dice.firstWhere((die) => die.id == editingDieId);
    final isDefensePhase = phase == CombatPhase.hero;
    final intentText = aiIntentMessage?.trim() ?? '';
    return _DiceBackgroundBand(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (intentText.isNotEmpty) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: GameDesign.obsidianBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: enemy.rank.color.withValues(alpha: 0.55),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.psychology_rounded,
                    size: 16,
                    color: enemy.rank.color,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildRollIntentRichText(intentText),
                  ),
                ],
              ),
            ),
          ],
          if (visibleDice.isNotEmpty || isDefensePhase) ...[
            if (visibleDice.isNotEmpty)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: visibleDice.length == 5
                          ? Alignment.center
                          : Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < visibleDice.length; i++) ...[
                            if (i > 0) const SizedBox(width: 10),
                            DieTile(
                              die: visibleDice[i],
                              onTap: !visibleDice[i].settled
                                  ? null
                                  : editMode || rerollOneMode
                                  ? () => onTapDie(visibleDice[i])
                                  : null,
                              highlight:
                                  visibleDice[i].settled &&
                                  (visibleDice[i].reserved ||
                                      editingDieId == visibleDice[i].id),
                              highlightColor: editingDieId == visibleDice[i].id
                                  ? heroAccent
                                  : enemy.rank.color,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (onDeselectDie != null) ...[
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'Deselect AI die',
                      child: InkWell(
                        onTap: hasReservedSettled ? onDeselectDie : null,
                        borderRadius: BorderRadius.circular(10),
                        child: Opacity(
                          opacity: hasReservedSettled ? 1.0 : 0.35,
                          child: Container(
                            height: 50,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xffffb300,
                              ).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(
                                  0xffffb300,
                                ).withValues(alpha: 0.55),
                                width: 1.4,
                              ),
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.layers_clear_rounded,
                                  size: 18,
                                  color: Color(0xffffb300),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Deselect',
                                  style: TextStyle(
                                    color: Color(0xffffd54f),
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            const SizedBox(height: 10),
          ],
          if (visibleDice.isNotEmpty || isDefensePhase) ...[
            if (hasBlindOnAttacker) ...[
              SizedBox(
                height: 46,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: enemy.rank.color,
                    disabledBackgroundColor: enemy.rank.color.withValues(
                      alpha: 0.3,
                    ),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 2,
                  ),
                  onPressed: hasActiveAttack ? onBlindPressed : null,
                  icon: Image.asset(
                    'assets/token/Blind.png',
                    width: 24,
                    height: 24,
                    errorBuilder: (ctx, err, stack) =>
                        const Icon(Icons.visibility_off, size: 20),
                  ),
                  label: const Text(
                    'Blind',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                if (maxRolls > 0) ...[
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(maxRolls, (i) {
                      final isAvailable = i < (maxRolls - rollCount);
                      return Container(
                        width: 20,
                        height: 6,
                        margin: EdgeInsets.only(bottom: i == maxRolls - 1 ? 0 : 4),
                        decoration: BoxDecoration(
                          color: isAvailable
                              ? enemy.rank.color
                              : Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(3),
                          border: isAvailable
                              ? null
                              : Border.all(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  width: 0.5,
                                ),
                          boxShadow: isAvailable
                              ? [
                                  BoxShadow(
                                    color: enemy.rank.color.withValues(alpha: 0.45),
                                    blurRadius: 4,
                                    spreadRadius: 0.5,
                                  ),
                                ]
                              : null,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  flex: 2,
                  child: _SolidRollButton(
                    onPressed: hasBlindOnAttacker && isDefensePhase
                        ? onBlindPressed
                        : (!hasRollingDice &&
                                  rollCount < maxRolls &&
                                  diceToRoll > 0
                              ? onRoll
                              : null),
                    color: (isDefensePhase ||
                            enemy.profileKey == 'naraxus' ||
                            enemy.profileKey == 'ourokhor' ||
                            enemy.rank == EnemyRank.naraxus)
                        ? enemy.rank.color
                        : GameDesign.actionPrimary,
                    child: Text(
                      isDefensePhase
                          ? 'ROLL DEFENSE'
                          : (rollCount == 0 ? 'ROLL ENEMY DICE' : 'REROLL'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                        color: (isDefensePhase ||
                                enemy.profileKey == 'naraxus' ||
                                enemy.profileKey == 'ourokhor' ||
                                enemy.rank == EnemyRank.naraxus)
                            ? (ThemeData.estimateBrightnessForColor(
                                        enemy.rank.color,
                                      ) ==
                                      Brightness.light
                                  ? Colors.black
                                  : Colors.white)
                            : GameDesign.goldText,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 1,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: heroAccent,
                      foregroundColor: Colors.black,
                      minimumSize: const Size(0, GameDesign.buttonHeight),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          GameDesign.buttonRadius,
                        ),
                      ),
                    ),
                    onPressed: onToggleEdit,
                    child: Text(
                      editMode ? 'Stop edit' : 'Edit die',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 1,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: heroAccent,
                      foregroundColor: Colors.black,
                      minimumSize: const Size(0, GameDesign.buttonHeight),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          GameDesign.buttonRadius,
                        ),
                      ),
                    ),
                    onPressed: onToggleRerollOne,
                    child: Text(
                      rerollOneMode ? 'Choose' : 'Reroll die',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (editingDie != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Edit die ${editingDie.id + 1}',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  for (final face in [1, 2, 3, 4, 5, 6])
                    if (face != editingDie.value)
                      InkWell(
                        onTap: () => onSelectFace(editingDie, face),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.white24),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.asset(
                            'assets/dice_faces/face_$face.webp',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: GameDesign.actionPrimary,
                      foregroundColor: GameDesign.goldText,
                      textStyle: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    onPressed: onValidateEdit,
                    child: const Text('Confirm'),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildRollIntentRichText(String raw) {
    final cleaned = raw
        .replaceAll('**Battle phase.**\n', '')
        .replaceAll('**Battle phase.**', '')
        .replaceAll('**', '')
        .replaceAll('_', '')
        .trim();
    final spans = <InlineSpan>[];
    final tokenRegex = RegExp(
      r'\{(die|undef|imparable|dmg):([^}]+)\}|'
      r'\b(rolled|keep|with)\s+([1-6](?:/[1-6])*)|'
      r'(Kept dice:\s*)([1-6](?:/[1-6])*)',
      caseSensitive: false,
    );

    InlineSpan dieImageSpan(int face) {
      return WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Image.asset(
              'assets/dice_faces/face_$face.webp',
              width: 18,
              height: 18,
              fit: BoxFit.contain,
            ),
          ),
        ),
      );
    }

    InlineSpan dieColorSpan(String colorKey) {
      final color = switch (colorKey.toLowerCase()) {
        'white' => Colors.white,
        'yellow' => const Color(0xffffe22d),
        'orange' => const Color(0xffff9f1c),
        'red' => const Color(0xffff4d4d),
        _ => Colors.white70,
      };
      return WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Container(
          width: 16,
          height: 16,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.black54, width: 1),
          ),
        ),
      );
    }

    var cursor = 0;
    for (final match in tokenRegex.allMatches(cleaned)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: cleaned.substring(cursor, match.start)));
      }
      final shortcodeKind = match.group(1)?.toLowerCase();
      final shortcodeArg = match.group(2)?.trim();
      final verb = match.group(3);
      final verbDice = match.group(4);
      final keptPrefix = match.group(5);
      final keptDice = match.group(6);

      if (shortcodeKind == 'die' && shortcodeArg != null) {
        final face = int.tryParse(shortcodeArg);
        if (face != null) {
          spans.add(dieImageSpan(face));
        } else if (shortcodeArg.toLowerCase() == 'any') {
          spans.add(
            const WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 2),
                child: DieValueBadge(value: 6, showValue: false, size: 18),
              ),
            ),
          );
        } else {
          spans.add(dieColorSpan(shortcodeArg));
        }
      } else if ((shortcodeKind == 'undef' ||
              shortcodeKind == 'imparable' ||
              shortcodeKind == 'dmg') &&
          shortcodeArg != null) {
        final val = int.tryParse(shortcodeArg) ?? 0;
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: SizedBox(
                width: 24,
                height: 22,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: DamageBadge(
                    value: val,
                    imparable: shortcodeKind != 'dmg',
                  ),
                ),
              ),
            ),
          ),
        );
      } else if (verb != null && verbDice != null) {
        spans.add(TextSpan(text: '$verb '));
        for (final part in verbDice.split('/')) {
          final face = int.tryParse(part);
          if (face != null) spans.add(dieImageSpan(face));
        }
      } else if (keptPrefix != null && keptDice != null) {
        spans.add(TextSpan(text: keptPrefix));
        for (final part in keptDice.split('/')) {
          final face = int.tryParse(part);
          if (face != null) spans.add(dieImageSpan(face));
        }
      }
      cursor = match.end;
    }
    if (cursor < cleaned.length) {
      spans.add(TextSpan(text: cleaned.substring(cursor)));
    }

    return Text.rich(
      TextSpan(
        style: const TextStyle(
          fontSize: 12,
          color: Colors.white,
          fontWeight: FontWeight.w600,
          height: 1.35,
        ),
        children: spans,
      ),
    );
  }
}

String _aiMessageFor(
  EnemyNode enemy,
  CombatPhase phase,
  List<GameDie> dice,
  int rollCount,
  AdventureState adventure,
  List<GameRecord> historyRecords,
  String lastBattleOutcome,
  String extraDiceOutcome,
  int heroAttackCount,
  int lastHeroAttack,
  int heroAttackTotal, {
  int? blindingLightRoll,
  bool blindingLightZeroDamage = false,
  int blindingLightReducedDamage = 0,
  int blindingLightBaseAttack = 0,
  bool heroCoalTriggered = false,
  bool minionCoalTriggered = false,
  bool heroSilenceActive = false,
  bool minionSilenceActive = false,
}) {
  return switch (phase) {
    CombatPhase.intro => _introAiMessage(adventure, enemy, historyRecords),
    CombatPhase.heroUpkeep => _heroUpkeepAiMessage(
      adventure,
      enemy,
      historyRecords,
      lastBattleOutcome,
      coalTriggered: heroCoalTriggered,
    ),
    CombatPhase.hero => _heroBattleAiMessage(
      enemy,
      adventure,
      historyRecords,
      heroAttackCount,
      lastHeroAttack,
      heroAttackTotal,
      blindingLightRoll: blindingLightRoll,
      blindingLightZeroDamage: blindingLightZeroDamage,
      blindingLightReducedDamage: blindingLightReducedDamage,
      blindingLightBaseAttack: blindingLightBaseAttack,
      heroSilenceActive: heroSilenceActive,
    ),
    CombatPhase.minionUpkeep => _minionUpkeepAiMessage(
      adventure,
      enemy,
      historyRecords,
      lastBattleOutcome,
      extraDiceOutcome,
      coalTriggered: minionCoalTriggered,
    ),
    CombatPhase.minionAttack => _minionAttackAiMessage(
      enemy,
      dice,
      rollCount,
      adventure,
      extraDiceOutcome,
      blindingLightRoll: blindingLightRoll,
      blindingLightZeroDamage: blindingLightZeroDamage,
      blindingLightReducedDamage: blindingLightReducedDamage,
      blindingLightBaseAttack: blindingLightBaseAttack,
      minionSilenceActive: minionSilenceActive,
    ),
  };
}

String _introAiMessage(
  AdventureState adventure,
  EnemyNode enemy,
  List<GameRecord> historyRecords,
) {
  final isFirstEverCombat =
      historyRecords.isEmpty && adventure.defeatedEnemies.isEmpty;
  return [
    _openingAiLines(adventure, enemy, historyRecords),
    if (isFirstEverCombat) '{video:how_to_play}',
  ].join('\n');
}

String _combatIntroLine(AdventureState adventure, EnemyNode enemy) {
  return '**Battle: ${adventure.hero.label} vs ${enemy.label}.**';
}

String _openingAiLines(
  AdventureState adventure,
  EnemyNode enemy,
  List<GameRecord> historyRecords,
) {
  final lines = <String>[_combatIntroLine(adventure, enemy)];
  final runs =
      historyRecords
          .where(
            (record) =>
                record.hero == adventure.hero &&
                record.mode.difficulty == adventure.config.mode.difficulty,
          )
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  if (adventure.config.mode == SurvivalMode.naraxus) {
    if (runs.isEmpty) {
      lines.add(
        '_${adventure.hero.label} enters Naxarus mode for the first time. Can this hero defeat the dragon?_',
      );
    } else if (runs.length == 1) {
      final won = (runs.first.bossHealthRemaining ?? 1) <= 0;
      lines.add(
        won
            ? '_${adventure.hero.label} is challenging Naxarus for the second time. Can the dragon be defeated twice?_'
            : '_${adventure.hero.label} is challenging Naxarus for the second time. Can the dragon fall this time?_',
      );
    } else {
      final wins = runs
          .where((record) => (record.bossHealthRemaining ?? 1) <= 0)
          .length;
      final losses = runs.length - wins;
      final winRate = (wins / runs.length * 100).round();
      lines.add(
        '_${adventure.hero.label} has a $winRate% win rate in Naxarus mode: $wins win(s), $losses defeat(s). Can these stats improve?_',
      );
    }
    return lines.join('\n');
  }

  final encounter = adventure.defeatedEnemies.length + 1;
  if (runs.isEmpty) {
    if (encounter == 1 && enemy.rank == EnemyRank.green) {
      lines.add(
        '_${adventure.hero.label} starts Minion Rush for the first time. Can this hero beat every enemy on the path?_',
      );
    }
  } else if (runs.length == 1) {
    final last = runs.first;
    lines.add(
      '_In ${adventure.config.label}, ${adventure.hero.label} scored ${last.score} points in the last run and defeated ${last.enemiesDefeated} enemy/enemies. Can you do better this time?_',
    );
  } else {
    final averageScore =
        runs.fold<int>(0, (sum, record) => sum + record.score) / runs.length;
    final averageEnemies =
        runs.fold<int>(0, (sum, record) => sum + record.enemiesDefeated) /
        runs.length;
    lines.add(
      '_In ${adventure.config.label}, ${adventure.hero.label} averages ${averageScore.toStringAsFixed(1)} points and ${averageEnemies.toStringAsFixed(1)} defeated enemies. Can you improve the run?_',
    );
  }
  lines.add('This is the ${_ordinal(encounter)} Minion Rush encounter.');
  final whoStarts = _firstCombatPhaseFor(enemy);
  if (whoStarts == CombatPhase.heroUpkeep) {
    lines.add(
      '**${adventure.hero.label} starts first!** (${enemy.label} has ${enemy.health} HP, ${enemy.combatPoints} CP and ${enemy.alterations.length} token(s)).',
    );
  } else {
    lines.add(
      '**${enemy.label} starts first!** (${enemy.health} HP, ${enemy.combatPoints} CP and ${enemy.alterations.length} token(s)).',
    );
  }
  return lines.join('\n');
}

String _ordinal(int value) {
  if (value % 100 >= 11 && value % 100 <= 13) {
    return '${value}th';
  }
  return switch (value % 10) {
    1 => '${value}st',
    2 => '${value}nd',
    3 => '${value}rd',
    _ => '${value}th',
  };
}

String _heroUpkeepAiMessage(
  AdventureState adventure,
  EnemyNode enemy,
  List<GameRecord> historyRecords,
  String lastBattleOutcome, {
  bool coalTriggered = false,
}) {
  final tokenSummary = _tokenUpkeepSummary(
    owner: adventure.hero.label,
    tokens: adventure.alterations,
    isHero: true,
    currentCp: adventure.combatPoints,
  );
  final hasCoal4 = adventure.alterations.where(_isCoalToken).length >= 4;
  final coalSpent = coalTriggered || (hasCoal4 && adventure.combatPoints < 15);
  final lines = <String>[
    if (lastBattleOutcome.isNotEmpty) lastBattleOutcome,
    '**Upkeep of ${adventure.hero.label}.**',
    if (coalSpent)
      '4 Coal tokens removed: upkeep CP gain reduced by 1 (0 CP gained). ${adventure.hero.label} remains at ${adventure.combatPoints} CP.'
    else if (adventure.combatPoints >= 15)
      '${adventure.hero.label} is at maximum CP (15 CP) and gains no more CP.'
    else
      '${adventure.hero.label} gains 1 CP and is now at ${adventure.combatPoints} CP.',
    if (tokenSummary.isNotEmpty) tokenSummary,
    if (!adventure.alterations.contains('Commotion'))
      '${adventure.hero.label} should draw 1 card before the battle phase.',
  ];
  return lines.join('\n');
}

String _minionUpkeepAiMessage(
  AdventureState adventure,
  EnemyNode enemy,
  List<GameRecord> historyRecords,
  String lastBattleOutcome,
  String extraDiceOutcome, {
  bool coalTriggered = false,
}) {
  final tokenSummary = _tokenUpkeepSummary(
    owner: enemy.label,
    tokens: enemy.alterations,
    isHero: false,
    currentCp: enemy.combatPoints,
  );
  final isNaxOrViseer =
      enemy.profileKey == 'naraxus' ||
      enemy.profileKey == 'ourokhor' ||
      enemy.profileKey == 'viseer';
  final hasCoal4 = enemy.alterations.where(_isCoalToken).length >= 4;
  final coalSpent = (coalTriggered || hasCoal4) && !isNaxOrViseer;
  final lines = <String>[
    if (lastBattleOutcome.isNotEmpty) lastBattleOutcome,
    '**Upkeep of ${enemy.label}.**',
    if (enemy.profileKey == 'vert-vert-014')
      extraDiceOutcome.isEmpty
          ? 'Druid passive: roll 1 {die:any} to discover the active form. The next phase is locked until this roll is done.'
          : extraDiceOutcome,
    if (coalSpent)
      '4 Coal tokens removed: upkeep CP gain reduced by 1 (0 CP gained). ${enemy.label} remains at ${enemy.combatPoints} CP.'
    else if (!isNaxOrViseer)
      '${enemy.label} gains 1 CP and is now at ${enemy.combatPoints} CP.',
    if (tokenSummary.isNotEmpty) tokenSummary,
  ];
  return lines.join('\n');
}

String _heroBattleAiMessage(
  EnemyNode enemy,
  AdventureState adventure,
  List<GameRecord> historyRecords,
  int heroAttackCount,
  int lastHeroAttack,
  int heroAttackTotal, {
  int? blindingLightRoll,
  bool blindingLightZeroDamage = false,
  int blindingLightReducedDamage = 0,
  int blindingLightBaseAttack = 0,
  bool heroSilenceActive = false,
}) {
  final intro = heroAttackCount == 0
      ? '_${adventure.hero.label} enters the fight. How much damage will the first attack deal?_'
      : heroAttackCount == 1
      ? 'The first attack dealt $lastHeroAttack damage. Can ${adventure.hero.label} do better?'
      : '${adventure.hero.label} averages ${(heroAttackTotal / heroAttackCount).toStringAsFixed(1)} damage per attack. Can this turn beat that?';
  final isZeroDamage = blindingLightZeroDamage || blindingLightRoll == 1;
  return [
    '**Battle phase.**',
    intro,
    '${enemy.label} is waiting for the hero attack result.',
    if (!isZeroDamage)
      'If the attack is defendable, roll ${enemy.label} defense.',
    if (adventure.alterations.contains('Silence') || heroSilenceActive)
      'Silence is active: ${adventure.hero.label} cannot validate Small or Large Straights this turn (micro suites allowed).',
    if (adventure.alterations.any(_isBarbedVineAlteration))
      'Barbed Vine is active: each roll attempt beyond the first inflicts 1 counter damage on ${adventure.hero.label}.',
    if (adventure.alterations.any(_isConstrictAlteration))
      'Constrict is active: each roll attempt beyond the first costs ${adventure.hero.label} 1 CP. Rolling stops at 0 CP.',
    if (blindingLightRoll != null)
      if (isZeroDamage)
        'Blinding Light (D6: 1): ${adventure.hero.label}\'s Offensive Ability fails to activate! 0 damage dealt.'
      else if (blindingLightRoll == 2 || blindingLightRoll == 3)
        'Blinding Light (D6: $blindingLightRoll): ${adventure.hero.label}\'s attack damage is reduced by half (-$blindingLightReducedDamage). Net attack: ${(blindingLightBaseAttack - blindingLightReducedDamage).clamp(0, 99)}.'
      else
        'Blinding Light (D6: $blindingLightRoll): ${adventure.hero.label}\'s attack applies at full strength ($blindingLightBaseAttack damage).'
    else if (adventure.alterations.any(
      (t) =>
          _normalizeTokenKey(t) == 'blindinglight' ||
          _normalizeTokenKey(t) == 'lumiereaveuglante',
    ))
      'Blinding Light is active: ${adventure.hero.label} must roll 1 D6 on attack (1 = fails, 2-3 = 1/2 damage, 4-6 = full damage).',
  ].join('\n');
}

String _minionAttackAiMessage(
  EnemyNode enemy,
  List<GameDie> dice,
  int rollCount,
  AdventureState adventure,
  String extraDiceOutcome, {
  int? blindingLightRoll,
  bool blindingLightZeroDamage = false,
  int blindingLightReducedDamage = 0,
  int blindingLightBaseAttack = 0,
  bool minionSilenceActive = false,
}) {
  final rolled = dice.where((die) => die.value != null).toList();
  if (enemy.profileKey == 'naraxus') {
    return _naraxusAiMessage(enemy, rolled, adventure, extraDiceOutcome);
  }
  final hasBarbedVine = enemy.alterations.any(_isBarbedVineAlteration);
  final hasConstrict = enemy.alterations.any(_isConstrictAlteration);
  final hasParlay = enemy.alterations.any(
    (t) =>
        _normalizeTokenKey(t) == 'parlay' ||
        _normalizeTokenKey(t) == 'pourparlers',
  );
  final hasBlindingLight = enemy.alterations.any(
    (t) =>
        _normalizeTokenKey(t) == 'blindinglight' ||
        _normalizeTokenKey(t) == 'lumiereaveuglante',
  );
  final isZeroDamage =
      blindingLightZeroDamage || blindingLightRoll == 1 || hasParlay;

  if (enemy.health <= 0) {
    return '${enemy.label} was defeated by Barbed Vine counter damage!';
  }

  String? blindingLightNote;
  if (blindingLightRoll != null) {
    if (isZeroDamage) {
      blindingLightNote =
          'Blinding Light (D6: 1): Offensive Ability fails to activate! 0 damage dealt.';
    } else if (blindingLightRoll == 2 || blindingLightRoll == 3) {
      final netDmg = (blindingLightBaseAttack - blindingLightReducedDamage)
          .clamp(0, 99);
      blindingLightNote =
          'Blinding Light (D6: $blindingLightRoll): Attack damage is reduced by half (-$blindingLightReducedDamage). Net attack: $netDmg.';
    } else {
      blindingLightNote =
          'Blinding Light (D6: $blindingLightRoll): Attack applies at full strength ($blindingLightBaseAttack damage).';
    }
  } else if (hasBlindingLight) {
    blindingLightNote =
        'Afflicted by Blinding Light: must roll 1 D6 on attack (1 = fails, 2-3 = 1/2 damage, 4-6 = full damage).';
  }

  final parlayPrefix = hasParlay
      ? 'Afflicted by Parlay: All attack damage is negated (0 dmg). Do NOT aim for damage! Aim for an attack that grants a positive status token to the minion or inflicts a status token on the hero!\n'
      : '';

  if (rollCount == 0 || rolled.isEmpty) {
    final blPrefix = blindingLightNote != null ? '$blindingLightNote\n' : '';
    final constrictPrefix = hasConstrict
        ? 'Afflicted by Constrict: each reroll beyond the first costs 1 CP. I stop if I reach 0 CP or max damage.\n'
        : '';
    final attackName = enemy.attacks.isNotEmpty
        ? enemy.attacks.first
        : enemy.label;
    if (enemy.attackPlan.style == MinionAttackStyle.suite) {
      final hasMicro = _suiteDamage(enemy, 3) != null;
      final minSuiteLabel = hasMicro ? 'micro suite' : 'small suite';
      return 'I use $attackName.\n'
          '$parlayPrefix'
          '$blPrefix'
          '${hasBarbedVine ? 'Afflicted by Barbed Vine: I will stop rolling as soon as a suite is validated to avoid counter damage.\n' : ''}'
          '$constrictPrefix'
          'First target: $minSuiteLabel. If it succeeds, ${hasBarbedVine ? 'I will stop immediately.' : 'I will try to improve.'}';
    }
    return 'I use $attackName.\n'
        '$parlayPrefix'
        '$blPrefix'
        '${hasBarbedVine ? 'Afflicted by Barbed Vine: I will stop rolling as soon as an attack is validated to avoid counter damage.\n' : ''}'
        '$constrictPrefix'
        'First target: ${hasParlay ? 'an attack with status tokens (positive/negative).' : 'the smallest valid symbol attack.'}';
  }

  final values = rolled.map((die) => die.value!).toList()..sort();
  final kept =
      rolled.where((die) => die.reserved).map((die) => die.value!).toList()
        ..sort();

  _AttackDamage? adjustDamage(_AttackDamage? raw) {
    if (raw == null) return null;
    if (isZeroDamage) {
      return const _AttackDamage(0);
    }
    if (blindingLightRoll == 2 || blindingLightRoll == 3) {
      final reduced = (raw.value / 2.0).ceil();
      return _AttackDamage(
        (raw.value - reduced).clamp(0, 99),
        imparable: raw.imparable,
      );
    }
    return raw;
  }

  final blLine = blindingLightNote != null ? '\n$blindingLightNote' : '';

  if (enemy.attackPlan.style == MinionAttackStyle.suite) {
    final hasMicro = _suiteDamage(enemy, 3) != null;
    final isSilenced =
        minionSilenceActive ||
        enemy.alterations.any((t) => _normalizeTokenKey(t) == 'silence');
    final decision = MinionDiceEngine.chooseSuiteHold(
      dice,
      limitTo3: isSilenced,
      minLength: hasMicro ? 3 : 4,
    );
    final best = _bestSuiteLength(values);
    final rollLabel = _rollLabel(rollCount);

    if (isSilenced) {
      if (best >= 3 && hasMicro) {
        final damage = adjustDamage(_suiteDamage(enemy, 3, adventure: adventure));
        final suiteBlockedNote = best >= 4
            ? 'Silence is active: Small/Large suite blocked, micro suite validated with ${_bestSuiteValues(values, 3).join('/')}.'
            : 'Silence is active: micro suite validated with ${_bestSuiteValues(values, 3).join('/')}.';
        if (hasBarbedVine && rollCount < 3) {
          return 'On my $rollLabel roll, $suiteBlockedNote\n'
              'Afflicted by Barbed Vine, I stop my attack rolls here to avoid taking counter damage.$blLine\n'
              '${_defenseInstruction(adventure, damage)}';
        }
        return rollCount >= 3
            ? 'After my 3 attack rolls, $suiteBlockedNote$blLine\n'
                  '${_defenseInstruction(adventure, damage)}'
            : 'On my $rollLabel roll, $suiteBlockedNote$blLine\n'
                  'I keep ${kept.take(3).join('/')} (capped at micro suite by Silence).';
      }
      final silenceReason = hasMicro
          ? 'Silence is active: Small and Large suites are blocked (only micro suite allowed).'
          : 'Silence is active: Small and Large suites are blocked (no valid suite allowed).';
      return '$silenceReason$blLine\n'
          'On my $rollLabel roll, I deal no damage yet.'
          '${hasBarbedVine ? '\nAfflicted by Barbed Vine: rerolling will inflict 1 counter damage on me.' : ''}\n'
          '${decision.reason}\n'
          'Kept dice: ${kept.isEmpty ? 'nothing' : kept.take(3).join('/')}.';
    }

    if (best >= 5 && _suiteDamage(enemy, 5) != null) {
      final damage = adjustDamage(_suiteDamage(enemy, 5, adventure: adventure));
      if (hasBarbedVine && rollCount < 3) {
        return 'On my $rollLabel roll, large suite validated with ${_bestSuiteValues(values, 5).join('/')}.\n'
            'Afflicted by Barbed Vine, I stop my attack rolls here to avoid taking counter damage.$blLine\n'
            '${_defenseInstruction(adventure, damage)}';
      }
      return rollCount >= 3
          ? 'After my 3 attack rolls, large suite validated with ${_bestSuiteValues(values, 5).join('/')}.$blLine\n'
                '${_defenseInstruction(adventure, damage)}'
          : 'On my $rollLabel roll, large suite validated with ${_bestSuiteValues(values, 5).join('/')}.$blLine\n'
                'The resolution line is ready; I can still try to improve if one roll remains.';
    }
    if (best >= 4 && _suiteDamage(enemy, 4) != null) {
      final damage = adjustDamage(_suiteDamage(enemy, 4, adventure: adventure));
      if (hasBarbedVine && rollCount < 3) {
        return 'On my $rollLabel roll, small suite validated with ${_bestSuiteValues(values, 4).join('/')}.\n'
            'Afflicted by Barbed Vine, I stop my attack rolls here to avoid taking counter damage.$blLine\n'
            '${_defenseInstruction(adventure, damage)}';
      }
      return rollCount >= 3
          ? 'After my 3 attack rolls, small suite validated with ${_bestSuiteValues(values, 4).join('/')}.$blLine\n'
                '${_defenseInstruction(adventure, damage)}'
          : 'On my $rollLabel roll, small suite validated with ${_bestSuiteValues(values, 4).join('/')}.$blLine\n'
                'I can hit, then try to improve if one roll remains.';
    }
    if (best >= 3 && hasMicro) {
      final damage = adjustDamage(_suiteDamage(enemy, 3, adventure: adventure));
      if (hasBarbedVine && rollCount < 3) {
        return 'On my $rollLabel roll, micro suite validated with ${_bestSuiteValues(values, 3).join('/')}.\n'
            'Afflicted by Barbed Vine, I stop my attack rolls here to avoid taking counter damage.$blLine\n'
            '${_defenseInstruction(adventure, damage)}';
      }
      return rollCount >= 3
          ? 'After my 3 attack rolls, micro suite validated with ${_bestSuiteValues(values, 3).join('/')}.$blLine\n'
                '${_defenseInstruction(adventure, damage)}'
          : 'On my $rollLabel roll, micro suite validated.$blLine\n'
                'I keep ${kept.join('/')} and can keep rolling to improve.';
    }
    if (rollCount >= 3) {
      final failOutcome = MinionPassiveResolver.resolveOffensiveFailure(
        enemy: enemy,
        hasValidAttack: false,
        rollPhaseFinished: true,
      );
      if (failOutcome.triggered) {
        final lines = <String>[
          'After my 3 attack rolls, no valid suite was made.$blLine',
          ...failOutcome.notes,
        ];
        if (failOutcome.damage > 0) {
          lines.add(
            _defenseInstruction(
              adventure,
              _AttackDamage(
                failOutcome.damage,
                imparable: failOutcome.undefendable,
              ),
            ),
          );
        }
        return lines.join('\n');
      }
      return 'After my 3 attack rolls, no valid suite was made.$blLine';
    }
    return 'On my $rollLabel roll, I deal no damage yet.'
        '${hasBarbedVine ? '\nAfflicted by Barbed Vine: rerolling will inflict 1 counter damage on me.' : ''}$blLine\n'
        '${decision.reason}\n'
        'Kept dice: ${kept.isEmpty ? 'nothing' : kept.join('/')}.';
  }

  final isSingleRollBoss = enemy.profileKey == 'ourokhor';
  final maxSymbolRolls = isSingleRollBoss ? 1 : 3;

  final rawSymbolDamage = _bestSymbolAttackDamage(
    enemy,
    dice,
    includeFallbackZero: rollCount >= maxSymbolRolls,
  );
  final symbolDamage = rawSymbolDamage != null
      ? adjustDamage(rawSymbolDamage)
      : null;
  final hasMetSymbolGoal = enemy.attackPlan.goals.any(
    (g) => (g.white + g.yellow + g.red) > 0 && _symbolGoalMetDice(dice, g),
  );
  final rollLabel = _rollLabel(rollCount);
  if (rollCount >= maxSymbolRolls) {
    if (symbolDamage == null && hasMetSymbolGoal) {
      return 'Attack is validated with ${_reservedDiceText(dice)}.$blLine'
          '${extraDiceOutcome.isNotEmpty ? '\n$extraDiceOutcome' : ''}';
    }
    if (symbolDamage == null) {
      final failOutcome = MinionPassiveResolver.resolveOffensiveFailure(
        enemy: enemy,
        hasValidAttack: false,
        rollPhaseFinished: true,
      );
      if (failOutcome.triggered) {
        final lines = <String>[
          isSingleRollBoss
              ? 'After my attack roll, no valid attack combination was made.$blLine'
              : 'After my 3 attack rolls, no valid attack combination was made.$blLine',
          ...failOutcome.notes,
        ];
        if (failOutcome.damage > 0) {
          lines.add(
            _defenseInstruction(
              adventure,
              _AttackDamage(
                failOutcome.damage,
                imparable: failOutcome.undefendable,
              ),
            ),
          );
        }
        return lines.join('\n');
      }
      return isSingleRollBoss
          ? 'After my attack roll, no valid attack combination was made.$blLine'
          : 'After my 3 attack rolls, no valid attack combination was made.$blLine';
    }
    return isSingleRollBoss
        ? 'Attack is validated with ${_reservedDiceText(dice)}.$blLine\n'
            '${_defenseInstruction(adventure, symbolDamage)}'
        : 'After my 3 attack rolls, the attack is validated with ${_reservedDiceText(dice)}.$blLine\n'
            '${_defenseInstruction(adventure, symbolDamage)}';
  }
  if (symbolDamage != null || hasMetSymbolGoal) {
    if (hasBarbedVine) {
      return 'On my $rollLabel roll, attack is validated with ${_reservedDiceText(dice)}.\n'
          'Afflicted by Barbed Vine, I stop my attack rolls here to avoid taking counter damage.$blLine'
          '${symbolDamage != null ? '\n${_defenseInstruction(adventure, symbolDamage)}' : ''}';
    }
    return 'On my $rollLabel roll, the attack is validated with ${_reservedDiceText(dice)}.$blLine\n'
        'I can hit, or try to improve if a roll remains.'
        '${symbolDamage != null ? '\n${_defenseInstruction(adventure, symbolDamage)}' : ''}';
  }
  final symbolDecision = MinionDiceEngineSymbols.chooseSymbolHold(
    dice: dice,
    goals: enemy.attackPlan.goals,
    enemy: enemy,
  );
  return kept.isEmpty
      ? 'On my $rollLabel roll, I deal no damage yet.${hasBarbedVine ? '\nAfflicted by Barbed Vine: rerolling will inflict 1 counter damage on me.' : ''}$blLine\n${symbolDecision.reason.isNotEmpty ? symbolDecision.reason : 'I reroll toward the first attack.'}'
      : 'On my $rollLabel roll, I keep ${kept.join('/')}.${hasBarbedVine ? '\nAfflicted by Barbed Vine: rerolling will inflict 1 counter damage on me.' : ''}$blLine\n${symbolDecision.reason}';
}

String minionAttackAiMessage(
  EnemyNode enemy,
  List<GameDie> dice,
  int rollCount,
  AdventureState adventure,
  String extraDiceOutcome, {
  int? blindingLightRoll,
  bool blindingLightZeroDamage = false,
  int blindingLightReducedDamage = 0,
  int blindingLightBaseAttack = 0,
  bool minionSilenceActive = false,
}) => _minionAttackAiMessage(
  enemy,
  dice,
  rollCount,
  adventure,
  extraDiceOutcome,
  blindingLightRoll: blindingLightRoll,
  blindingLightZeroDamage: blindingLightZeroDamage,
  blindingLightReducedDamage: blindingLightReducedDamage,
  blindingLightBaseAttack: blindingLightBaseAttack,
  minionSilenceActive: minionSilenceActive,
);

String _defenseInstruction(AdventureState adventure, _AttackDamage? damage) {
  if (damage == null || damage.value <= 0) {
    return 'No damage is dealt.';
  }
  if (damage.imparable) {
    return 'No defense roll: this attack is undefendable. Defensive cards may still reduce the damage.';
  }
  return '${adventure.hero.label} should perform a defense roll.';
}

String _rollLabel(int rollCount) {
  return switch (rollCount) {
    1 => 'first',
    2 => 'second',
    3 => 'third and final',
    _ => '${rollCount}th',
  };
}

List<int> _bestSuiteValues(List<int> values, int length) {
  final unique = values.toSet();
  final suites = switch (length) {
    5 => const [
      [1, 2, 3, 4, 5],
      [2, 3, 4, 5, 6],
    ],
    4 => const [
      [1, 2, 3, 4],
      [2, 3, 4, 5],
      [3, 4, 5, 6],
    ],
    _ => const [
      [1, 2, 3],
      [2, 3, 4],
      [3, 4, 5],
      [4, 5, 6],
    ],
  };
  return suites.firstWhere(
    (suite) => suite.every(unique.contains),
    orElse: () => const [],
  );
}

String _reservedDiceText(List<GameDie> dice) {
  final values =
      dice
          .where((die) => die.reserved && die.value != null)
          .map((die) => die.value!)
          .toList()
        ..sort();
  return values.isEmpty ? 'none' : values.join('/');
}

String _naraxusAiMessage(
  EnemyNode enemy,
  List<GameDie> rolled,
  AdventureState adventure,
  String extraDiceOutcome,
) {
  final isOurokhor = enemy.profileKey == 'ourokhor';
  if (rolled.isEmpty || rolled.first.value == null) {
    return 'Roll 1 {die:any} to choose the boss attack.';
  }
  final value = rolled.first.value!;
  if (isOurokhor) {
    return switch (value) {
      1 => '{die:1} Venomous Spit',
      2 => '{die:2} Toxic Miasma',
      3 =>
        '{die:3} Corrosive Maw — roll 4 extra dice below.'
            '${extraDiceOutcome.isEmpty ? '' : '\n$extraDiceOutcome'}',
      4 => '{die:4} Constricting Coil',
      5 => '{die:5} Shedding & Slough',
      6 =>
        '{die:6} Apocalyptic Surge — roll 1 extra die below (5-6 triggers Shedding & Slough).'
            '${extraDiceOutcome.isEmpty ? '' : '\n$extraDiceOutcome'}',
      _ => 'Ourokhor coils and waits.',
    };
  }
  return switch (value) {
    1 => '{die:1} Swoop',
    2 => '{die:2} Ember Spark',
    3 =>
      '{die:3} Gashing Bite — roll 4 extra dice below.'
          '${extraDiceOutcome.isEmpty ? '' : '\n$extraDiceOutcome'}',
    4 => '{die:4} Hoarding',
    5 => '{die:5} Thundering Roar',
    6 =>
      "{die:6} Dragon's Might — roll 1 extra die below (5-6 adds Swoop)."
          '${extraDiceOutcome.isEmpty ? '' : '\n$extraDiceOutcome'}',
    _ => 'Naxarus waits.',
  };
}

_AttackDamage? _bestSymbolAttackDamage(
  EnemyNode enemy,
  List<GameDie> dice, {
  bool includeFallbackZero = false,
}) {
  if (enemy.attackPlan.style != MinionAttackStyle.symbols) {
    return null;
  }
  _AttackDamage? result;
  for (final goal in enemy.attackPlan.goals) {
    if (!includeFallbackZero && (goal.white + goal.yellow + goal.red == 0)) {
      continue;
    }
    if (_symbolGoalMetDice(dice, goal)) {
      result = _damageForSymbolGoal(enemy, goal);
    }
  }
  return result;
}

bool _symbolGoalMetDice(List<GameDie> dice, SymbolGoal goal) {
  final counts = <DieSymbol, int>{};
  for (final die in dice) {
    final symbol = die.symbol;
    if (symbol != null) {
      counts[symbol] = (counts[symbol] ?? 0) + 1;
    }
  }
  final w = counts[DieSymbol.white] ?? 0;
  final y = counts[DieSymbol.yellow] ?? 0;
  final r = counts[DieSymbol.red] ?? 0;
  final eff = goal.effect;
  if (eff != null && eff.orWhiteOrange && (goal.white > 0 || goal.yellow > 0)) {
    final matchW = goal.white > 0 && w >= goal.white;
    final matchY = goal.yellow > 0 && y >= goal.yellow;
    final matchR = goal.red == 0 || r >= goal.red;
    return (matchW || matchY) && matchR;
  }
  if (eff != null && eff.orOrangeRed && (goal.yellow > 0 || goal.red > 0)) {
    final matchY = goal.yellow > 0 && y >= goal.yellow;
    final matchR = goal.red > 0 && r >= goal.red;
    final matchW = goal.white == 0 || w >= goal.white;
    return (matchY || matchR) && matchW;
  }
  return w >= goal.white && y >= goal.yellow && r >= goal.red;
}

int _bestSuiteLength(List<int> values) {
  final unique = values.toSet();
  for (final suite in const [
    [1, 2, 3, 4, 5],
    [2, 3, 4, 5, 6],
    [1, 2, 3, 4],
    [2, 3, 4, 5],
    [3, 4, 5, 6],
    [1, 2, 3],
    [2, 3, 4],
    [3, 4, 5],
    [4, 5, 6],
  ]) {
    if (suite.every(unique.contains)) {
      return suite.length;
    }
  }
  return 0;
}

class ManualExtraDicePhasePanel extends StatefulWidget {
  const ManualExtraDicePhasePanel({
    this.title = 'Extra dice phase',
    this.initialDiceCount = 1,
    this.accent = const Color(0xff8f43ff),
    this.autoRoll = false,
    this.isHexed = false,
    this.onChanged,
    super.key,
  });

  final String title;
  final int initialDiceCount;
  final Color accent;
  final bool autoRoll;
  final bool isHexed;
  final ValueChanged<List<GameDie>>? onChanged;

  @override
  State<ManualExtraDicePhasePanel> createState() =>
      _ManualExtraDicePhasePanelState();
}

class _ManualExtraDicePhasePanelState extends State<ManualExtraDicePhasePanel> {
  final _random = Random();
  late final List<GameDie> _dice = List.generate(
    6,
    (index) => GameDie(id: index)..isHexed = widget.isHexed,
  );
  late int _diceToRoll;
  int _rollCount = 0;
  bool _editMode = false;
  bool _rerollMode = false;
  bool _animationPending = false;
  int? _editingDieId;

  @override
  void initState() {
    super.initState();
    _diceToRoll = widget.initialDiceCount.clamp(0, 5);
    if (widget.autoRoll && _diceToRoll > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _rollVisibleDice());
    }
  }

  @override
  void didUpdateWidget(covariant ManualExtraDicePhasePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialDiceCount != widget.initialDiceCount ||
        oldWidget.title != widget.title) {
      _diceToRoll = widget.initialDiceCount.clamp(0, 5);
      _rollCount = 0;
      _editMode = false;
      _rerollMode = false;
      _animationPending = false;
      _editingDieId = null;
      for (final die in _dice) {
        die
          ..value = null
          ..settled = true
          ..reserved = false
          ..isHexed = widget.isHexed;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleDice = _dice.take(_diceToRoll.clamp(0, 5)).toList();
    final hasRollingDice = visibleDice.any((die) => !die.settled);
    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: TextStyle(
                    color: widget.accent,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              DropdownButton<int>(
                value: _diceToRoll,
                items: [0, 1, 2, 3, 4, 5]
                    .map(
                      (count) => DropdownMenuItem(
                        value: count,
                        child: Text('$count dice'),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _diceToRoll = value);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              for (final die in visibleDice)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: DieTile(
                    die: die,
                    onTap: die.settled ? () => _tapDie(die) : null,
                    compact: true,
                    highlight: die.reserved || _editingDieId == die.id,
                    highlightColor: _editingDieId == die.id
                        ? heroAccent
                        : die.reserved
                        ? widget.accent
                        : null,
                  ),
                ),
            ],
          ),
          if (_editingDieId != null) ...[
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              children: [
                for (var face = 1; face <= 6; face++)
                  InkWell(
                    onTap: () {
                      setState(() {
                        _dice.firstWhere((die) => die.id == _editingDieId)
                          ..value = face
                          ..settled = true;
                        _editingDieId = null;
                        _editMode = false;
                      });
                      widget.onChanged?.call(
                        _dice.take(_diceToRoll.clamp(0, 5)).toList(),
                      );
                    },
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white10,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.white24),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/dice_faces/face_$face.webp',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: _SolidRollButton(
                  color: widget.accent,
                  onPressed: _diceToRoll <= 0 || hasRollingDice
                      ? null
                      : _rollVisibleDice,
                  child: Text(
                    _rollCount == 0 ? 'Roll' : 'Reroll',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 1,
                child: FilledButton(
                  onPressed: () => setState(() {
                    _editMode = !_editMode;
                    _rerollMode = false;
                    _editingDieId = null;
                  }),
                  style: FilledButton.styleFrom(
                    backgroundColor: heroAccent,
                    foregroundColor: Colors.black,
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  child: Text(
                    _editMode ? 'Stop edit' : 'Edit die',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 1,
                child: FilledButton(
                  onPressed: () => setState(() {
                    _rerollMode = !_rerollMode;
                    _editMode = false;
                    _editingDieId = null;
                  }),
                  style: FilledButton.styleFrom(
                    backgroundColor: heroAccent,
                    foregroundColor: Colors.black,
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  child: Text(
                    _rerollMode ? 'Cancel' : 'Reroll die',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _rollVisibleDice() {
    final rolledIds = <int>[];
    setState(() {
      final visibleDice = _dice.take(_diceToRoll.clamp(0, 5)).toList();
      _animationPending =
          combatDiceAnimationSeconds > 0 && visibleDice.isNotEmpty;
      for (final die in visibleDice) {
        die.value = _random.nextInt(6) + 1;
        die.settled = !_animationPending;
        die.rollTick++;
        die.isHexed = widget.isHexed;
        rolledIds.add(die.id);
      }
      _rollCount++;
    });
    _notifyAfterAnimation(rolledIds);
  }

  void _notifyAfterAnimation(List<int> rolledIds) {
    if (!_animationPending) {
      widget.onChanged?.call(_dice.take(_diceToRoll.clamp(0, 5)).toList());
      return;
    }
    Future<void>.delayed(
      Duration(seconds: combatDiceAnimationSeconds.clamp(1, 5).toInt()),
      () {
        if (!mounted) {
          return;
        }
        setState(() {
          for (final die in _dice.where((die) => rolledIds.contains(die.id))) {
            die.settled = true;
          }
          _animationPending = _dice.any((die) => !die.settled);
        });
        if (!_animationPending) {
          widget.onChanged?.call(_dice.take(_diceToRoll.clamp(0, 5)).toList());
        }
      },
    );
  }

  void _tapDie(GameDie die) {
    setState(() {
      if (_editMode) {
        _editingDieId = die.id;
        return;
      }
      if (_rerollMode) {
        die.value = _random.nextInt(6) + 1;
        die.settled = combatDiceAnimationSeconds <= 0;
        die.rollTick++;
        die.isHexed = widget.isHexed;
        _rerollMode = false;
        _animationPending = !die.settled;
        _notifyAfterAnimation([die.id]);
        return;
      }
      if (_rollCount > 0) {
        die.reserved = !die.reserved;
      }
    });
  }
}

/// Harmonized summary for an attack that triggers an additional dice roll.
///
/// Layout (lines that apply are shown in order; absent lines are skipped):
/// - L1: triggering attack's success dice ([SymbolGoalView]) + the attack's
///   direct result (damage) when the action itself deals damage before the
///   roll (e.g. Disciple "AbnÃ©gation" 5 undefendable).
/// - L2: the roll instruction ([MinionExtraRoll.rollText]) + a cube icon.
/// - L3-5: one [_ResultLine] per [ExtraRollOutcome] (face symbol on the left,
///   badges/label on the right). `face: any` uses a cube icon as the marker.
/// - L6: optional final effect ([MinionExtraRoll.finalText]) inside a
///   [_PassiveNote], rendered via [InlineTokenText] so token names become
///   images.
///
/// Replaces the previous hard-coded per-`profileKey` branches (Roc, Oni,
/// Mage de l'Entropie, Mage Lezard, Homme Lezard, Disciple, Yokai) with a
/// single data-driven renderer. The runtime resolution
/// (`_resolveExtraDicePhase`, keyed on `profileKey`) is untouched.
class _ExtraRollAttackSummary extends StatelessWidget {
  const _ExtraRollAttackSummary({
    required this.enemy,
    required this.goal,
    required this.extraRoll,
    required this.color,
    this.actionAlign = 'left',
    this.directDamage,
    this.directUndefendable = false,
    this.passiveNote,
  });

  final EnemyNode enemy;
  final SymbolGoal goal;
  final MinionExtraRoll extraRoll;
  final Color color;
  final String actionAlign;

  /// Direct damage dealt by the triggering attack itself (before the extra
  /// roll), shown on L1. Null when the attack's only effect is the roll.
  final _AttackDamage? directDamage;

  /// Whether [directDamage] is undefendable.
  final bool directUndefendable;

  /// Optional passive note appended after the summary (e.g. Roc's "if the
  /// offensive roll fails, deal 1 undefendable damage").
  final Widget? passiveNote;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];

    // L1: success dice + direct result.
    final result = <Widget>[];
    if (directDamage != null) {
      result.add(
        DamageBadge(value: directDamage!.value, imparable: directUndefendable),
      );
    }
    children.add(
      _AttackResultLine(goal: goal, result: result, align: actionAlign),
    );

    // L2: roll instruction with the die image inlined where `{die}` appears.
    if (extraRoll.rollText.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: _RollTextWithDie(
            text: extraRoll.rollText,
            align: extraRoll.align,
          ),
        ),
      );
    }

    if (extraRoll.displayRows.isNotEmpty) {
      for (final row in extraRoll.displayRows) {
        children.add(_ExtraRollDisplayRow(row: row, color: color));
      }
    } else {
      // L3-5: one line per outcome.
      for (final outcome in extraRoll.outcomes) {
        children.add(_buildOutcomeLine(outcome));
      }

      // L6: final effect note (attack continuation, not a passive).
      final finalText = extraRoll.finalText;
      if (finalText != null && finalText.isNotEmpty) {
        children.add(const SizedBox(height: 6));
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Align(
              alignment: extraRoll.align == 'center'
                  ? Alignment.center
                  : Alignment.centerLeft,
              child: InlineTokenText(
                finalText,
                color: color,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xffcbd8cc),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        );
      }
    }

    // Appended passive note (kept from the legacy branch, e.g. Roc).
    if (passiveNote != null) {
      children.add(const SizedBox(height: 6));
      children.add(passiveNote!);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  Widget _buildOutcomeLine(ExtraRollOutcome outcome) {
    final badges = <Widget>[];

    // Label text (may contain token names â†’ InlineTokenText).
    final label = outcome.label;
    if (label != null && label.isNotEmpty) {
      badges.add(
        InlineTokenText(
          label,
          color: color,
          style: const TextStyle(fontSize: 12, color: Color(0xffcbd8cc)),
        ),
      );
    }
    if (outcome.damage > 0) {
      badges.add(
        DamageBadge(value: outcome.damage, imparable: outcome.undefendable),
      );
    }
    if (outcome.heal > 0) {
      badges.add(
        _HealBadge(value: outcome.heal, color: color),
      );
    }
    if (outcome.stealHp > 0) {
      badges.add(LifeStealBadge(value: outcome.stealHp, color: color));
    }
    if (outcome.loseHp > 0) {
      badges.add(LoseHpBadge(value: outcome.loseHp, color: color));
    }
    if (outcome.stealCp > 0) {
      badges.add(CpStealBadge(value: outcome.stealCp, color: color));
    }
    final tokenCounts = <String, int>{};
    for (final token in outcome.tokens) {
      tokenCounts[token] = (tokenCounts[token] ?? 0) + 1;
    }
    for (final entry in tokenCounts.entries) {
      badges.add(TokenBadge(label: entry.key, color: color, count: entry.value));
    }

    final align = outcome.align ?? extraRoll.align;
    if (outcome.face == ExtraRollFace.any) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Wrap(
          spacing: 5,
          alignment: align == 'center'
              ? WrapAlignment.center
              : WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: badges,
        ),
      );
    }
    final symbol = switch (outcome.face) {
      ExtraRollFace.white => DieSymbol.white,
      ExtraRollFace.yellow => DieSymbol.yellow,
      ExtraRollFace.red => DieSymbol.red,
      ExtraRollFace.any => DieSymbol.white,
    };
    return _ResultLine(
      symbol: symbol,
      align: align,
      repeat: outcome.repeat,
      children: badges,
    );
  }
}

class _ResultLine extends StatelessWidget {
  const _ResultLine({
    required this.symbol,
    required this.children,
    this.align = 'left',
    this.repeat = false,
  });

  final DieSymbol symbol;
  final List<Widget> children;
  final String align;
  final bool repeat;

  @override
  Widget build(BuildContext context) {
    final symbolWidget = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (repeat) ...[
          const Text(
            'x',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 4),
        ],
        DieSymbolMark(symbol: symbol),
      ],
    );
    if (align == 'center') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            symbolWidget,
            Wrap(
              spacing: 5,
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: children,
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          symbolWidget,
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 5,
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// Renders the extra-roll instruction ([MinionExtraRoll.rollText]) as a
/// rich text where the `{die}` marker is replaced by an inline [_CubeIcon],
/// so the die image appears in place of the word "die" instead of being a
/// separate icon duplicated at the end of the line. When the text contains
/// no `{die}` marker (legacy), a trailing cube icon is appended so the line
/// still shows the roll icon.
class _RollTextWithDie extends StatelessWidget {
  const _RollTextWithDie({required this.text, this.align = 'left'});

  final String text;
  final String align;

  static final RegExp _dieMarker = RegExp(r'\{die\}', caseSensitive: false);

  @override
  Widget build(BuildContext context) {
    final style = const TextStyle(
      fontWeight: FontWeight.w900,
      fontSize: 13,
      color: Color(0xffcbd8cc),
    );
    final iconSpan = WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: _CubeIcon(size: 22),
      ),
    );

    if (!_dieMarker.hasMatch(text)) {
      // Legacy text without the marker: append the icon after the text.
      return Text.rich(
        TextSpan(
          style: style,
          children: [
            TextSpan(text: text),
            const WidgetSpan(child: SizedBox(width: 6)),
            iconSpan,
          ],
        ),
        textAlign: align == 'center' ? TextAlign.center : TextAlign.left,
      );
    }

    final spans = <InlineSpan>[];
    var last = 0;
    for (final match in _dieMarker.allMatches(text)) {
      if (match.start > last) {
        spans.add(TextSpan(text: text.substring(last, match.start)));
      }
      spans.add(iconSpan);
      last = match.end;
    }
    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last)));
    }
    return Text.rich(
      TextSpan(style: style, children: spans),
      textAlign: align == 'center' ? TextAlign.center : TextAlign.left,
    );
  }
}

class _SuiteLine extends StatelessWidget {
  const _SuiteLine({
    required this.label,
    required this.length,
    required this.result,
  });

  final String label;
  final int length;
  final List<Widget> result;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          Expanded(child: SuiteGoalView(length: length)),
          ...result,
        ],
      ),
    );
  }
}

class _SuiteEffectLine extends StatelessWidget {
  const _SuiteEffectLine({
    required this.label,
    required this.length,
    required this.result,
  });

  final String label;
  final int length;
  final List<Widget> result;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          Expanded(child: SuiteGoalView(length: length)),
          const SizedBox(width: 8),
          SizedBox(
            width: 112,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 5,
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: result,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DisplayRowsColumn extends StatelessWidget {
  const _DisplayRowsColumn({required this.rows, required this.color});

  final List<DisplayRow> rows;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows) _ExtraRollDisplayRow(row: row, color: color),
      ],
    );
  }
}

class _ExtraRollDisplayRow extends StatelessWidget {
  const _ExtraRollDisplayRow({required this.row, required this.color});

  final DisplayRow row;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final eqIndex = row.items.indexOf('=');
    if (eqIndex != -1) {
      final leftItems = row.items.sublist(0, eqIndex);
      final rightItems = row.items.sublist(eqIndex + 1);
      return Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.04),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withOpacity(0.06)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Wrap(
              spacing: 5,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: leftItems
                  .map(
                    (item) => InlineTokenText(
                      item,
                      color: color,
                      style: const TextStyle(fontSize: 12, color: Color(0xffcbd8cc)),
                    ),
                  )
                  .toList(growable: false),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: rightItems
                    .map(
                      (item) => InlineTokenText(
                        item,
                        color: color,
                        style: const TextStyle(fontSize: 12, color: Color(0xffcbd8cc)),
                      ),
                    )
                    .toList(growable: false),
              ),
            ),
          ],
        ),
      );
    }

    final alignment = switch (row.align) {
      'center' || 'centre' => WrapAlignment.center,
      'right' => WrapAlignment.end,
      _ => WrapAlignment.start,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Wrap(
        spacing: 5,
        runSpacing: 4,
        alignment: alignment,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: row.items
            .map(
              (item) => InlineTokenText(
                item,
                color: color,
                style: const TextStyle(fontSize: 12, color: Color(0xffcbd8cc)),
              ),
            )
            .toList(growable: false),
      ),
    );
  }
}

class _AttackResultLine extends StatelessWidget {
  const _AttackResultLine({
    required this.goal,
    required this.result,
    this.label,
    this.align = 'left',
  });

  final SymbolGoal goal;
  final List<Widget> result;
  final Widget? label;
  final String align;

  @override
  Widget build(BuildContext context) {
    final showRepeat = goal.effect?.repeat == true;
    final orWhiteOrange = goal.effect?.orWhiteOrange ?? false;
    final orOrangeRed = goal.effect?.orOrangeRed ?? false;
    final leftSymbolView = showRepeat
        ? Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text(
                'x',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 4),
              SymbolGoalView(
                goal: goal,
                orWhiteOrange: orWhiteOrange,
                orOrangeRed: orOrangeRed,
              ),
            ],
          )
        : SymbolGoalView(
            goal: goal,
            orWhiteOrange: orWhiteOrange,
            orOrangeRed: orOrangeRed,
          );

    if (align == 'center') {
      return Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.04),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withOpacity(0.06)),
        ),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            leftSymbolView,
            if (label != null) label!,
            if (result.isNotEmpty)
              Wrap(
                spacing: 5,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: result,
              ),
          ],
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          leftSymbolView,
          const SizedBox(width: 8),
          if (label != null) ...[
            Expanded(
              child: Center(
                child: label!,
              ),
            ),
            const SizedBox(width: 8),
          ] else ...[
            const Spacer(),
          ],
          Wrap(
            spacing: 6,
            runSpacing: 4,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: result,
          ),
        ],
      ),
    );
  }
}

/// Builds a rich-text widget that replaces token names found inside [text]
/// with inline [TokenBadge] images. A token name is replaced only when the
/// matching [StatusTokenRule] has a non-null [StatusTokenRule.imageAsset],
/// so labels without an artwork stay as plain text.
///
/// Two forms are recognized:
///   - Explicit shortcodes: `{token:Chaos}`, `{token:Sort 6}` ...
///   - Bare localized labels declared in `assets/data/token_catalog.json`
///     (label, frLabel and aliases), e.g. "Chaos", "Sort 6", "Silence",
///     "Eboulissement", "Ronces", "HÃ©morragie", "Poison", "Ã€ Terre",
///     "EnchevÃªtrement", "Parasite", "Riposte", "PremiÃ¨re Frappe", "Salve",
///     "Domination", "Siphon vital", "Prime", "Forme Ours", "Forme Elan",
///     "Hoarding" and their English aliases.
///
/// Matching is case-insensitive and word-boundary aware so "Ronce" never
/// matches inside "Ronces" and "Sort" never matches inside "Sortie".
class InlineTokenText extends StatelessWidget {
  const InlineTokenText(
    this.text, {
    required this.color,
    this.style,
    this.textAlign,
    super.key,
  });

  final String text;
  final Color color;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final spans = _buildSpans(context, text, color, style);
    return Text.rich(
      TextSpan(children: spans),
      textAlign: textAlign,
      style: style ?? const TextStyle(fontSize: 12, color: Color(0xffcbd8cc)),
    );
  }
}

/// Regex for visual effect shortcodes inside authored text.
final RegExp _visualShortcodeRegex = RegExp(
  r'\{(hp|pv|damage|dmg|undef|imparable|prevent|block|shield|bouclier|half_prevent|half_shield|half_block|heal|life|vie|soin|losehp|lose_hp|losehealth|loselife|pertevie|steals-cp|steal-cp|steals_cp|steal_cp|stealcp|gains-cp|gain-cp|gains_cp|gain_cp|gaincp|gainscp|cp|die|dice)(?::([^}]+))?\}',
  caseSensitive: false,
);

/// Regex for the explicit `{token:Name}` shortcode. The capture group holds
/// the raw token name as authored in JSON (it may include spaces, accents or
/// digits, e.g. "Sort 6", "Première Frappe").
final RegExp _tokenShortcodeRegex = RegExp(
  r'\{token:([^}]+)\}',
  caseSensitive: false,
);

/// Tokens, sorted by descending label length so that the longest name wins
/// when two candidates overlap (e.g. "Dégat Bonus 2" before "Dégat Bonus").
List<StatusTokenRule> get _inlineTokenRules =>
    TokenCatalogRepository.rules
        .where((rule) => rule.imageAsset != null && rule.editorVisible)
        .toList()
      ..sort((a, b) => b.label.length.compareTo(a.label.length));

/// Builds the inline span list for [text]. Returns a single [TextSpan] when
/// no token is found, otherwise alternates [TextSpan] and [WidgetSpan].
List<InlineSpan> _buildSpans(
  BuildContext context,
  String text,
  Color color,
  TextStyle? style,
) {
  final effective =
      style ?? const TextStyle(fontSize: 12, color: Color(0xffcbd8cc));
  if (text.isEmpty) {
    return <InlineSpan>[TextSpan(text: text, style: effective)];
  }

  // Gather every replacement as (start, end, label). Shortcodes are scanned
  // first (they take precedence), then bare labels are scanned on the text
  // that is NOT already covered by a shortcode.
  final matches = <_TokenMatch>[];

  bool overlaps(int start, int end) {
    for (final m in matches) {
      if (start < m.end && end > m.start) {
        return true;
      }
    }
    return false;
  }

  void scanVisualShortcodes() {
    for (final match in _visualShortcodeRegex.allMatches(text)) {
      final tag = match.group(1)!.toLowerCase();
      final rawValue = (match.group(2) ?? '').trim();
      if (tag == 'die' || tag == 'dice') {
        final normalized = rawValue.toLowerCase();
        final Widget widget = switch (normalized) {
          '' || 'any' || 'd6' => const _CubeIcon(size: 24),
          'white' || 'blanc' => Transform.scale(
            scale: 0.72,
            child: const DieSymbolMark(symbol: DieSymbol.white),
          ),
          'orange' || 'yellow' || 'jaune' => Transform.scale(
            scale: 0.72,
            child: const DieSymbolMark(symbol: DieSymbol.yellow),
          ),
          'red' || 'rouge' => Transform.scale(
            scale: 0.72,
            child: const DieSymbolMark(symbol: DieSymbol.red),
          ),
          '1' || '2' || '3' || '4' || '5' || '6' => DieValueBadge(
            value: int.parse(normalized),
            size: 24,
          ),
          _ => Text(rawValue),
        };
        matches.add(_TokenMatch(match.start, match.end, null, null, widget));
        continue;
      }
      if (tag == 'half_prevent' ||
          tag == 'half_shield' ||
          tag == 'half_block' ||
          (rawValue == '1/2' || rawValue == 'half')) {
        matches.add(
          _TokenMatch(
            match.start,
            match.end,
            null,
            null,
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 2),
              child: _HalfPreventBadge(),
            ),
          ),
        );
        continue;
      }
      if (tag == 'steals-cp' ||
          tag == 'steal-cp' ||
          tag == 'steals_cp' ||
          tag == 'steal_cp' ||
          tag == 'stealcp') {
        final amount = int.tryParse(rawValue) ?? 1;
        matches.add(
          _TokenMatch(
            match.start,
            match.end,
            null,
            null,
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: CpStealBadge(value: amount, color: color),
            ),
          ),
        );
        continue;
      }
      if (tag == 'gains-cp' ||
          tag == 'gain-cp' ||
          tag == 'gains_cp' ||
          tag == 'gain_cp' ||
          tag == 'gaincp' ||
          tag == 'gainscp') {
        final amount = int.tryParse(rawValue) ?? 1;
        matches.add(
          _TokenMatch(
            match.start,
            match.end,
            null,
            null,
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: CpGainBadge(value: amount, color: color),
            ),
          ),
        );
        continue;
      }
      if (tag == 'cp') {
        final amount = int.tryParse(rawValue) ?? 1;
        matches.add(
          _TokenMatch(
            match.start,
            match.end,
            null,
            null,
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: CpBadge(value: amount),
            ),
          ),
        );
        continue;
      }
      final amount = int.tryParse(rawValue);
      if (amount == null) {
        if (tag == 'hp' || tag == 'pv') {
          matches.add(
            _TokenMatch(
              match.start,
              match.end,
              null,
              null,
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 2),
                child: HpBadge(value: 0),
              ),
            ),
          );
          continue;
        }
        if (tag == 'shield' || tag == 'bouclier' || tag == 'prevent' || tag == 'block') {
          matches.add(
            _TokenMatch(
              match.start,
              match.end,
              null,
              null,
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 2),
                child: PreventBadge(value: 0),
              ),
            ),
          );
          continue;
        }
        matches.add(_TokenMatch(match.start, match.end, null, rawValue));
        continue;
      }
      final Widget widget = switch (tag) {
        'hp' || 'pv' => HpBadge(value: amount),
        'stealhp' || 'steal_hp' => LifeStealBadge(value: amount, color: color),
        'undef' || 'imparable' => DamageBadge(value: amount, imparable: true),
        'damage' || 'dmg' => DamageBadge(value: amount, imparable: false),
        'prevent' || 'block' || 'shield' || 'bouclier' => PreventBadge(value: amount),
        'heal' || 'life' || 'vie' || 'soin' => _HealBadge(value: amount),
        'losehp' || 'lose_hp' || 'losehealth' || 'loselife' || 'pertevie' => LoseHpBadge(value: amount, color: color),
        _ => _InlineChatBadge(label: amount.toString(), color: Colors.white),
      };
      matches.add(
        _TokenMatch(
          match.start,
          match.end,
          null,
          null,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: widget,
          ),
        ),
      );
    }
  }

  void scanShortcodes() {
    for (final match in _tokenShortcodeRegex.allMatches(text)) {
      if (overlaps(match.start, match.end)) continue;
      final raw = match.group(1)!.trim();
      final rule = TokenCatalogRepository.byLabel(raw);
      if (rule == null || rule.imageAsset == null || !rule.editorVisible) {
        // Unknown token shortcode: render the inner name as plain text so the
        // author can spot the typo in the UI.
        matches.add(_TokenMatch(match.start, match.end, null, raw));
        continue;
      }
      matches.add(_TokenMatch(match.start, match.end, rule, rule.label));
    }
  }

  void scanBareLabels() {
    final lower = text.toLowerCase();
    for (final rule in _inlineTokenRules) {
      final candidates = <String>{
        rule.label,
        rule.frLabel,
        ...rule.aliases,
      }.where((value) => value.isNotEmpty);
      for (final candidate in candidates) {
        if (candidate.length < 3) {
          // Avoid trivial collisions on short tokens like "Vol".
          continue;
        }
        final needle = candidate.toLowerCase();
        var from = 0;
        while (true) {
          final idx = lower.indexOf(needle, from);
          if (idx < 0) break;
          final end = idx + needle.length;
          // Word-boundary: previous char must not be a letter/digit and the
          // next char must not be a letter (digit is allowed so "Sort 6" can
          // be followed by punctuation, but "Sort" alone stops at "Sortie").
          final prevOk = idx == 0 || !_isWordChar(lower.codeUnitAt(idx - 1));
          final nextOk =
              end == text.length || !_isLetterChar(lower.codeUnitAt(end));
          if (prevOk && nextOk && !overlaps(idx, end)) {
            matches.add(_TokenMatch(idx, end, rule, rule.label));
          }
          from = end;
        }
      }
    }
  }

  scanVisualShortcodes();
  scanShortcodes();
  scanBareLabels();
  matches.sort((a, b) => a.start.compareTo(b.start));

  if (matches.isEmpty) {
    return <InlineSpan>[TextSpan(text: text, style: effective)];
  }

  final spans = <InlineSpan>[];
  var cursor = 0;
  for (final m in matches) {
    if (m.start > cursor) {
      spans.add(
        TextSpan(text: text.substring(cursor, m.start), style: effective),
      );
    }
    if (m.widget != null) {
      spans.add(
        WidgetSpan(alignment: PlaceholderAlignment.middle, child: m.widget!),
      );
    } else if (m.rule != null) {
      final rule = m.rule!;
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: InkWell(
            onTap: () => showTokenDetails(context, rule),
            borderRadius: BorderRadius.circular(4),
            child: TokenBadge(label: rule.label, color: color),
          ),
        ),
      );
    } else {
      // Unknown shortcode fallback: keep the authored name visible.
      spans.add(TextSpan(text: m.fallback ?? '', style: effective));
    }
    cursor = m.end;
  }
  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor), style: effective));
  }
  return spans;
}

bool _isWordChar(int codeUnit) {
  return _isLetterChar(codeUnit) || _isDigitChar(codeUnit);
}

bool _isLetterChar(int codeUnit) {
  // Covers ASCII letters and accented Latin-1 letters used in French token
  // names (Ã©, Ã¨, Ã , Ã§, Ã», etc.). Digits are handled separately so "Sort 6"
  // matches while "Sortie" does not.
  final c = codeUnit;
  return (c >= 0x41 && c <= 0x5A) || // A-Z
      (c >= 0x61 && c <= 0x7A) || // a-z
      c >= 0xC0; // Ã€-Ã¿ and beyond (Latin-1 supplement letters)
}

bool _isDigitChar(int codeUnit) {
  final c = codeUnit;
  return c >= 0x30 && c <= 0x39; // 0-9
}

class _TokenMatch {
  const _TokenMatch(
    this.start,
    this.end,
    this.rule,
    this.fallback, [
    this.widget,
  ]);

  final int start;
  final int end;
  final StatusTokenRule? rule;
  final String? fallback;
  final Widget? widget;
}

class _PassiveNote extends StatelessWidget {
  const _PassiveNote({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        image: DecorationImage(
          image: const AssetImage('assets/passive_background_umbra.png'),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(
            Colors.black.withValues(alpha: 0.18),
            BlendMode.darken,
          ),
        ),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: panelBorderGrey.withValues(alpha: 0.75)),
      ),
      child: child,
    );
  }
}

/// Renders one passive ability as a text line plus, when the JSON provides
/// structured effects, the corresponding badges (damage, lifesteal, heal,
/// tokens). This is the generic passive zone used for profiles that do not
/// have a dedicated hard-coded view.
class _PassiveLine extends StatelessWidget {
  const _PassiveLine({required this.passive});

  final MinionPassive passive;

  @override
  Widget build(BuildContext context) {
    final effect = passive.effect;
    final children = <Widget>[
      InlineTokenText(
        passive.text,
        color: const Color(0xffcbd8cc),
        style: const TextStyle(fontSize: 12, color: Color(0xffcbd8cc)),
      ),
    ];
    if (effect != null && !passive.text.contains('{')) {
      final badges = <Widget>[];
      if (effect.damage > 0) {
        badges.add(
          DamageBadge(value: effect.damage, imparable: effect.undefendable),
        );
      }
      if (effect.stealHp > 0) {
        badges.add(
          LifeStealBadge(value: effect.stealHp, color: Colors.redAccent),
        );
      }
      if (effect.loseHp > 0) {
        badges.add(
          LoseHpBadge(value: effect.loseHp, color: Colors.redAccent),
        );
      }
      if (effect.heal > 0) {
        badges.add(
          TokenBadge(label: '+$effect.heal PV', color: Colors.greenAccent),
        );
      }
      final tokenCounts = <String, int>{};
      for (final token in effect.heroTokens) {
        tokenCounts[token] = (tokenCounts[token] ?? 0) + 1;
      }
      for (final entry in tokenCounts.entries) {
        badges.add(
          TokenBadge(
            label: entry.key,
            color: Colors.deepOrangeAccent,
            count: entry.value,
          ),
        );
      }
      if (badges.isNotEmpty) {
        children
          ..add(const SizedBox(height: 4))
          ..add(
            Wrap(
              spacing: 5,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: badges,
            ),
          );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}

class SuiteGoalView extends StatelessWidget {
  const SuiteGoalView({required this.length, super.key});

  final int length;

  @override
  Widget build(BuildContext context) {
    final count = length.clamp(1, 5);
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (var index = 0; index < count; index++)
          Container(
            width: 20 + index * 4,
            height: 20 + index * 4,
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.white, width: 1.5),
            ),
          ),
      ],
    );
  }
}

class _CubeIcon extends StatelessWidget {
  const _CubeIcon({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: const _CubeIconPainter()),
    );
  }
}

class _UpkeepCubeIcon extends StatelessWidget {
  const _UpkeepCubeIcon({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: const _CubeIconPainter(
          faceColor: Color(0xffd94c1f),
          lineColor: Colors.white,
        ),
      ),
    );
  }
}

class _CubeIconPainter extends CustomPainter {
  const _CubeIconPainter({
    this.faceColor = Colors.white,
    this.lineColor = const Color(0xff252724),
  });

  final Color faceColor;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 100;
    canvas.save();
    canvas.translate(
      (size.width - 100 * scale) / 2,
      (size.height - 100 * scale) / 2,
    );
    canvas.scale(scale);

    final fill = Paint()..color = faceColor;
    final stroke = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final pip = Paint()..color = lineColor;

    final top = Path()
      ..moveTo(50, 6)
      ..lineTo(88, 28)
      ..lineTo(50, 50)
      ..lineTo(12, 28)
      ..close();
    final left = Path()
      ..moveTo(12, 28)
      ..lineTo(50, 50)
      ..lineTo(50, 94)
      ..lineTo(12, 72)
      ..close();
    final right = Path()
      ..moveTo(88, 28)
      ..lineTo(50, 50)
      ..lineTo(50, 94)
      ..lineTo(88, 72)
      ..close();

    canvas.drawPath(top, fill);
    canvas.drawPath(left, fill);
    canvas.drawPath(right, fill);
    canvas.drawPath(top, stroke);
    canvas.drawPath(left, stroke);
    canvas.drawPath(right, stroke);

    canvas.drawOval(
      Rect.fromCenter(center: const Offset(50, 27), width: 12, height: 9),
      pip,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(25, 45), width: 9, height: 13),
      pip,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(35, 61), width: 9, height: 13),
      pip,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(44, 78), width: 9, height: 13),
      pip,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(65, 59), width: 9, height: 13),
      pip,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(78, 72), width: 9, height: 13),
      pip,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CubeIconPainter oldDelegate) {
    return oldDelegate.faceColor != faceColor ||
        oldDelegate.lineColor != lineColor;
  }
}

class SymbolGoalView extends StatelessWidget {
  const SymbolGoalView({
    required this.goal,
    this.orWhiteOrange = false,
    this.orOrangeRed = false,
    super.key,
  });

  final SymbolGoal goal;
  final bool orWhiteOrange;
  final bool orOrangeRed;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    final whiteSymbols = [
      for (var i = 0; i < goal.white; i++)
        const DieSymbolMark(symbol: DieSymbol.white),
    ];
    final yellowSymbols = [
      for (var i = 0; i < goal.yellow; i++)
        const DieSymbolMark(symbol: DieSymbol.yellow),
    ];
    final redSymbols = [
      for (var i = 0; i < goal.red; i++)
        const DieSymbolMark(symbol: DieSymbol.red),
    ];

    if (whiteSymbols.isNotEmpty) {
      items.addAll(whiteSymbols);
    }
    if (orWhiteOrange && whiteSymbols.isNotEmpty && yellowSymbols.isNotEmpty) {
      items.add(
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            'or',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xffa0b0a8),
            ),
          ),
        ),
      );
    }
    if (yellowSymbols.isNotEmpty) {
      items.addAll(yellowSymbols);
    }
    if (orOrangeRed && yellowSymbols.isNotEmpty && redSymbols.isNotEmpty) {
      items.add(
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            'or',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xffa0b0a8),
            ),
          ),
        ),
      );
    }
    if (redSymbols.isNotEmpty) {
      items.addAll(redSymbols);
    }

    return Wrap(
      spacing: 2,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: items,
    );
  }
}

class DieSymbolMark extends StatelessWidget {
  const DieSymbolMark({required this.symbol, super.key});

  final DieSymbol symbol;

  @override
  Widget build(BuildContext context) {
    final asset = switch (symbol) {
      DieSymbol.white => 'assets/dice_faces/symbol_white.webp',
      DieSymbol.yellow => 'assets/dice_faces/symbol_orange.webp',
      DieSymbol.red => 'assets/dice_faces/symbol_red.webp',
    };
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Image.asset(asset, width: 34, height: 34, fit: BoxFit.contain),
    );
  }
}

class DamageBadge extends StatelessWidget {
  const DamageBadge({required this.value, required this.imparable, this.plusValue = 0, super.key});

  final int value;
  final bool imparable;
  final int plusValue;

  @override
  Widget build(BuildContext context) {
    return _EffectImageBadge(
      value: plusValue > 0 ? '$value+$plusValue' : value.toString(),
      asset: imparable
          ? 'assets/illustration/degat-imp.webp'
          : 'assets/illustration/degat.webp',
      textColor: Colors.white,
      size: plusValue > 0 ? 40 : 30,
    );
  }
}

class PreventBadge extends StatelessWidget {
  const PreventBadge({required this.value, super.key});

  final int value;

  @override
  Widget build(BuildContext context) {
    return _EffectImageBadge(
      value: value.toString(),
      asset: 'assets/illustration/bouclier.webp',
      textColor: Colors.white,
      size: 32,
    );
  }
}

class _HalfPreventBadge extends StatelessWidget {
  const _HalfPreventBadge();

  @override
  Widget build(BuildContext context) {
    return const _EffectImageBadge(
      value: '1/2',
      asset: 'assets/illustration/bouclier.webp',
      textColor: Colors.white,
      size: 34,
      fontSize: 10,
    );
  }
}

class _EffectImageBadge extends StatelessWidget {
  const _EffectImageBadge({
    required this.value,
    required this.asset,
    required this.textColor,
    this.size = 28,
    this.fontSize = 11,
  });

  final String value;
  final String asset;
  final Color textColor;
  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Image.asset(asset, width: size, height: size, fit: BoxFit.contain),
          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textColor,
              fontSize: fontSize,
              fontWeight: FontWeight.w900,
              height: 1,
              shadows: const [Shadow(color: Colors.black, blurRadius: 2)],
            ),
          ),
        ],
      ),
    );
  }
}

class _MultiplierBadge extends StatelessWidget {
  const _MultiplierBadge();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'x',
      style: TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w900,
      ),
    );
  }
}

class DieValueBadge extends StatelessWidget {
  const DieValueBadge({
    required this.value,
    this.showValue = true,
    this.size = 26,
    super.key,
  });

  final int value;
  final bool showValue;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.18),
      child: Image.asset(
        'assets/dice_faces/face_$value.webp',
        width: size,
        height: size,
        fit: BoxFit.contain,
      ),
    );
  }
}

class _NaxarusDieValueBadge extends StatelessWidget {
  const _NaxarusDieValueBadge({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    return DieValueBadge(value: value, size: 30);
  }
}

class TokenBadge extends StatelessWidget {
  const TokenBadge({
    required this.label,
    required this.color,
    this.count = 1,
    super.key,
  });

  final String label;
  final Color color;
  final int count;

  @override
  Widget build(BuildContext context) {
    final isActive = label.endsWith('_active');
    final actualLabel = isActive ? label.replaceAll('_active', '') : label;
    final rule = TokenCatalogRepository.byLabel(actualLabel);
    if (rule != null) {
      if (!rule.editorVisible) {
        return const SizedBox.shrink();
      }
      Widget badge = StatusTokenImage(rule: rule, size: 30);
      if (isActive) {
        badge = Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.purpleAccent, width: 2),
            borderRadius: BorderRadius.circular(15),
            boxShadow: const [
              BoxShadow(color: Colors.purple, blurRadius: 4, spreadRadius: 1),
            ],
          ),
          child: badge,
        );
      }
      Widget widget = Tooltip(
        message: rule.label,
        child: GestureDetector(
          onTap: () => showTokenDetails(context, rule),
          child: badge,
        ),
      );
      if (count > 1) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              '${count}x ',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            widget,
          ],
        );
      }
      return widget;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color),
      ),
      child: Text(
        count > 1 ? '$count x $label' : label,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 11,
        ),
      ),
    );
  }
}

class LifeStealBadge extends StatelessWidget {
  const LifeStealBadge({required this.value, required this.color, super.key});

  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 5,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'steal',
          style: TextStyle(color: color, fontWeight: FontWeight.w900),
        ),
        _EffectImageBadge(
          value: value.toString(),
          asset: 'assets/illustration/soin.webp',
          textColor: Colors.white,
          size: 28,
          fontSize: 12,
        ),
      ],
    );
  }
}

class CpStealBadge extends StatelessWidget {
  const CpStealBadge({required this.value, required this.color, super.key});

  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color),
      ),
      child: Text(
        'Steal $value CP',
        style: TextStyle(color: color, fontWeight: FontWeight.w900),
      ),
    );
  }
}

class _HealBadge extends StatelessWidget {
  const _HealBadge({required this.value, this.color});

  final int value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? const Color(0xff43a047);
    return Wrap(
      spacing: 5,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'gain',
          style: TextStyle(color: effectiveColor, fontWeight: FontWeight.w900),
        ),
        _EffectImageBadge(
          value: '+$value',
          asset: 'assets/illustration/soin.webp',
          textColor: Colors.white,
          size: 28,
          fontSize: 12,
        ),
      ],
    );
  }
}

class _DiscardCardBadge extends StatelessWidget {
  const _DiscardCardBadge({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 34,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: Colors.black, width: 1.5),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            right: 1,
            top: 1,
            child: Icon(Icons.south_east, color: Colors.black, size: 10),
          ),
          Text(
            value.toString(),
            style: const TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _FourDiceToTopTwoBadge extends StatelessWidget {
  const _FourDiceToTopTwoBadge();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 3,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('4x', style: TextStyle(fontWeight: FontWeight.w900)),
        _CubeIcon(size: 22),
        const Text('='),
        const _TopDieBadge(),
        const Text('+'),
        const _TopDieBadge(),
      ],
    );
  }
}

class _DiePenaltyBadge extends StatelessWidget {
  const _DiePenaltyBadge();

  @override
  Widget build(BuildContext context) {
    return const _EmptyDieBadge(
      size: 30,
      label: '-1',
      borderColor: heroAccent,
      textColor: heroAccent,
    );
  }
}

class _OneDieBadge extends StatelessWidget {
  const _OneDieBadge();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 3,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('1x', style: TextStyle(fontWeight: FontWeight.w900)),
        _CubeIcon(size: 24),
      ],
    );
  }
}

class _TopDieBadge extends StatelessWidget {
  const _TopDieBadge();

  @override
  Widget build(BuildContext context) {
    return const _EmptyDieBadge(
      size: 22,
      label: '^',
      borderColor: Colors.white,
      textColor: Colors.white,
    );
  }
}

class _SwoopOnFiveSixBadge extends StatelessWidget {
  const _SwoopOnFiveSixBadge();

  @override
  Widget build(BuildContext context) {
    return const Text(
      '5/6 -> Swoop',
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
    );
  }
}

class _DragonMightResultBadge extends StatelessWidget {
  const _DragonMightResultBadge();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: const [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _OneDieBadge(),
            SizedBox(height: 2),
            _SwoopOnFiveSixBadge(),
          ],
        ),
        SizedBox(width: 6),
        Text(
          '+',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        SizedBox(width: 2),
        DamageBadge(value: 10, imparable: false),
      ],
    );
  }
}

class _EmptyDieBadge extends StatelessWidget {
  const _EmptyDieBadge({
    required this.size,
    this.label,
    this.borderColor = Colors.white,
    this.textColor = Colors.white,
  });

  final double size;
  final String? label;
  final Color borderColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: borderColor, width: 1.5),
      ),
      child: label == null
          ? null
          : Text(
              label!,
              style: TextStyle(
                color: textColor,
                fontSize: size <= 24 ? 12 : 13,
                fontWeight: FontWeight.w900,
              ),
            ),
    );
  }
}

class AttackDamage {
  const AttackDamage(this.value, {this.imparable = false});

  final int value;
  final bool imparable;
}

typedef _AttackDamage = AttackDamage;

/// Public helper to inspect suite damage resolution (used in tests and analytics).
AttackDamage? minionSuiteDamage(EnemyNode enemy, int length, {AdventureState? adventure}) =>
    _suiteDamage(enemy, length, adventure: adventure);

/// Public helper to inspect symbol goal damage resolution (used in tests and analytics).
AttackDamage? minionSymbolGoalDamage(EnemyNode enemy, SymbolGoal goal) =>
    _damageForSymbolGoal(enemy, goal);

/// Mutable accumulators passed through [ConditionalRule] application so the
/// generic runtime can mutate attack resolution the same way the legacy
/// per-profile switch did. Top-level (Dart forbids classes nested in other
/// classes).
class _ConditionalAccumulators {
  _ConditionalAccumulators({
    required this.result,
    required this.values,
    required this.symbols,
    required this.attack,
    required this.attackUndefendable,
    required this.lifeSteal,
    required this.loseHp,
    required this.cpSteal,
    this.discardCards = 0,
    this.enemyHeal = 0,
    required this.heroTokens,
    required this.minionTokens,
    required this.notes,
  });

  final _AttackDamage? result;
  final List<int> values;
  final List<DieSymbol> symbols;
  int attack;
  bool attackUndefendable;
  int lifeSteal;
  int loseHp;
  int cpSteal;
  int discardCards;
  int enemyHeal;
  final List<String> heroTokens;
  final List<String> minionTokens;
  final List<String> notes;
}

/// Returns the first goal of an extra-roll attack. Extra-roll attacks
/// (Roc, Oni, Mage de l'Entropie, Mage Lezard, Homme Lezard, Disciple,
/// Yokai) carry a single triggering goal in `attackPlan.goals`.
SymbolGoal? _extraRollGoalFor(EnemyNode enemy) {
  final goals = enemy.attackPlan.goals;
  if (goals.isEmpty) {
    return null;
  }
  for (final g in goals) {
    if (g.effect?.extraRoll != null) return g;
  }
  return goals.first;
}

/// Returns the parsed [MinionExtraRoll] attached to the first goal of an
/// extra-roll attack, or null when the action has no extra roll. The extra
/// roll is attached to the goal's [SymbolGoalEffect] by the JSON parser.
MinionExtraRoll? _extraRollFor(EnemyNode enemy) {
  final goal = _extraRollGoalFor(enemy);
  if (goal == null) {
    return null;
  }
  return goal.effect?.extraRoll;
}

/// Returns the direct damage dealt by the triggering attack itself (before
/// the extra roll), read from the first goal's effect. Used as the L1 result
/// badge for extra-roll attacks whose action deals damage (The Butcher 3
/// undefendable, The Hermit 3 undefendable, Farceur 4 undefendable, Cyclope
/// Brutal 6). Null when the action only triggers the roll.
_AttackDamage? _extraRollDirectDamageFor(EnemyNode enemy) {
  final goal = _extraRollGoalFor(enemy);
  if (goal == null) {
    return null;
  }
  final effect = goal.effect;
  if (effect == null) {
    return null;
  }
  if (effect.damage <= 0) {
    return null;
  }
  return _AttackDamage(effect.damage, imparable: effect.undefendable);
}

bool _isDruidBearForm(EnemyNode enemy) {
  if (enemy.alterations.contains('Forme Elan')) {
    return false;
  }
  return true;
}

_AttackDamage? _damageForSymbolGoal(EnemyNode enemy, SymbolGoal goal) {
  final key = enemy.profileKey;
  final goalIndex = _goalIndex(enemy.attackPlan.goals, goal);
  // Special hardcoded resolvers take precedence (they encode logic that the
  // JSON effect model cannot express, e.g. dynamic damage from goal values).
  if (key == 'orange-orange-005') {
    final dmg = (enemy.health / 2).ceil();
    return _AttackDamage(dmg, imparable: dmg <= 5);
  }
  if (key == 'ronin-vagabond') {
    return _AttackDamage(goal.white + 2);
  }
  if (key == 'enchanteur-gobelin') {
    return const _AttackDamage(4, imparable: true);
  }
  if (key == 'archer-de-lombre') {
    return _AttackDamage(goal.yellow + 3);
  }
  if (key == 'ombre-feline') {
    return _AttackDamage(goal.white + 1);
  }
  if (key == 'epeiste-egare') {
    return _AttackDamage(goal.white + 2);
  }
  if (key == 'vert-vert-016') {
    return const _AttackDamage(5, imparable: true);
  }
  if (key == 'vert-vert-012' || key == 'vert-vert-017') {
    return null;
  }
  if (key == 'vert-vert-014') {
    return const _AttackDamage(6);
  }
  if (key == 'vert-vert-018') {
    if (goal.white == 2 && goal.yellow == 1 && goal.red == 0) {
      return const _AttackDamage(4);
    }
    if (goal.white == 2 && goal.yellow == 2 && goal.red == 0) {
      return const _AttackDamage(5);
    }
    if (goal.white == 2 && goal.yellow == 2 && goal.red == 1) {
      return const _AttackDamage(7);
    }
  }
  if (key == 'vert-vert-019') {
    return const _AttackDamage(4, imparable: true);
  }
  if (key == 'vert-vert-021') {
    return null;
  }
  if (key == 'bleu-bleu-001') {
    return const _AttackDamage(6, imparable: true);
  }
  if (key == 'bleu-bleu-002') {
    if (goal.yellow == 3) {
      return const _AttackDamage(4, imparable: true);
    }
    if (goal.yellow == 4) {
      return const _AttackDamage(5, imparable: true);
    }
    if (goal.yellow == 5) {
      return const _AttackDamage(6, imparable: true);
    }
  }
  if (key == 'bleu-bleu-003') {
    return null;
  }
  if (key == 'bleu-bleu-004') {
    return const _AttackDamage(0);
  }
  // Prefer the structured effect parsed from the JSON `attackPlan.actions`
  // entry for this goal. This is the source of truth and avoids fragile text
  // parsing of the localized `attacks` strings (which caused wrong damage and
  // missed attacks for profiles like Roi Vautour / vert-vert-011).
  final effect = goal.effect;
  if (effect != null) {
    if (effect.formulas.any((f) => f.contains('minionCp'))) {
      int dmg = effect.damage;
      for (final formula in effect.formulas) {
        if (formula.contains('minionCp / 2') || formula.contains('minionCp/2')) {
          dmg += (enemy.combatPoints / 2.0).ceil();
        } else if (formula.contains('minionCp')) {
          dmg += enemy.combatPoints;
        }
      }
      return _AttackDamage(dmg, imparable: effect.undefendable);
    }
    return _AttackDamage(effect.damage, imparable: effect.undefendable);
  }
  return _damageFromAttackText(enemy, goalIndex);
}

_AttackDamage? _suiteDamage(EnemyNode enemy, int length, {AdventureState? adventure}) {
  final key = enemy.profileKey;
  // Prefer the structured effect parsed from the JSON `attackPlan.actions`
  // entry for this suite length. Same rationale as `_damageForSymbolGoal`:
  // the JSON is the source of truth and avoids fragile text parsing.
  final effect = enemy.attackPlan.suiteEffects[length];
  if (effect != null) {
    if (adventure != null && ((key == 'orange-orange-009' && length >= 4) || effect.formulas.any((f) => f.contains('Bleed')))) {
      final existingBleeds = adventure.alterations.where(_isBleedToken).length;
      final newBleeds = effect.heroTokens.where(_isBleedToken).length;
      final totalBleeds = existingBleeds + newBleeds;
      final multiplier = length >= 5 ? 2 : 1;
      return _AttackDamage(effect.damage + totalBleeds * multiplier, imparable: effect.undefendable);
    }
    if (effect.formulas.any((f) => f.contains('minionCp'))) {
      int dmg = effect.damage;
      for (final formula in effect.formulas) {
        if (formula.contains('minionCp / 2') || formula.contains('minionCp/2')) {
          dmg += (enemy.combatPoints / 2.0).ceil();
        } else if (formula.contains('minionCp')) {
          dmg += enemy.combatPoints;
        }
      }
      return _AttackDamage(dmg, imparable: effect.undefendable);
    }
    return _AttackDamage(effect.damage, imparable: effect.undefendable);
  }
  if (key == 'fee') {
    return switch (length) {
      3 => const _AttackDamage(2, imparable: true),
      4 => const _AttackDamage(5),
      5 => const _AttackDamage(6),
      _ => null,
    };
  }
  if (key == 'elfe-du-chaos') {
    return switch (length) {
      3 => const _AttackDamage(4),
      4 => const _AttackDamage(7),
      5 => const _AttackDamage(8),
      _ => null,
    };
  }
  if (key == 'vert-vert-020') {
    return switch (length) {
      3 => const _AttackDamage(4),
      4 => const _AttackDamage(7),
      5 => const _AttackDamage(7),
      _ => null,
    };
  }
  if (enemy.attackPlan.suiteEffects.isNotEmpty) {
    // Attack plan has structured suite actions: it is the source of truth!
    // Never invent an absent micro suite from regex text fallback.
    return null;
  }
  return _suiteDamageFromAttackText(enemy, length);
}

int _goalIndex(List<SymbolGoal> goals, SymbolGoal goal) {
  return goals.indexWhere(
    (candidate) =>
        candidate.white == goal.white &&
        candidate.yellow == goal.yellow &&
        candidate.red == goal.red,
  );
}

_AttackDamage? _damageFromAttackText(EnemyNode enemy, int goalIndex) {
  if (goalIndex < 0) {
    return null;
  }
  final damageValues = _attackDamageValues(enemy.attacks);
  if (goalIndex >= damageValues.length) {
    return null;
  }
  final value = damageValues[goalIndex];
  return _AttackDamage(value, imparable: _attackTextIsImparable(enemy.attacks));
}

_AttackDamage? _suiteDamageFromAttackText(EnemyNode enemy, int length) {
  final index = switch (length) {
    3 => 0,
    4 => 1,
    5 => 2,
    _ => -1,
  };
  if (index < 0) {
    return null;
  }
  final damageValues = _attackDamageValues(enemy.attacks);
  if (index >= damageValues.length) {
    return null;
  }
  return _AttackDamage(
    damageValues[index],
    imparable: _attackTextIsImparable(enemy.attacks),
  );
}

bool _attackNeedsExtraDice(EnemyNode enemy) {
  // Extra dice must be backed by resolver code. Text-only detections create
  // dangling phases where the roll is displayed but never applied.
  return false;
}

int _extraDiceCountFor(EnemyNode enemy) {
  if (enemy.profileKey == 'vert-vert-012') {
    return 2;
  }
  final text = _normalizeAttackText(enemy.attacks.join(' '));
  final match = RegExp(
    r'(?:lance|lancer|roll)\s+(\d+)\s+(?:de|des|die|dice)',
  ).firstMatch(text);
  return (int.tryParse(match?.group(1) ?? '') ?? 1).clamp(1, 5);
}

List<int> _attackDamageValues(List<String> attacks) {
  final values = <int>[];
  for (final line in attacks.skip(1)) {
    final normalized = _normalizeAttackText(line);
    // Primary: "<number>[/<number>...] (degats|damage)" anywhere on the line.
    for (final match in RegExp(
      r'(\d+(?:\s*/\s*\d+)*)\s*(?:degats|damage)',
    ).allMatches(normalized)) {
      final raw = match.group(1);
      if (raw == null) {
        continue;
      }
      values.addAll(
        raw
            .split('/')
            .map((value) => int.tryParse(value.trim()))
            .whereType<int>(),
      );
    }
    if (values.isNotEmpty) {
      continue;
    }
    // Fallback A: "X orange = N" style lines (e.g. "3 orange = 4 degats"
    // where the word was not recognized â€” take the number right after '=').
    final equalsMatch = RegExp(r'=\s*(\d+)').firstMatch(normalized);
    if (equalsMatch != null) {
      final value = int.tryParse(equalsMatch.group(1) ?? '');
      if (value != null) {
        values.add(value);
        continue;
      }
    }
    // Fallback B: bare trailing number when no damage keyword and no '='.
    // Only used as a last resort and only takes the FIRST number to avoid
    // grabbing unrelated counts (e.g. CP cost, symbol thresholds).
    if (!normalized.contains('degats') &&
        !normalized.contains('damage') &&
        !normalized.contains('=')) {
      final bare = RegExp(r'(\d+)').firstMatch(normalized);
      if (bare != null) {
        final value = int.tryParse(bare.group(1) ?? '');
        if (value != null) {
          values.add(value);
        }
      }
    }
  }
  return values;
}

bool _attackTextIsImparable(List<String> attacks) {
  final text = _normalizeAttackText(attacks.join(' '));
  return text.contains('imparable') || text.contains('undefendable');
}

/// Strips French (and common Latin-1) diacritics and lowercases the input.
///
/// Used by attack/defense text parsing so that localized words like `dÃ©gÃ¢ts`,
/// `dÃ©fensif`, `hÃ©morragie` can be matched against simple ASCII patterns
/// (`degats`, `defensif`, `hemorragie`). Keep this exhaustive: any missing
/// diacritic leaks through and silently breaks the regex matches, which is
/// exactly what caused wrong damage values for Roi Vautour.
String _stripDiacritics(String value) {
  return value
      .toLowerCase()
      .replaceAll('Ã ', 'a')
      .replaceAll('Ã¡', 'a')
      .replaceAll('Ã¢', 'a')
      .replaceAll('Ã¤', 'a')
      .replaceAll('Ã¥', 'a')
      .replaceAll('Ã£', 'a')
      .replaceAll('Ä', 'a')
      .replaceAll('Ã§', 'c')
      .replaceAll('Ä‡', 'c')
      .replaceAll('Ã¨', 'e')
      .replaceAll('Ã©', 'e')
      .replaceAll('Ãª', 'e')
      .replaceAll('Ã«', 'e')
      .replaceAll('Ä“', 'e')
      .replaceAll('Ä—', 'e')
      .replaceAll('Ã®', 'i')
      .replaceAll('Ã¯', 'i')
      .replaceAll('Ã­', 'i')
      .replaceAll('Ä«', 'i')
      .replaceAll('Ã±', 'n')
      .replaceAll('Ã´', 'o')
      .replaceAll('Ã¶', 'o')
      .replaceAll('Ã²', 'o')
      .replaceAll('Ã³', 'o')
      .replaceAll('Ãµ', 'o')
      .replaceAll('Å“', 'oe')
      .replaceAll('Ã¦', 'ae')
      .replaceAll('Ã¹', 'u')
      .replaceAll('Ã»', 'u')
      .replaceAll('Ã¼', 'u')
      .replaceAll('Ãº', 'u')
      .replaceAll('Å«', 'u')
      .replaceAll('Ã¿', 'y')
      .replaceAll('Ã½', 'y');
}

String _normalizeAttackText(String value) {
  return _stripDiacritics(value);
}

String _compactDefenseText(String value) {
  final stripped = _stripDiacritics(value);
  return stripped
      .replaceAll('jaunes', 'orange')
      .replaceAll('jaune', 'orange')
      .replaceAll('symboles', 'symbols')
      .replaceAll('symbole', 'symbol')
      .replaceAll('des', 'dice')
      .replaceAll('de', 'die')
      .replaceAll('degats', 'damage')
      .replaceAll('degat', 'damage')
      .replaceAll('jet defensif ', '')
      .replaceAll('jetdefensif ', '');
}

class FightStatusPanel extends StatefulWidget {
  const FightStatusPanel({
    required this.adventure,
    required this.enemy,
    required this.phase,
    required this.naraxusRollHistory,
    required this.onFinish,
    required this.onChanged,
    required this.onEditHeroTokens,
    required this.onEditEnemyTokens,
    this.onHeroTokenRemoved,
    this.onHeroTokenAdded,
    this.onEnemyTokenRemoved,
    this.onEnemyTokenAdded,
    this.heroTokens,
    this.enemyTokens,
    super.key,
  });

  final AdventureState adventure;
  final EnemyNode enemy;
  final CombatPhase phase;
  final List<String> naraxusRollHistory;
  final VoidCallback? onFinish;
  final VoidCallback onChanged;
  final VoidCallback onEditHeroTokens;
  final VoidCallback onEditEnemyTokens;
  final ValueChanged<String>? onHeroTokenRemoved;
  final ValueChanged<String>? onHeroTokenAdded;
  final ValueChanged<String>? onEnemyTokenRemoved;
  final ValueChanged<String>? onEnemyTokenAdded;
  final List<String>? heroTokens;
  final List<String>? enemyTokens;

  @override
  State<FightStatusPanel> createState() => _FightStatusPanelState();
}

class _FightStatusPanelState extends State<FightStatusPanel> {
  final Set<String> _editing = {};
  final Map<String, int> _draftValues = {};

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 8),
      decoration: const BoxDecoration(
        color: Color(0xee121212),
        border: Border(top: BorderSide(color: Colors.white12)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CombatVersusStatusPanel(
            adventure: widget.adventure,
            enemy: widget.enemy,
            heroTokens: widget.heroTokens,
            enemyTokens: widget.enemyTokens,
            isRollPhase:
                widget.phase == CombatPhase.hero ||
                widget.phase == CombatPhase.minionAttack,
            onHeroHp: () => _openEditor('heroHp', widget.adventure.health),
            onHeroCp: () =>
                _openEditor('heroCp', widget.adventure.combatPoints),
            onEnemyHp: () => _openEditor('enemyHp', widget.enemy.health),
            onEnemyCp: () => _openEditor('enemyCp', widget.enemy.combatPoints),
            onEditHeroTokens: widget.onEditHeroTokens,
            onEditEnemyTokens: widget.onEditEnemyTokens,
            onTokensChanged: _onTokensChanged,
            onHeroTokenRemoved: widget.onHeroTokenRemoved,
            onHeroTokenAdded: widget.onHeroTokenAdded,
            onEnemyTokenRemoved: widget.onEnemyTokenRemoved,
            onEnemyTokenAdded: widget.onEnemyTokenAdded,
          ),
          if (_editing.contains('heroHp') || _editing.contains('enemyHp')) ...[
            const SizedBox(height: 6),
            _buildEditorPair('heroHp', 'enemyHp'),
          ],
          if (_editing.contains('heroCp') || _editing.contains('enemyCp')) ...[
            const SizedBox(height: 6),
            _buildEditorPair('heroCp', 'enemyCp'),
          ],
          if (widget.onFinish != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Spacer(),
                SizedBox(
                  width: 150,
                  child: FilledButton.icon(
                    onPressed: widget.onFinish,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xff8f43ff),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.flag),
                    label: const Text('Finish'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEditorPair(String leftKey, String rightKey) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          Expanded(
            child: _editing.contains(leftKey)
                ? _buildEditorRow(leftKey)
                : const SizedBox(height: 44),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _editing.contains(rightKey)
                ? _buildEditorRow(rightKey)
                : const SizedBox(height: 44),
          ),
        ],
      ),
    );
  }

  Widget _buildEditorRow(String key) {
    final isHero = key.startsWith('hero');
    final isHp = key.endsWith('Hp');
    final accent = isHero ? heroAccent : widget.enemy.rank.color;
    final value = _draftValues[key] ?? 0;

    int originalValue = 0;
    switch (key) {
      case 'heroHp':
        originalValue = widget.adventure.health;
      case 'heroCp':
        originalValue = widget.adventure.combatPoints;
      case 'enemyHp':
        originalValue = widget.enemy.health;
      case 'enemyCp':
        originalValue = widget.enemy.combatPoints;
    }
    final isModified = value != originalValue;

    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: panelBorderGrey),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            height: 32,
            child: isModified
                ? FilledButton(
                    onPressed: () => _saveStat(key),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.black,
                      padding: EdgeInsets.zero,
                    ),
                    child: const Icon(Icons.check, size: 18),
                  )
                : IconButton(
                    onPressed: () => _saveStat(key), // pour fermer sans save
                    padding: EdgeInsets.zero,
                    icon: isHp
                        ? Icon(Icons.favorite, color: accent, size: 18)
                        : Text(
                            'CP',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                  ),
          ),
          const SizedBox(width: 8),
          _CompactRoundIconButton(
            icon: Icons.remove,
            tooltip: 'Remove',
            color: accent,
            onPressed: () => setState(() => _draftValues[key] = value - 1),
          ),
          Expanded(
            child: Center(
              child: Text(
                value.toString(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: accent,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          _CompactRoundIconButton(
            icon: Icons.add,
            tooltip: 'Add',
            color: accent,
            onPressed: () => setState(() => _draftValues[key] = value + 1),
          ),
        ],
      ),
    );
  }

  void _openEditor(String key, int value) {
    setState(() {
      if (_editing.contains(key)) {
        _editing.remove(key);
      } else {
        _editing.add(key);
        _draftValues[key] = value;
      }
    });
  }

  Future<void> _saveStat(String key) async {
    final value = _draftValues[key] ?? 0;
    switch (key) {
      case 'heroHp':
        widget.adventure.setHeroHealth(value);
      case 'heroCp':
        widget.adventure.setHeroPc(value);
      case 'enemyHp':
        final oldHealth = widget.enemy.health;
        widget.enemy.health = value.clamp(0, widget.enemy.maxHealth);
        if (oldHealth != widget.enemy.health) {
          widget.adventure.log(
            '[HP] ${widget.enemy.label} HP: $oldHealth âž” ${widget.enemy.health} (Manual Adjustment)',
          );
        }
        if (widget.enemy.health <= 0 && isHydraEnemy(widget.enemy)) {
          checkAndApplyHydraRevival(widget.enemy, onLog: widget.adventure.log);
        }
        if (widget.phase == CombatPhase.hero &&
            widget.enemy.health < oldHealth &&
            widget.enemy.alterations.contains('Riposte')) {
          await _offerRiposte();
        }
      case 'enemyCp':
        final oldCp = widget.enemy.combatPoints;
        widget.enemy.combatPoints = value.clamp(0, 99);
        if (oldCp != widget.enemy.combatPoints) {
          widget.adventure.log(
            '[CP] ${widget.enemy.label} CP: $oldCp âž” ${widget.enemy.combatPoints} (Manual Adjustment)',
          );
        }
    }
    setState(() => _editing.remove(key));
    widget.onChanged();
  }

  Future<void> _offerRiposte() async {
    final spend = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Riposte'),
        content: const Text(
          'The minion lost HP during the hero turn. Spend Riposte now?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    if (spend != true) {
      return;
    }
    final roll = Random().nextInt(6) + 1;
    final damage = (roll / 2).ceil();
    widget.enemy.alterations.remove('Riposte');
    widget.adventure.setHeroHealth(widget.adventure.health - damage);
    widget.adventure.log('Riposte spent: D6 $roll, hero loses $damage HP.');
  }

  void _onTokensChanged() {
    widget.onChanged();
    setState(() {});
  }
}

class CombatVersusStatusPanel extends StatelessWidget {
  const CombatVersusStatusPanel({
    required this.adventure,
    required this.enemy,
    this.isRollPhase = false,
    required this.onHeroHp,
    required this.onHeroCp,
    required this.onEnemyHp,
    required this.onEnemyCp,
    required this.onEditHeroTokens,
    required this.onEditEnemyTokens,
    required this.onTokensChanged,
    this.onHeroTokenRemoved,
    this.onHeroTokenAdded,
    this.onEnemyTokenRemoved,
    this.onEnemyTokenAdded,
    this.heroTokens,
    this.enemyTokens,
    super.key,
  });

  final AdventureState adventure;
  final EnemyNode enemy;
  final VoidCallback onHeroHp;
  final VoidCallback onHeroCp;
  final VoidCallback onEnemyHp;
  final VoidCallback onEnemyCp;
  final VoidCallback onEditHeroTokens;
  final VoidCallback onEditEnemyTokens;
  final VoidCallback onTokensChanged;
  final ValueChanged<String>? onHeroTokenRemoved;
  final ValueChanged<String>? onHeroTokenAdded;
  final ValueChanged<String>? onEnemyTokenRemoved;
  final ValueChanged<String>? onEnemyTokenAdded;
  final bool isRollPhase;
  final List<String>? heroTokens;
  final List<String>? enemyTokens;

  @override
  Widget build(BuildContext context) {
    final effectiveHeroTokens = heroTokens ?? adventure.alterations;
    final effectiveEnemyTokens = enemyTokens ?? enemy.alterations;
    if (isRollPhase) {
      return Container(
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.26)),
        clipBehavior: Clip.hardEdge,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: CombatImpactAvatarWrapper(
                    hp: adventure.health,
                    cp: adventure.combatPoints,
                    tokens: effectiveHeroTokens,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _CombatBadgeButton(
                          onTap: onHeroHp,
                          child: Transform.scale(
                            scale: 0.65,
                            child: _HpHeartBadge(
                              value: adventure.health,
                              style: _CombatHpStyle.hero,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _CombatBadgeButton(
                          onTap: onHeroCp,
                          child: Transform.scale(
                            scale: 0.65,
                            child: _PcTriangleBadge(
                              value: adventure.combatPoints,
                              infinity: false,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 40,
                  color: panelBorderGrey.withValues(alpha: 0.75),
                ),
                Expanded(
                  child: CombatImpactAvatarWrapper(
                    hp: enemy.health,
                    cp: enemy.combatPoints,
                    tokens: effectiveEnemyTokens,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _CombatBadgeButton(
                          onTap: onEnemyHp,
                          child: Transform.scale(
                            scale: 0.65,
                            child: _HpHeartBadge(
                              value: enemy.health,
                              style: _CombatHpStyle.enemy,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _CombatBadgeButton(
                          onTap:
                              enemy.profileKey == 'naraxus' ||
                                  enemy.profileKey == 'ourokhor' ||
                                  enemy.profileKey == 'viseer'
                              ? () {}
                              : onEnemyCp,
                          child: Transform.scale(
                            scale: 0.65,
                            child: _PcTriangleBadge(
                              value: enemy.combatPoints,
                              infinity:
                                  enemy.profileKey == 'naraxus' ||
                                  enemy.profileKey == 'ourokhor' ||
                                  enemy.profileKey == 'viseer',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 45,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 0, 6, 7),
                      child: CompactItemStrip(
                        label: 'Tokens',
                        emptyText: 'Tokens',
                        items: effectiveHeroTokens,
                        accent: heroAccent,
                        background: Colors.black.withValues(alpha: 0.22),
                        border: panelBorderGrey,
                        onTokensChanged: onTokensChanged,
                        onTokenRemoved: onHeroTokenRemoved,
                        onTokenAdded: onHeroTokenAdded,
                        trailing: IconButton(
                          tooltip: 'Edit tokens',
                          visualDensity: VisualDensity.compact,
                          onPressed: onEditHeroTokens,
                          icon: const Icon(Icons.edit, size: 16),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 45,
                  color: panelBorderGrey.withValues(alpha: 0.75),
                ),
                Expanded(
                  child: SizedBox(
                    height: 45,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 0, 6, 7),
                      child: CompactItemStrip(
                        label: 'Tokens',
                        emptyText: 'Tokens',
                        items: effectiveEnemyTokens,
                        accent: enemy.rank.color,
                        background: Colors.black.withValues(alpha: 0.22),
                        border: panelBorderGrey,
                        onTokensChanged: onTokensChanged,
                        onTokenRemoved: onEnemyTokenRemoved,
                        onTokenAdded: onEnemyTokenAdded,
                        trailing: IconButton(
                          tooltip: 'Edit tokens',
                          visualDensity: VisualDensity.compact,
                          onPressed: onEditEnemyTokens,
                          icon: const Icon(Icons.edit, size: 16),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      height: 196,
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.26)),
      clipBehavior: Clip.none,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Row(
            children: [
              Expanded(
                child: CombatImpactAvatarWrapper(
                  hp: adventure.health,
                  cp: adventure.combatPoints,
                  tokens: effectiveHeroTokens,
                  child: _CombatantVersusHalf(
                    title: adventure.hero.label,
                    hp: adventure.health,
                    cp: adventure.combatPoints,
                    tokens: effectiveHeroTokens,
                    accent: heroAccent,
                    portraitAsset: adventure.hero.asset,
                    portraitAlignment: adventure.hero.imageAlignment,
                    portraitScale: min(adventure.hero.imageScale, 1.08),
                    hpStyle: _CombatHpStyle.hero,
                    onHp: onHeroHp,
                    onCp: onHeroCp,
                    onEditTokens: onEditHeroTokens,
                    onTokensChanged: onTokensChanged,
                    onTokenRemoved: onHeroTokenRemoved,
                    onTokenAdded: onHeroTokenAdded,
                    imageOnRight: false,
                  ),
                ),
              ),
              Container(
                width: 1,
                color: panelBorderGrey.withValues(alpha: 0.75),
              ),
              Expanded(
                child: CombatImpactAvatarWrapper(
                  hp: enemy.health,
                  cp: enemy.combatPoints,
                  tokens: effectiveEnemyTokens,
                  child: _CombatantVersusHalf(
                    title: enemy.label,
                    hp: enemy.health,
                    cp: enemy.combatPoints,
                    tokens: effectiveEnemyTokens,
                    accent: enemy.rank.color,
                    portraitAsset: enemy.previewAsset,
                    portraitAlignment: enemy.profileKey == 'naraxus'
                        ? Alignment.center
                        : Alignment.centerLeft,
                    hpStyle: _CombatHpStyle.enemy,
                    infiniteCp:
                        enemy.profileKey == 'naraxus' ||
                        enemy.profileKey == 'ourokhor' ||
                        enemy.profileKey == 'viseer',
                    onHp: onEnemyHp,
                  onCp: onEnemyCp,
                  onEditTokens: onEditEnemyTokens,
                  onTokensChanged: onTokensChanged,
                  onTokenRemoved: onEnemyTokenRemoved,
                  onTokenAdded: onEnemyTokenAdded,
                  imageOnRight: true,
                ),
                ),
              ),
            ],
          ),
          Positioned(
            top: 66,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.66),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: panelBorderGrey),
                ),
                child: const Text(
                  'VS',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _CombatHpStyle { enemy, hero }

class _CombatantVersusHalf extends StatelessWidget {
  const _CombatantVersusHalf({
    required this.title,
    required this.hp,
    required this.cp,
    required this.tokens,
    required this.accent,
    required this.portraitAsset,
    required this.portraitAlignment,
    required this.hpStyle,
    required this.onHp,
    required this.onCp,
    required this.onEditTokens,
    required this.onTokensChanged,
    this.onTokenRemoved,
    this.onTokenAdded,
    this.portraitScale = 1,
    this.imageOnRight = false,
    this.infiniteCp = false,
  });

  final String title;
  final int hp;
  final int cp;
  final List<String> tokens;
  final Color accent;
  final String portraitAsset;
  final Alignment portraitAlignment;
  final double portraitScale;
  final _CombatHpStyle hpStyle;
  final VoidCallback onHp;
  final VoidCallback onCp;
  final VoidCallback onEditTokens;
  final VoidCallback onTokensChanged;
  final ValueChanged<String>? onTokenRemoved;
  final ValueChanged<String>? onTokenAdded;
  final bool imageOnRight;
  final bool infiniteCp;

  @override
  Widget build(BuildContext context) {
    final portrait = Expanded(
      flex: 7,
      child: _NamedCombatPortrait(
        title: title,
        asset: portraitAsset,
        alignment: portraitAlignment,
        scale: portraitScale,
        accent: accent,
      ),
    );
    final stats = Expanded(
      flex: 5,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _CombatBadgeButton(
              onTap: onHp,
              child: _HpHeartBadge(value: hp, style: hpStyle),
            ),
            const SizedBox(height: 8),
            _CombatBadgeButton(
              onTap: infiniteCp ? () {} : onCp,
              child: _PcTriangleBadge(value: cp, infinity: infiniteCp),
            ),
          ],
        ),
      ),
    );
    return Column(
      children: [
        Expanded(
          child: Row(
            children: imageOnRight ? [stats, portrait] : [portrait, stats],
          ),
        ),
        SizedBox(
          height: 45,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 7),
            child: CompactItemStrip(
              label: 'Tokens',
              emptyText: 'Tokens',
              items: tokens,
              accent: accent,
              background: Colors.black.withValues(alpha: 0.22),
              border: panelBorderGrey,
              onTokensChanged: onTokensChanged,
              onTokenRemoved: onTokenRemoved,
              onTokenAdded: onTokenAdded,
              trailing: IconButton(
                tooltip: 'Edit tokens',
                visualDensity: VisualDensity.compact,
                onPressed: onEditTokens,
                icon: const Icon(Icons.edit, size: 16),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NamedCombatPortrait extends StatelessWidget {
  const _NamedCombatPortrait({
    required this.title,
    required this.asset,
    required this.alignment,
    required this.accent,
    this.scale = 1,
  });

  final String title;
  final String asset;
  final Alignment alignment;
  final Color accent;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: Transform.scale(
            scale: scale,
            child: Image.asset(
              asset,
              fit: BoxFit.cover,
              alignment: _topCropAlignment(alignment),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0),
                  Colors.black.withValues(alpha: 0.78),
                ],
              ),
            ),
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: accent,
                fontSize: 12,
                fontWeight: FontWeight.w900,
                shadows: const [Shadow(color: Colors.black, blurRadius: 8)],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Alignment _topCropAlignment(Alignment alignment) {
  return Alignment(alignment.x.clamp(-1.0, 1.0).toDouble(), -1);
}

Alignment _heroEyeAlignment(HeroType hero) {
  return switch (hero) {
    HeroType.barbare => const Alignment(0, -0.62),
    HeroType.elfeLunaire => const Alignment(0, -0.70),
    HeroType.tacticien => const Alignment(0, -0.66),
    HeroType.monk => const Alignment(0, -0.78),
    HeroType.paladin => const Alignment(0, -0.72),
    HeroType.pyromancer => const Alignment(0, -0.76),
    HeroType.shadowThief => const Alignment(0, -0.72),
    HeroType.spiderman => const Alignment(0, -0.58),
    HeroType.benjamin => const Alignment(0, -0.20),
    _ => const Alignment(0, -0.66),
  };
}

Alignment _minionEyeAlignment(EnemyNode enemy) {
  if (enemy.profileKey == 'naraxus') {
    return Alignment.center;
  }
  return switch (enemy.profileKey) {
    'rat-de-la-rue' => const Alignment(-0.18, -0.58),
    'fee' => const Alignment(0, -0.76),
    'ronin-vagabond' => const Alignment(0, -0.72),
    'enchanteur-gobelin' => const Alignment(-0.12, -0.64),
    'archer-de-lombre' => const Alignment(0, -0.68),
    _ => const Alignment(0, -0.68),
  };
}

BoxFit _minionEyeFit(EnemyNode enemy) {
  return BoxFit.cover;
}

class _CombatBadgeButton extends StatelessWidget {
  const _CombatBadgeButton({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(width: 74, height: 62, child: Center(child: child)),
      ),
    );
  }
}

class _HpHeartBadge extends StatelessWidget {
  const _HpHeartBadge({required this.value, required this.style});

  final int value;
  final _CombatHpStyle style;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _HpHeartBadgePainter(style: style),
      child: SizedBox(
        width: 58,
        height: 48,
        child: Center(
          child: Text(
            value.clamp(0, 99).toString(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              shadows: [Shadow(color: Colors.black, blurRadius: 4)],
            ),
          ),
        ),
      ),
    );
  }
}

class _PcTriangleBadge extends StatelessWidget {
  const _PcTriangleBadge({required this.value, this.infinity = false});

  final int value;
  final bool infinity;

  @override
  Widget build(BuildContext context) {
    final safeValue = value.clamp(0, 99);
    final valueText = infinity ? '\u221E' : safeValue.toString();
    final showPcLabel = !infinity && safeValue < 10;
    return CustomPaint(
      painter: const _PcTriangleBadgePainter(),
      child: SizedBox(
        width: 58,
        height: 58,
        child: Stack(
          children: [
            Align(
              alignment: showPcLabel
                  ? const Alignment(-0.54, -0.02)
                  : const Alignment(-0.24, 0),
              child: Text(
                valueText,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.96),
                  fontSize: infinity ? 24 : (showPcLabel ? 28 : 21),
                  fontWeight: FontWeight.w900,
                  shadows: const [Shadow(color: Colors.white54, blurRadius: 8)],
                ),
              ),
            ),
            if (showPcLabel)
              Align(
                alignment: const Alignment(0.18, -0.04),
                child: Text(
                  'CP',
                  style: TextStyle(
                    color: const Color(0xff9ee8e2).withValues(alpha: 0.98),
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0,
                    shadows: const [
                      Shadow(color: Colors.white54, blurRadius: 5),
                      Shadow(color: Colors.black87, blurRadius: 2),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HpHeartBadgePainter extends CustomPainter {
  const _HpHeartBadgePainter({required this.style});

  final _CombatHpStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.5, size.height * 0.88)
      ..cubicTo(
        size.width * 0.18,
        size.height * 0.64,
        size.width * 0.03,
        size.height * 0.43,
        size.width * 0.12,
        size.height * 0.23,
      )
      ..cubicTo(
        size.width * 0.22,
        size.height * 0.02,
        size.width * 0.42,
        size.height * 0.08,
        size.width * 0.5,
        size.height * 0.24,
      )
      ..cubicTo(
        size.width * 0.58,
        size.height * 0.08,
        size.width * 0.78,
        size.height * 0.02,
        size.width * 0.88,
        size.height * 0.23,
      )
      ..cubicTo(
        size.width * 0.97,
        size.height * 0.43,
        size.width * 0.82,
        size.height * 0.64,
        size.width * 0.5,
        size.height * 0.88,
      )
      ..close();
    final fill = style == _CombatHpStyle.hero
        ? (Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xff8d1749), Color(0xffd34165)],
            ).createShader(Offset.zero & size))
        : (Paint()..color = const Color(0xff1a1a1a));
    canvas.drawPath(path, fill);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _HpHeartBadgePainter oldDelegate) {
    return oldDelegate.style != style;
  }
}

class _PcTriangleBadgePainter extends CustomPainter {
  const _PcTriangleBadgePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.22, size.height * 0.10)
      ..quadraticBezierTo(
        size.width * 0.10,
        size.height * 0.10,
        size.width * 0.10,
        size.height * 0.23,
      )
      ..lineTo(size.width * 0.10, size.height * 0.77)
      ..quadraticBezierTo(
        size.width * 0.10,
        size.height * 0.90,
        size.width * 0.22,
        size.height * 0.90,
      )
      ..lineTo(size.width * 0.78, size.height * 0.58)
      ..quadraticBezierTo(
        size.width * 0.98,
        size.height * 0.50,
        size.width * 0.78,
        size.height * 0.42,
      )
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff0f706e), Color(0xff0b4c51)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white.withValues(alpha: 0.92),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class CombatantStatusRow extends StatelessWidget {
  CombatantStatusRow.hero({
    required AdventureState adventure,
    required this.onHp,
    required this.onCp,
    required this.onEditTokens,
    this.hideCp = false,
    this.rollHistory = const [],
    super.key,
  }) : hero = adventure.hero,
       enemy = null,
       title = 'Hero',
       hp = adventure.health,
       cp = adventure.combatPoints,
       tokens = adventure.alterations,
       accent = heroAccent;

  CombatantStatusRow.enemy({
    required this.enemy,
    required this.onHp,
    required this.onCp,
    required this.onEditTokens,
    this.hideCp = false,
    this.rollHistory = const [],
    super.key,
  }) : hero = null,
       title = 'Enemy',
       hp = enemy!.health,
       cp = enemy.combatPoints,
       tokens = enemy.alterations,
       accent = enemy.rank.color;

  final HeroType? hero;
  final EnemyNode? enemy;
  final String title;
  final int hp;
  final int cp;
  final List<String> tokens;
  final Color accent;
  final VoidCallback onHp;
  final VoidCallback onCp;
  final VoidCallback onEditTokens;
  final bool hideCp;
  final List<String> rollHistory;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (hero != null)
          HeroAvatar(hero: hero!, size: 36)
        else if (enemy != null)
          EnemyRankAvatar(enemy: enemy!, size: 36),
        const SizedBox(width: 7),
        SizedBox(
          width: 68,
          child: MapStatChip(
            icon: Icons.favorite,
            label: '',
            value: hp.toString(),
            color: accent,
            accent: accent,
            borderColor: panelBorderGrey,
            onTap: onHp,
          ),
        ),
        const SizedBox(width: 6),
        if (!hideCp) ...[
          SizedBox(
            width: 68,
            child: MapStatChip(
              label: 'CP',
              value: cp.toString(),
              color: accent,
              accent: accent,
              borderColor: panelBorderGrey,
              onTap: onCp,
            ),
          ),
          const SizedBox(width: 6),
        ],
        Flexible(
          flex: hideCp ? 1 : 2,
          child: CompactItemStrip(
            label: 'Tokens',
            emptyText: 'Tokens',
            items: tokens,
            accent: accent,
            background: Colors.black.withValues(alpha: 0.32),
            border: panelBorderGrey,
            trailing: IconButton(
              tooltip: 'Edit tokens',
              visualDensity: VisualDensity.compact,
              onPressed: onEditTokens,
              icon: const Icon(Icons.edit, size: 18),
            ),
          ),
        ),
      ],
    );
  }
}

class EnemyCombatPanel extends StatefulWidget {
  const EnemyCombatPanel({
    required this.enemy,
    required this.onChanged,
    super.key,
  });

  final EnemyNode enemy;
  final VoidCallback onChanged;

  @override
  State<EnemyCombatPanel> createState() => _EnemyCombatPanelState();
}

class _EnemyCombatPanelState extends State<EnemyCombatPanel> {
  String? _editing;
  int _draftValue = 0;

  EnemyNode get enemy => widget.enemy;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xff301d1d),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: enemy.rank.color.withValues(alpha: 0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 160,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(enemy.rank.asset, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${enemy.label} - ${enemy.rank.label} (+${enemy.rank.points})',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: MapStatChip(
                  icon: Icons.favorite,
                  label: 'HP',
                  value: enemy.health.toString(),
                  color: enemy.rank.color,
                  onTap: () => _openEditor('HP', enemy.health),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: MapStatChip(
                  icon: Icons.bolt,
                  label: 'CP',
                  value: enemy.combatPoints.toString(),
                  color: Colors.amber,
                  onTap: () => _openEditor('CP', enemy.combatPoints),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xff44272f),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: enemy.rank.color),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.auto_fix_high, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          enemy.alterations
                                  .where(_isVisibleStatusTokenLabel)
                                  .isEmpty
                              ? 'Tokens'
                              : enemy.alterations
                                    .where(_isVisibleStatusTokenLabel)
                                    .join(', '),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Add token',
                        visualDensity: VisualDensity.compact,
                        onPressed: () async {
                          final values = await showAlterationDialog(
                            context,
                            enemy.alterations,
                            forMinion: true,
                            duelTokens: enemy.alterations,
                          );
                          if (values != null) {
                            setState(() {
                              enemy.alterations
                                ..clear()
                                ..addAll(values);
                            });
                            widget.onChanged();
                          }
                        },
                        icon: const Icon(Icons.edit, size: 18),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_editing != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: enemy.rank.color),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          _editing == 'HP' ? Icons.favorite : Icons.bolt,
                          color: _editing == 'HP'
                              ? enemy.rank.color
                              : Colors.amber,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _editing!,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        const Spacer(),
                        RoundIconButton(
                          icon: Icons.remove,
                          tooltip: 'Remove',
                          onPressed: () => setState(() => _draftValue--),
                        ),
                        SizedBox(
                          width: 58,
                          child: Text(
                            _draftValue.toString(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        RoundIconButton(
                          icon: Icons.add,
                          tooltip: 'Add',
                          onPressed: () => setState(() => _draftValue++),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 88,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: GameDesign.actionPrimary,
                        foregroundColor: GameDesign.goldText,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            GameDesign.buttonRadius,
                          ),
                        ),
                      ),
                      onPressed: _saveEnemyStat,
                      child: const Text(
                        'Save',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          const Text('Attacks', style: TextStyle(fontWeight: FontWeight.w900)),
          ...enemy.attacks.map((attack) => Text('- $attack')),
          const SizedBox(height: 8),
          Text('Defense: ${enemy.defense}'),
        ],
      ),
    );
  }

  void _openEditor(String label, int value) {
    setState(() {
      _editing = label;
      _draftValue = value;
    });
  }

  void _saveEnemyStat() {
    if (_editing == 'HP') {
      enemy.health = _draftValue.clamp(0, enemy.maxHealth);
    } else if (_editing == 'CP') {
      enemy.combatPoints = _draftValue.clamp(0, 99);
    }
    setState(() => _editing = null);
    widget.onChanged();
  }
}

enum DieSymbol { white, yellow, red }

DieSymbol _symbolForFace(int face) {
  if (face == 6) {
    return DieSymbol.red;
  }
  if (face >= 4) {
    return DieSymbol.yellow;
  }
  return DieSymbol.white;
}

class GameDie {
  GameDie({required this.id, this.value, this.reserved = false});

  final int id;
  int? value;
  bool reserved = false;
  bool settled = true;
  int rollTick = 0;
  bool isHexed = false;
  bool isLocked = false;
  bool isScarletWitch = false;

  int? get effectiveValue {
    if (isHexed && value == 6) {
      return null;
    }
    return value;
  }

  DieSymbol? get symbol {
    if (isScarletWitch) {
      return null;
    }
    final face = effectiveValue;
    if (face == null) {
      return null;
    }
    return _symbolForFace(face);
  }
}

class EnemyFightHeader extends StatelessWidget {
  const EnemyFightHeader({
    required this.enemy,
    required this.developerMode,
    required this.showUndo,
    required this.onUndo,
    required this.onOpenSettings,
    super.key,
  });

  final EnemyNode enemy;
  final bool developerMode;
  final bool showUndo;
  final VoidCallback onUndo;
  final VoidCallback onOpenSettings;

  void _openEnemyCard(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4,
                  child: Center(child: Image.asset(enemy.cardAsset)),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton.filled(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xff121212),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          InkWell(
            onTap: () => _openEnemyCard(context),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              width: 64,
              height: 46,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: panelBorderGrey),
                image: DecorationImage(
                  image: AssetImage(enemy.cardAsset),
                  fit: BoxFit.cover,
                  alignment: Alignment.centerLeft,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (developerMode)
                    Text(
                      enemy.profileKey ?? 'Unknown',
                      style: TextStyle(
                        color: enemy.rank.color.withValues(alpha: 0.7),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  Text(
                    enemy.label,
                    maxLines: 1,
                    style: TextStyle(
                      color: enemy.rank.color,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (showUndo) ...[
            IconButton.filledTonal(
              tooltip: 'Undo step',
              onPressed: onUndo,
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: 0.55),
                foregroundColor: const Color(0xff8f43ff),
                side: const BorderSide(color: Color(0xff8f43ff)),
              ),
              icon: const Icon(Icons.arrow_back),
            ),
            const SizedBox(width: 6),
          ],
          IconButton.filledTonal(
            tooltip: 'Combat settings',
            onPressed: onOpenSettings,
            style: IconButton.styleFrom(
              backgroundColor: Colors.black.withValues(alpha: 0.22),
              foregroundColor: developerMode
                  ? Colors.orangeAccent
                  : Colors.white,
              side: BorderSide(
                color: developerMode ? Colors.orangeAccent : panelBorderGrey,
              ),
            ),
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
    );
  }
}
