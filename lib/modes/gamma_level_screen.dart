import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import '../data/game_questions.dart';
import 'screen_orientation_helper.dart';
import 'alpha_level_screen.dart'; // For RewardType enum

class GammaLevelScreen extends StatefulWidget {
  final int level;
  final int lives;
  final int hints;
  final Function(int lives, int hints)? onStateChanged;
  final Function(int stars)? onStarsChanged;
  
  const GammaLevelScreen({
    super.key,
    required this.level,
    this.lives = 30,
    this.hints = 3,
    this.onStateChanged,
    this.onStarsChanged,
  });

  @override
  State<GammaLevelScreen> createState() => _GammaLevelScreenState();
}

class _GammaLevelScreenState extends State<GammaLevelScreen> with WidgetsBindingObserver {
  late int _energy;
  late int _hints;
  late int _timerSeconds;
  Timer? _timer;
  Timer? _previewTimer;
  Timer? _orientationCheckTimer;
  bool _restoreOrientationOnDispose = true;
  bool _timerPaused = false;
  final AudioPlayer _flipPlayer = AudioPlayer();
  final AudioPlayer _correctPlayer = AudioPlayer();
  final AudioPlayer _wrongPlayer = AudioPlayer();
  // Static shared AudioPlayer for BGM (shared across all instances to prevent restart)
  static AudioPlayer? _sharedBgmPlayer;
  static bool _bgmInitialized = false;
  int _currentPoolIndex = -1;
  int _lives = 3;

  List<_GammaCard> _cards = [];
  int? _firstFlippedIndex;
  int _matchesFound = 0;
  bool _lockBoard = false;
  bool _completed = false;
  bool _failed = false;
  int _resets = 0;
  bool _gameStarted = false;
  bool _inPreview = false;

  // Reward system
  RewardType? _rewardType;
  int _rewardAmount = 0;
  bool _rewardClaimed = false;
  String? _rewardLetter; // Reward letter for word puzzle
  static const int _previewSecondsTotal = 10;
  int _previewSeconds = _previewSecondsTotal;

  // Word puzzle for gamma stage
  static const String _wordPuzzle = 'COMMONFACTOR'; // 12 letters
  
  // State to trigger word puzzle refresh
  String _collectedLettersCache = '';

  int get _initialTimerSeconds => 90;

