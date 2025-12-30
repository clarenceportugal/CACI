// Beta Stage - Defend Ship (Trinomial Factoring)
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import '../data/game_questions.dart';
import 'screen_orientation_helper.dart';

class BetaLevelScreen extends StatefulWidget {
  final int level;
  final int lives;
  final int hints;
  final Function(int lives, int hints)? onStateChanged;
  final bool autoStart;

  const BetaLevelScreen({
    super.key,
    required this.level,
    this.lives = 3,
    this.hints = 3,
    this.onStateChanged,
    this.autoStart = false,
  });

  @override
  State<BetaLevelScreen> createState() => _BetaLevelScreenState();
}

class _BetaLevelScreenState extends State<BetaLevelScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  int? _selectedAnswer;
  bool _isAnswered = false;
  bool _isCorrect = false;
  String? _rewardLetter;
  final Set<int> _disabledOptions = {};
  double _shipHealth = 100.0;
  double _pirateShipHealth = 100.0;
  int _score = 100; // Start with 100, deduct for mistakes
  int _timeRemaining = 45; // Timer in seconds
  Timer? _gameTimer;
  Timer? _orientationCheckTimer;
  bool _gameStarted = false; // Track if game has started
  bool _timerPaused = false;
  bool _questionVisible = true; // Fade-out control
  int _wrongAttempts = 0; // Track wrong answers (max 3)
  bool _showCorrectFire = false;
  bool _showEnemyFire = false;
  late int _energy; // Use lives as energy
  bool _restoreOrientationOnDispose = true;
  bool _autoStart = false;
  static const String _wordPuzzle =
      'COEFFICIENT'; // 11 letters for header slots
  int? _currentQuestionIndex;
  bool _questionReady = false;
  bool _pendingAutoStart = false;
  bool _energySpentThisLevel = false;
  List<String> _shuffledOptions = const [];
  int _shuffledCorrectIndex = 0;
  bool _levelFailed = false;
  bool _showFriendlyFire = false;
  bool _showEnemyExplosion = false;
  bool _showFriendlyExplosion = false;
  late int _hints;
  bool _isShowingBackDialog = false; // Prevent duplicate dialogs

  late AnimationController _waveAnimationController;
  late AnimationController _enemyExplosionController;
  late AnimationController _friendlyExplosionController;

  final AudioPlayer _correctSoundPlayer = AudioPlayer();
  final AudioPlayer _wrongSoundPlayer = AudioPlayer();
  
  // Static shared AudioPlayer for BGM (shared across all instances to prevent restart)
  static AudioPlayer? _sharedBgmPlayer;
  static bool _bgmInitialized = false;

  Question get currentQuestion {
    final questions = GameQuestions.getBetaQuestions();
    if (_currentQuestionIndex != null &&
        _currentQuestionIndex! >= 0 &&
        _currentQuestionIndex! < questions.length) {
      return questions[_currentQuestionIndex!];
    }
    // Fallback to first if not ready
    return questions[0];
  }

  List<String> get currentOptions =>
      _questionReady ? _shuffledOptions : (currentQuestion.options);
  int get currentCorrectIndex =>
      _questionReady ? _shuffledCorrectIndex : currentQuestion.correctAnswer;

  @override
  void initState() {
    super.initState();
    // Add observer to handle app lifecycle
    WidgetsBinding.instance.addObserver(this);
    _energy = widget.lives;
    _hints = widget.hints;
    _autoStart =
        widget.autoStart; // auto-start only when flagged (from previous level)
    _loadQuestionIndex();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    lockScreenOrientation();
    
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
    
    _waveAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
    _enemyExplosionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _friendlyExplosionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _configureSoundEffects();
    _startBackgroundMusic();
    _pendingAutoStart = _autoStart;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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
    _waveAnimationController.dispose();
    _enemyExplosionController.dispose();
    _friendlyExplosionController.dispose();
    _correctSoundPlayer.dispose();
    _wrongSoundPlayer.dispose();
    
    // Only stop BGM if going back to level selection (not when continuing to next level)
    // This prevents BGM from restarting when navigating to next level
    if (_restoreOrientationOnDispose) {
      stopBgm(); // Stop and dispose shared BGM player when leaving beta stage
      _restorePortraitOrientation();
    }
    // If _restoreOrientationOnDispose is false, we're navigating to next level,
    // so don't stop the shared player to keep music playing
    super.dispose();
  }

  void _startGame() {
    if (!_questionReady) return;
    setState(() {
      _gameTimer?.cancel();
      _timeRemaining = 45;
      _questionVisible = true;
      _wrongAttempts = 0;
      _score = 100; // Reset to 100 at start of each question
      _shipHealth = 100.0;
      _pirateShipHealth = 100.0;
      _disabledOptions.clear();
      _isAnswered = false;
      _selectedAnswer = null;
      _energySpentThisLevel = false;
      _levelFailed = false;
      _gameStarted = false; // allow _startTimer to run
      _startTimer();
    });
  }

  bool get _canUseHint =>
      _hints > 0 &&
      _gameStarted &&
      _questionReady;

  void _restorePortraitOrientation() {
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

  void _startTimer() {
    if (_gameStarted) return; // Prevent multiple timers
    _gameStarted = true;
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
            _markLevelFailedOnce(); // lose energy on timeout (once per level)
            // Mark level as failed in SharedPreferences
            SharedPreferences.getInstance().then((prefs) {
              prefs.setBool('beta_level_${widget.level}_failed', true);
            });
            _showGameOverDialog(isTimeUp: true);
          }
        }
      });
    });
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
      await _sharedBgmPlayer!.setVolume(0.5);
      await _sharedBgmPlayer!.play(AssetSource('sounds/beta_bgm.mp3'));
      
      // Mark BGM as initialized
      _bgmInitialized = true;
    } catch (e) {
      debugPrint('Error playing background music: $e');
    }
  }
  
  // Static method to stop and dispose BGM (call when leaving beta stage completely)
  static void stopBgm() {
    _sharedBgmPlayer?.stop();
    _sharedBgmPlayer?.dispose();
    _sharedBgmPlayer = null;
    _bgmInitialized = false;
  }

  void _selectAnswer(int index) {
    if (_isAnswered || !_gameStarted || _disabledOptions.contains(index)) {
      return; // Don't allow answering before game starts or if option is disabled
    }

    const fadeDuration = Duration(milliseconds: 300);
    const fireDelay = Duration(milliseconds: 350); // fire after fade finishes

    setState(() {
      _selectedAnswer = index;
      _isAnswered = true;
      _isCorrect = index == currentCorrectIndex;
      _rewardLetter = currentQuestion.rewardLetter;
      _questionVisible = false; // fade out question before firing
    });

    // Pause timer when answer is selected
    _timerPaused = true;

    // After fade-out, trigger firing logic
    Future.delayed(fireDelay, () {
      if (!mounted) return;

      if (_isCorrect) {
        // Play sound first, then show feedback (timer already paused at line 325)
        _playCorrectSound().then((_) {
          if (mounted) {
            setState(() {
              _showCorrectFire = true;
              _showFriendlyFire = true; // Friendly ship fires when correct
              // Score stays at current value (100 if no mistakes, less if mistakes were made)
              // Cap at 100 maximum
              if (_score > 100) _score = 100;
            });
            
                // Show feedback dialog for correct answer
            _showFeedbackDialog(isCorrect: true).then((_) {
              if (mounted) {
                _timerPaused = false; // Resume timer
                // Handle correct answer first
                _handleCorrectAnswer().then((_) {
                  if (mounted) {
                    // After feedback is closed and correct answer is handled, show level complete dialog
                    // Bullet hits enemy ship after travel time
                    Future.delayed(const Duration(milliseconds: 800), () {
                      if (mounted) {
                        setState(() {
                          _showFriendlyFire = false;
                          _showEnemyExplosion = true;
                          _pirateShipHealth = 0.0; // One hit and pirate ship is destroyed
                        });
                        _enemyExplosionController.forward(from: 0.0).then((_) {
                          if (mounted) {
                            setState(() {
                              _showEnemyExplosion = false;
                            });
                            _enemyExplosionController.reset();
                          }
                        });
                      }
                    });

                    // After fade and animations, show level complete dialog
                    Future.delayed(fadeDuration + const Duration(seconds: 2), () {
                      if (!mounted) return;
                      setState(() {
                        _showCorrectFire = false;
                        _questionVisible = true; // reset for next view
                      });
                      // Correct answer - show completion dialog
                      debugPrint(
                        '✅ Correct answer - showing completion dialog (current level: ${widget.level}, _isCorrect=$_isCorrect)',
                      );
                      if (mounted) {
                        // Ensure _isCorrect is still true
                        _isCorrect = true;
                        _showLevelCompleteDialog();
                      } else {
                        debugPrint('❌ Widget not mounted, cannot show dialog');
                      }
                    });
                  }
                });
              }
            });
          }
        });
      } else {
        // Increment wrong attempts first
        final newWrongAttempts = (_wrongAttempts + 1).clamp(
          0,
          999,
        ); // Allow unlimited attempts

        // Store the wrong answer index before resetting
        final wrongAnswerIndex = _selectedAnswer;

        setState(() {
          _showEnemyFire = true; // Enemy ship fires when wrong
          _wrongAttempts = newWrongAttempts;
          // Deduct 20 points for wrong answer
          _score = (_score - 20).clamp(0, 100);
        });

        // Play sound first, then show feedback (timer already paused at line 325)
        _playWrongSound().then((_) {
          if (mounted) {
            // Show feedback dialog for wrong answer
            _showFeedbackDialog(isCorrect: false).then((_) {
              if (mounted) {
                _timerPaused = false; // Resume timer
                // Reset UI immediately so question appears right away
                setState(() {
                  _selectedAnswer = null;
                  _isAnswered = false;
                  _questionVisible = true; // Show question again
                  // Disable the wrong answer option
                  if (wrongAnswerIndex != null) {
                    _disabledOptions.add(wrongAnswerIndex);
                  }
                });
                // Handle wrong answer (check for game over if ship health reaches 0)
                _handleWrongAnswer();
              }
            });
          }
        });

        // Bullet hits friendly ship after travel time
        Future.delayed(const Duration(milliseconds: 800), () {
          if (mounted) {
            final newShipHealth = (_shipHealth - 34).clamp(0.0, 100.0);
            setState(() {
              _showEnemyFire = false;
              _showFriendlyExplosion = true;
              _shipHealth = newShipHealth; // 3 hits -> 0%
            });
            // Check for game over if ship health reaches 0
            if (newShipHealth <= 0) {
              _handleWrongAnswer();
            }
            _friendlyExplosionController.forward(from: 0.0).then((_) {
              if (mounted) {
                setState(() {
                  _showFriendlyExplosion = false;
                });
                _friendlyExplosionController.reset();
              }
            });
          }
        });

        // UI is already reset in feedback dialog callback, no need for delay
        // Just clean up animations after they complete
        Future.delayed(fadeDuration + const Duration(milliseconds: 800), () {
          if (!mounted) return;
          setState(() {
            _showEnemyFire = false;
            _showFriendlyExplosion = false;
          });
        });
      }
    });
  }

  Future<void> _handleCorrectAnswer() async {
    final prefs = await SharedPreferences.getInstance();
    
    // For levels 1-14: Use fixed letter assignment
    // For level 15: Always use 'T' from question
    String? letterToAssign;
    if (widget.level == 15) {
      // Level 15 always gets 'T' from the question
      letterToAssign = _rewardLetter; // Should be 'T' from question index 14
    } else {
      // Levels 1-14: Get letter from fixed assignment
      letterToAssign = await _getShuffledLetterForLevel(widget.level);
    }
    
    // Update _rewardLetter to match the assigned letter for display in dialog
    if (letterToAssign != null && letterToAssign.isNotEmpty) {
      setState(() {
        _rewardLetter = letterToAssign;
      });
    } else {
      setState(() {
        _rewardLetter = null;
      });
    }
    
    // Assign letter to puzzle BEFORE marking as completed
    if (letterToAssign != null && letterToAssign.isNotEmpty) {
      await _assignLetterToPuzzle(letterToAssign);
      debugPrint('✅ Beta Level ${widget.level}: Letter "$letterToAssign" assigned to puzzle');
    } else {
      debugPrint('⚠️ Beta Level ${widget.level}: No reward letter to assign');
    }

    await prefs.setBool('beta_level_${widget.level}_completed', true);
    // Clear failed status when completed correctly
    await prefs.setBool('beta_level_${widget.level}_failed', false);
    if (widget.level < 15) {
      await prefs.setBool('beta_level_${widget.level + 1}_unlocked', true);
    }
    
    // If this is level 15 (last Beta level), check if all Beta levels are completed
    // If so, unlock Gamma level 1
    if (widget.level == 15) {
      bool allBetaCompleted = true;
      for (int betaLevel = 1; betaLevel <= 15; betaLevel++) {
        if (!(prefs.getBool('beta_level_${betaLevel}_completed') ?? false)) {
          allBetaCompleted = false;
          break;
        }
      }
      if (allBetaCompleted) {
        // Unlock Gamma level 1 when all Beta levels are completed
        await prefs.setBool('gamma_level_1_unlocked', true);
      }
    }
  }

  void _handleWrongAnswer() async {
    // Mark level as failed when any wrong answer occurs
    if (!_levelFailed) {
      _markLevelFailedOnce(); // only once per level
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('beta_level_${widget.level}_failed', true);
    }
    
    // Only show game over if ship health reaches 0
    // Player must answer correctly to proceed to next level
    if (_shipHealth <= 0) {
      _gameTimer?.cancel();
      _showGameOverDialog();
    }
  }

  void _handleNext({bool forceFail = false}) async {
    final isLastLevel = widget.level >= 15;
    debugPrint(
      '_handleNext called: level=${widget.level}, isLastLevel=$isLastLevel, forceFail=$forceFail, _isCorrect=$_isCorrect',
    );

    if (isLastLevel) {
      if (_isCorrect) {
        _gameTimer?.cancel();
        // Check if word puzzle is complete first
        final wordPuzzleComplete = await _isWordPuzzleComplete();
        if (wordPuzzleComplete) {
          // Show the special completion dialog
          _showStageCompleteDialog();
        } else {
          // Show regular level complete dialog
          _showLevelCompleteDialog();
        }
      } else {
        _markLevelFailedOnce();
        _gameTimer?.cancel();
        _showGameOverDialog();
      }
      return;
    }

    final prefs = await SharedPreferences.getInstance();

    if (forceFail) {
      _markLevelFailedOnce();
      // Mark level as failed in SharedPreferences
      await prefs.setBool('beta_level_${widget.level}_failed', true);
    } else {
      // Clear failed status if answered correctly
      await prefs.setBool('beta_level_${widget.level}_failed', false);
    }

    // Always unlock next level (even if failed) so player can continue
    if (widget.level < 15) {
      await prefs.setBool('beta_level_${widget.level + 1}_unlocked', true);
      debugPrint('Unlocked next level: ${widget.level + 1}');
    }

    // For non-final levels, always advance to next level (even on wrong/forceFail)
    _gameTimer?.cancel();
    _restoreOrientationOnDispose = false; // keep landscape when chaining levels
    debugPrint('Navigating to level ${widget.level + 1}, mounted=$mounted');

    if (!mounted) {
      debugPrint('Widget not mounted, cannot navigate');
      return;
    }

    final nextLevel = widget.level + 1;
    debugPrint(
      '🚀 About to navigate: current level=${widget.level}, next level=$nextLevel, mounted=$mounted',
    );

    if (!mounted) {
      debugPrint('❌ Widget not mounted, cannot navigate');
      return;
    }

    // Small delay to ensure state is stable before navigation
    Future.delayed(const Duration(milliseconds: 100), () {
      if (!mounted) {
        debugPrint('❌ Widget not mounted after delay');
        return;
      }

      try {
        debugPrint('🚀 Executing navigation to level $nextLevel');
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => BetaLevelScreen(
              level: nextLevel,
              lives: _energy,
              hints: _hints,
              onStateChanged: widget.onStateChanged,
              autoStart: false, // Always require pressing start button
            ),
          ),
        );
        debugPrint('✅ Navigation completed to level $nextLevel');
      } catch (e, stackTrace) {
        debugPrint('❌ Error during navigation: $e');
        debugPrint('Stack trace: $stackTrace');
      }
    });
  }

  Future<bool> _areAllLevelsCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    for (int i = 1; i <= 15; i++) {
      final completed = prefs.getBool('beta_level_${i}_completed') ?? false;
      if (!completed) {
        return false;
      }
    }
    return true;
  }

  // Check if word puzzle is complete (all 11 letters collected for COEFFICIENT)
  Future<bool> _isWordPuzzleComplete() async {
    final prefs = await SharedPreferences.getInstance();
    final target = _wordPuzzle.toUpperCase(); // "COEFFICIENT"
    final letters = prefs.getString('beta_word_puzzle_slots') ??
        List.filled(target.length, ' ').join();
    
    // Ensure correct length
    if (letters.length != target.length) {
      return false;
    }
    
    // Check if all positions are filled (no empty spaces)
    if (letters.contains(' ') || letters.trim().length != target.length) {
      return false;
    }
    
    // Verify that each position has the correct letter
    for (int i = 0; i < target.length; i++) {
      if (letters[i].toUpperCase() != target[i]) {
        return false; // Wrong letter in this position
      }
    }
    
    return true; // All positions filled with correct letters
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
    
    final isLastLevel = widget.level >= 15;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: const Color(0xFF0A0E27),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
            maxWidth: MediaQuery.of(context).size.width * 0.9,
          ),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1B2A4A), Color(0xFF0A0E27)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF1C27D), width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.5),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Icon(Icons.sailing, color: Color(0xFFF1C27D), size: 40),
                const SizedBox(height: 10),
                const Text(
                  'Level Complete!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 14),
                // Score
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFF1C27D).withOpacity(0.5),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    'Score: $_score',
                    style: const TextStyle(
                      color: Color(0xFFF1C27D),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                // Reward letter (if any)
                if (_rewardLetter != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFFF1C27D).withOpacity(0.3),
                          const Color(0xFFF1C27D).withOpacity(0.2),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFF1C27D),
                        width: 2,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.abc,
                          color: Color(0xFFF1C27D),
                          size: 28,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Letter: $_rewardLetter',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                // Action buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    // Back button
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          Navigator.of(
                            context,
                          ).pop(); // Go back to level selection
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white.withOpacity(0.2),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(
                              color: Colors.white.withOpacity(0.5),
                              width: 2,
                            ),
                          ),
                        ),
                        child: const Text(
                          'Back',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    if (!isLastLevel) ...[
                      const SizedBox(width: 10),
                      // Continue button
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            _handleNext(forceFail: false);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFF1C27D),
                            foregroundColor: const Color(0xFF0A0E27),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            elevation: 5,
                          ),
                          child: const Text(
                            'Continue',
                            style: TextStyle(
                              fontSize: 14,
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
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: const Color(0xFF0A0E27),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1B2A4A), Color(0xFF0A0E27)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF1C27D), width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.5),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(
                Icons.emoji_events,
                color: Color(0xFFF1C27D),
                size: 48,
              ),
              const SizedBox(height: 12),
              const Text(
                'Stage Complete!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Text(
                    "You successfully defended your ship against every attack by mastering the Factoring of Trinomials! Your sharp thinking and ability to find the correct binomial pairs saved the day. The treacherous waters of 〖ax〗^2 + bx + c is now safe. Congratulations, Captain! Prepare for the next mission!",
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFE4E7F5),
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF1C27D),
                    foregroundColor: const Color(0xFF0A0E27),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).pop(true);
                  },
                  child: const Text(
                    'Continue',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showGameOverDialog({bool isTimeUp = false}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        backgroundColor: Colors.white,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.5,
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                isTimeUp ? Icons.hourglass_empty : Icons.warning_amber_rounded,
                color: const Color(0xFFD9534F),
                size: 28,
              ),
              const SizedBox(height: 8),
              Text(
                isTimeUp ? "Time's Up!" : "Ship Destroyed!",
                style: const TextStyle(
                  color: Color(0xFF1A1A1A),
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isTimeUp
                    ? "Time ran out! Try again to defend the ship in time."
                    : "Your ship health reached 0%. Try again!",
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF444444),
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(
                          color: Color(0xFFD9534F),
                          width: 1.6,
                        ),
                        foregroundColor: const Color(0xFFD9534F),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).pop(); // close dialog
                        _restoreOrientationOnDispose =
                            false; // keep landscape on retry
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (context) => BetaLevelScreen(
                              level: widget.level,
                              lives: _energy,
                              hints: widget.hints,
                              onStateChanged: widget.onStateChanged,
                              autoStart:
                                  false, // show start when coming from selection/retry
                            ),
                          ),
                        );
                      },
                      child: const Text(
                        'Retry',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD9534F),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).pop(); // close dialog
                        Navigator.of(context).pop(); // back to level selection
                      },
                      child: const Text(
                        'Quit',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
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

  // Get fixed letter assignment for levels 1-14 (COEFFICIENT letters)
  Future<String?> _getShuffledLetterForLevel(int level) async {
    if (level < 1 || level > 14) return null; // Only for levels 1-14
    
    final prefs = await SharedPreferences.getInstance();
    
    // Fixed letter assignments for Beta levels 1-14
    // COEFFICIENT = C, O, E, F, F, I, C, I, E, N, T
    // Without T = C, O, E, F, F, I, C, I, E, N (10 letters)
    // 10 levels with letters, 4 levels without letters
    final fixedLetters = [
      'F', // Level 1
      'I', // Level 2
      'C', // Level 3
      'E', // Level 4
      'N', // Level 5
      '',  // Level 6 (no letter)
      'F', // Level 7
      'O', // Level 8
      '',  // Level 9 (no letter)
      'I', // Level 10
      'E', // Level 11
      '',  // Level 12 (no letter)
      'C', // Level 13
      '',  // Level 14 (no letter)
    ];
    
    // Get the letter for this level
    if (level < 1 || level > fixedLetters.length) return null;
    final letter = fixedLetters[level - 1].trim();
    
    // Store which letter was assigned to this level
    if (letter.isNotEmpty) {
      await prefs.setString('beta_level_${level}_letter', letter);
    } else {
      await prefs.setString('beta_level_${level}_letter', '');
    }
    
    return letter.isEmpty ? null : letter;
  }

  Future<void> _assignLetterToPuzzle(String letter) async {
    if (letter.isEmpty) return;
    
    final prefs = await SharedPreferences.getInstance();
    final target = _wordPuzzle.toUpperCase(); // "COEFFICIENT"
    String slots =
        prefs.getString('beta_word_puzzle_slots') ??
        List.filled(target.length, ' ').join();
    
    // Ensure slots string has correct length
    if (slots.length != target.length) {
      slots = List.filled(target.length, ' ').join();
    }
    
    final chars = slots.split('');
    final upper = letter.toUpperCase();
    
    // Count how many times this letter appears in target and how many are already placed
    int targetCount = 0;
    int placedCount = 0;
    for (int i = 0; i < target.length; i++) {
      if (target[i] == upper) {
        targetCount++;
        if (chars[i].trim().isNotEmpty && chars[i] != ' ') {
          placedCount++;
        }
      }
    }
    
    // Only place if we haven't placed all required instances of this letter
    if (placedCount >= targetCount) {
      debugPrint('⚠️ Beta Level ${widget.level}: Letter "$upper" already has all required instances placed ($placedCount/$targetCount)');
      return;
    }
    
    // Find the first empty position where this letter should go
    bool letterPlaced = false;
    for (int i = 0; i < target.length; i++) {
      if (target[i] == upper && (chars[i].trim().isEmpty || chars[i] == ' ')) {
        chars[i] = upper;
        letterPlaced = true;
        break;
      }
    }
    
    // Save the updated puzzle slots
    final updatedSlots = chars.join();
    await prefs.setString('beta_word_puzzle_slots', updatedSlots);
    
    // Debug: Print to verify assignment
    if (letterPlaced) {
      debugPrint('✅ Beta Level ${widget.level}: Assigned letter "$upper" to puzzle. Current state: $updatedSlots');
    } else {
      debugPrint('⚠️ Beta Level ${widget.level}: Could not place letter "$upper" - all positions may be filled or letter not in target word');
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

  void _markLevelFailedOnce() {
    if (_levelFailed) return;
    _levelFailed = true;
    _spendEnergyOnce();
  }

  void _spendEnergyOnce() {
    if (_energySpentThisLevel) return;
    _energy = (_energy - 1).clamp(0, 999);
    _energySpentThisLevel = true;
    widget.onStateChanged?.call(_energy, _hints);
  }
  
  Future<bool?> _showBackConfirmationDialog() async {
    // Prevent showing duplicate dialogs
    if (_isShowingBackDialog) return false;
    
    _isShowingBackDialog = true;
    final betaAmber = Colors.amber.shade700;
    final darkNight = const Color(0xFF0A0E27);
    
    final result = await showDialog<bool>(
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
                  colors: [betaAmber.withOpacity(0.95), darkNight.withOpacity(0.9)],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: betaAmber, width: 2),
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
                            Navigator.of(context).pop(false); // Cancel - don't exit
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
                            await prefs.setBool('beta_level_${widget.level}_failed', true);
                            
                            // Deduct energy
                            final currentEnergy = prefs.getInt('totalLives') ?? _energy;
                            final newEnergy = (currentEnergy - 1).clamp(0, 999);
                            await prefs.setInt('totalLives', newEnergy);
                            widget.onStateChanged?.call(newEnergy, _hints);
                            
                            // Go back
                            _restoreOrientationOnDispose = true;
                            Navigator.of(context).pop(true); // Exit - return true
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
    
    // Reset flag after dialog is closed
    _isShowingBackDialog = false;
    return result;
  }

  void _useHint() {
    if (!_canUseHint) return;

    final incorrectOptions = List<int>.generate(currentOptions.length, (i) => i)
      ..removeWhere(
        (i) => i == currentCorrectIndex || _disabledOptions.contains(i),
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

  // Get collected letters for word puzzle
  Future<String> _getCollectedLetters() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('beta_word_puzzle_slots') ??
        List.filled(_wordPuzzle.length, ' ').join();
  }

  Future<void> _loadQuestionIndex() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final questions = GameQuestions.getBetaQuestions();
      
      // Safety check: ensure questions list is not empty
      if (questions.isEmpty) {
        debugPrint('ERROR: Beta questions list is empty!');
        if (mounted) {
          setState(() {
            _questionReady = false;
          });
        }
        return;
      }
      
      // Level 15 must always get question index 14 (last question with 'T' reward letter)
      // Check and fix if level 15 has wrong question assigned
      if (widget.level == 15) {
        final level15QuestionIndex = 14; // Last question (index 14) has 'T' reward letter
        final assigned = prefs.getInt('beta_level_q_${widget.level}');
        if (assigned != level15QuestionIndex) {
          // Level 15 has wrong question, reassign it
          await prefs.setInt('beta_level_q_${widget.level}', level15QuestionIndex);
          if (mounted) {
            setState(() {
              _currentQuestionIndex = level15QuestionIndex;
              _prepareShuffledOptions(questions[level15QuestionIndex]);
              _questionReady = true;
            });
          }
          if (_pendingAutoStart) {
            _pendingAutoStart = false;
            WidgetsBinding.instance.addPostFrameCallback((_) => _startGame());
          }
          debugPrint('✅ Level 15: Reassigned to question index $level15QuestionIndex (has reward letter T)');
          return;
        }
      }
      
      // Identify which questions have reward letters and which don't
      final questionsWithLetters = <int>[];
      final questionsWithoutLetters = <int>[];
      for (int i = 0; i < questions.length; i++) {
        if (questions[i].rewardLetter != null && questions[i].rewardLetter!.isNotEmpty) {
          questionsWithLetters.add(i);
        } else {
          questionsWithoutLetters.add(i);
        }
      }
      
      // Levels that should have letters: 1, 2, 3, 4, 5, 7, 8, 9, 10, 12, 15 (11 levels)
      // Levels without letters: 6, 11, 13, 14 (4 levels)
      final levelsWithLetters = {1, 2, 3, 4, 5, 7, 8, 9, 10, 12, 15};
      final shouldHaveLetter = levelsWithLetters.contains(widget.level);
      
      // Question index 14 (has 'T') is EXCLUSIVE to level 15
      const level15QuestionIndex = 14;
      
      // If already assigned for this level, verify it has the correct type and is not question 14 (unless level 15)
      final assigned = prefs.getInt('beta_level_q_${widget.level}');
      if (assigned != null && assigned >= 0 && assigned < questions.length) {
        final assignedQuestion = questions[assigned];
        final hasLetter = assignedQuestion.rewardLetter != null && assignedQuestion.rewardLetter!.isNotEmpty;
        
        // CRITICAL: If level is NOT 15 but has question index 14 (with 'T'), reassign it
        if (widget.level != 15 && assigned == level15QuestionIndex) {
          debugPrint('⚠️ Level ${widget.level}: Has question index $level15QuestionIndex (T letter) which is EXCLUSIVE to level 15, reassigning...');
          // Don't return, continue to reassignment logic below
        }
        // If the assigned question doesn't match the level's requirement, reassign it
        else if ((shouldHaveLetter && !hasLetter) || (!shouldHaveLetter && hasLetter)) {
          debugPrint('⚠️ Level ${widget.level}: Assigned question has wrong type (shouldHaveLetter=$shouldHaveLetter, hasLetter=$hasLetter), reassigning...');
          // Don't return, continue to reassignment logic below
        } else {
          // Question type matches and is valid, use it
          if (mounted) {
            setState(() {
              _currentQuestionIndex = assigned;
              _prepareShuffledOptions(questions[assigned]);
              _questionReady = true;
            });
          }
          if (_pendingAutoStart) {
            _pendingAutoStart = false;
            WidgetsBinding.instance.addPostFrameCallback((_) => _startGame());
          }
          return;
        }
      }

      // Level 15 must always get question index 14 (last question with 'T' reward letter)
      if (widget.level == 15) {
        final level15QuestionIndex = 14; // Last question (index 14) has 'T' reward letter
        if (level15QuestionIndex >= 0 && level15QuestionIndex < questions.length) {
          await prefs.setInt('beta_level_q_${widget.level}', level15QuestionIndex);
          if (mounted) {
            setState(() {
              _currentQuestionIndex = level15QuestionIndex;
              _prepareShuffledOptions(questions[level15QuestionIndex]);
              _questionReady = true;
            });
          }
          if (_pendingAutoStart) {
            _pendingAutoStart = false;
            WidgetsBinding.instance.addPostFrameCallback((_) => _startGame());
          }
          debugPrint('✅ Level 15: Assigned question index $level15QuestionIndex (has reward letter T)');
          return;
        }
      }
      
      // Collect used question indices from other levels
      final used = <int>{};
      for (int i = 1; i <= 15; i++) {
        final v = prefs.getInt('beta_level_q_$i');
        if (v != null && v >= 0 && v < questions.length) {
          used.add(v);
        }
      }
      
      // Question index 14 (has 'T') is EXCLUSIVE to level 15 - exclude it from other levels
      // Use the constant defined earlier (level15QuestionIndex = 14)
      const questionIndex14 = 14; // This question has 'T' and is ONLY for level 15
      
      // Filter pools based on whether this level should have a letter
      // IMPORTANT: Exclude question index 14 from all levels except level 15
      final availableWithLetters = questionsWithLetters
          .where((i) => !used.contains(i) && (widget.level == 15 || i != questionIndex14))
          .toList();
      final availableWithoutLetters = questionsWithoutLetters
          .where((i) => !used.contains(i))
          .toList();
      
      int chosen;
      if (shouldHaveLetter) {
        // This level must get a question with a letter
        if (availableWithLetters.isNotEmpty) {
          chosen = availableWithLetters[math.Random().nextInt(availableWithLetters.length)];
        } else {
          // Fallback: use level - 1 if it has a letter and is NOT question index 14, otherwise use first available question with letter
          final fallback = (widget.level - 1).clamp(0, questions.length - 1);
          if (fallback != questionIndex14 && 
              questions[fallback].rewardLetter != null && 
              questions[fallback].rewardLetter!.isNotEmpty) {
            chosen = fallback;
          } else {
            // Find first question with letter that is NOT index 14
            final safeQuestions = questionsWithLetters.where((i) => i != questionIndex14).toList();
            chosen = safeQuestions.isNotEmpty ? safeQuestions[0] : 0;
          }
          debugPrint('WARNING: No available questions with letters for level ${widget.level}, using fallback index $chosen');
        }
      } else {
        // This level should get a question without a letter
        if (availableWithoutLetters.isNotEmpty) {
          chosen = availableWithoutLetters[math.Random().nextInt(availableWithoutLetters.length)];
        } else {
          // Fallback: use level - 1 if it has no letter, otherwise use first question without letter
          final fallback = (widget.level - 1).clamp(0, questions.length - 1);
          if (questions[fallback].rewardLetter == null || questions[fallback].rewardLetter!.isEmpty) {
            chosen = fallback;
          } else {
            chosen = questionsWithoutLetters.isNotEmpty ? questionsWithoutLetters[0] : 0;
          }
          debugPrint('WARNING: No available questions without letters for level ${widget.level}, using fallback index $chosen');
        }
      }
      
      // Final safety check: Ensure question index 14 (with 'T') is NEVER assigned to levels other than 15
      if (chosen == questionIndex14 && widget.level != 15) {
        debugPrint('⚠️ ERROR: Attempted to assign question index $questionIndex14 (has T) to level ${widget.level}. Reassigning...');
        // Find an alternative question with a letter (excluding index 14)
        final safeQuestions = questionsWithLetters.where((i) => i != questionIndex14).toList();
        if (safeQuestions.isNotEmpty) {
          chosen = safeQuestions[0];
          debugPrint('✅ Reassigned to question index $chosen');
        } else {
          chosen = 0; // Last resort fallback
          debugPrint('⚠️ No safe alternative found, using index 0');
        }
      }
      
      // Double-check chosen index is valid
      if (chosen < 0 || chosen >= questions.length) {
        debugPrint('ERROR: Invalid chosen index $chosen for level ${widget.level}, using 0');
        chosen = 0;
      }
      
      await prefs.setInt('beta_level_q_${widget.level}', chosen);
      if (mounted) {
        setState(() {
          _currentQuestionIndex = chosen;
          _prepareShuffledOptions(questions[chosen]);
          _questionReady = true;
        });
      }
      if (_pendingAutoStart) {
        _pendingAutoStart = false;
        WidgetsBinding.instance.addPostFrameCallback((_) => _startGame());
      }
    } catch (e, stackTrace) {
      debugPrint('ERROR in _loadQuestionIndex for level ${widget.level}: $e');
      debugPrint('Stack trace: $stackTrace');
      // Set a fallback question index
      final questions = GameQuestions.getBetaQuestions();
      if (questions.isNotEmpty && mounted) {
        setState(() {
          _currentQuestionIndex = 0;
          _prepareShuffledOptions(questions[0]);
          _questionReady = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // Always prevent automatic pop - we'll handle it manually
      onPopInvoked: (didPop) async {
        if (didPop) return;
        // Show confirmation dialog if game has started
        if (_gameStarted) {
          final shouldExit = await _showBackConfirmationDialog();
          if (shouldExit == true && mounted) {
            Navigator.of(context).pop();
          }
        } else {
          // If game hasn't started, allow back navigation
          if (mounted) {
            Navigator.of(context).pop();
          }
        }
      },
      child: Scaffold(
      backgroundColor: const Color(0xFF0A0E27), // Dark night sky
      body: Stack(
        children: [
          // Background: Night Sky with Stars and Moon
          _buildNightSkyBackground(),

          // Ocean at bottom
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: MediaQuery.of(context).size.height * 0.42,
            child: _buildOcean(),
          ),

          // Main Content
          SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left Sidebar - Game Stats
                _buildLeftSidebar(),

                // Center Content
                Expanded(
                  child: Column(
                    children: [
                      // Top Banner
                      _buildTopBanner(),

                      const SizedBox(height: 8),

                      // Main Game Area
                      Expanded(
                        child: Stack(
                          children: [
                            // Ships (in the ocean/water)
                            Positioned(
                              bottom: MediaQuery.of(context).size.height * 0.20,
                              left: 0,
                              right: 0,
                              child: _buildShips(),
                            ),

                            // Enemy Cannon Fire (when wrong answer)
                            if (_showEnemyFire) _buildEnemyCannonFire(),

                            // Friendly Cannon Fire (when correct answer)
                            if (_showFriendlyFire) _buildFriendlyCannonFire(),

                            // Enemy Explosion (when friendly bullet hits)
                            if (_showEnemyExplosion) _buildEnemyExplosion(),

                            // Friendly Explosion (when enemy bullet hits)
                            if (_showFriendlyExplosion)
                              _buildFriendlyExplosion(),

                            // Pirate Ship HP Display
                            _buildPirateShipHP(),

                            // Question Container with answers inside (larger: higher and taller)
                            Positioned(
                              top: 30,
                              left: 50,
                              right: 50,
                              bottom:
                                  60, // slight lift so buttons sit lower inside
                              child: AnimatedOpacity(
                                duration: const Duration(milliseconds: 250),
                                opacity: _questionVisible ? 1.0 : 0.0,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 640,
                                  ),
                                  child: SizedBox.expand(
                                    child: _buildQuestionContainer(),
                                  ),
                                ),
                              ),
                            ),

                            // Correct Fire Button (top right)
                            if (_showCorrectFire)
                              Positioned(
                                top: 8,
                                right: 16,
                                child: _buildCorrectFireButton(),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
        ],
      ),
    ),
    );
  }

  Widget _buildNightSkyBackground() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF0A0E27), // Dark blue
            const Color(0xFF1A1F3A), // Slightly lighter
            const Color(0xFF2A2F4A), // Ocean transition
          ],
          stops: const [0.0, 0.65, 1.0],
        ),
      ),
      child: CustomPaint(painter: StarsPainter(), child: Container()),
    );
  }

  Widget _buildOcean() {
    return AnimatedBuilder(
      animation: _waveAnimationController,
      builder: (context, child) {
        return CustomPaint(
          painter: OceanPainter(_waveAnimationController.value),
          child: Container(),
        );
      },
    );
  }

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
            color: const Color(0xFF8B4513), // Wooden brown
            borderRadius: BorderRadius.circular((screenWidth * 0.015).clamp(4.0, 8.0)),
            border: Border.all(
              color: const Color(0xFF654321),
              width: (screenWidth * 0.004).clamp(1.5, 2.5),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(height: (screenWidth * 0.012).clamp(4.0, 8.0)),
                // Back button
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () async {
                      if (_gameStarted) {
                        final shouldExit = await _showBackConfirmationDialog();
                        if (shouldExit == true && mounted) {
                          _restoreOrientationOnDispose = true;
                          Navigator.of(context).pop();
                        }
                      } else {
                        _restoreOrientationOnDispose = true;
                        Navigator.of(context).pop();
                      }
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: EdgeInsets.all((screenWidth * 0.012).clamp(4.0, 8.0)),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade700.withOpacity(0.2),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.amber.shade700,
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
                SizedBox(height: (screenWidth * 0.015).clamp(6.0, 10.0)),

                // Score
                _buildStatItem(Icons.monetization_on, 'SCORE', '$_score'),
                SizedBox(height: (screenWidth * 0.015).clamp(6.0, 10.0)),

                // Ship Health
                _buildStatItem(
                  Icons.favorite,
                  'SHIP HEALTH',
                  '${_shipHealth.toStringAsFixed(0)}%',
                ),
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
                        backgroundColor: Colors.yellow.shade700,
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
                          borderRadius: BorderRadius.circular((screenWidth * 0.012).clamp(4.0, 8.0)),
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
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: (screenWidth * 0.018).clamp(8.0, 11.0),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                SizedBox(height: (screenWidth * 0.012).clamp(4.0, 8.0)),

                // Treasure Chest
                Padding(
                  padding: EdgeInsets.only(
                    bottom: (screenWidth * 0.012).clamp(4.0, 8.0),
                  ),
                  child: Icon(
                    Icons.inventory_2,
                    color: Colors.amber.shade700,
                    size: (screenWidth * 0.035).clamp(16.0, 22.0),
                  ),
                ),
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
            vertical: (screenWidth * 0.012).clamp(4.0, 8.0),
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
                  color: Colors.amber.shade300,
                  fontSize: (screenWidth * 0.024).clamp(11.0, 15.0),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTopBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF8B4513), // Wooden
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: const Color(0xFF654321), width: 2),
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
              'BETA STAGE: FACTORING TRINOMIALS - DEFEND SHIP!',
              style: TextStyle(
                color: Colors.white,
                fontSize: 11,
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
              final letters = snapshot.data ?? '';
              final targetLength = _wordPuzzle.length; // 11 for COEFFICIENT
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < targetLength; i++)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B4513),
                        border: Border.all(
                          color: const Color(0xFF654321),
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Center(
                        child: Text(
                          i < letters.length ? letters[i] : ' ',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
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

  Widget _buildShips() {
    return AnimatedBuilder(
      animation: _waveAnimationController,
      builder: (context, child) {
        // Calculate ship bobbing based on wave animation
        final wavePhase = _waveAnimationController.value * 2 * math.pi;
        final shipBobbing =
            math.sin(wavePhase) * 3.0; // 3 pixels up/down movement

        return Transform.translate(
          offset: Offset(0, shipBobbing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Friendly Ship (Left)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(left: 20),
                  child: _buildFriendlyShip(),
                ),
              ),

              // Enemy Pirate Ship (Right) with Cannon
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: _buildEnemyShip(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFriendlyShip() {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 350),
      opacity: _shipHealth > 0 ? 1.0 : 0.0,
      child: Image.asset(
        'assets/images/mc_ship.png',
        fit: BoxFit.contain,
        width: 140,
        height: 175,
      ),
    );
  }

  Widget _buildEnemyShip() {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 350),
      opacity: _pirateShipHealth > 0 ? 1.0 : 0.0,
      child: Image.asset(
        'assets/images/pirate.png',
        fit: BoxFit.contain,
        width: 120,
        height: 150,
      ),
    );
  }

  // Pirate Ship HP Display
  Widget _buildPirateShipHP() {
    // Position at the top right, near the banner area, well above the pirate ship
    // Use top positioning to place it in the upper area of the screen
    return Positioned(
      top: 30, // Position higher, closer to the top banner
      right: 20, // Align with right side
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.9),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.red.shade700, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.7),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.local_fire_department,
              color: Colors.red,
              size: 18,
            ),
            const SizedBox(width: 6),
            Text(
              'Pirate HP: ${_pirateShipHealth.toStringAsFixed(0)}%',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Enemy Explosion Animation (when friendly bullet hits)
  Widget _buildEnemyExplosion() {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    // Account for sidebar width (90px) and margins
    // The Stack is inside an Expanded widget, so available width = screenWidth - sidebar - margins
    final sidebarWidth = 90.0;
    final margins = 8.0; // Sidebar margin
    final availableWidth = screenWidth - sidebarWidth - margins;

    // Position at enemy ship center - ship is in Row with spaceBetween, right padding 20
    // Ship right edge: availableWidth - 20
    // Ship left edge: availableWidth - 20 - 120
    // Ship center X: availableWidth - 20 - 60
    final shipCenterX = availableWidth - 20.0 - 60.0; // Center X of ship
    // Ship bottom: screenHeight * 0.20, height 150
    // Ship center Y: screenHeight * 0.20 + 75
    final shipCenterY =
        screenHeight * 0.20 + 75.0; // Center Y of ship (height/2)

    // Explosion is 80x80, so center it by subtracting half (40)
    return Positioned(
      left: shipCenterX - 40.0, // Center explosion at ship center X
      bottom: shipCenterY - 40.0, // Center explosion at ship center Y
      child: AnimatedBuilder(
        animation: _enemyExplosionController,
        builder: (context, child) {
          final scale = _enemyExplosionController.value;
          final opacity = 1.0 - _enemyExplosionController.value;

          return Transform.scale(
            scale: scale * 2.0,
            child: Opacity(
              opacity: opacity,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.yellow.withOpacity(0.9),
                      Colors.orange.withOpacity(0.8),
                      Colors.red.withOpacity(0.7),
                      Colors.red.shade900.withOpacity(0.5),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.orange.withOpacity(0.8),
                      blurRadius: 30,
                      spreadRadius: 10,
                    ),
                  ],
                ),
                child: Center(
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.yellow.withOpacity(0.9),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // Friendly Explosion Animation (when enemy bullet hits)
  Widget _buildFriendlyExplosion() {
    final screenHeight = MediaQuery.of(context).size.height;

    // Position at friendly ship center
    // Ship is at bottom: screenHeight * 0.20, width 140, height 175
    final friendlyShipLeft = 20.0; // Left padding
    final explosionX = friendlyShipLeft + 70.0; // Center of ship (width/2)
    final explosionBottom =
        screenHeight * 0.20 + 87.5; // Middle of ship (height/2)

    return Positioned(
      left: explosionX - 40,
      bottom: explosionBottom - 40,
      child: AnimatedBuilder(
        animation: _friendlyExplosionController,
        builder: (context, child) {
          final scale = _friendlyExplosionController.value;
          final opacity = 1.0 - _friendlyExplosionController.value;

          return Transform.scale(
            scale: scale * 2.0,
            child: Opacity(
              opacity: opacity,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.yellow.withOpacity(0.9),
                      Colors.orange.withOpacity(0.8),
                      Colors.red.withOpacity(0.7),
                      Colors.red.shade900.withOpacity(0.5),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.orange.withOpacity(0.8),
                      blurRadius: 30,
                      spreadRadius: 10,
                    ),
                  ],
                ),
                child: Center(
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.yellow.withOpacity(0.9),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // Enemy cannon fire animation (when wrong answer)
  Widget _buildEnemyCannonFire() {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    // Calculate enemy ship position
    // Ship is on the right with padding 20, ship width is 120, height is 150
    // Cannon is typically on the left side of the ship (facing left)
    final enemyShipLeft =
        screenWidth - 20.0 - 120.0; // Right edge minus padding minus ship width
    final cannonX =
        enemyShipLeft + 15.0; // Cannon position on left side of ship
    // Position at ship level - ships are at bottom: screenHeight * 0.20
    // Cannon should be at middle-lower part of ship (around 60% from bottom)
    // Ship height is 150, so 60% = 90px from bottom
    final cannonBottom =
        screenHeight * 0.20 + 90.0; // Middle-lower part of ship

    return Positioned(
      left: cannonX,
      bottom: cannonBottom,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 800),
        builder: (context, value, child) {
          return Transform.translate(
            offset: Offset(
              -value * 500,
              0,
            ), // Fire moves left towards friendly ship
            child: Opacity(
              opacity: 1.0 - value, // Fade out as it travels
              child: Container(
                width: 50,
                height: 25,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [
                      Colors.yellow,
                      Colors.orange,
                      Colors.red,
                      Colors.red.shade900,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.orange.withOpacity(0.8),
                      blurRadius: 15,
                      spreadRadius: 3,
                    ),
                  ],
                ),
                child: Center(
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: const BoxDecoration(
                      color: Colors.yellow,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // Friendly cannon fire animation (when correct answer)
  Widget _buildFriendlyCannonFire() {
    final screenHeight = MediaQuery.of(context).size.height;

    // Calculate friendly ship position
    // Ship is on the left with padding 20, ship width is 140, height is 175
    // Cannon is typically on the right side of the ship (facing right)
    final friendlyShipLeft = 20.0; // Left padding
    final cannonX =
        friendlyShipLeft + 140.0 - 15.0; // Right side of ship minus offset
    // Position at ship level - ships are at bottom: screenHeight * 0.20
    // Cannon should be at middle-lower part of ship (around 60% from bottom)
    // Ship height is 175, so 60% = 105px from bottom
    final cannonBottom =
        screenHeight * 0.20 + 105.0; // Middle-lower part of ship

    return Positioned(
      left: cannonX,
      bottom: cannonBottom,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 800),
        builder: (context, value, child) {
          return Transform.translate(
            offset: Offset(
              value * 500,
              0,
            ), // Fire moves right towards enemy ship
            child: Opacity(
              opacity: 1.0 - value, // Fade out as it travels
              child: Container(
                width: 50,
                height: 25,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [
                      Colors.lightBlue,
                      Colors.blue,
                      Colors.blue.shade700,
                      Colors.blue.shade900,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.blue.withOpacity(0.8),
                      blurRadius: 15,
                      spreadRadius: 3,
                    ),
                  ],
                ),
                child: Center(
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: const BoxDecoration(
                      color: Colors.lightBlue,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuestionContainer() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;
        final padding = (screenWidth * 0.06).clamp(16.0, 28.0);
        final borderRadius = (screenWidth * 0.03).clamp(10.0, 16.0);
        final borderWidth = (screenWidth * 0.005).clamp(1.5, 2.5);
        final maxWidth = (screenWidth * 0.8).clamp(400.0, 700.0);

        return Container(
          width: double.infinity,
          constraints: BoxConstraints(maxWidth: maxWidth),
          padding: EdgeInsets.symmetric(
            horizontal: padding,
            vertical: (screenHeight * 0.022).clamp(14.0, 22.0),
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFF5E6D3), // Parchment color
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: const Color(0xFF8B7355),
              width: borderWidth,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.4),
                blurRadius: 12,
                offset: const Offset(0, 4),
                spreadRadius: 1,
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, innerConstraints) {
              final innerScreenWidth = MediaQuery.of(context).size.width;
              final titleFontSize = (innerScreenWidth * 0.04).clamp(14.0, 18.0);
              final bodyFontSize = (innerScreenWidth * 0.035).clamp(12.0, 16.0);
              final smallFontSize = (innerScreenWidth * 0.032).clamp(
                11.0,
                15.0,
              );
              final buttonFontSize = (innerScreenWidth * 0.045).clamp(
                16.0,
                20.0,
              );
              final buttonPadding = EdgeInsets.symmetric(
                horizontal: (innerScreenWidth * 0.07).clamp(24.0, 32.0),
                vertical: (screenHeight * 0.018).clamp(12.0, 16.0),
              );

              if (!_gameStarted) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _questionReady 
                          ? 'Press START to begin'
                          : 'Loading question...',
                        style: TextStyle(
                          fontSize: titleFontSize,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF3D2817),
                        ),
                      ),
                      SizedBox(height: (screenHeight * 0.02).clamp(12.0, 16.0)),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _questionReady 
                            ? const Color(0xFFB86A29)
                            : Colors.grey,
                          foregroundColor: Colors.white,
                          padding: buttonPadding,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(borderRadius),
                          ),
                        ),
                        onPressed: _questionReady ? () {
                          _startGame();
                        } : () {
                          // If question not ready, try loading again
                          _loadQuestionIndex().then((_) {
                            if (_questionReady && mounted) {
                              _startGame();
                            }
                          });
                        },
                        child: Text(
                          _questionReady ? 'START' : 'LOADING...',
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

              final narrative = currentQuestion.question;
              final isLargeScreen = screenHeight > 600; // Consider large screen if height > 600
              
              return AnimatedOpacity(
                duration: const Duration(milliseconds: 250),
                opacity: _questionVisible ? 1.0 : 0.0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: isLargeScreen ? MainAxisSize.max : MainAxisSize.min,
                  children: [
                    Text(
                      'QUESTION:',
                      style: TextStyle(
                        fontSize: titleFontSize,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF3D2817),
                        letterSpacing: 0.5,
                        shadows: const [
                          Shadow(
                            color: Colors.black26,
                            offset: Offset(1, 1),
                            blurRadius: 2,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: (screenHeight * 0.01).clamp(5.0, 8.0)),
                    Text(
                      narrative,
                      style: TextStyle(
                        fontSize: bodyFontSize,
                        color: const Color(0xFF3D2817),
                        height: 1.3,
                      ),
                      softWrap: true,
                    ),
                    SizedBox(height: (screenHeight * 0.01).clamp(5.0, 8.0)),
                    Text(
                      'Wrong attempts: $_wrongAttempts / 3',
                      style: TextStyle(
                        fontSize: smallFontSize,
                        color: _wrongAttempts >= 2
                            ? Colors.red.shade700
                            : const Color(0xFF3D2817),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    // Use Spacer to push answer buttons to bottom on large screens
                    if (isLargeScreen) ...[
                      SizedBox(height: (screenHeight * 0.025).clamp(18.0, 24.0)),
                      const Spacer(),
                    ] else ...[
                      SizedBox(height: (screenHeight * 0.025).clamp(18.0, 24.0)),
                    ],
                    // Answer options inside the container
                    _buildAnswerOptions(),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildAnswerOptions() {
    if (!_questionReady) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;
        final containerWidth = constraints.maxWidth;
        final spacing = (screenWidth * 0.02).clamp(6.0, 10.0);
        // Calculate width so 4 buttons fit in one row: (containerWidth - 3*spacing) / 4
        final totalSpacing = spacing * 3; // 3 spaces between 4 buttons
        final availableWidth = containerWidth - totalSpacing;
        final optionWidth = (availableWidth / 4).clamp(100.0, double.infinity);
        final optionPadding = EdgeInsets.symmetric(
          vertical: (screenHeight * 0.018).clamp(12.0, 16.0),
          horizontal: (screenWidth * 0.02).clamp(6.0, 10.0),
        );
        final optionFontSize = (screenWidth * 0.032).clamp(11.0, 15.0);
        final optionBorderRadius = (screenWidth * 0.025).clamp(8.0, 12.0);

        return Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: spacing,
            runSpacing: spacing,
            children: currentOptions.asMap().entries.map((entry) {
              final index = entry.key;
              final option = entry.value;
              final isSelected = _selectedAnswer == index;
              final isDisabled = _disabledOptions.contains(index);

              Color bgColor = const Color(0xFF87CEEB); // Light blue
              Color textColor = Colors.white;

              // No answer reveal: only highlight selection, gray out disabled
              if (isDisabled) {
                bgColor = Colors.grey.shade600;
              } else if (isSelected) {
                bgColor = const Color(0xFF4682B4); // Darker blue for selected
              }

              final letter = String.fromCharCode(65 + index);
              return SizedBox(
                width: optionWidth,
                child: GestureDetector(
                  onTap: _isAnswered || !_gameStarted || isDisabled
                      ? null
                      : () => _selectAnswer(index),
                  child: Container(
                    padding: optionPadding,
                    decoration: BoxDecoration(
                      color: isDisabled ? Colors.grey.shade500 : bgColor,
                      borderRadius: BorderRadius.circular(optionBorderRadius),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.4),
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                          spreadRadius: 1,
                        ),
                        if (!_isAnswered && isSelected)
                          BoxShadow(
                            color: bgColor.withOpacity(0.6),
                            blurRadius: 12,
                            spreadRadius: 2,
                          ),
                      ],
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '$letter. $option',
                        style: TextStyle(
                          fontSize: optionFontSize,
                          fontWeight: FontWeight.w700,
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
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _buildCorrectFireButton() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.orange.shade600, Colors.orange.shade800],
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.orange.shade900, width: 3),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withOpacity(0.7),
            blurRadius: 15,
            spreadRadius: 3,
          ),
        ],
      ),
      child: const Text(
        'CORRECT! FIRE',
        style: TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
          shadows: [
            Shadow(color: Colors.black, offset: Offset(1, 1), blurRadius: 2),
          ],
        ),
      ),
    );
  }
}

// Custom Painters for Background Effects
class StarsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    // Draw stars
    final random = List.generate(50, (i) => i);
    for (final i in random) {
      final x = (i * 37.5) % size.width;
      final y = (i * 23.7) % (size.height * 0.65);
      canvas.drawCircle(Offset(x, y), 1.5, paint);
    }

    // Draw moon
    canvas.drawCircle(
      Offset(size.width * 0.85, size.height * 0.15),
      30,
      Paint()..color = Colors.white.withOpacity(0.3),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class OceanPainter extends CustomPainter {
  final double animationValue;

  OceanPainter(this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    // Main ocean fill with realistic gradient
    final gradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        const Color(0xFF2E4A8A), // Lighter blue at surface
        const Color(0xFF1E3A8A), // Medium blue
        const Color(0xFF1A2F6B), // Darker blue
        const Color(0xFF0F1F4A), // Very dark at bottom
      ],
      stops: const [0.0, 0.2, 0.6, 1.0],
    );

    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final basePaint = Paint()
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.fill;

    canvas.drawRect(rect, basePaint);

    // Realistic wave parameters - use fixed wave length for seamless loop
    final primaryWaveLength = 200.0; // Fixed length for seamless looping
    // Use continuous animation value (no modulo) - multiply by wave length for smooth movement
    final primarySpeed = animationValue * primaryWaveLength;
    final primaryAmplitude = 12.0;

    // Draw main surface waves with realistic shape
    final surfacePath = Path();
    surfacePath.moveTo(-primaryWaveLength, 0);

    // Create realistic wave shape using multiple sine waves combined
    for (
      double x = -primaryWaveLength;
      x < size.width + primaryWaveLength * 2;
      x += 0.8
    ) {
      // Use continuous phase calculation for seamless animation
      final phase1 = (x + primarySpeed) / primaryWaveLength * 2 * math.pi;
      final phase2 =
          (x + primarySpeed * 0.6) / (primaryWaveLength * 0.7) * 2 * math.pi;
      final phase3 =
          (x + primarySpeed * 0.4) / (primaryWaveLength * 0.5) * 2 * math.pi;

      // Combine multiple wave frequencies for realistic shape
      final waveY =
          (math.sin(phase1) * 0.6 +
              math.sin(phase2) * 0.3 +
              math.sin(phase3) * 0.1) *
          primaryAmplitude;

      surfacePath.lineTo(x, waveY);
    }

    // Close path to fill ocean
    surfacePath.lineTo(size.width + primaryWaveLength * 2, size.height);
    surfacePath.lineTo(-primaryWaveLength, size.height);
    surfacePath.close();

    // Draw wave fill - no separate fill, just the path
    final surfacePaint = Paint()
      ..color = const Color(0xFF1E3A8A)
      ..style = PaintingStyle.fill;

    canvas.drawPath(surfacePath, surfacePaint);

    // Draw wave crests (white foam on top of waves) - subtle only
    final crestPath = Path();
    bool crestStarted = false;

    for (
      double x = -primaryWaveLength;
      x < size.width + primaryWaveLength * 2;
      x += 0.8
    ) {
      final phase1 = (x + primarySpeed) / primaryWaveLength * 2 * math.pi;
      final phase2 =
          (x + primarySpeed * 0.6) / (primaryWaveLength * 0.7) * 2 * math.pi;
      final phase3 =
          (x + primarySpeed * 0.4) / (primaryWaveLength * 0.5) * 2 * math.pi;

      final waveY =
          (math.sin(phase1) * 0.6 +
              math.sin(phase2) * 0.3 +
              math.sin(phase3) * 0.1) *
          primaryAmplitude;

      // Only draw foam on wave crests (positive values)
      if (waveY > 0) {
        if (!crestStarted) {
          crestPath.moveTo(x, waveY);
          crestStarted = true;
        } else {
          crestPath.lineTo(x, waveY);
        }
      } else {
        crestStarted = false;
      }
    }

    final crestPaint = Paint()
      ..color = Colors.white.withOpacity(0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(crestPath, crestPaint);

    // Draw secondary wave layer (mid-depth) - aligned with primary wave
    final secondaryPath = Path();
    final secondaryAmplitude = 8.0;
    final secondaryWaveLength = primaryWaveLength; // Same length for alignment
    final secondarySpeed = primarySpeed * 0.75; // Slightly different speed
    final secondaryY = size.height * 0.2;

    secondaryPath.moveTo(-primaryWaveLength, secondaryY);

    for (
      double x = -primaryWaveLength;
      x < size.width + primaryWaveLength * 2;
      x += 0.8
    ) {
      final phase1 = (x + secondarySpeed) / secondaryWaveLength * 2 * math.pi;
      final phase2 =
          (x + secondarySpeed * 0.7) /
          (secondaryWaveLength * 0.8) *
          2 *
          math.pi;

      final waveY =
          secondaryY +
          (math.sin(phase1) * 0.7 + math.sin(phase2) * 0.3) *
              secondaryAmplitude;
      secondaryPath.lineTo(x, waveY);
    }

    final secondaryPaint = Paint()
      ..color = Colors.white.withOpacity(0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    canvas.drawPath(secondaryPath, secondaryPaint);

    // Draw tertiary wave layer (deep water) - aligned with primary wave
    final tertiaryPath = Path();
    final tertiaryAmplitude = 5.0;
    final tertiaryWaveLength = primaryWaveLength; // Same length for alignment
    final tertiarySpeed = primarySpeed * 0.5; // Different speed
    final tertiaryY = size.height * 0.4;

    tertiaryPath.moveTo(-primaryWaveLength, tertiaryY);

    for (
      double x = -primaryWaveLength;
      x < size.width + primaryWaveLength * 2;
      x += 0.8
    ) {
      final phase = (x + tertiarySpeed) / tertiaryWaveLength * 2 * math.pi;
      final waveY = tertiaryY + math.sin(phase) * tertiaryAmplitude;
      tertiaryPath.lineTo(x, waveY);
    }

    final tertiaryPaint = Paint()
      ..color = Colors.white.withOpacity(0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.drawPath(tertiaryPath, tertiaryPaint);

    // Draw small ripples/foam particles on surface
    final ripplePaint = Paint()
      ..color = Colors.white.withOpacity(0.5)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < 20; i++) {
      final baseX = i * 50.0;
      final rippleX = (baseX + primarySpeed * 0.3) % (size.width + 100) - 50;
      final normalizedRippleX = rippleX % primaryWaveLength;
      final ripplePhase =
          (normalizedRippleX + primarySpeed) / primaryWaveLength * 2 * math.pi;
      final rippleY =
          (math.sin(ripplePhase) * 0.6 + math.sin(ripplePhase * 1.3) * 0.3) *
          primaryAmplitude;

      if (rippleY > -3 && rippleX > -50 && rippleX < size.width + 50) {
        canvas.drawCircle(
          Offset(rippleX, rippleY),
          2.0 + math.sin(ripplePhase * 2) * 1.0,
          ripplePaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant OceanPainter oldDelegate) => true;
}

// Show feedback dialog for correct or incorrect answers
extension BetaFeedbackDialog on _BetaLevelScreenState {
  Future<void> _showFeedbackDialog({required bool isCorrect}) async {
    String explanation = '';
    String correctAnswer = '';
    
    if (isCorrect) {
      explanation = 'Excellent! You correctly factored the trinomial. '
          'The two binomials multiply together to equal the original trinomial.';
      correctAnswer = currentQuestion.options[currentQuestion.correctAnswer];
    } else {
      explanation = 'Not quite right. When factoring trinomials, you need to find two binomials '
          'that multiply together to equal the original trinomial. '
          'Try looking for factors of the constant term that add up to the coefficient of the middle term. '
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
                  isCorrect ? '✓ CORRECT: FIRE!' : '✗ Ship Damaged!',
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
}
