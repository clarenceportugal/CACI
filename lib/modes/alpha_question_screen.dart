// Alpha Stage - Coefficient Challenge (Multiple Choice Questions)
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import '../data/game_questions.dart';
import 'screen_orientation_helper.dart';
import 'alpha_level_screen.dart'; // For RewardType enum

class AlphaQuestionScreen extends StatefulWidget {
  final int level;
  final int lives;
  final int hints;
  final Function(int lives, int hints)? onStateChanged;
  final Function(int stars)? onStarsChanged;

  const AlphaQuestionScreen({
    super.key,
    required this.level,
    this.lives = 3,
    this.hints = 3,
    this.onStateChanged,
    this.onStarsChanged,
  });

  @override
  State<AlphaQuestionScreen> createState() => _AlphaQuestionScreenState();
}

class _AlphaQuestionScreenState extends State<AlphaQuestionScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  bool _restoreOrientationOnDispose = true;
  
  // Static shared AudioPlayer for BGM (shared across all instances to prevent restart)
  static AudioPlayer? _sharedBgmPlayer;
  static bool _bgmInitialized = false;

  // Game state
  int? _selectedAnswer;
  bool _isAnswered = false;
  bool _isCorrect = false;
  final Set<int> _disabledOptions = {};
  int _score = 100; // Start with 100, deduct for mistakes
  int _timeRemaining = 60; // Timer in seconds
  Timer? _gameTimer;
  bool _gameStarted = false;
  int _wrongAttempts = 0; // Track wrong answers (max 3)
  bool _hasWrongAnswer = false; // Track if any wrong answer occurred
  late int _hints;
  late int _energy;

  // Animation controllers
  late AnimationController _questionFadeController;
  late AnimationController _lightAnimationController;
  late AnimationController _shakeController;
  late Animation<double> _questionFadeAnimation;
  late Animation<double> _lightFadeAnimation;
  late Animation<double> _shakeAnimation;
  bool _showWhiteLight = false;

  // Reward system
  RewardType? _rewardType;
  int _rewardAmount = 0;
  bool _rewardClaimed = false;

  // Question data
  Question? _currentQuestion;
  List<String> _shuffledOptions = const [];
  int _shuffledCorrectIndex = 0;
  bool _questionReady = false;
  Timer? _orientationCheckTimer;
  bool _timerPaused = false;
  
  // Word puzzle for alpha stage
  static const String _wordPuzzle = 'MONOMIAL'; // 8 letters
  
  // State to trigger word puzzle refresh
  String _collectedLettersCache = '';

  // Audio players
  final AudioPlayer _correctSoundPlayer = AudioPlayer();
  final AudioPlayer _wrongSoundPlayer = AudioPlayer();

  // Color scheme - Mystical theme
  static const Color _darkBlue = Color(0xFF0A0E27);
  static const Color _mysticalPurple = Color(0xFF6B46C1);
  static const Color _mysticalGold = Color(0xFFD4AF37);
  static const Color _mysticalBlue = Color(0xFF4A90E2);

  // Get background image path based on level
  String _getBackgroundImagePath() {
    final backgroundImages = [
      'assets/images/AncientLibraryDoor.jpg',
      'assets/images/ArcaneStoneSealDoor.jpg',
      'assets/images/CelestialStarDoor.jpg',
      'assets/images/ClockworkMagicDoor.jpg',
      'assets/images/CrystalArcaneDoor.jpg',
      'assets/images/FloatingRuneGate.jpg',
      'assets/images/GoldenRuneDoor.jpg',
      'assets/images/LightPortalDoor.jpg',
      'assets/images/MoonstoneDoor.jpg',
      'assets/images/NatureEnchantedDoor.jpg',
    ];

    // Level 1-10 maps to index 0-9
    final index = (widget.level - 1).clamp(0, backgroundImages.length - 1);
    return backgroundImages[index];
  }

  @override
  void initState() {
    super.initState();
    _energy = widget.lives;
    _hints = widget.hints;

    // Initialize animation controllers
    _questionFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _lightAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _questionFadeAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _questionFadeController, curve: Curves.easeOut),
    );

    _lightFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _lightAnimationController, curve: Curves.easeIn),
    );

    _shakeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticOut),
    );

    _loadQuestion();

    // Refresh word puzzle when screen loads
    _refreshCollectedLetters();

    // Configure sound effects and start background music
    _configureSoundEffects();
    _startBackgroundMusic();

    // Set landscape orientation immediately
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    // Also set after first frame to ensure it takes effect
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
    // Aggressively maintain landscape orientation for all lifecycle states
    if (mounted) {
      if (state == AppLifecycleState.resumed || 
          state == AppLifecycleState.inactive || 
          state == AppLifecycleState.paused) {
        // Re-enforce landscape when app resumes, becomes inactive, or is paused
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        lockScreenOrientation();
      }
    }
  }

  @override
  void dispose() {
    // Remove lifecycle observer
    WidgetsBinding.instance.removeObserver(this);
    _gameTimer?.cancel();
    _orientationCheckTimer?.cancel();
    _questionFadeController.dispose();
    _lightAnimationController.dispose();
    _shakeController.dispose();
    _correctSoundPlayer.dispose();
    _wrongSoundPlayer.dispose();
    
    // Only stop BGM if going back to level selection (not when continuing to next level)
    // This prevents BGM from restarting when navigating to next level
    if (_restoreOrientationOnDispose) {
      stopBgm(); // Stop and dispose shared BGM player when leaving alpha stage
    }
    // If _restoreOrientationOnDispose is false, we're navigating to next level,
    // so don't stop the shared player to keep music playing

    // Restore portrait orientation
    if (_restoreOrientationOnDispose) {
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

  Future<void> _loadQuestion() async {
    final prefs = await SharedPreferences.getInstance();
    final questions = GameQuestions.getAlphaQuestions();
    
    // Check if question already assigned for this level
    final assigned = prefs.getInt('alpha_level_q_${widget.level}');
    int chosenIndex;
    
    if (assigned != null && assigned >= 0 && assigned < questions.length) {
      chosenIndex = assigned;
    } else {
      // Collect used question indices from other levels to avoid repeats
      final used = <int>{};
      for (int i = 1; i <= questions.length; i++) {
        final v = prefs.getInt('alpha_level_q_$i');
        if (v != null && v >= 0 && v < questions.length) {
          used.add(v);
        }
      }
      // Remaining pool
      final pool = List<int>.generate(questions.length, (i) => i)
        ..removeWhere((i) => used.contains(i));
      
      if (pool.isEmpty) {
        chosenIndex = widget.level - 1; // fallback
      } else {
        chosenIndex = pool[math.Random().nextInt(pool.length)];
      }
      await prefs.setInt('alpha_level_q_${widget.level}', chosenIndex);
    }
    
    if (chosenIndex >= 0 && chosenIndex < questions.length) {
      final question = questions[chosenIndex];
      setState(() {
        _currentQuestion = question;
        _prepareShuffledOptions(question);
        _questionReady = true;
      });
    }
  }

  void _prepareShuffledOptions(Question q) {
    final pairs = q.options.asMap().entries.toList();
    pairs.shuffle(math.Random());
    _shuffledOptions = pairs.map((e) => e.value).toList();
    _shuffledCorrectIndex = pairs
        .indexWhere((e) => e.key == q.correctAnswer)
        .clamp(0, _shuffledOptions.length - 1);
  }

  void _startGame() {
    if (!_questionReady || _currentQuestion == null) return;
    setState(() {
      _gameTimer?.cancel();
      _timeRemaining = 60;
      _selectedAnswer = null;
      _isAnswered = false;
      _isCorrect = false;
      _disabledOptions.clear();
      _wrongAttempts = 0;
      _score = 100; // Reset to 100 at start of each question
      _showWhiteLight = false;
      _questionFadeController.reset();
      _lightAnimationController.reset();
      _shakeController.reset();
      _gameStarted = true;
      _startTimer();
    });
  }

  void _startTimer() {
    if (_gameStarted) {
      _gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) return;
        // Don't process timer if paused or level is already completed
        if (_timerPaused || (_isAnswered && _isCorrect)) {
          return;
        }
        setState(() {
          if (_timeRemaining > 0) {
            _timeRemaining--;
          } else {
            _gameTimer?.cancel();
            // Only show time up if level is not already completed
            if (!(_isAnswered && _isCorrect)) {
              _handleTimeUp();
            }
          }
        });
      });
    }
  }

  void _handleTimeUp() {
    // Don't show time up dialog if level is already completed
    if (_isAnswered && _isCorrect) {
      _gameTimer?.cancel();
      return;
    }
    _gameTimer?.cancel();
    _showGameOverDialog(isTimeUp: true);
  }

  bool get _canUseHint =>
      _hints > 0 && _gameStarted && !_timerPaused && _questionReady;

  void _useHint() {
    if (!_canUseHint || _currentQuestion == null) return;

    final incorrectOptions =
        List<int>.generate(_shuffledOptions.length, (i) => i)..removeWhere(
          (i) => i == _shuffledCorrectIndex || _disabledOptions.contains(i),
        );

    if (incorrectOptions.isEmpty) return;

    final removeIndex =
        incorrectOptions[math.Random().nextInt(incorrectOptions.length)];

    setState(() {
      _disabledOptions.add(removeIndex);
      _hints = (_hints - 1).clamp(0, 999);
    });

    widget.onStateChanged?.call(_energy, _hints);
  }

  void _selectAnswer(int index) {
    if (_isAnswered ||
        !_gameStarted ||
        _currentQuestion == null ||
        _wrongAttempts >= 3 ||
        _disabledOptions.contains(index)) {
      return;
    }

    setState(() {
      _selectedAnswer = index;
      _isAnswered = true;
      _isCorrect = index == _shuffledCorrectIndex;
      _gameTimer?.cancel();
    });

    // Fade out question
    _questionFadeController.forward();

    if (_isCorrect) {
      // Play sound first, then show feedback
      _timerPaused = true;
      _playCorrectSound().then((_) {
        if (mounted) {
          _showFeedbackDialog(isCorrect: true).then((_) {
            if (mounted) {
              // Stop the correct sound when feedback dialog closes
              _correctSoundPlayer.stop();
              _timerPaused = false; // Resume timer
              // Wait for question to fade, then show white light
              Future.delayed(const Duration(milliseconds: 500), () {
                _handleCorrectAnswer();
              });
            }
          });
        }
      });
    } else {
      // Store the wrong answer index before resetting
      final wrongAnswerIndex = _selectedAnswer;
      
      // Mark level as failed immediately when wrong answer is selected
      SharedPreferences.getInstance().then((prefs) async {
        await prefs.setBool('alpha_level_${widget.level}_failed', true);
      });
      
      // Play sound first, then show feedback
      _timerPaused = true;
      _playWrongSound().then((_) {
        if (mounted) {
          _showFeedbackDialog(isCorrect: false).then((_) {
            if (mounted) {
              // Stop the wrong sound when feedback dialog closes
              _wrongSoundPlayer.stop();
              _timerPaused = false; // Resume timer
              // Restart the timer since it was cancelled in _selectAnswer
              _startTimer();
              // Reset UI immediately so question appears right away
              _questionFadeController.reset();
              _questionFadeController.reverse(); // Fade question back in
              setState(() {
                _selectedAnswer = null;
                _isAnswered = false;
                // Disable the wrong answer option
                if (wrongAnswerIndex != null) {
                  _disabledOptions.add(wrongAnswerIndex);
                }
                // Don't reset _wrongAttempts - keep track of attempts
              });
              // Deduct 20 points for wrong answer
              setState(() {
                _score = (_score - 20).clamp(0, 100);
              });
              _handleWrongAnswer();
            }
          });
        }
      });
    }
  }

  // Calculate reward based on level and score
  void _calculateReward() {
    // Base reward per level: Level 1 = 10, Level 2 = 20, etc.
    int baseReward = widget.level * 10;

    // Bonus based on time remaining (more time = more bonus)
    int timeBonus = (_timeRemaining ~/ 6).clamp(0, 10); // 0-10 bonus

    _rewardAmount = baseReward + timeBonus;

    // Randomly select reward type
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

  // Claim reward and save to SharedPreferences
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
          debugPrint('✅ Alpha Question Level ${widget.level}: Reward claimed: +$_rewardAmount stars. Old: $currentStars, New: $newTotal, Verified: $verifiedStars');
          // Notify parent about stars change - use verified value
          if (widget.onStarsChanged != null) {
            widget.onStarsChanged!(verifiedStars);
            debugPrint('✅ Alpha Question Level ${widget.level}: onStarsChanged callback called with $verifiedStars');
          } else {
            debugPrint('⚠️ Alpha Question Level ${widget.level}: onStarsChanged callback is null!');
          }
          break;
        case RewardType.energy:
          // Get current energy from SharedPreferences to ensure we add to the total
          final currentEnergy = prefs.getInt('totalLives') ?? _energy;
          final newEnergy = (currentEnergy + _rewardAmount).clamp(0, 999);
          _energy = newEnergy;
          await prefs.setInt('totalLives', newEnergy);
          widget.onStateChanged?.call(newEnergy, _hints);
          debugPrint('✅ Alpha Question Level ${widget.level}: Reward claimed: +$_rewardAmount energy. Old: $currentEnergy, New: $newEnergy');
          break;
        case RewardType.hints:
          // Get current energy from SharedPreferences to ensure we add to the total
          final currentEnergy = prefs.getInt('totalLives') ?? _energy;
          final newEnergy = (currentEnergy + _rewardAmount).clamp(0, 999);
          _energy = newEnergy;
          await prefs.setInt('totalLives', newEnergy);
          widget.onStateChanged?.call(newEnergy, _hints);
          debugPrint('✅ Alpha Question Level ${widget.level}: Reward claimed: +$_rewardAmount energy (hints). Old: $currentEnergy, New: $newEnergy');
          break;
      }

      setState(() {
        _rewardClaimed = true;
      });
    } catch (e) {
      debugPrint('Error claiming reward: $e');
    }
  }

  // Get reward display info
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
    if (_rewardType == null) return _mysticalGold;
    switch (_rewardType!) {
      case RewardType.stars:
        return Colors.amber;
      case RewardType.energy:
        return Colors.red;
      case RewardType.hints:
        return Colors.red;
    }
  }

  Future<void> _handleCorrectAnswer() async {
    // Sound is already played in _selectAnswer() before feedback dialog, so don't play again

    // Score stays at 100 (or current score if no mistakes)
    // No bonus for correct answer, just maintain current score
    // Score is capped at 100 maximum

    // Calculate reward
    _calculateReward();
    _rewardClaimed = false;

    setState(() {
      // Score remains at current value (100 if no mistakes, less if mistakes were made)
      // Cap at 100 maximum
      if (_score > 100) _score = 100;
      _showWhiteLight = true;
    });

    // Start white light animation
    _lightAnimationController.forward().then((_) {
      // After light fades out, show level complete dialog
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          // Save completion
          SharedPreferences.getInstance().then((prefs) async {
            await prefs.setBool('alpha_level_${widget.level}_completed', true);
            // Clear failed status when completed correctly
            await prefs.setBool('alpha_level_${widget.level}_failed', false);
            if (widget.level < 10) {
              await prefs.setBool(
                'alpha_level_${widget.level + 1}_unlocked',
                true,
              );
            }

            // If this is level 10 (last Alpha level), check if all Alpha levels are completed
            // If so, unlock Beta level 1
            if (widget.level == 10) {
              bool allAlphaCompleted = true;
              for (int alphaLevel = 1; alphaLevel <= 10; alphaLevel++) {
                if (!(prefs.getBool('alpha_level_${alphaLevel}_completed') ?? false)) {
                  allAlphaCompleted = false;
                  break;
                }
              }
              if (allAlphaCompleted) {
                // Unlock Beta level 1 when all Alpha levels are completed
                await prefs.setBool('beta_level_1_unlocked', true);
              }
            }

            // Assign random letter to puzzle when level is completed (all 10 levels)
            if (widget.level <= 10) {
              await _assignLetterToPuzzle(widget.level);
            }

            // Show success dialog
            _showLevelCompleteDialog();
          });
        }
      });
    });
  }

  Future<void> _handleWrongAnswer() async {
    // Mark that wrong answer occurred
    _hasWrongAnswer = true;
    
    // Note: Level is already marked as failed in _selectAnswer when wrong answer is selected
    
    // Sound is already played in _selectAnswer before feedback dialog, so don't play again

    // Start shake animation (non-blocking)
    _shakeController.forward().then((_) {
      if (mounted) {
        _shakeController.reset();
      }
    });

    // Update wrong attempts
    // Note: Wrong answer is already disabled in _selectAnswer callback
    if (mounted) {
      setState(() {
        _wrongAttempts = (_wrongAttempts + 1).clamp(0, 3);
      });
    }

    // Check if max attempts reached
    if (_wrongAttempts >= 3) {
      _gameTimer?.cancel();
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          _showGameOverDialog(isTimeUp: false);
        }
      });
    }
  }

  Future<void> _playCorrectSound() async {
    try {
      // Check if sound effects are enabled
      final prefs = await SharedPreferences.getInstance();
      final soundEffectsEnabled = prefs.getBool('soundEffectsEnabled') ?? true;
      if (!soundEffectsEnabled) return;
      
      // Stop any currently playing sound to ensure it plays
      await _correctSoundPlayer.stop();
      // Play the correct sound
      await _correctSoundPlayer.play(AssetSource('sounds/correct_sound.mp3'));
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
      await _wrongSoundPlayer.stop();
      // Play the wrong sound
      await _wrongSoundPlayer.play(AssetSource('sounds/wrong_sound.mp3'));
      // Wait a bit to ensure sound is audible before proceeding
      await Future.delayed(const Duration(milliseconds: 200));
    } catch (e) {
      debugPrint('Error playing wrong sound: $e');
    }
  }

  // Configure sound effects audio context
  Future<void> _configureSoundEffects() async {
    try {
      // Configure sound effects to NOT request audio focus
      // This allows them to play alongside background music without interfering
      final soundEffectsContext = AudioContext(
        android: AudioContextAndroid(
          audioFocus: AndroidAudioFocus.none, // Don't request focus - play alongside music
          stayAwake: false,
        ),
      );
      
      await _correctSoundPlayer.setAudioContext(soundEffectsContext);
      await _wrongSoundPlayer.setAudioContext(soundEffectsContext);
      
      // Set sound effects to lowLatency mode (doesn't interfere with background music)
      await _correctSoundPlayer.setPlayerMode(PlayerMode.lowLatency);
      await _wrongSoundPlayer.setPlayerMode(PlayerMode.lowLatency);
    } catch (e) {
      debugPrint('Error configuring sound effects: $e');
    }
  }

  Future<void> _startBackgroundMusic() async {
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
        ),
      );
      
      // Use mediaPlayer mode for background music (allows it to play continuously)
      await _sharedBgmPlayer!.setPlayerMode(PlayerMode.mediaPlayer);
      // Set to loop mode so music continues playing
      await _sharedBgmPlayer!.setReleaseMode(ReleaseMode.loop);
      await _sharedBgmPlayer!.setVolume(0.7);
      await _sharedBgmPlayer!.play(AssetSource('sounds/alpha_bgm.mp3'));
      
      // Mark BGM as initialized
      _bgmInitialized = true;
    } catch (e) {
      debugPrint('Error playing background music: $e');
    }
  }
  
  // Static method to stop and dispose BGM (call when leaving alpha stage completely)
  static void stopBgm() {
    _sharedBgmPlayer?.stop();
    _sharedBgmPlayer?.dispose();
    _sharedBgmPlayer = null;
    _bgmInitialized = false;
  }

  Future<bool> _areAllLevelsCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    for (int i = 1; i <= 10; i++) {
      final completed = prefs.getBool('alpha_level_${i}_completed') ?? false;
      if (!completed) {
        return false;
      }
    }
    return true;
  }

  // Check if word puzzle is complete (all 8 letters collected)
  Future<bool> _isWordPuzzleComplete() async {
    final prefs = await SharedPreferences.getInstance();
    final letters = prefs.getString('alpha_word_puzzle_slots') ??
        List.filled(_wordPuzzle.length, ' ').join();
    // Check if all positions are filled (no empty spaces)
    return letters.trim().length == _wordPuzzle.length && 
           !letters.contains(' ') && 
           letters.length == _wordPuzzle.length;
  }

  void _showLevelCompleteDialog() async {
    // Check if word puzzle is complete
    final wordPuzzleComplete = await _isWordPuzzleComplete();
    
    // Only show stage complete dialog if word puzzle is complete
    if (wordPuzzleComplete) {
      // Show the special completion dialog
      _showStageCompleteDialog();
      return;
    }
    
    final isLastLevel = widget.level >= 10;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => LayoutBuilder(
        builder: (context, constraints) {
          final screenWidth = MediaQuery.of(dialogContext).size.width;
          final screenHeight = MediaQuery.of(dialogContext).size.height;
          final dialogPadding = (screenWidth * 0.025).clamp(12.0, 18.0);
          
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular((screenWidth * 0.04).clamp(16.0, 24.0)),
            ),
            child: Container(
              constraints: BoxConstraints(
                maxHeight: screenHeight * 0.8,
                maxWidth: screenWidth * 0.6,
              ),
              padding: EdgeInsets.all(dialogPadding),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                _mysticalPurple.withOpacity(0.95),
                _mysticalBlue.withOpacity(0.85),
              ],
            ),
            borderRadius: BorderRadius.circular((screenWidth * 0.04).clamp(16.0, 24.0)),
            border: Border.all(
              color: _mysticalGold,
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
                  // Title
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.auto_awesome,
                        color: _mysticalGold,
                        size: (screenWidth * 0.05).clamp(20.0, 28.0),
                      ),
                      SizedBox(width: (screenWidth * 0.015).clamp(6.0, 10.0)),
                      Flexible(
                        child: Text(
                          'Level Complete!',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: (screenWidth * 0.04).clamp(16.0, 22.0),
                            fontWeight: FontWeight.bold,
                            shadows: [
                              Shadow(
                                color: Colors.black.withOpacity(0.5),
                                offset: const Offset(2, 2),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: (screenWidth * 0.015).clamp(6.0, 10.0)),

                  // Score
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: (screenWidth * 0.025).clamp(10.0, 16.0),
                      vertical: (screenWidth * 0.012).clamp(4.0, 8.0),
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular((screenWidth * 0.025).clamp(10.0, 16.0)),
                      border: Border.all(
                        color: _mysticalGold.withOpacity(0.5),
                        width: (screenWidth * 0.002).clamp(1.0, 2.0),
                      ),
                    ),
                    child: Text(
                      'Score: $_score',
                      style: TextStyle(
                        color: _mysticalGold,
                        fontSize: (screenWidth * 0.032).clamp(14.0, 18.0),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  SizedBox(height: (screenWidth * 0.015).clamp(6.0, 10.0)),

                  // Reward section
                  if (_rewardType != null) ...[
                    Container(
                      padding: EdgeInsets.all((screenWidth * 0.02).clamp(8.0, 14.0)),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: _rewardClaimed
                              ? [Colors.grey.shade600, Colors.grey.shade700]
                              : [
                                  _getRewardColor().withOpacity(0.3),
                                  _getRewardColor().withOpacity(0.2),
                                ],
                        ),
                        borderRadius: BorderRadius.circular((screenWidth * 0.025).clamp(10.0, 16.0)),
                        border: Border.all(
                          color: _rewardClaimed
                              ? Colors.grey.shade500
                              : _getRewardColor(),
                          width: (screenWidth * 0.004).clamp(1.5, 2.5),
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
                            size: (screenWidth * 0.045).clamp(20.0, 26.0),
                          ),
                          SizedBox(width: (screenWidth * 0.015).clamp(6.0, 10.0)),
                          Flexible(
                            child: Text(
                              _rewardClaimed
                                  ? 'Reward Claimed!'
                                  : _getRewardText(),
                              style: TextStyle(
                                color: _rewardClaimed
                                    ? Colors.green.shade300
                                    : Colors.white,
                                fontSize: (screenWidth * 0.03).clamp(13.0, 17.0),
                                fontWeight: FontWeight.bold,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!_rewardClaimed) ...[
                      SizedBox(height: (screenWidth * 0.015).clamp(6.0, 10.0)),
                      ElevatedButton(
                        onPressed: () async {
                          await _claimReward();
                          if (mounted) {
                            // OPTION 2: Auto-continue to next level after claiming reward
                            // Close dialog first
                            Navigator.of(dialogContext).pop();
                            
                            if (!isLastLevel) {
                              // Don't restore orientation when continuing to next level
                              _restoreOrientationOnDispose = false;
                              // Navigate directly to next level
                              final nextLevel = widget.level + 1;
                              // Notify parent about state change to update status immediately
                              widget.onStateChanged?.call(_energy, _hints);
                              // Use pushReplacement to keep BGM playing
                              if (mounted) {
                                Navigator.of(context).pushReplacement(
                                  MaterialPageRoute(
                                    builder: (context) => AlphaQuestionScreen(
                                      level: nextLevel,
                                      lives: _energy,
                                      hints: _hints,
                                      onStateChanged: widget.onStateChanged,
                                      onStarsChanged: widget.onStarsChanged,
                                    ),
                                  ),
                                );
                              }
                            } else {
                              // Last level - go back with result to refresh parent
                              _restoreOrientationOnDispose = true;
                              if (mounted) {
                                Navigator.of(context).pop(true);
                              }
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _getRewardColor(),
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(
                            horizontal: (screenWidth * 0.04).clamp(16.0, 24.0),
                            vertical: (screenWidth * 0.02).clamp(8.0, 12.0),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular((screenWidth * 0.025).clamp(10.0, 16.0)),
                          ),
                          elevation: 5,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.card_giftcard,
                              size: (screenWidth * 0.033).clamp(14.0, 18.0),
                            ),
                            SizedBox(width: (screenWidth * 0.012).clamp(4.0, 8.0)),
                            Text(
                              'Claim Reward',
                              style: TextStyle(
                                fontSize: (screenWidth * 0.028).clamp(12.0, 16.0),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    SizedBox(height: (screenWidth * 0.015).clamp(6.0, 10.0)),
                  ],

                  // Action buttons
                  // OPTION 2: Auto-continue - show buttons if reward is claimed or if no reward exists
                  // If reward is not claimed yet, auto-continue happens after claiming (see above)
                  if (_rewardClaimed || _rewardType == null) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Back button
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              // Restore portrait orientation when going back
                              _restoreOrientationOnDispose = true;
                              Navigator.of(dialogContext).pop(); // Close dialog
                              Navigator.of(
                                context,
                              ).pop(true); // Go back to level selection with result to refresh
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white.withOpacity(0.2),
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.symmetric(
                                vertical: (screenWidth * 0.02).clamp(8.0, 12.0),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular((screenWidth * 0.025).clamp(10.0, 16.0)),
                                side: BorderSide(
                                  color: Colors.white.withOpacity(0.5),
                                  width: (screenWidth * 0.004).clamp(1.5, 2.5),
                                ),
                              ),
                            ),
                            child: Text(
                              'Back',
                              style: TextStyle(
                                fontSize: (screenWidth * 0.028).clamp(12.0, 16.0),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        // Continue button (only if not last level)
                        if (!isLastLevel) ...[
                          SizedBox(width: (screenWidth * 0.02).clamp(8.0, 12.0)),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () async {
                                // Don't restore orientation when continuing to next level
                                _restoreOrientationOnDispose = false;
                                Navigator.of(dialogContext).pop(); // Close dialog
                                
                                // Navigate directly to next level
                                final nextLevel = widget.level + 1;
                                // Notify parent about state change to update status immediately
                                widget.onStateChanged?.call(_energy, _hints);
                                // Use pushReplacement to keep BGM playing
                                Navigator.of(context).pushReplacement(
                                  MaterialPageRoute(
                                    builder: (context) => AlphaQuestionScreen(
                                      level: nextLevel,
                                      lives: _energy,
                                      hints: _hints,
                                      onStateChanged: widget.onStateChanged,
                                      onStarsChanged: widget.onStarsChanged,
                                    ),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _mysticalGold,
                                foregroundColor: Colors.black,
                                padding: EdgeInsets.symmetric(
                                  vertical: (screenWidth * 0.02).clamp(8.0, 12.0),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular((screenWidth * 0.025).clamp(10.0, 16.0)),
                                ),
                                elevation: 5,
                              ),
                              child: Text(
                                'Continue',
                                style: TextStyle(
                                  fontSize: (screenWidth * 0.028).clamp(12.0, 16.0),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showStageCompleteDialog() {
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
                  maxWidth: screenWidth * 0.5,
                ),
                padding: EdgeInsets.all(dialogPadding),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      _mysticalPurple.withOpacity(0.95),
                      _mysticalBlue.withOpacity(0.9),
                    ],
                  ),
                  borderRadius: BorderRadius.circular((screenWidth * 0.03).clamp(12.0, 20.0)),
                  border: Border.all(
                    color: _mysticalGold,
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
                      Icons.auto_awesome,
                      color: _mysticalGold,
                      size: (screenWidth * 0.06).clamp(32.0, 48.0),
                    ),
                    SizedBox(height: (screenWidth * 0.015).clamp(6.0, 10.0)),
                    Text(
                      'Congratulations!',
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
                          "Congratulations! You've mastered the challenge of identifying coefficients. You carefully analyzed each term in the expressions instead of guessing, showing strong algebraic insight. Your ability to spot coefficients accurately proves your command of algebra!",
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
                          backgroundColor: _mysticalGold,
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

  void _showGameOverDialog({bool isTimeUp = false}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => LayoutBuilder(
        builder: (dialogContext, constraints) {
          final screenWidth = MediaQuery.of(context).size.width;
          final screenHeight = MediaQuery.of(context).size.height;
          final dialogPadding = (screenWidth * 0.03).clamp(12.0, 20.0);
          
          return AlertDialog(
            backgroundColor: Colors.red.shade900.withOpacity(0.95),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular((screenWidth * 0.035).clamp(14.0, 20.0)),
              side: BorderSide(
                color: Colors.red.shade700,
                width: (screenWidth * 0.006).clamp(2.0, 4.0),
              ),
            ),
            contentPadding: EdgeInsets.fromLTRB(
              dialogPadding,
              (screenWidth * 0.03).clamp(12.0, 18.0),
              dialogPadding,
              (screenWidth * 0.025).clamp(10.0, 16.0),
            ),
            titlePadding: EdgeInsets.fromLTRB(
              dialogPadding,
              dialogPadding,
              dialogPadding,
              (screenWidth * 0.025).clamp(10.0, 16.0),
            ),
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.close,
                  color: Colors.white,
                  size: (screenWidth * 0.05).clamp(20.0, 28.0),
                ),
                SizedBox(width: (screenWidth * 0.02).clamp(8.0, 12.0)),
                Flexible(
                  child: Text(
                    isTimeUp ? 'Time\'s Up!' : 'Game Over',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: (screenWidth * 0.042).clamp(18.0, 24.0),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: screenWidth * 0.5,
              child: Text(
                isTimeUp
                    ? 'Time ran out! You can try again.'
                    : 'You\'ve reached the maximum of 3 wrong attempts. You can try again!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: (screenWidth * 0.035).clamp(14.0, 18.0),
                ),
                textAlign: TextAlign.center,
              ),
            ),
            actions: [
              // Retry button
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop(); // Close dialog
                  // Reset game state and restart
                  _startGame();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(
                    horizontal: (screenWidth * 0.04).clamp(16.0, 24.0),
                    vertical: (screenWidth * 0.02).clamp(8.0, 12.0),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular((screenWidth * 0.016).clamp(6.0, 10.0)),
                  ),
                ),
                child: Text(
                  'Retry',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: (screenWidth * 0.03).clamp(13.0, 17.0),
                  ),
                ),
              ),
              // Quit button
              ElevatedButton(
                onPressed: () {
                  // Restore portrait orientation when going back
                  _restoreOrientationOnDispose = true;
                  Navigator.of(context).pop(); // Close dialog
                  Navigator.of(context).pop(); // Go back to level selection
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.red.shade900,
                  padding: EdgeInsets.symmetric(
                    horizontal: (screenWidth * 0.04).clamp(16.0, 24.0),
                    vertical: (screenWidth * 0.02).clamp(8.0, 12.0),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular((screenWidth * 0.016).clamp(6.0, 10.0)),
                  ),
                ),
                child: Text(
                  'Quit',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: (screenWidth * 0.03).clamp(13.0, 17.0),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // Build background with level-specific image
  Widget _buildBackground() {
    final imagePath = _getBackgroundImagePath();

    return SizedBox.expand(
      child: Image.asset(
        imagePath,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: _darkBlue,
            child: const Center(
              child: Text(
                'Image not found',
                style: TextStyle(color: Colors.red),
              ),
            ),
          );
        },
      ),
    );
  }

  // Build left sidebar with stats
  Widget _buildLeftSidebar() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final sidebarWidth = (screenWidth * 0.12).clamp(80.0, 120.0);
        final margin = (screenWidth * 0.01).clamp(3.0, 6.0);
        
        return Container(
          width: sidebarWidth,
          margin: EdgeInsets.all(margin),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _mysticalPurple.withOpacity(0.9),
            _mysticalBlue.withOpacity(0.8),
          ],
        ),
        borderRadius: BorderRadius.circular((screenWidth * 0.025).clamp(10.0, 16.0)),
        border: Border.all(
          color: _mysticalGold,
          width: (screenWidth * 0.004).clamp(1.5, 2.5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          children: [
            SizedBox(height: (screenWidth * 0.012).clamp(4.0, 8.0)),
            // FIXED: Back button with proper handling
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () async {
                  // Check if game is in progress
                  final isGameInProgress = _gameStarted && (!_isAnswered || (_isAnswered && !_isCorrect));
                  
                  if (isGameInProgress) {
                    // Show confirmation dialog
                    final shouldExit = await _showBackConfirmationDialog();
                    if (shouldExit == true && mounted) {
                      _restoreOrientationOnDispose = true;
                      Navigator.of(context).pop(true);
                    }
                  } else {
                    // No game in progress, go back immediately
                    _restoreOrientationOnDispose = true;
                    Navigator.of(context).pop(true);
                  }
                },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: EdgeInsets.all((screenWidth * 0.012).clamp(4.0, 8.0)),
                  decoration: BoxDecoration(
                    color: _mysticalGold.withOpacity(0.2),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _mysticalGold,
                      width: (screenWidth * 0.004).clamp(1.5, 2.5),
                    ),
                  ),
                  child: Icon(
                    Icons.arrow_back,
                    color: Colors.white,
                    size: (screenWidth * 0.035).clamp(16.0, 20.0),
                  ),
                ),
              ),
            ),
            SizedBox(height: (screenWidth * 0.015).clamp(6.0, 10.0)),

            // Time
            _buildStatItem(Icons.access_time, 'TIME', '$_timeRemaining'),
            SizedBox(height: (screenWidth * 0.012).clamp(4.0, 8.0)),

            // Score
            _buildStatItem(Icons.star, 'SCORE', '$_score'),
            SizedBox(height: (screenWidth * 0.012).clamp(4.0, 8.0)),

            // Level
            _buildStatItem(Icons.layers, 'LEVEL', '${widget.level}'),
            SizedBox(height: (screenWidth * 0.012).clamp(4.0, 8.0)),

            // Hint button
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: (screenWidth * 0.012).clamp(4.0, 8.0),
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _canUseHint ? _useHint : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _mysticalGold,
                    foregroundColor: Colors.black87,
                    padding: EdgeInsets.symmetric(
                      vertical: (screenWidth * 0.012).clamp(4.0, 8.0),
                      horizontal: (screenWidth * 0.012).clamp(4.0, 8.0),
                    ),
                    elevation: 3,
                    shadowColor: Colors.black45,
                    textStyle: TextStyle(
                      fontSize: (screenWidth * 0.02).clamp(9.0, 12.0),
                      fontWeight: FontWeight.bold,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular((screenWidth * 0.016).clamp(6.0, 10.0)),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lightbulb_outline,
                        size: (screenWidth * 0.025).clamp(11.0, 15.0),
                        color: _canUseHint ? Colors.black87 : Colors.black45,
                      ),
                      SizedBox(width: (screenWidth * 0.006).clamp(2.0, 4.0)),
                      Flexible(
                        child: Text(
                          'Hint ($_hints)',
                          style: TextStyle(
                            fontSize: (screenWidth * 0.018).clamp(8.0, 11.0),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            SizedBox(height: (screenWidth * 0.012).clamp(4.0, 8.0)),

            // Mystical symbol
            Icon(
              Icons.auto_awesome,
              color: _mysticalGold,
              size: (screenWidth * 0.035).clamp(16.0, 22.0),
            ),
            SizedBox(height: (screenWidth * 0.012).clamp(4.0, 8.0)),
          ],
        ),
      ),
    );
      },
    );
  }

  Widget _buildStatItem(IconData icon, String label, String value) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        return Container(
          padding: EdgeInsets.symmetric(
            vertical: (screenWidth * 0.008).clamp(3.0, 6.0),
            horizontal: (screenWidth * 0.004).clamp(1.0, 3.0),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: Colors.white,
                size: (screenWidth * 0.04).clamp(16.0, 20.0),
              ),
              SizedBox(height: (screenWidth * 0.006).clamp(2.0, 4.0)),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: (screenWidth * 0.016).clamp(7.0, 10.0),
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: (screenWidth * 0.004).clamp(1.0, 3.0)),
              Text(
                value,
                style: TextStyle(
                  color: _mysticalGold,
                  fontSize: (screenWidth * 0.026).clamp(12.0, 16.0),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Build top banner
  // Assign random letter to word puzzle for this level
  Future<void> _assignLetterToPuzzle(int level) async {
    if (level > 10) return; // 10 levels total
    
    final prefs = await SharedPreferences.getInstance();
    final target = _wordPuzzle.toUpperCase();
    
    // Check if letter already assigned for this level
    final assignedLetter = prefs.getString('alpha_level_${level}_letter');
    if (assignedLetter != null) {
      if (assignedLetter.isEmpty) {
        // This level has no letter reward, don't assign anything
        return;
      }
      // Letter already assigned, just place it in the puzzle
      await _placeLetterInPuzzle(assignedLetter);
      return;
    }
    
    // Get or create shuffled letter order (8 letters + 2 empty slots, scrambled)
    // Level 10 must always have a letter
    String? shuffledOrderStr = prefs.getString('alpha_shuffled_letters');
    List<String> shuffledLetters;
    
    if (shuffledOrderStr == null || shuffledOrderStr.isEmpty) {
      // Create shuffled list: 8 letters (MONOMIAL needs 8) + 2 empty slots (for levels with no letter)
      // Total: 10 levels, 8 with letters, 2 without letters
      final allLetters = target.split(''); // ['M', 'O', 'N', 'O', 'M', 'I', 'A', 'L'] - 8 letters
      final letterList = List<String>.from(allLetters); // 8 letters
      letterList.addAll(['', '']); // 2 empty slots (total: 10 items for 10 levels)
      shuffledLetters = letterList;
      shuffledLetters.shuffle(math.Random());
      
      // Ensure level 10 (index 9) always has a letter (not empty)
      if (shuffledLetters[9].isEmpty) {
        // Find a letter to swap with level 10
        for (int i = 0; i < 9; i++) {
          if (shuffledLetters[i].isNotEmpty) {
            // Swap: put letter at level 10, put empty at this position
            final temp = shuffledLetters[i];
            shuffledLetters[i] = shuffledLetters[9];
            shuffledLetters[9] = temp;
            break;
          }
        }
      }
      
      // Store the shuffled order for consistency
      await prefs.setString('alpha_shuffled_letters', shuffledLetters.join(','));
    } else {
      // Use existing shuffled order
      shuffledLetters = shuffledOrderStr.split(',');
    }
    
    // Get current puzzle state
    String slots =
        prefs.getString('alpha_word_puzzle_slots') ??
        List.filled(target.length, ' ').join();
    final chars = slots.split('');
    
    // Get the letter for this level (one letter per level, from shuffled order)
    if (level < 1 || level > shuffledLetters.length) return;
    final letter = shuffledLetters[level - 1].toUpperCase();
    
    // If this level has no letter reward (empty slot), don't assign anything
    if (letter.isEmpty) {
      // Store empty string to mark this level has no letter
      await prefs.setString('alpha_level_${level}_letter', '');
      return;
    }
    
    // Find the first empty position for this letter in the target word
    // Note: M and O appear twice in MONOMIAL, so we can place them in multiple positions
    int positionToFill = -1;
    for (int i = 0; i < target.length; i++) {
      if (target[i] == letter && chars[i].trim().isEmpty) {
        positionToFill = i;
        break;
      }
    }
    
    // If no position found, it means all positions for this letter are filled
    // This can happen if we have fewer letters than needed (e.g., only 6 letters for 8 positions)
    // In that case, we can still place the letter in any empty position if it matches
    if (positionToFill == -1) {
      // Try to find any empty position (for cases where we have duplicate letters)
      for (int i = 0; i < target.length; i++) {
        if (chars[i].trim().isEmpty) {
          positionToFill = i;
          break;
        }
      }
    }
    
    if (positionToFill == -1) return; // No empty position found
    
    // Place the letter in the puzzle
    chars[positionToFill] = letter;
    await prefs.setString('alpha_word_puzzle_slots', chars.join());
    
    // Store which letter was assigned to this level (one letter per level)
    await prefs.setString('alpha_level_${level}_letter', letter);
    
    // Update cache
    _collectedLettersCache = chars.join();
    if (mounted) {
      setState(() {}); // Trigger rebuild to show updated puzzle
    }
  }
  
  // Place a specific letter in the puzzle (used when level already has assigned letter)
  Future<void> _placeLetterInPuzzle(String letter) async {
    final prefs = await SharedPreferences.getInstance();
    final target = _wordPuzzle.toUpperCase();
    String slots =
        prefs.getString('alpha_word_puzzle_slots') ??
        List.filled(target.length, ' ').join();
    final chars = slots.split('');
    final upper = letter.toUpperCase();
    for (int i = 0; i < target.length; i++) {
      if (target[i] == upper && chars[i].trim().isEmpty) {
        chars[i] = upper;
        break;
      }
    }
    await prefs.setString('alpha_word_puzzle_slots', chars.join());
    _collectedLettersCache = chars.join();
    if (mounted) {
      setState(() {}); // Trigger rebuild
    }
  }

  // Get collected letters for word puzzle (always fresh from SharedPreferences)
  Future<String> _getCollectedLetters() async {
    final prefs = await SharedPreferences.getInstance();
    final letters = prefs.getString('alpha_word_puzzle_slots') ??
        List.filled(_wordPuzzle.length, ' ').join();
    _collectedLettersCache = letters; // Update cache for immediate display
    return letters;
  }
  
  // Refresh collected letters (call when coming back to screen)
  Future<void> _refreshCollectedLetters() async {
    final prefs = await SharedPreferences.getInstance();
    final letters = prefs.getString('alpha_word_puzzle_slots') ??
        List.filled(_wordPuzzle.length, ' ').join();
    _collectedLettersCache = letters;
    if (mounted) {
      setState(() {}); // Trigger rebuild to show updated puzzle
    }
  }

  Widget _buildTopBanner() {
    final Color color = const Color(0xFF5A189A); // Purple for alpha
    final Color borderColor = const Color(0xFF3C096C); // Darker purple for border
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
              'ALPHA STAGE: COEFFICIENT CHALLENGE',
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
              final targetLength = _wordPuzzle.length; // 8 for MONOMIAL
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

  // Build question container
  Widget _buildQuestionContainer() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;
        final padding = (screenWidth * 0.04).clamp(16.0, 24.0);
        final borderRadius = (screenWidth * 0.025).clamp(12.0, 18.0);
        final maxWidth = (screenWidth * 0.7).clamp(500.0, 800.0);

        return AnimatedBuilder(
          animation: Listenable.merge([
            _questionFadeAnimation,
            _shakeAnimation,
          ]),
          builder: (context, child) {
            // Calculate shake offset (earthquake effect)
            double shakeX = 0.0;
            double shakeY = 0.0;
            if (_shakeAnimation.value > 0) {
              final shakeAmount = 20.0;
              final progress = _shakeAnimation.value;
              // Use sine waves for smooth earthquake shake
              shakeX =
                  math.sin(progress * math.pi * 10) *
                  shakeAmount *
                  (1 - progress);
              shakeY =
                  math.cos(progress * math.pi * 8) *
                  shakeAmount *
                  (1 - progress);
            }

            return Transform.translate(
              offset: Offset(shakeX, shakeY),
              child: Opacity(
                opacity: _questionFadeAnimation.value,
                child: Container(
                  width: double.infinity,
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  padding: EdgeInsets.all(padding),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withOpacity(0.95),
                        _mysticalPurple.withOpacity(0.1),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(borderRadius),
                    border: Border.all(
                      color: _mysticalGold,
                      width: (screenWidth * 0.006).clamp(2.0, 4.0),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.5),
                        blurRadius: 15,
                        offset: const Offset(0, 6),
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    child: LayoutBuilder(
                      builder: (context, innerConstraints) {
                        final innerScreenWidth = MediaQuery.of(
                          context,
                        ).size.width;
                        final titleFontSize = (innerScreenWidth * 0.035).clamp(
                          16.0,
                          20.0,
                        );
                        final bodyFontSize = (innerScreenWidth * 0.03).clamp(
                          14.0,
                          18.0,
                        );
                        final buttonFontSize = (innerScreenWidth * 0.04).clamp(
                          16.0,
                          20.0,
                        );
                        final buttonPadding = EdgeInsets.symmetric(
                          horizontal: (innerScreenWidth * 0.05).clamp(20.0, 28.0),
                          vertical: (screenHeight * 0.02).clamp(14.0, 18.0),
                        );
                        final iconSize = (innerScreenWidth * 0.04).clamp(20.0, 28.0);
                        final spacing = (screenHeight * 0.02).clamp(12.0, 20.0);

                        if (!_gameStarted) {
                          return Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.auto_awesome,
                                  color: _mysticalGold,
                                  size: (innerScreenWidth * 0.08).clamp(40.0, 56.0),
                                ),
                                SizedBox(height: spacing),
                                Text(
                                  'Ready to Begin?',
                                  style: TextStyle(
                                    fontSize: titleFontSize,
                                    fontWeight: FontWeight.bold,
                                    color: _mysticalPurple,
                                  ),
                                ),
                                SizedBox(height: spacing * 1.5),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _mysticalGold,
                                    foregroundColor: Colors.black,
                                    padding: buttonPadding,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        borderRadius,
                                      ),
                                    ),
                                    elevation: 5,
                                  ),
                                  onPressed: _startGame,
                                  child: Text(
                                    'START',
                                    style: TextStyle(
                                      fontSize: buttonFontSize,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        if (_currentQuestion == null) {
                          return const Center(child: CircularProgressIndicator());
                        }

                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.help_outline,
                                  color: _mysticalPurple,
                                  size: iconSize,
                                ),
                                SizedBox(width: (innerScreenWidth * 0.015).clamp(6.0, 10.0)),
                                Flexible(
                                  child: Text(
                                    'QUESTION:',
                                    style: TextStyle(
                                      fontSize: titleFontSize,
                                      fontWeight: FontWeight.bold,
                                      color: _mysticalPurple,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: spacing),
                            Text(
                              _currentQuestion!.question,
                              style: TextStyle(
                                fontSize: bodyFontSize,
                                color: Colors.black87,
                                height: 1.4,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (_gameStarted) ...[
                              SizedBox(height: (screenHeight * 0.015).clamp(10.0, 16.0)),
                              Text(
                                'Wrong attempts: $_wrongAttempts / 3',
                                style: TextStyle(
                                  fontSize: (innerScreenWidth * 0.025).clamp(
                                    11.0,
                                    14.0,
                                  ),
                                  color: _wrongAttempts >= 2
                                      ? Colors.red.shade700
                                      : _mysticalPurple,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            SizedBox(height: spacing * 1.5),
                            _buildAnswerOptions(),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // Build answer options
  Widget _buildAnswerOptions() {
    if (!_questionReady || _shuffledOptions.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;
        final containerWidth = constraints.maxWidth;
        final spacing = (screenWidth * 0.015).clamp(8.0, 12.0);
        final totalSpacing = spacing * 3;
        final availableWidth = containerWidth - totalSpacing;
        final optionWidth = (availableWidth / 4).clamp(100.0, double.infinity);
        final optionPadding = EdgeInsets.symmetric(
          vertical: (screenHeight * 0.02).clamp(14.0, 18.0),
          horizontal: (screenWidth * 0.02).clamp(8.0, 12.0),
        );
        final optionFontSize = (screenWidth * 0.028).clamp(13.0, 17.0);
        final optionBorderRadius = (screenWidth * 0.02).clamp(10.0, 14.0);

        return Wrap(
          alignment: WrapAlignment.center,
          spacing: spacing,
          runSpacing: spacing,
          children: _shuffledOptions.asMap().entries.map((entry) {
            final index = entry.key;
            final option = entry.value;
            final isSelected = _selectedAnswer == index;
            final isDisabled = _disabledOptions.contains(index);
            // Only show correct answer if the selected answer was actually correct
            final isCorrectAnswer = index == _shuffledCorrectIndex && _isAnswered && _isCorrect;

            Color bgColor = _mysticalBlue;
            Color textColor = Colors.white;

            if (isDisabled || _wrongAttempts >= 3) {
              bgColor = Colors.grey.shade600;
            } else if (isCorrectAnswer) {
              bgColor = Colors.green.shade600;
            } else if (isSelected && _isAnswered && !_isCorrect) {
              bgColor = Colors.red.shade600;
            } else if (isSelected) {
              bgColor = _mysticalPurple;
            }

            final letter = String.fromCharCode(65 + index);
            final isMaxAttemptsReached = _wrongAttempts >= 3;
            
            // Remove letter prefixes (A., B., C., D.) from option text
            String displayOption = option;
            final letterPrefixPattern = RegExp(r'^[A-D]\.\s*');
            displayOption = displayOption.replaceFirst(letterPrefixPattern, '');
            
            return SizedBox(
              width: optionWidth,
              child: GestureDetector(
                onTap:
                    _isAnswered ||
                        !_gameStarted ||
                        isDisabled ||
                        isMaxAttemptsReached
                    ? null
                    : () => _selectAnswer(index),
                child: Container(
                  padding: optionPadding,
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(optionBorderRadius),
                    border: Border.all(
                      color: isSelected
                          ? _mysticalGold
                          : Colors.white.withOpacity(0.5),
                      width: isSelected 
                          ? (screenWidth * 0.006).clamp(2.5, 4.0)
                          : (screenWidth * 0.004).clamp(1.5, 2.5),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                        spreadRadius: 1,
                      ),
                      if (isSelected)
                        BoxShadow(
                          color: _mysticalGold.withOpacity(0.6),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                    ],
                  ),
                  child: Text(
                    '$letter. $displayOption',
                    style: TextStyle(
                      fontSize: optionFontSize,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                      shadows: [
                        Shadow(
                          color: Colors.black.withOpacity(0.4),
                          offset: const Offset(1, 1),
                          blurRadius: 2,
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  // Build white light overlay
  Widget _buildWhiteLightOverlay() {
    if (!_showWhiteLight) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: _lightFadeAnimation,
      builder: (context, child) {
        // Fade in then fade out (forward) or fade out (reverse)
        double opacity;
        final value = _lightFadeAnimation.value;
        if (_lightAnimationController.status == AnimationStatus.reverse) {
          // When reversing, fade out from current value to 0
          opacity = value;
        } else if (value < 0.5) {
          // Fade in (0 to 1)
          opacity = value * 2;
        } else {
          // Fade out (1 to 0)
          opacity = 2 - (value * 2);
        }

        return Positioned.fill(
          child: Container(
            color: Colors.white.withOpacity(opacity * 0.95),
            child: Center(
              child: Icon(
                Icons.auto_awesome,
                size: 200,
                color: Colors.white.withOpacity(opacity),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<bool?> _showBackConfirmationDialog() async {
    final mysticalPurple = const Color(0xFF6B46C1);
    final darkBlue = const Color(0xFF0A0E27);
    
    return showDialog<bool>(
      context: context,
      barrierDismissible: false, // Prevent dismissing by tapping outside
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
                  colors: [mysticalPurple.withOpacity(0.95), darkBlue.withOpacity(0.9)],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: mysticalPurple, width: 2),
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
                            Navigator.of(dialogContext).pop(false); // Return false - don't exit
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
                            await prefs.setBool('alpha_level_${widget.level}_failed', true);
                            
                            // Deduct energy
                            final currentEnergy = prefs.getInt('totalLives') ?? _energy;
                            final newEnergy = (currentEnergy - 1).clamp(0, 999);
                            await prefs.setInt('totalLives', newEnergy);
                            widget.onStateChanged?.call(newEnergy, _hints);
                            
                            // Close dialog and return true
                            Navigator.of(dialogContext).pop(true); // Return true - exit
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
  
  // Show feedback dialog for correct or incorrect answers
  Future<void> _showFeedbackDialog({required bool isCorrect}) async {
    if (_currentQuestion == null) return;
    
    String explanation = '';
    String correctAnswer = '';
    
    if (isCorrect) {
      explanation = 'Great job! You correctly identified the coefficient. '
          'The coefficient is the numerical factor that multiplies the variable.';
      correctAnswer = _currentQuestion!.options[_currentQuestion!.correctAnswer];
    } else {
      explanation = 'Not quite right. The coefficient is the numerical factor that multiplies the variable. '
          'Remember: if no number appears before the variable, the coefficient is 1 or -1. '
          'Try again!';
      correctAnswer = ''; // Don't show correct answer for wrong attempts
    }
    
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
                  isCorrect ? '✓ Correct!' : '✗ Incorrect',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (isCorrect) ...[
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
                          'Correct Answer:',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          correctAnswer,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Explanation:',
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

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // Prevent automatic back navigation
      onPopInvokedWithResult: (didPop, result) async {
        // If already popped, do nothing
        if (didPop) return;
        
        // FIXED: Check if game is in progress
        // Game is in progress if: started AND (not answered OR answered incorrectly)
        final isGameInProgress = _gameStarted && (!_isAnswered || (_isAnswered && !_isCorrect));
        
        if (isGameInProgress) {
          // Show confirmation dialog
          final shouldExit = await _showBackConfirmationDialog();
          if (shouldExit == true && mounted) {
            _restoreOrientationOnDispose = true;
            Navigator.of(context).pop(true);
          }
        } else {
          // No game in progress, allow back navigation
          _restoreOrientationOnDispose = true;
          if (mounted) {
            Navigator.of(context).pop(true);
          }
        }
      },
      child: Scaffold(
      backgroundColor: _darkBlue,
      body: Stack(
        children: [
          // Background image
          _buildBackground(),

          // Main content
          SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left Sidebar
                _buildLeftSidebar(),

                // Center Content
                Expanded(
                  child: Column(
                    children: [
                      // Top Banner
                      _buildTopBanner(),

                      const SizedBox(height: 8),

                      // Main Game Area
                      Expanded(child: Center(child: _buildQuestionContainer())),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // White light overlay (when correct answer)
          _buildWhiteLightOverlay(),
        ],
      ),
    ),
    );
  }
}