  @override
  void initState() {
    super.initState();
    // Add observer to handle app lifecycle
    WidgetsBinding.instance.addObserver(this);
    
    // Set landscape orientation immediately
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    lockScreenOrientation();
    
    _energy = widget.lives;
    _hints = widget.hints;
    _configureAudioContext();
    _configureAudioPlayers();
    _startBgm();
    _startLevel();
    
    // Refresh word puzzle when screen loads
    _refreshCollectedLetters();
    
    // Ensure landscape is set after widget builds (in case main.dart overrides it)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        lockScreenOrientation();
      }
    });
    
    // Start periodic orientation check to maintain landscape even when notifications appear
    _orientationCheckTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        lockScreenOrientation();
      }
    });
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh word puzzle when screen becomes visible again
    _refreshCollectedLetters();
    // Aggressively ensure landscape orientation is maintained
    if (mounted) {
      // Use a small delay to ensure it takes effect after dependencies change
      Future.microtask(() {
        if (mounted) {
          SystemChrome.setPreferredOrientations([
            DeviceOrientation.landscapeLeft,
            DeviceOrientation.landscapeRight,
          ]);
          lockScreenOrientation();
        }
      });
    }
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // When app resumes, ensure landscape orientation is maintained
    if (state == AppLifecycleState.resumed && mounted) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  Future<void> _configureAudioPlayers() async {
    try {
      // Use static shared player to prevent restart when navigating to next level
      _sharedBgmPlayer ??= AudioPlayer();
      
      // Configure BGM to use mediaPlayer mode for continuous playback
      await _sharedBgmPlayer!.setPlayerMode(PlayerMode.mediaPlayer);

      // Configure sound effects to NOT request audio focus
      // This allows them to play alongside background music without interfering
      final soundEffectsContext = AudioContext(
        android: AudioContextAndroid(
          audioFocus: AndroidAudioFocus
              .none, // Don't request focus - play alongside music
          stayAwake: false,
        ),
      );

      await _flipPlayer.setAudioContext(soundEffectsContext);
      await _correctPlayer.setAudioContext(soundEffectsContext);
      await _wrongPlayer.setAudioContext(soundEffectsContext);

      // Configure sound effects to use lowLatency mode so they don't interfere with BGM
      await _flipPlayer.setPlayerMode(PlayerMode.lowLatency);
      await _correctPlayer.setPlayerMode(PlayerMode.lowLatency);
      await _wrongPlayer.setPlayerMode(PlayerMode.lowLatency);
    } catch (e) {
      debugPrint('Error configuring audio players: $e');
    }
  }

  Future<void> _configureAudioContext() async {
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          android: AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: false,
            contentType: AndroidContentType.music,
            audioFocus: AndroidAudioFocus.gain,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: {AVAudioSessionOptions.mixWithOthers},
          ),
        ),
      );
    } catch (e) {
      debugPrint('Error setting audio context: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _previewTimer?.cancel();
    _orientationCheckTimer?.cancel();
    _correctPlayer.dispose();
    _wrongPlayer.dispose();
    _flipPlayer.dispose();
    
    // Only stop BGM if going back to level selection (not when continuing to next level)
    // This prevents BGM from restarting when navigating to next level
    if (_restoreOrientationOnDispose) {
      stopBgm(); // Stop and dispose shared BGM player when leaving gamma stage
      // If _restoreOrientationOnDispose is false, we're navigating to next level,
      // so don't stop the shared player to keep music playing
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
      unlockScreenOrientation();
      Future.delayed(const Duration(milliseconds: 300), () {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      });
    }
    super.dispose();
  }

  void _startLevel() {
    _pickRandomPool();
    _buildCardsForLevel();
    _matchesFound = 0;
    _firstFlippedIndex = null;
    _lockBoard = false;
    _completed = false;
    _failed = false;
    _lives = 3;
    _timerSeconds = _initialTimerSeconds;
    _timer?.cancel();
    _previewTimer?.cancel();
    _previewSeconds = _previewSecondsTotal;
    _gameStarted = false;
    _inPreview = false;
    _setAllFlipped(false);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (!_gameStarted || _inPreview || _timerPaused) return;
      setState(() {
        _timerSeconds--;
        if (_timerSeconds <= 0) {
          _timerSeconds = 0;
          _handleFail();
        }
      });
    });
    setState(() {});
  }

  void _buildCardsForLevel() {
    final pairsAll = GameQuestions.getGammaPairs();
    final levelIndex = _currentPoolIndex.clamp(0, pairsAll.length - 1);
    // Levels 1-10: 3 pairs (6 cards), Levels 11-20: 6 pairs (12 cards)
    final numPairs = widget.level <= 10 ? 3 : 6;
    final pairs = pairsAll[levelIndex]
        .take(numPairs)
        .toList();

    final cards = <_GammaCard>[];
    for (int i = 0; i < pairs.length; i++) {
      final pair = pairs[i];
      cards.add(
        _GammaCard(id: i, text: pair['expanded'] ?? '', isExpanded: true),
      );
      cards.add(
        _GammaCard(id: i, text: pair['factored'] ?? '', isExpanded: false),
      );
    }
    cards.shuffle(Random());
    _cards = cards;
  }

  void _pickRandomPool() {
    final pools = GameQuestions.getGammaPairs();
    if (pools.isEmpty) {
      _currentPoolIndex = 0;
      return;
    }
    final rand = Random();
    int next = rand.nextInt(pools.length);
    if (pools.length > 1 && next == _currentPoolIndex) {
      next = (next + 1) % pools.length;
    }
    _currentPoolIndex = next;
  }

  void _handleTap(int index) {
    if (_lockBoard || _completed || _failed || !_gameStarted || _inPreview) {
      return;
    }
    if (_cards[index].isFlipped || _cards[index].isMatched) return;

    setState(() {
      _cards[index] = _cards[index].copyWith(isFlipped: true);
    });
    _playFlipSound();

    if (_firstFlippedIndex == null) {
      _firstFlippedIndex = index;
      return;
    }

    final firstIndex = _firstFlippedIndex!;
    final firstCard = _cards[firstIndex];
    final secondCard = _cards[index];

    _firstFlippedIndex = null;

    final isMatch =
        firstCard.id == secondCard.id &&
        firstCard.isExpanded != secondCard.isExpanded;

    if (isMatch) {
      setState(() {
        _cards[firstIndex] = firstCard.copyWith(isMatched: true);
        _cards[index] = secondCard.copyWith(isMatched: true);
        _matchesFound++;
      });
      // Play sound first, then show feedback
      _timerPaused = true;
      _playCorrectSound().then((_) {
        if (mounted) {
          _showFeedbackDialog(
            isCorrect: true,
            expandedCard: firstCard.isExpanded ? firstCard.text : secondCard.text,
            factoredCard: firstCard.isExpanded ? secondCard.text : firstCard.text,
          ).then((_) {
            if (mounted) {
              _timerPaused = false; // Resume timer
              if (_matchesFound >= _totalPairs) {
                _handleComplete();
              }
            }
          });
        }
      });
    } else {
      _lives = (_lives - 1).clamp(0, 3);
      _lockBoard = true;
      
      // Play sound first, then show feedback for incorrect match
      _timerPaused = true;
      _playWrongSound().then((_) {
        if (mounted) {
          _showFeedbackDialog(
            isCorrect: false,
            expandedCard: firstCard.isExpanded ? firstCard.text : secondCard.text,
            factoredCard: firstCard.isExpanded ? secondCard.text : firstCard.text,
            wrongExpanded: firstCard.isExpanded ? firstCard.text : null,
            wrongFactored: firstCard.isExpanded ? null : firstCard.text,
          ).then((_) {
            if (!mounted) return;
            _timerPaused = false; // Resume timer
            // Reset cards immediately so user can try again right away
            setState(() {
              _cards[firstIndex] = firstCard.copyWith(isFlipped: false);
              _cards[index] = secondCard.copyWith(isFlipped: false);
            });
            _playFlipSound();
            _lockBoard = false;
            if (_lives <= 0) {
              _handleFail();
            }
          });
        }
      });
    }
  }

  // Calculate reward based on level and time
  void _calculateReward() {
    int baseReward = widget.level * 10;
    int timeBonus = ((60 - _timerSeconds) ~/ 6).clamp(0, 10);
    _rewardAmount = baseReward + timeBonus;

    final random = DateTime.now().millisecondsSinceEpoch % 2;
    switch (random) {
      case 0:
        _rewardType = RewardType.stars;
        break;
      case 1:
        _rewardType = RewardType.energy;
        _rewardAmount = (_rewardAmount / 2).round().clamp(1, 20);
        break;
    }
  }

  // Claim reward
  Future<void> _claimReward() async {
    if (_rewardType == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      switch (_rewardType!) {
        case RewardType.stars:
          final currentStars = prefs.getInt('totalStars') ?? 0;
          final newTotal = currentStars + _rewardAmount;
          await prefs.setInt('totalStars', newTotal);
          // Verify the save by reading back
          final verifiedStars = prefs.getInt('totalStars') ?? 0;
          debugPrint('✅ Gamma Level ${widget.level}: Reward claimed: +$_rewardAmount stars. Old: $currentStars, New: $newTotal, Verified: $verifiedStars');
          // Notify parent about stars change - use verified value
          if (widget.onStarsChanged != null) {
            widget.onStarsChanged!(verifiedStars);
            debugPrint('✅ Gamma Level ${widget.level}: onStarsChanged callback called with $verifiedStars');
          } else {
            debugPrint('⚠️ Gamma Level ${widget.level}: onStarsChanged callback is null!');
          }
          break;
        case RewardType.energy:
          // Get current energy from SharedPreferences to ensure we add to the total
          final currentEnergy = prefs.getInt('totalLives') ?? widget.lives;
          final newEnergy = (currentEnergy + _rewardAmount).clamp(0, 999);
          _energy = newEnergy;
          await prefs.setInt('totalLives', newEnergy);
          widget.onStateChanged?.call(newEnergy, _hints);
          debugPrint('✅ Gamma Level ${widget.level}: Reward claimed: +$_rewardAmount energy. Old: $currentEnergy, New: $newEnergy');
          break;
        case RewardType.hints:
          // Get current energy from SharedPreferences to ensure we add to the total
          final currentEnergy = prefs.getInt('totalLives') ?? widget.lives;
          final newEnergy = (currentEnergy + _rewardAmount).clamp(0, 999);
          _energy = newEnergy;
          await prefs.setInt('totalLives', newEnergy);
          widget.onStateChanged?.call(newEnergy, _hints);
          debugPrint('✅ Gamma Level ${widget.level}: Reward claimed: +$_rewardAmount energy (hints). Old: $currentEnergy, New: $newEnergy');
          break;
      }
      setState(() {
        _rewardClaimed = true;
      });
    } catch (e) {
      debugPrint('Error claiming reward: $e');
    }
  }

  String _getRewardText() {
    if (_rewardType == null) return '';
    switch (_rewardType!) {
      case RewardType.stars:
        return '+$_rewardAmount Stars';
      case RewardType.energy:
        return '+$_rewardAmount Energy';
      case RewardType.hints:
        return '+$_rewardAmount Energy';
    }
  }

  IconData _getRewardIcon() {
    if (_rewardType == null) return Icons.star;
    switch (_rewardType!) {
      case RewardType.stars:
        return Icons.star;
      case RewardType.energy:
        return Icons.favorite;
      case RewardType.hints:
        return Icons.favorite;
    }
  }

  Color _getRewardColor() {
    if (_rewardType == null) return Colors.blue;
    switch (_rewardType!) {
      case RewardType.stars:
        return Colors.amber;
      case RewardType.energy:
        return Colors.red;
      case RewardType.hints:
        return Colors.red;
    }
  }

  void _handleComplete() async {
    if (_completed) return;
    _completed = true;
    _timer?.cancel();

    // Calculate reward
    _calculateReward();
    _rewardClaimed = false;

    final prefs = await SharedPreferences.getInstance();
    final currentCorrect =
        prefs.getInt('gamma_level_${widget.level}_correct') ?? 0;
    await prefs.setInt(
      'gamma_level_${widget.level}_correct',
      currentCorrect + 1,
    );
    await prefs.setBool('gamma_level_${widget.level}_completed', true);
    // Clear failed status when completed correctly
    await prefs.setBool('gamma_level_${widget.level}_failed', false);
    if (widget.level < 20) {
      await prefs.setBool('gamma_level_${widget.level + 1}_unlocked', true);
    }
    
    // If this is level 20 (last Gamma level), check if all Gamma levels are completed
    // If so, unlock Delta level 1
    if (widget.level == 20) {
      bool allGammaCompleted = true;
      for (int gammaLevel = 1; gammaLevel <= 20; gammaLevel++) {
        if (!(prefs.getBool('gamma_level_${gammaLevel}_completed') ?? false)) {
          allGammaCompleted = false;
          break;
        }
      }
      if (allGammaCompleted) {
        // Unlock Delta level 1 when all Gamma levels are completed
        await prefs.setBool('delta_level_1_unlocked', true);
      }
    }
    widget.onStateChanged?.call(_energy, _hints);

    if (!mounted) return;
    _showLevelCompleteDialog();
  }

  Future<bool> _areAllLevelsCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    for (int i = 1; i <= 20; i++) {
      final completed = prefs.getBool('gamma_level_${i}_completed') ?? false;
      if (!completed) {
        return false;
      }
    }
    return true;
  }

  // Assign random letter to word puzzle for this level
  // Ensures one letter per level, even if letter appears multiple times in word
  // Example: If O appears 3 times, only one O is collected per level
  Future<void> _assignLetterToPuzzle(int level) async {
    if (level > 20) return; // 20 levels total
    
    final prefs = await SharedPreferences.getInstance();
    final target = _wordPuzzle.toUpperCase(); // "COMMONFACTOR"
    
    // Check if letter already assigned for this level
    final assignedLetter = prefs.getString('gamma_level_${level}_letter');
    if (assignedLetter != null) {
      if (assignedLetter.isEmpty) {
        // This level has no letter reward, don't assign anything
        return;
      }
      // Letter already assigned - check if it's already in the puzzle to prevent duplicates
      String slots = prefs.getString('gamma_word_puzzle_slots') ??
          List.filled(target.length, ' ').join();
      final chars = slots.split('');
      bool alreadyPlaced = false;
      for (int i = 0; i < target.length; i++) {
        if (target[i] == assignedLetter && chars[i] == assignedLetter) {
          alreadyPlaced = true;
          break;
        }
      }
      if (alreadyPlaced) {
        debugPrint('✅ Gamma Level $level: Letter "$assignedLetter" already in puzzle, skipping');
        return;
      }
      // Letter assigned but not yet in puzzle, place it (ONE letter only)
      await _placeLetterInPuzzle(assignedLetter);
      return;
    }
    
    // Fixed letter assignments for Gamma levels 1-20
    // COMMONFACTOR = C, O, M, M, O, N, F, A, C, T, O, R (12 letters)
    // 12 levels with letters, 8 levels without letters
    // Level 20 must always have a letter
    final fixedLetters = [
      'M', // Level 1
      'O', // Level 2
      'C', // Level 3
      'T', // Level 4
      'A', // Level 5
      '',  // Level 6 (no letter)
      'O', // Level 7
      'M', // Level 8
      '',  // Level 9 (no letter)
      'R', // Level 10
      'F', // Level 11
      '',  // Level 12 (no letter)
      'C', // Level 13
      '',  // Level 14 (no letter)
      '',  // Level 15 (no letter)
      'N', // Level 16
      '',  // Level 17 (no letter)
      '',  // Level 18 (no letter)
      '',  // Level 19 (no letter)
      'O', // Level 20 (last level - always has letter)
    ];
    
    // Get the letter for this level
    if (level < 1 || level > fixedLetters.length) {
      return; // Invalid level
    }
    final letterToAssign = fixedLetters[level - 1];
    
    // If this level has no letter reward (empty slot), don't assign anything
    if (letterToAssign.isEmpty) {
      // Store empty string to mark this level has no letter
      await prefs.setString('gamma_level_${level}_letter', '');
      return;
    }
    
    // Get current puzzle state
    String slots =
        prefs.getString('gamma_word_puzzle_slots') ??
        List.filled(target.length, ' ').join();
    final chars = slots.split('');
    
    // Find the first available position for this letter in the target word
    // IMPORTANT: One level = one letter, placed in the correct position only
    int? positionToFill;
    for (int i = 0; i < target.length; i++) {
      if (target[i] == letterToAssign && chars[i].trim().isEmpty) {
        positionToFill = i;
        break; // Only place ONE letter per level
      }
    }
    
    // If no correct position found for this letter, don't place it anywhere
    // This ensures letters are only placed in their correct positions
    if (positionToFill == null) {
      debugPrint('⚠️ Gamma Level $level: No available position for letter "$letterToAssign"');
      return; // Don't place letter if correct position is already filled
    }
    
    // Place the letter at the chosen position (ONE letter per level)
    chars[positionToFill] = letterToAssign;
    await prefs.setString('gamma_word_puzzle_slots', chars.join());
    
    // Store which letter was assigned to this level (one letter per level)
    await prefs.setString('gamma_level_${level}_letter', letterToAssign);
    debugPrint('✅ Gamma Level $level: Letter "$letterToAssign" assigned to position $positionToFill (one letter per level)');
    
    // Update cache
    _collectedLettersCache = chars.join();
    if (mounted) {
      setState(() {}); // Trigger rebuild to show updated puzzle
    }
  }
  
  // Place a specific letter in the puzzle (used when level already has assigned letter)
  // IMPORTANT: Only places ONE letter, checks if already placed to prevent duplicates
  Future<void> _placeLetterInPuzzle(String letter) async {
    final prefs = await SharedPreferences.getInstance();
    final target = _wordPuzzle.toUpperCase();
    String slots =
        prefs.getString('gamma_word_puzzle_slots') ??
        List.filled(target.length, ' ').join();
    final chars = slots.split('');
    final upper = letter.toUpperCase();
    
    // Check if this letter is already placed in the puzzle
    bool letterAlreadyPlaced = false;
    for (int i = 0; i < target.length; i++) {
      if (target[i] == upper && chars[i] == upper) {
        letterAlreadyPlaced = true;
        break;
      }
    }
    
    // If letter is already placed, don't place it again
    if (letterAlreadyPlaced) {
      debugPrint('✅ Gamma: Letter "$upper" already placed in puzzle, skipping duplicate placement');
      return;
    }
    
    // Find first empty position for this letter and place it (ONE letter only)
    for (int i = 0; i < target.length; i++) {
      if (target[i] == upper && chars[i].trim().isEmpty) {
        chars[i] = upper;
        break; // Only place ONE letter
      }
    }
    await prefs.setString('gamma_word_puzzle_slots', chars.join());
    _collectedLettersCache = chars.join();
    if (mounted) {
      setState(() {}); // Trigger rebuild
    }
  }

  // Get collected letters for word puzzle (always fresh from SharedPreferences)
  Future<String> _getCollectedLetters() async {
    final prefs = await SharedPreferences.getInstance();
    final letters = prefs.getString('gamma_word_puzzle_slots') ??
        List.filled(_wordPuzzle.length, ' ').join();
    _collectedLettersCache = letters; // Update cache for immediate display
    return letters;
  }
  
  // Refresh collected letters (call when coming back to screen)
  Future<void> _refreshCollectedLetters() async {
    final prefs = await SharedPreferences.getInstance();
    final letters = prefs.getString('gamma_word_puzzle_slots') ??
        List.filled(_wordPuzzle.length, ' ').join();
    _collectedLettersCache = letters;
    if (mounted) {
      setState(() {}); // Trigger rebuild to show updated puzzle
    }
  }

  void _showLevelCompleteDialog() async {
    // Assign letter to puzzle when level is completed (12 levels with letters for COMMONFACTOR)
    await _assignLetterToPuzzle(widget.level);
    
    // Get the reward letter for this level to display in dialog
    final prefs = await SharedPreferences.getInstance();
    final assignedLetter = prefs.getString('gamma_level_${widget.level}_letter');
    setState(() {
      _rewardLetter = (assignedLetter != null && assignedLetter.isNotEmpty) ? assignedLetter : null;
    });
    
    // Check if all levels are completed
    final allCompleted = await _areAllLevelsCompleted();
    
    if (allCompleted) {
      // Show the special completion dialog
      _showStageCompleteDialog();
      return;
    }
    
    final isLastLevel = widget.level >= 20;
    final gammaBlue = const Color(0xFF1E88E5);
    final gammaTeal = const Color(0xFF00ACC1);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.75,
            maxWidth: MediaQuery.of(context).size.width * 0.6,
          ),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                gammaBlue.withOpacity(0.95),
                gammaTeal.withOpacity(0.85),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.cyan, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.5),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              const Icon(Icons.psychology, color: Colors.cyan, size: 20),
              const SizedBox(height: 4),
              const Text(
                'Level Complete!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
                // Time
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.cyan.withOpacity(0.5),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    'Time: ${_formatTime(_timerSeconds)}',
                    style: const TextStyle(
                      color: Colors.cyan,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                // Reward letter (if any)
                if (_rewardLetter != null && _rewardLetter!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.cyan.withOpacity(0.3),
                          Colors.cyan.withOpacity(0.2),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.cyan,
                        width: 2,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.abc,
                          color: Colors.cyan,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Letter: $_rewardLetter',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                // Reward section
                if (_rewardType != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: _rewardClaimed
                            ? [Colors.grey.shade600, Colors.grey.shade700]
                            : [
                                _getRewardColor().withOpacity(0.3),
                                _getRewardColor().withOpacity(0.2),
                              ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _rewardClaimed
                            ? Colors.grey.shade500
                            : _getRewardColor(),
                        width: 2,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _rewardClaimed
                              ? Icons.check_circle
                              : _getRewardIcon(),
                          color: _rewardClaimed
                              ? Colors.green.shade300
                              : _getRewardColor(),
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            _rewardClaimed
                                ? 'Reward Claimed!'
                                : _getRewardText(),
                            style: TextStyle(
                              color: _rewardClaimed
                                  ? Colors.green.shade300
                                  : Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!_rewardClaimed) ...[
                    const SizedBox(height: 4),
                    ElevatedButton(
                      onPressed: () {
                        _claimReward().then((_) {
                          if (mounted) {
                            Navigator.of(context).pop();
                            _showLevelCompleteDialog();
                          }
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _getRewardColor(),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 5,
                      ),
                          child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.card_giftcard, size: 14),
                          const SizedBox(width: 4),
                          const Text(
                            'Claim Reward',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                ],
                // Action buttons
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          Navigator.of(context).pop(); // Go back
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white.withOpacity(0.2),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: Colors.white.withOpacity(0.5),
                              width: 2,
                            ),
                          ),
                        ),
                        child: const Text(
                          'Back',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    if (!isLastLevel && _rewardClaimed) ...[
                      const SizedBox(width: 6),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            _restoreOrientationOnDispose = false;
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (_) => GammaLevelScreen(
                                  level: widget.level + 1,
                                  lives: _energy,
                                  hints: _hints,
                                  onStateChanged: widget.onStateChanged,
                                  onStarsChanged: widget.onStarsChanged,
                                ),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.cyan,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 5,
                          ),
                          child: const Text(
                            'Continue',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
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

  void _showStageCompleteDialog() {
    final gammaTeal = const Color(0xFF00D8FF);
    final darkBlue = const Color(0xFF0A0E27);
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => LayoutBuilder(
        builder: (dialogContext, constraints) {
          final screenWidth = MediaQuery.of(context).size.width;
          final screenHeight = MediaQuery.of(context).size.height;
          final dialogPadding = (screenWidth * 0.025).clamp(12.0, 16.0);
          
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular((screenWidth * 0.03).clamp(12.0, 20.0)),
            ),
            child: IntrinsicHeight(
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: screenWidth * 0.6,
                ),
                padding: EdgeInsets.all(dialogPadding),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      gammaTeal.withOpacity(0.95),
                      darkBlue.withOpacity(0.9),
                    ],
                  ),
                  borderRadius: BorderRadius.circular((screenWidth * 0.03).clamp(12.0, 20.0)),
                  border: Border.all(
                    color: gammaTeal,
                    width: (screenWidth * 0.006).clamp(2.0, 4.0),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.5),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.psychology,
                      color: gammaTeal,
                      size: (screenWidth * 0.06).clamp(32.0, 48.0),
                    ),
                    SizedBox(height: (screenWidth * 0.015).clamp(6.0, 10.0)),
                    Text(
                      'Stage GAMMA COMPLETE!',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: (screenWidth * 0.04).clamp(18.0, 24.0),
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: (screenWidth * 0.02).clamp(8.0, 12.0)),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Text(
                          "Stage GAMMA COMPLETE! You crushed the Common Factor challenge! You found all 6 pairs of expanded and factored expressions. You've officially unlocked the next stage! Get ready for Delta!",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: (screenWidth * 0.022).clamp(12.0, 16.0),
                            height: 1.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    SizedBox(height: (screenWidth * 0.025).clamp(12.0, 16.0)),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          Navigator.of(context).pop(true);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: gammaTeal,
                          foregroundColor: Colors.black,
                          padding: EdgeInsets.symmetric(
                            vertical: (screenHeight * 0.015).clamp(10.0, 14.0),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular((screenWidth * 0.02).clamp(10.0, 14.0)),
                          ),
                          elevation: 5,
                        ),
                        child: Text(
                          'Continue',
                          style: TextStyle(
                            fontSize: (screenWidth * 0.025).clamp(14.0, 18.0),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  void _handleFail() async {
    if (_failed) return;
    _failed = true;
    _timer?.cancel();
    setState(() {
      _energy = (_energy - 1).clamp(0, 999);
    });
    widget.onStateChanged?.call(_energy, _hints);

    final prefs = await SharedPreferences.getInstance();

    // Track wrong answer attempt (level failed)
    final currentWrong = prefs.getInt('gamma_level_${widget.level}_wrong') ?? 0;
    await prefs.setInt('gamma_level_${widget.level}_wrong', currentWrong + 1);

    // Mark level as failed in SharedPreferences
    await prefs.setBool('gamma_level_${widget.level}_failed', true);

    _showGameOverDialog();
  }

  void _useHint() {
    if (_hints <= 0 ||
        _lockBoard ||
        _completed ||
        _failed ||
        !_gameStarted ||
        _inPreview) {
      return;
    }
    final hidden = _cards
        .asMap()
        .entries
        .where((e) => !e.value.isMatched && !e.value.isFlipped)
        .map((e) => e.key)
        .toList();
    if (hidden.length < 2) return;
    hidden.shuffle();
    final first = hidden[0];
    final second = hidden.firstWhere(
      (i) =>
          _cards[i].id == _cards[first].id &&
          _cards[i].isExpanded != _cards[first].isExpanded,
      orElse: () => -1,
    );
    if (second == -1) return;
    setState(() {
      _hints = (_hints - 1).clamp(0, 999);
    });
    widget.onStateChanged?.call(_energy, _hints);
    // Temporarily reveal the matching pair
    setState(() {
      _cards[first] = _cards[first].copyWith(isFlipped: true);
      _cards[second] = _cards[second].copyWith(isFlipped: true);
    });
    _playFlipSound();
    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted || _completed) return;
      setState(() {
        _cards[first] = _cards[first].copyWith(isFlipped: false);
        _cards[second] = _cards[second].copyWith(isFlipped: false);
      });
      _playFlipSound();
    });
  }

  int get _totalPairs => _cards.length ~/ 2;

  @override
  Widget build(BuildContext context) {
    final Color accent = const Color(0xFF00D8FF);
    final Color bg = const Color(0xFF0A1430);

    return PopScope(
      canPop: !_gameStarted, // Only allow pop if game not started
      onPopInvoked: (didPop) {
        if (didPop) return;
        if (_gameStarted) {
          _showBackConfirmationDialog();
        }
      },
      child: Scaffold(
      backgroundColor: bg,
      body: Stack(
        children: [
          SafeArea(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF0A1430), Color(0xFF0D1C45)],
                ),
              ),
              child: Row(
                children: [
                  _buildStatsPanel(accent),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildTopBanner(),
                          const SizedBox(height: 8),
                          _buildHeader(accent),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              if (!_gameStarted &&
                                  !_inPreview &&
                                  !_failed &&
                                  !_completed)
                                ElevatedButton(
                                  onPressed: _beginPreviewThenStart,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.lightGreenAccent,
                                    foregroundColor: Colors.black,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text(
                                    'START',
                                    style: TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              if (_inPreview)
                                Padding(
                                  padding: const EdgeInsets.only(left: 12),
                                  child: Text(
                                    'Preview: ${_previewSeconds}s',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              const Spacer(),
                              SizedBox(
                                width: 180,
                                child: _buildProgressBar(accent),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Expanded(child: _buildCardGrid(accent)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ));
  }

  Widget _buildTopBanner() {
    final Color color = const Color(0xFF1E88E5); // Blue for gamma
    final Color borderColor = const Color(0xFF0D47A1); // Darker blue for border
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color, // Solid color like beta
        borderRadius: BorderRadius.circular(5), // Same as beta
        border: Border.all(color: borderColor, width: 2), // Same style as beta
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              'GAMMA STAGE: COMMON FACTOR - MATCH THE PAIRS!',
              style: TextStyle(
                color: Colors.white,
                fontSize: 11, // Same as beta
                fontWeight: FontWeight.bold,
                shadows: [
                  Shadow(
                    color: Colors.black.withOpacity(0.5),
                    offset: const Offset(1, 1),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Word Puzzle Blocks
          FutureBuilder<String>(
            future: _getCollectedLetters(),
            builder: (context, snapshot) {
              final letters = snapshot.data ?? 
                  (_collectedLettersCache.isNotEmpty 
                      ? _collectedLettersCache 
                      : List.filled(_wordPuzzle.length, ' ').join());
              final targetLength = _wordPuzzle.length; // 12 for COMMONFACTOR
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < targetLength; i++)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      width: 26, // Same as beta
                      height: 26, // Same as beta
                      decoration: BoxDecoration(
                        color: color, // Same color as banner
                        border: Border.all(
                          color: borderColor, // Same border color
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Center(
                        child: Text(
                          i < letters.length ? letters[i] : ' ',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14, // Same as beta
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(Color accent) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final subtitleFontSize = (screenWidth * 0.03).clamp(10.0, 14.0);
        final livesFontSize = (screenWidth * 0.035).clamp(12.0, 16.0);
        final iconSize = (screenWidth * 0.045).clamp(16.0, 20.0);
        final padding = EdgeInsets.symmetric(
          horizontal: (screenWidth * 0.025).clamp(8.0, 12.0),
          vertical: (screenWidth * 0.015).clamp(4.0, 8.0),
        );
        final borderRadius = (screenWidth * 0.025).clamp(8.0, 12.0);

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MATCH THE PAIRS!',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: subtitleFontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: (screenWidth * 0.02).clamp(6.0, 10.0)),
            Container(
              padding: padding,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(borderRadius),
                border: Border.all(
                  color: accent.withOpacity(0.6),
                  width: (screenWidth * 0.004).clamp(1.0, 2.0),
                ),
                boxShadow: [
                  BoxShadow(
                    color: accent.withOpacity(0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.favorite,
                    color: Colors.pinkAccent,
                    size: iconSize,
                  ),
                  SizedBox(width: (screenWidth * 0.015).clamp(4.0, 8.0)),
                  Text(
                    '$_lives / 3',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: livesFontSize,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildProgressBar(Color accent) {
    final progress = _totalPairs == 0 ? 0.0 : _matchesFound / _totalPairs;
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final height = (screenWidth * 0.025).clamp(8.0, 12.0);

        return Container(
          height: height,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(999),
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: progress.clamp(0.0, 1.0),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [accent, Colors.blueAccent]),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatsPanel(Color accent) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final panelWidth = (screenWidth * 0.18).clamp(140.0, 180.0);
        final padding = EdgeInsets.symmetric(
          horizontal: (screenWidth * 0.025).clamp(8.0, 12.0),
          vertical: (screenWidth * 0.025).clamp(8.0, 12.0),
        );
        final margin = EdgeInsets.only(
          bottom: (screenWidth * 0.012).clamp(3.0, 6.0),
        );
        final boxPadding = EdgeInsets.symmetric(
          horizontal: (screenWidth * 0.018).clamp(5.0, 8.0),
          vertical: (screenWidth * 0.012).clamp(3.0, 6.0),
        );
        final iconSize = (screenWidth * 0.035).clamp(12.0, 16.0);
        final iconPadding = EdgeInsets.all(
          (screenWidth * 0.012).clamp(3.0, 6.0),
        );
        final labelFontSize = (screenWidth * 0.025).clamp(8.0, 11.0);
        final valueFontSize = (screenWidth * 0.032).clamp(11.0, 14.0);
        final borderRadius = (screenWidth * 0.025).clamp(8.0, 12.0);

        Widget statBox({
          required IconData icon,
          required String label,
          required String value,
          Color? color,
        }) {
          return Container(
            margin: margin,
            padding: boxPadding,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: Colors.white.withOpacity(0.15),
                width: (screenWidth * 0.0025).clamp(0.8, 1.5),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: iconPadding,
                  decoration: BoxDecoration(
                    color: (color ?? accent).withOpacity(0.18),
                    borderRadius: BorderRadius.circular(borderRadius * 0.8),
                  ),
                  child: Icon(
                    icon,
                    color: color ?? Colors.white,
                    size: iconSize,
                  ),
                ),
                SizedBox(width: (screenWidth * 0.02).clamp(6.0, 10.0)),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: labelFontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: (screenWidth * 0.005).clamp(1.0, 3.0)),
                    Text(
                      value,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: valueFontSize,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }

        return Container(
          width: panelWidth,
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: const BorderRadius.only(
              topRight: Radius.circular(16),
              bottomRight: Radius.circular(16),
            ),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.35),
                blurRadius: 12,
                offset: const Offset(2, 0),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Back button
                Container(
                  margin: margin,
                  padding: boxPadding,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        if (_gameStarted) {
                          _showBackConfirmationDialog();
                        } else {
                          _restoreOrientationOnDispose = true;
                          Navigator.of(context).pop();
                        }
                      },
                      borderRadius: BorderRadius.circular(borderRadius),
                      child: Container(
                        padding: iconPadding,
                        decoration: BoxDecoration(
                          color: accent.withOpacity(0.2),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: accent,
                            width: (screenWidth * 0.0025).clamp(0.8, 1.5),
                          ),
                        ),
                        child: Icon(
                          Icons.arrow_back,
                          color: Colors.white,
                          size: iconSize,
                        ),
                      ),
                    ),
                  ),
                ),
                statBox(
                  icon: Icons.access_time,
                  label: 'TIME',
                  value: _formatTime(_timerSeconds),
                  color: Colors.orangeAccent,
                ),
                statBox(
                  icon: Icons.emoji_events,
                  label: 'MATCHES',
                  value: '$_matchesFound / $_totalPairs',
                  color: Colors.amber,
                ),
                statBox(
                  icon: Icons.restart_alt,
                  label: 'RESETS',
                  value: '$_resets',
                  color: Colors.lightBlueAccent,
                ),
                statBox(
                  icon: Icons.star,
                  label: 'SCORE',
                  value: '${_computeScore()}',
                  color: Colors.lightGreenAccent,
                ),
                SizedBox(height: (screenWidth * 0.015).clamp(4.0, 8.0)),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _useHint,
                    icon: Icon(
                      Icons.lightbulb_outline,
                      size: (screenWidth * 0.025).clamp(11.0, 14.0),
                    ),
                    label: Text(
                      'HINT ($_hints)',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: (screenWidth * 0.022).clamp(9.0, 12.0),
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.yellowAccent,
                      foregroundColor: Colors.black,
                      padding: EdgeInsets.symmetric(
                        vertical: (screenWidth * 0.012).clamp(4.0, 6.0),
                      ),
                      minimumSize: Size(0, (screenWidth * 0.07).clamp(32.0, 40.0)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular((screenWidth * 0.02).clamp(8.0, 12.0)),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: (screenWidth * 0.008).clamp(2.0, 4.0)),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _failed || _completed
                        ? null
                        : () {
                            setState(() {
                              _resets++;
                            });
                            _startLevel();
                          },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withOpacity(0.3)),
                      padding: EdgeInsets.symmetric(
                        vertical: (screenWidth * 0.012).clamp(4.0, 6.0),
                      ),
                      minimumSize: Size(0, (screenWidth * 0.07).clamp(32.0, 40.0)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular((screenWidth * 0.02).clamp(8.0, 12.0)),
                      ),
                    ),
                    child: Text(
                      'RESET',
                      style: TextStyle(
                        fontSize: (screenWidth * 0.022).clamp(9.0, 12.0),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: (screenWidth * 0.012).clamp(4.0, 8.0)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCardGrid(Color accent) {
    final cardCount = _cards.length;
    if (cardCount == 0) {
      return const SizedBox.shrink();
    }
    // Levels 1-10: 3 columns x 2 rows (6 cards), Levels 11-20: 6 columns x 2 rows (12 cards)
    final int columns = widget.level <= 10 ? 3 : 6;
    final int rows = widget.level <= 10 ? 2 : 2;
    const double portraitAspect = 0.65; // width / height for portrait cards
    return LayoutBuilder(
      builder: (context, constraints) {
        // Minimal spacing to maximize card size
        final spacing = widget.level <= 10 ? 6.0 : 8.0;
        
        // Use maximum available space
        final availableWidth = constraints.maxWidth;
        final availableHeight = constraints.maxHeight;

        // Calculate spacing totals
        final spacingTotalWidth = spacing * (columns - 1);
        final spacingTotalHeight = spacing * (rows - 1);
        
        // Calculate card sizes from width constraint
        final cardWidthFromWidth = (availableWidth - spacingTotalWidth) / columns;
        final cardHeightFromWidth = cardWidthFromWidth / portraitAspect;
        final totalHeightFromWidth = (cardHeightFromWidth * rows) + spacingTotalHeight;
        
        // Calculate card sizes from height constraint
        final cardHeightFromHeight = (availableHeight - spacingTotalHeight) / rows;
        final cardWidthFromHeight = cardHeightFromHeight * portraitAspect;
        final totalWidthFromHeight = (cardWidthFromHeight * columns) + spacingTotalWidth;
        
        // Choose the constraint that gives larger cards while fitting both dimensions
        double cardWidth;
        double cardHeight;
        
        if (totalHeightFromWidth <= availableHeight && totalWidthFromHeight <= availableWidth) {
          // Both fit - choose the one that gives larger cards
          if (cardWidthFromWidth * cardHeightFromWidth > cardWidthFromHeight * cardHeightFromHeight) {
            cardWidth = cardWidthFromWidth;
            cardHeight = cardHeightFromWidth;
          } else {
            cardWidth = cardWidthFromHeight;
            cardHeight = cardHeightFromHeight;
          }
        } else if (totalHeightFromWidth <= availableHeight) {
          // Width constraint fits in height
          cardWidth = cardWidthFromWidth;
          cardHeight = cardHeightFromWidth;
        } else if (totalWidthFromHeight <= availableWidth) {
          // Height constraint fits in width
          cardWidth = cardWidthFromHeight;
          cardHeight = cardHeightFromHeight;
        } else {
          // Neither fits perfectly - scale down from the larger one
          if (cardWidthFromWidth * cardHeightFromWidth > cardWidthFromHeight * cardHeightFromHeight) {
            final scale = (availableHeight - spacingTotalHeight) / (cardHeightFromWidth * rows);
            cardHeight = cardHeightFromWidth * scale;
            cardWidth = cardHeight * portraitAspect;
            // Check width constraint
            if ((cardWidth * columns) + spacingTotalWidth > availableWidth) {
              final widthScale = (availableWidth - spacingTotalWidth) / (cardWidth * columns);
              cardWidth = cardWidth * widthScale;
              cardHeight = cardWidth / portraitAspect;
            }
          } else {
            final scale = (availableWidth - spacingTotalWidth) / (cardWidthFromHeight * columns);
            cardWidth = cardWidthFromHeight * scale;
            cardHeight = cardWidth / portraitAspect;
            // Check height constraint
            if ((cardHeight * rows) + spacingTotalHeight > availableHeight) {
              final heightScale = (availableHeight - spacingTotalHeight) / (cardHeight * rows);
              cardHeight = cardHeight * heightScale;
              cardWidth = cardHeight * portraitAspect;
            }
          }
        }
        
        // Final card sizes - no clamping to minimum, use calculated maximum
        final finalCardWidth = cardWidth;
        final finalCardHeight = cardHeight;

        // Build a fixed 3-row grid manually to avoid scroll/overflow
        List<Widget> rowWidgets = [];
        for (int r = 0; r < rows; r++) {
          final start = r * columns;
          rowWidgets.add(
            Padding(
              padding: EdgeInsets.only(bottom: r == rows - 1 ? 0 : spacing),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(columns, (c) {
                  final idx = start + c;
                  if (idx >= _cards.length) {
                    return SizedBox(width: finalCardWidth, height: finalCardHeight);
                  }
                  final card = _cards[idx];
                  return Padding(
                    padding: EdgeInsets.only(
                      right: c == columns - 1 ? 0 : spacing,
                    ),
                    child: SizedBox(
                      width: finalCardWidth,
                      height: finalCardHeight,
                      child: _buildCard(card, () => _handleTap(idx), accent),
                    ),
                  );
                }),
              ),
            ),
          );
        }

        return Column(mainAxisSize: MainAxisSize.min, children: rowWidgets);
      },
    );
  }

  Widget _buildCard(_GammaCard card, VoidCallback onTap, Color accent) {
    final isFace = card.isFlipped || card.isMatched;
    return GestureDetector(
      onTap: isFace ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          color: isFace ? Colors.white : Colors.white.withOpacity(0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: card.isMatched
                ? Colors.greenAccent
                : isFace
                ? accent
                : Colors.white.withOpacity(0.2),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
            if (card.isMatched)
              BoxShadow(
                color: Colors.greenAccent.withOpacity(0.4),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (child, animation) {
            final rotate = Tween(begin: pi, end: 0.0).animate(animation);
            return AnimatedBuilder(
              animation: rotate,
              child: child,
              builder: (context, childWidget) {
                final isUnder = (childWidget?.key != ValueKey(isFace));
                var tilt = ((animation.value - 0.5).abs() - 0.5) * 0.003;
                tilt *= isUnder ? -1.0 : 1.0;
                final value = isUnder
                    ? min(rotate.value, pi / 2)
                    : rotate.value;
                return Transform(
                  transform: Matrix4.rotationY(value)..setEntry(3, 0, tilt),
                  alignment: Alignment.center,
                  child: childWidget,
                );
              },
            );
          },
          child: isFace
              ? Container(
                  key: const ValueKey('front'),
                  alignment: Alignment.center,
                  padding: EdgeInsets
                      .zero, // match full-size footprint of the back image
                  child: Text(
                    card.text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.black87,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              : Image.asset(
                  'assets/images/b_card.png',
                  key: const ValueKey('back'),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      color: Colors.white.withOpacity(0.1),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.help_outline,
                        color: Colors.white.withOpacity(0.6),
                        size: 32,
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  int _computeScore() {
    if (_totalPairs == 0) return 0;
    final timeBonus = (_timerSeconds / _initialTimerSeconds * 50)
        .clamp(0, 50)
        .round();
    final matchScore = (_matchesFound / _totalPairs * 50).clamp(0, 50).round();
    return (timeBonus + matchScore).clamp(0, 100);
  }

  void _beginPreviewThenStart() {
    if (_inPreview || _gameStarted || _failed || _completed) return;
    
    // Ensure landscape orientation when game starts
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    
    setState(() {
      _inPreview = true;
      _previewSeconds = _previewSecondsTotal;
      _setAllFlipped(true);
    });
    _playFlipSound();

    _previewTimer?.cancel();
    _previewTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() {
        _previewSeconds--;
        if (_previewSeconds <= 0) {
          _previewSeconds = 0;
          _previewTimer?.cancel();
          _previewTimer = null;
          _inPreview = false;
          _setAllFlipped(false);
          _playFlipSound();
          _gameStarted = true;
        }
      });
    });
  }

  void _setAllFlipped(bool value) {
    _cards = _cards
        .map((c) => c.copyWith(isFlipped: value, isMatched: c.isMatched))
        .toList();
  }

  Future<void> _playFlipSound() async {
    try {
      // Check if sound effects are enabled
      final prefs = await SharedPreferences.getInstance();
      final soundEffectsEnabled = prefs.getBool('soundEffectsEnabled') ?? true;
      if (!soundEffectsEnabled) return;
      
      // Stop any currently playing sound to ensure it plays
      await _flipPlayer.stop();
      // Play the card flip sound
      await _flipPlayer.play(AssetSource('sounds/cardflip_sound.mp3'));
    } catch (e) {
      debugPrint('Error playing flip sound: $e');
    }
  }

  Future<void> _playCorrectSound() async {
    try {
      // Check if sound effects are enabled
      final prefs = await SharedPreferences.getInstance();
      final soundEffectsEnabled = prefs.getBool('soundEffectsEnabled') ?? true;
      if (!soundEffectsEnabled) return;
      
      // Stop any currently playing sound to ensure it plays
      await _correctPlayer.stop();
      // Play the correct sound
      await _correctPlayer.play(AssetSource('sounds/correct_sound.mp3'));
      // Wait a bit to ensure sound is audible before proceeding
      await Future.delayed(const Duration(milliseconds: 200));
    } catch (e) {
      debugPrint('Error playing correct sound: $e');
    }
  }

  Future<void> _playWrongSound() async {
    try {
      // Check if sound effects are enabled
      final prefs = await SharedPreferences.getInstance();
      final soundEffectsEnabled = prefs.getBool('soundEffectsEnabled') ?? true;
      if (!soundEffectsEnabled) return;
      
      // Stop any currently playing sound to ensure it plays
      await _wrongPlayer.stop();
      // Play the wrong sound
      await _wrongPlayer.play(AssetSource('sounds/wrong_sound.mp3'));
      // Wait a bit to ensure sound is audible before proceeding
      await Future.delayed(const Duration(milliseconds: 200));
    } catch (e) {
      debugPrint('Error playing wrong sound: $e');
    }
  }

  Future<void> _startBgm() async {
    try {
      // Check if background music is enabled
      final prefs = await SharedPreferences.getInstance();
      final backgroundMusicEnabled = prefs.getBool('backgroundMusicEnabled') ?? true;
      if (!backgroundMusicEnabled) {
        // Stop music if it's playing
        if (_sharedBgmPlayer != null) {
          await _sharedBgmPlayer!.stop();
          _bgmInitialized = false;
        }
        return;
      }
      
      // Use static shared player to prevent restart when navigating to next level
      _sharedBgmPlayer ??= AudioPlayer();
      
      // Don't restart BGM if it's already initialized and playing
      if (_bgmInitialized) {
        debugPrint('BGM already playing, skipping start');
        return;
      }
      
      // Configure audio context for background music
      // Use gain for permanent audio focus so music continues playing
      await _sharedBgmPlayer!.setAudioContext(
        AudioContext(
          android: AudioContextAndroid(
            audioFocus: AndroidAudioFocus.gain, // Permanent focus
            stayAwake: false,
            contentType: AndroidContentType.music,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: {AVAudioSessionOptions.mixWithOthers},
          ),
        ),
      );

      // Use mediaPlayer mode for background music (allows it to play continuously)
      await _sharedBgmPlayer!.setPlayerMode(PlayerMode.mediaPlayer);
      // Set to loop mode so music continues playing
      await _sharedBgmPlayer!.setReleaseMode(ReleaseMode.loop);
      await _sharedBgmPlayer!.setVolume(0.4);
      await _sharedBgmPlayer!.play(AssetSource('sounds/gamma_backgournd_music.mp3'));
      
      // Mark BGM as initialized
      _bgmInitialized = true;
    } catch (e) {
      debugPrint('Error playing background music: $e');
    }
  }
  
  // Static method to stop and dispose BGM (call when leaving gamma stage completely)
  static void stopBgm() {
    _sharedBgmPlayer?.stop();
    _sharedBgmPlayer?.dispose();
    _sharedBgmPlayer = null;
    _bgmInitialized = false;
  }

  Future<void> _markFailAndAdvance() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('gamma_level_${widget.level}_failed', true);
    if (!mounted) return;
    Navigator.of(context).pop(false); // go back to level selection
  }
  
  void _showBackConfirmationDialog() {
    final gammaTeal = const Color(0xFF00D8FF);
    final darkBlue = const Color(0xFF0A1430);
    
    showDialog(
      context: context,
      builder: (context) => LayoutBuilder(
        builder: (dialogContext, constraints) {
          final screenWidth = MediaQuery.of(context).size.width;
          final screenHeight = MediaQuery.of(context).size.height;
          
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Container(
              constraints: BoxConstraints(
                maxWidth: screenWidth * 0.4,
              ),
              padding: EdgeInsets.all((screenWidth * 0.025).clamp(12.0, 16.0)),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [gammaTeal.withOpacity(0.95), darkBlue.withOpacity(0.9)],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: gammaTeal, width: 2),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.white,
                    size: (screenWidth * 0.05).clamp(32.0, 40.0),
                  ),
                  SizedBox(height: (screenHeight * 0.012).clamp(6.0, 10.0)),
                  Text(
                    'Leave Level?',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: (screenWidth * 0.022).clamp(14.0, 18.0),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: (screenHeight * 0.012).clamp(6.0, 10.0)),
                  Text(
                    'Going back will cost 1 energy and mark this level as failed.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.9),
                      fontSize: (screenWidth * 0.016).clamp(11.0, 13.0),
                    ),
                  ),
                  SizedBox(height: (screenHeight * 0.02).clamp(12.0, 16.0)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.of(context).pop(); // Close dialog
                          },
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.symmetric(
                              vertical: (screenHeight * 0.01).clamp(6.0, 8.0),
                            ),
                            side: BorderSide(
                              color: Colors.white.withOpacity(0.5),
                              width: 1,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            'Cancel',
                            style: TextStyle(
                              fontSize: (screenWidth * 0.016).clamp(10.0, 12.0),
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: (screenWidth * 0.015).clamp(8.0, 10.0)),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            // Mark level as failed
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setBool('gamma_level_${widget.level}_failed', true);
                            
                            // Deduct energy
                            final currentEnergy = prefs.getInt('totalLives') ?? _energy;
                            final newEnergy = (currentEnergy - 1).clamp(0, 999);
                            await prefs.setInt('totalLives', newEnergy);
                            widget.onStateChanged?.call(newEnergy, _hints);
                            
                            // Go back
                            _restoreOrientationOnDispose = true;
                            Navigator.of(context).pop(); // Close dialog
                            Navigator.of(context).pop(); // Go back
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(
                              vertical: (screenHeight * 0.01).clamp(6.0, 8.0),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 5,
                          ),
                          child: Text(
                            'Yes, Leave',
                            style: TextStyle(
                              fontSize: (screenWidth * 0.016).clamp(10.0, 12.0),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showGameOverDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          backgroundColor: const Color(0xFF0F1A3A),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.zero,
              gradient: LinearGradient(
                colors: [const Color(0xFF0F1A3A), const Color(0xFF15254F)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(
                color: Colors.pinkAccent.withOpacity(0.5),
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.5),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.favorite,
                  color: Colors.pinkAccent.shade100,
                  size: 48,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Game Over',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'You ran out of lives. Retry this level or quit to select another.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          _restoreOrientationOnDispose = false;
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute(
                              builder: (_) => GammaLevelScreen(
                                level: widget.level,
                                lives: _energy,
                                hints: _hints,
                                onStateChanged: widget.onStateChanged,
                                onStarsChanged: widget.onStarsChanged,
                              ),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withOpacity(0.4),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Retry',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          _markFailAndAdvance();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.pinkAccent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          elevation: 4,
                          shadowColor: Colors.pinkAccent.withOpacity(0.4),
                        ),
                        child: const Text(
                          'Quit',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
  
  // Generate GCF explanation for feedback
  String _generateGCFExplanation(String expanded, String factored) {
    // Extract numbers and variables from expanded expression
    // Example: "8x + 16" -> GCF is 8, explanation: "GCF is 8. Dividing 8x by 8 gives x. Dividing 16 by 8 gives 2."
    try {
      // Simple parsing for common patterns
      final expandedClean = expanded.replaceAll(' ', '');
      
      // Pattern: number + variable + number (e.g., 8x+16, 5y-25)
      final pattern = RegExp(r'(-?\d+)([a-z]+)\+?(-?\d+)');
      final match = pattern.firstMatch(expandedClean);
      
      if (match != null) {
        final firstNum = int.tryParse(match.group(1) ?? '') ?? 1;
        final variable = match.group(2) ?? 'x';
        final secondNum = int.tryParse(match.group(3) ?? '') ?? 0;
        
        // Find GCF
        int gcf = _findGCF(firstNum.abs(), secondNum.abs());
        
        // Extract from factored form
        final factoredClean = factored.replaceAll(' ', '');
        final factoredPattern = RegExp(r'(\d+)\(');
        final factoredMatch = factoredPattern.firstMatch(factoredClean);
        
        if (factoredMatch != null) {
          final factoredGCF = int.tryParse(factoredMatch.group(1) ?? '') ?? gcf;
          gcf = factoredGCF;
        }
        
        final firstResult = firstNum ~/ gcf;
        final secondResult = secondNum ~/ gcf;
        
        return 'GCF is $gcf. Dividing $firstNum$variable by $gcf gives ${firstResult > 0 ? firstResult : firstResult}$variable. Dividing $secondNum by $gcf gives $secondResult.';
      }
      
      // Pattern with variable squared (e.g., 4x²-16x)
      final pattern2 = RegExp(r'(-?\d+)([a-z])\^?2\+?(-?\d+)([a-z])');
      final match2 = pattern2.firstMatch(expandedClean);
      
      if (match2 != null) {
        final firstNum = int.tryParse(match2.group(1) ?? '') ?? 1;
        final variable = match2.group(2) ?? 'x';
        final secondNum = int.tryParse(match2.group(3) ?? '') ?? 0;
        
        // Find GCF considering the variable
        int gcf = _findGCF(firstNum.abs(), secondNum.abs());
        
        // Check if variable is part of GCF
        final factoredClean = factored.replaceAll(' ', '');
        if (factoredClean.contains('$gcf$variable')) {
          return 'GCF is $gcf$variable. Dividing $firstNum$variable² by $gcf$variable gives $variable. Dividing $secondNum$variable by $gcf$variable gives ${secondNum ~/ gcf}.';
        }
        
        return 'GCF is $gcf. Dividing $firstNum$variable² by $gcf gives ${firstNum ~/ gcf}$variable². Dividing $secondNum$variable by $gcf gives ${secondNum ~/ gcf}$variable.';
      }
      
      // Default explanation
      return 'The expression $expanded can be factored as $factored by finding the Greatest Common Factor (GCF) and factoring it out.';
    } catch (e) {
      return 'The expression $expanded can be factored as $factored by finding the Greatest Common Factor (GCF) and factoring it out.';
    }
  }
  
  // Helper function to find GCF
  int _findGCF(int a, int b) {
    while (b != 0) {
      final temp = b;
      b = a % b;
      a = temp;
    }
    return a;
  }
  
  // Show feedback dialog for correct or incorrect matches
  Future<void> _showFeedbackDialog({
    required bool isCorrect,
    required String expandedCard,
    required String factoredCard,
    String? wrongExpanded,
    String? wrongFactored,
  }) async {
    final explanation = _generateGCFExplanation(expandedCard, factoredCard);
    
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.85,
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isCorrect
                  ? [
                      Colors.green.withOpacity(0.9),
                      Colors.green.shade700.withOpacity(0.9),
                    ]
                  : [
                      Colors.red.withOpacity(0.9),
                      Colors.red.shade700.withOpacity(0.9),
                    ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isCorrect ? Colors.green.shade300 : Colors.red.shade300,
              width: 2,
            ),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isCorrect ? '✓ Correct Match!' : '✗ Incorrect Match',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isCorrect ? 'Matched Cards:' : 'Cards You Selected:',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Expanded: $expandedCard',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontFamily: 'monospace',
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Factored: $factoredCard',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),
                if (isCorrect) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Explanation (GCF and Process):',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      explanation,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 16),
                  Text(
                    'Note:',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'These cards do not match. Remember: A pair consists of one expanded expression and its factored form (by taking out the Greatest Common Factor). Try again!',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
                if (!isCorrect && wrongExpanded != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.orange.shade300,
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Note:',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'The cards you selected do not match. Remember: A pair consists of one expanded expression and its factored form.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Center(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: isCorrect ? Colors.green.shade700 : Colors.red.shade700,
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                    child: const Text(
                      'Continue',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GammaCard {
  final int id;
  final String text;
  final bool isExpanded;
  final bool isFlipped;
  final bool isMatched;

  const _GammaCard({
    required this.id,
    required this.text,
    required this.isExpanded,
    this.isFlipped = false,
    this.isMatched = false,
  });

  _GammaCard copyWith({bool? isFlipped, bool? isMatched}) {
    return _GammaCard(
      id: id,
      text: text,
      isExpanded: isExpanded,
      isFlipped: isFlipped ?? this.isFlipped,
      isMatched: isMatched ?? this.isMatched,
    );
  }
}
