// Delta Stage - Cosmic Identities (Multiple Choice Questions)
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import '../data/game_questions.dart';
import 'screen_orientation_helper.dart';
import 'alpha_level_screen.dart'; // For RewardType enum

class DeltaLevelScreen extends StatefulWidget {
  final int level;
  final int lives;
  final int hints;
  final Function(int lives, int hints)? onStateChanged;
  final Function(int stars)? onStarsChanged;
  
  const DeltaLevelScreen({
    super.key,
    required this.level,
    this.lives = 3,
    this.hints = 3,
    this.onStateChanged,
    this.onStarsChanged,
  });

  @override
  State<DeltaLevelScreen> createState() => _DeltaLevelScreenState();
}

class _DeltaLevelScreenState extends State<DeltaLevelScreen> with TickerProviderStateMixin, WidgetsBindingObserver {
  bool _restoreOrientationOnDispose = true;
  
  int? _selectedAnswer;
  bool _isAnswered = false;
  bool _showFeedback = false;
  String? _feedbackMessage;
  bool _isCorrect = false;
  bool _gameStarted = false;
  
  // Game stats
  int _points = 100; // Start with 100, deduct for mistakes
  int _timeRemaining = 30; // Countdown timer in seconds (starts at 30)
  int _progress = 0;
  int _highScore = 0;
  int _currentLives = 3; // Current lives (starts at 3)
  int _attempts = 3; // Attempts per level (starts at 3)
  int _hints = 3; // Hints available
  final Set<int> _disabledOptions = {}; // Options disabled by hints
  Timer? _timer;
  Timer? _orientationCheckTimer;
  bool _timerPaused = false;
  
  // Reward system
  RewardType? _rewardType;
  int _rewardAmount = 0;
  bool _rewardClaimed = false;
  String? _rewardLetter; // Reward letter for word puzzle
  
  // Animation controllers
  late AnimationController _fadeOutController;
  late AnimationController _rocketFlyController;
  late Animation<double> _fadeOutAnimation;
  late Animation<Offset> _rocketFlyAnimation;
  
  final AudioPlayer _correctSoundPlayer = AudioPlayer();
  final AudioPlayer _wrongSoundPlayer = AudioPlayer();
  
  // Static shared AudioPlayer for BGM (shared across all instances to prevent restart)
  static AudioPlayer? _sharedBgmPlayer;
  static bool _bgmInitialized = false;
  
  // Question data with randomization
  Question? _currentQuestion;
  List<String> _shuffledOptions = const [];
  int _shuffledCorrectIndex = 0;
  
  // Word puzzle for delta stage
  static const String _wordPuzzle = 'GREATESTCOMMONFACTOR'; // 20 letters
  
  // State to trigger word puzzle refresh
  String _collectedLettersCache = '';
  
  Question get currentQuestion {
    return _currentQuestion ?? GameQuestions.getDeltaQuestions()[0];
  }
  
  void _prepareShuffledOptions(Question q) {
    final pairs = q.options.asMap().entries.toList();
    pairs.shuffle(math.Random());
    _shuffledOptions = pairs.map((e) => e.value).toList();
    _shuffledCorrectIndex = pairs
        .indexWhere((e) => e.key == q.correctAnswer)
        .clamp(0, _shuffledOptions.length - 1);
  }
  
  Future<void> _loadQuestion() async {
    final prefs = await SharedPreferences.getInstance();
    final questions = GameQuestions.getDeltaQuestions();
    
    // Check if question already assigned for this level
    final assigned = prefs.getInt('delta_level_q_${widget.level}');
    int chosenIndex;
    
    if (assigned != null && assigned >= 0 && assigned < questions.length) {
      chosenIndex = assigned;
    } else {
      // Collect used question indices from other levels to avoid repeats
      final used = <int>{};
      for (int i = 1; i <= questions.length; i++) {
        final v = prefs.getInt('delta_level_q_$i');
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
      await prefs.setInt('delta_level_q_${widget.level}', chosenIndex);
    }
    
    if (chosenIndex >= 0 && chosenIndex < questions.length) {
      final question = questions[chosenIndex];
      setState(() {
        _currentQuestion = question;
        _prepareShuffledOptions(question);
      });
    }
  }
  
  @override
  void initState() {
    super.initState();
    // Add observer to handle app lifecycle
    WidgetsBinding.instance.addObserver(this);
    _currentLives = widget.lives.clamp(0, 3); // Clamp to max 3
    _hints = widget.hints;
    _attempts = 3; // Reset attempts to 3 for each level
    _loadHighScore();
    _loadQuestion(); // Load and randomize question
    _startTimer();
    
    // Refresh word puzzle when screen loads
    _refreshCollectedLetters();
    
    // Initialize animation controllers
    _fadeOutController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    
    _rocketFlyController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
    
    // Fade out animation
    _fadeOutAnimation = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(CurvedAnimation(
      parent: _fadeOutController,
      curve: Curves.easeOut,
    ));
    
    // Rocket fly animation (moves upward)
    _rocketFlyAnimation = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -2.0), // Fly upward
    ).animate(CurvedAnimation(
      parent: _rocketFlyController,
      curve: Curves.easeOut,
    ));
    
    // Set landscape orientation immediately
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
    
    _configureSoundEffects();
    _startBackgroundMusic();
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
    _timer?.cancel();
    _orientationCheckTimer?.cancel();
    _correctSoundPlayer.dispose();
    _wrongSoundPlayer.dispose();
    _fadeOutController.dispose();
    _rocketFlyController.dispose();
    
    // Only stop BGM if going back to level selection (not when continuing to next level)
    // This prevents BGM from restarting when navigating to next level
    if (_restoreOrientationOnDispose) {
      stopBgm(); // Stop and dispose shared BGM player when leaving delta stage
      // If _restoreOrientationOnDispose is false, we're navigating to next level,
      // so don't stop the shared player to keep music playing
    }
    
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
  
  void _startTimer() {
    if (_gameStarted) {
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || _isAnswered || !_gameStarted || _timerPaused) {
          return;
        }
        setState(() {
          if (_timeRemaining > 0) {
            _timeRemaining--;
          } else {
            _timer?.cancel();
            // Time's up - handle it
            _handleTimeUp();
          }
        });
      });
    }
  }
  
  void _handleTimeUp() {
    if (_isAnswered) return;
    
    _timer?.cancel();
    _timerPaused = false;
    
    setState(() {
      _isAnswered = true;
      _isCorrect = false;
      _selectedAnswer = null; // No answer selected when time's up
    });
    
    _playWrongSound();
    // Show game over dialog with Quit/Retry options
    _showGameOverDialog(isTimeUp: true);
  }
  
  void _startGame() {
    setState(() {
      _gameStarted = true;
      _selectedAnswer = null;
      _isAnswered = false;
      _timeRemaining = 30; // Reset to 30 seconds
      _points = 100; // Reset to 100 at start of each question
    });
    _startTimer();
  }
  
  Future<void> _loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _highScore = prefs.getInt('delta_high_score') ?? 0;
    });
  }
  
  void _selectAnswer(int index) {
    if (_isAnswered || !_gameStarted || _disabledOptions.contains(index) || _attempts <= 0) return;
    
    setState(() {
      _selectedAnswer = index;
    });
    
    // Auto-submit when answer is selected
    _submitAnswer();
  }
  
  bool get _canUseHint =>
      _hints > 0 && _gameStarted && !_timerPaused;
  
  void _useHint() {
    if (!_canUseHint) return;
    
    final incorrectOptions = List<int>.generate(_shuffledOptions.length, (i) => i)
      ..removeWhere((i) => i == _shuffledCorrectIndex || _disabledOptions.contains(i));
    
    if (incorrectOptions.isEmpty) return;
    
    final removeIndex = incorrectOptions[math.Random().nextInt(incorrectOptions.length)];
    
    setState(() {
      _disabledOptions.add(removeIndex);
      _hints = (_hints - 1).clamp(0, 999);
    });
    
    widget.onStateChanged?.call(_currentLives, _hints);
  }
  
  void _submitAnswer() {
    if (_isAnswered || _selectedAnswer == null || !_gameStarted) return;
    
    setState(() {
      _isAnswered = true;
      _isCorrect = _selectedAnswer == _shuffledCorrectIndex;
      
      // Start fade out animation
      _fadeOutController.forward();
      
      if (_isCorrect) {
        _feedbackMessage = null;
        // Start rocket fly animation first
        _rocketFlyController.forward();
        
        // Play sound first, then wait for rocket animation to complete before showing feedback
        _timerPaused = true;
        _playCorrectSound().then((_) {
          if (mounted) {
            // Wait for rocket animation to complete (2000ms) before showing feedback
            Future.delayed(const Duration(milliseconds: 2000), () {
              if (mounted) {
                _showFeedbackDialog(isCorrect: true).then((_) {
                  if (mounted) {
                    _timerPaused = false; // Resume timer
                    _handleCorrectAnswer();
                  }
                });
              }
            });
          }
        });
      } else {
        _feedbackMessage = null;
        
        // Store the wrong answer index before resetting
        final wrongAnswerIndex = _selectedAnswer;
        
        // Play sound first, then show feedback
        _timerPaused = true;
        _playWrongSound().then((_) {
          if (mounted) {
            _showFeedbackDialog(isCorrect: false).then((_) {
              if (mounted) {
                _timerPaused = false; // Resume timer
                // Reset UI immediately so question appears right away
                _fadeOutController.reset();
                setState(() {
                  _selectedAnswer = null;
                  _isAnswered = false;
                  // Disable the wrong answer option
                  if (wrongAnswerIndex != null) {
                    _disabledOptions.add(wrongAnswerIndex);
                  }
                });
                _handleWrongAnswer();
              }
            });
          }
        });
      }
      _showFeedback = false;
    });
    
    if (_isCorrect) {
      // Show completion dialog after feedback is closed
      // (handled in _showFeedbackDialog callback)
    } else {
      // For wrong answers, check if game over
      if (_attempts <= 0) {
        // Game over - handled in _handleWrongAnswer, don't do anything here
        return;
      }
      
      // Still have attempts - show wrong answer feedback and allow retry
      // Don't go back, let them try again on the same level
      // The game over dialog will be shown by _handleWrongAnswer if attempts reach 0
    }
  }
  
  // Calculate reward
  void _calculateReward() {
    int baseReward = widget.level * 10;
    _rewardAmount = baseReward;
    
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
  
  // Claim reward - works for all levels 1-30
  Future<void> _claimReward() async {
    // Safety check: If reward wasn't calculated, calculate it now
    if (_rewardType == null || _rewardAmount <= 0) {
      debugPrint('⚠️ Delta Level ${widget.level}: Reward not calculated, calculating now...');
      _calculateReward();
    }
    
    if (_rewardType == null || _rewardAmount <= 0) {
      debugPrint('❌ Delta Level ${widget.level}: Still no reward type/amount after calculation. Type: $_rewardType, Amount: $_rewardAmount');
      return;
    }
    
    try {
      final prefs = await SharedPreferences.getInstance();
      switch (_rewardType!) {
        case RewardType.stars:
          final currentStars = prefs.getInt('totalStars') ?? 0;
          final newTotal = currentStars + _rewardAmount;
          await prefs.setInt('totalStars', newTotal);
          // Verify the save by reading back
          final verifiedStars = prefs.getInt('totalStars') ?? 0;
          debugPrint('✅ Delta Level ${widget.level}: Reward claimed: +$_rewardAmount stars. Old: $currentStars, New: $newTotal, Verified: $verifiedStars');
          // Notify parent about stars change - use verified value
          if (widget.onStarsChanged != null) {
            widget.onStarsChanged!(verifiedStars);
            debugPrint('✅ Delta Level ${widget.level}: onStarsChanged callback called with $verifiedStars');
          } else {
            debugPrint('⚠️ Delta Level ${widget.level}: onStarsChanged callback is null!');
          }
          break;
        case RewardType.energy:
          // Get current energy from SharedPreferences to ensure we add to the total
          final currentEnergy = prefs.getInt('totalLives') ?? widget.lives;
          final newEnergy = (currentEnergy + _rewardAmount).clamp(0, 999);
          await prefs.setInt('totalLives', newEnergy);
          widget.onStateChanged?.call(newEnergy, widget.hints);
          debugPrint('✅ Delta Level ${widget.level}: Reward claimed: +$_rewardAmount energy. Old: $currentEnergy, New: $newEnergy');
          break;
        case RewardType.hints:
          // Get current energy from SharedPreferences to ensure we add to the total
          final currentEnergy = prefs.getInt('totalLives') ?? widget.lives;
          final newEnergy = (currentEnergy + _rewardAmount).clamp(0, 999);
          await prefs.setInt('totalLives', newEnergy);
          widget.onStateChanged?.call(newEnergy, widget.hints);
          debugPrint('✅ Delta Level ${widget.level}: Reward claimed: +$_rewardAmount energy (hints). Old: $currentEnergy, New: $newEnergy');
          break;
      }
      setState(() {
        _rewardClaimed = true;
      });
    } catch (e, stackTrace) {
      debugPrint('❌ Delta Level ${widget.level}: Error claiming reward: $e');
      debugPrint('Stack trace: $stackTrace');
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
        return Icons.flash_on;
      case RewardType.hints:
        return Icons.flash_on;
    }
  }
  
  Color _getRewardColor() {
    if (_rewardType == null) return Colors.purple;
    switch (_rewardType!) {
      case RewardType.stars:
        return Colors.amber;
      case RewardType.energy:
        return Colors.red;
      case RewardType.hints:
        return Colors.red;
    }
  }
  
  void _handleCorrectAnswer() async {
    // Score stays at current value (100 if no mistakes, less if mistakes were made)
    // Cap at 100 maximum
    // No bonus for correct answer, just maintain current score
    
    // Calculate progress (based on level out of 30)
    final newProgress = ((widget.level / 30) * 100).round();
    
    setState(() {
      // Score remains at current value (100 if no mistakes, less if mistakes were made)
      // Cap at 100 maximum
      if (_points > 100) _points = 100;
      _progress = newProgress;
    });
    
    // Update high score if needed (high score is now based on final score, max 100)
    if (_points > _highScore) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('delta_high_score', _points);
      setState(() {
        _highScore = _points;
      });
    }
    
    // Calculate reward
    _calculateReward();
    
    // Automatically claim the reward
    await _claimReward();
    
    final prefs = await SharedPreferences.getInstance();
    final currentCorrect = prefs.getInt('delta_level_${widget.level}_correct') ?? 0;
    await prefs.setInt('delta_level_${widget.level}_correct', currentCorrect + 1);
    await prefs.setBool('delta_level_${widget.level}_completed', true);
    // Clear failed status when completed correctly
    await prefs.setBool('delta_level_${widget.level}_failed', false);
    if (widget.level < 30) {
      await prefs.setBool('delta_level_${widget.level + 1}_unlocked', true);
    }
    
    // Assign letter to puzzle when level is completed (20 levels with letters for GREATESTCOMMONFACTOR)
    await _assignLetterToPuzzle(widget.level);
  }
  
  void _handleWrongAnswer() async {
    // Decrease attempts for this level
    setState(() {
      _attempts = (_attempts - 1).clamp(0, 3);
      // Deduct 20 points for wrong answer
      _points = (_points - 20).clamp(0, 100);
      // Note: Wrong answer is already disabled in _submitAnswer callback
    });
    
    // Track wrong answer attempt and mark as failed
    final prefs = await SharedPreferences.getInstance();
    final currentWrong = prefs.getInt('delta_level_${widget.level}_wrong') ?? 0;
    await prefs.setInt('delta_level_${widget.level}_wrong', currentWrong + 1);
    // Mark level as failed when wrong answer occurs
    await prefs.setBool('delta_level_${widget.level}_failed', true);
    
    // Check if game over (attempts reached 0)
    if (_attempts <= 0) {
      // Stop timer
      _timer?.cancel();
      
      // Prevent further answers
      setState(() {
        _isAnswered = true;
        _gameStarted = false;
      });
      
      // Show game over dialog immediately
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          _showGameOverDialog();
        }
      });
    } else {
      // Still have attempts - disable the wrong button and allow them to try again
      // Reset answer state immediately so they can try again right away
      // (UI reset is already done in _submitAnswer after feedback closes)
      // Timer continues automatically since _timerPaused is set to false
    }
  }
  
  void _showRetryDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => LayoutBuilder(
        builder: (dialogContext, constraints) {
          final screenWidth = MediaQuery.of(context).size.width;
          final screenHeight = MediaQuery.of(context).size.height;
          
          return AlertDialog(
            backgroundColor: Colors.orange.shade900.withOpacity(0.95),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular((screenWidth * 0.035).clamp(14.0, 20.0)),
              side: BorderSide(
                color: Colors.orange.shade700,
                width: (screenWidth * 0.006).clamp(2.0, 4.0),
              ),
            ),
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.warning,
                  color: Colors.white,
                  size: (screenWidth * 0.05).clamp(20.0, 28.0),
                ),
                SizedBox(width: (screenWidth * 0.02).clamp(8.0, 12.0)),
                Flexible(
                  child: Text(
                    'Wrong Answer!',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: (screenWidth * 0.038).clamp(16.0, 22.0),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: screenWidth * 0.7,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Remaining attempts: $_attempts',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: (screenWidth * 0.035).clamp(14.0, 18.0),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: (screenWidth * 0.025).clamp(10.0, 14.0)),
                  Text(
                    'You can try again or go back to level selection.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: (screenWidth * 0.03).clamp(13.0, 17.0),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  // Restore portrait orientation when going back
                  _restoreOrientationOnDispose = true;
                  Navigator.of(context).pop(); // Close dialog
                  Navigator.of(context).pop(false); // Go back to level selection
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.orange.shade900,
                  padding: EdgeInsets.symmetric(
                    horizontal: (screenWidth * 0.04).clamp(16.0, 24.0),
                    vertical: (screenWidth * 0.02).clamp(8.0, 12.0),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular((screenWidth * 0.016).clamp(6.0, 10.0)),
                  ),
                ),
                child: Text(
                  'Back',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: (screenWidth * 0.03).clamp(13.0, 17.0),
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  // Retry - reset answer state and restart timer (attempts already decreased)
                  Navigator.of(context).pop(); // Close dialog
                  setState(() {
                    _selectedAnswer = null;
                    _isAnswered = false;
                    _showFeedback = false;
                    _timeRemaining = 30; // Reset timer to 30 seconds
                    _disabledOptions.clear(); // Clear disabled options
                  });
                  _startTimer(); // Restart timer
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
            ],
          );
        },
      ),
    );
  }
  
  Future<bool> _areAllLevelsCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    for (int i = 1; i <= 30; i++) {
      final completed = prefs.getBool('delta_level_${i}_completed') ?? false;
      if (!completed) {
        return false;
      }
    }
    return true;
  }

  void _showLevelCompleteDialog() async {
    // Get the reward letter for this level to display in dialog
    final prefs = await SharedPreferences.getInstance();
    final assignedLetter = prefs.getString('delta_level_${widget.level}_letter');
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
    
    final isLastLevel = widget.level == 30;
    final spaceBlue = const Color(0xFF1E88E5);
    final darkSpace = const Color(0xFF0A0E27);
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => LayoutBuilder(
        builder: (dialogContext, constraints) {
          final screenWidth = MediaQuery.of(context).size.width;
          final screenHeight = MediaQuery.of(context).size.height;
          final dialogPadding = (screenWidth * 0.025).clamp(10.0, 16.0);
          
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular((screenWidth * 0.03).clamp(12.0, 20.0)),
            ),
            child: Container(
              constraints: BoxConstraints(
                maxWidth: screenWidth * 0.5,
              ),
              padding: EdgeInsets.all(dialogPadding),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [spaceBlue.withOpacity(0.95), darkSpace.withOpacity(0.9)],
                ),
                borderRadius: BorderRadius.circular((screenWidth * 0.03).clamp(12.0, 20.0)),
                border: Border.all(
                  color: spaceBlue,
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
                    Icons.rocket_launch,
                    color: spaceBlue,
                    size: (screenWidth * 0.045).clamp(20.0, 28.0),
                  ),
                  SizedBox(height: (screenWidth * 0.01).clamp(3.0, 6.0)),
                  Text(
                    'Level Complete!',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: (screenWidth * 0.03).clamp(12.0, 18.0),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: (screenWidth * 0.012).clamp(4.0, 8.0)),
              // Reward letter (if any)
              if (_rewardLetter != null && _rewardLetter!.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        spaceBlue.withOpacity(0.3),
                        spaceBlue.withOpacity(0.2),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: spaceBlue,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.abc,
                        color: spaceBlue,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Letter: $_rewardLetter',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: (screenWidth * 0.01).clamp(3.0, 6.0)),
              ],
              // Reward section
              if (_rewardType != null) ...[
                Container(
                  padding: const EdgeInsets.all(8),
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
                        _rewardClaimed ? Icons.check_circle : _getRewardIcon(),
                        color: _rewardClaimed
                            ? Colors.green.shade300
                            : _getRewardColor(),
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Text(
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
                    ],
                  ),
                ),
                if (!_rewardClaimed) ...[
                  const SizedBox(height: 6),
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
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 5,
                    ),
                    child: Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Icon(Icons.card_giftcard, size: 14),
                        const Text(
                          'Claim Reward',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    ),
                  ],
                  const SizedBox(height: 8),
                ],
              // Action buttons
              if (isLastLevel) ...[
                // Last level - show stage complete message
                const SizedBox(height: 8),
                const Text(
                  'Congratulations! You completed all Delta levels!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      _showStageCompleteDialog();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: spaceBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 5,
                    ),
                    child: const Text(
                      'View Final Message',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          // Restore portrait orientation when going back
                          _restoreOrientationOnDispose = true;
                          Navigator.of(context).pop();
                          Navigator.of(context).pop(); // Go back
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white.withOpacity(0.2),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: Colors.white.withOpacity(0.5), width: 2),
                          ),
                        ),
                        child: const Text(
                          'Back',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    if (_rewardClaimed) ...[
                      const SizedBox(width: 6),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            // Don't restore orientation when continuing to next level
                            _restoreOrientationOnDispose = false;
                            Navigator.of(context).pop(); // Close dialog
                            
                            // Navigate directly to next level
                            if (widget.level < 30) {
                              final nextLevel = widget.level + 1;
                              Navigator.of(context).pushReplacement(
                                MaterialPageRoute(
                                  builder: (context) => DeltaLevelScreen(
                                    level: nextLevel,
                                    lives: widget.lives,
                                    hints: widget.hints,
                                    onStateChanged: widget.onStateChanged,
                                    onStarsChanged: widget.onStarsChanged,
                                  ),
                                ),
                              );
                            } else {
                              // Last level - just go back
                              Navigator.of(context).pop();
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: spaceBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 5,
                          ),
                          child: const Text(
                            'Continue',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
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
  
  void _showGameOverDialog({bool isTimeUp = false}) {
    final spaceBlue = const Color(0xFF1E88E5);
    final darkSpace = const Color(0xFF0A0E27);
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => LayoutBuilder(
        builder: (dialogContext, constraints) {
          final screenWidth = MediaQuery.of(context).size.width;
          final screenHeight = MediaQuery.of(context).size.height;
          
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: screenWidth * 0.5,
                maxHeight: screenHeight * 0.7,
              ),
              child: Container(
                padding: EdgeInsets.all((screenWidth * 0.025).clamp(10.0, 16.0)),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.red.shade900.withOpacity(0.95),
                      darkSpace.withOpacity(0.95),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.red.shade600, width: 3),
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
                    Icon(
                      isTimeUp ? Icons.hourglass_empty : Icons.warning,
                      color: Colors.white,
                      size: (screenWidth * 0.05).clamp(32.0, 40.0),
                    ),
                    SizedBox(height: (screenHeight * 0.012).clamp(6.0, 10.0)),
                    Text(
                      isTimeUp ? 'Time\'s Up!' : 'Game Over!',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: (screenWidth * 0.022).clamp(14.0, 18.0),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: (screenHeight * 0.012).clamp(6.0, 10.0)),
                    Text(
                      isTimeUp
                          ? 'Time ran out! The spaceship needs more power to continue. Try again!'
                          : 'You ran out of attempts! The spaceship needs more power to continue.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: (screenWidth * 0.016).clamp(11.0, 13.0),
                      ),
                    ),
                    SizedBox(height: (screenHeight * 0.02).clamp(12.0, 16.0)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              // Quit - go back to level selection
                              _restoreOrientationOnDispose = true;
                              Navigator.of(context).pop(); // Close dialog
                              Navigator.of(context).pop(); // Go back to level selection
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white.withOpacity(0.2),
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.symmetric(
                                vertical: (screenHeight * 0.01).clamp(6.0, 8.0),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(color: Colors.white.withOpacity(0.5), width: 2),
                              ),
                            ),
                            child: Text(
                              'Quit',
                              style: TextStyle(
                                fontSize: (screenWidth * 0.016).clamp(10.0, 12.0),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: (screenWidth * 0.015).clamp(8.0, 10.0)),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              // Retry - restart level with 3 attempts
                              _restoreOrientationOnDispose = false;
                              Navigator.of(context).pop(); // Close dialog
                              // Use pushReplacement on the current route (not after popping)
                              Navigator.of(context).pushReplacement(
                                MaterialPageRoute(
                                  builder: (context) => DeltaLevelScreen(
                                    level: widget.level,
                                    lives: widget.lives,
                                    hints: widget.hints,
                                    onStateChanged: widget.onStateChanged,
                                    onStarsChanged: widget.onStarsChanged,
                                  ),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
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
                              'Retry',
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
              ),
            ),
          );
        },
      ),
    );
  }
  
  void _showStageCompleteDialog() {
    final spaceBlue = const Color(0xFF1E88E5);
    final darkSpace = const Color(0xFF0A0E27);
    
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
                    colors: [spaceBlue.withOpacity(0.95), darkSpace.withOpacity(0.9)],
                  ),
                  borderRadius: BorderRadius.circular((screenWidth * 0.03).clamp(12.0, 20.0)),
                  border: Border.all(
                    color: spaceBlue,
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
                      Icons.rocket_launch,
                      color: spaceBlue,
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
                          "Congratulations! You didn't just pass the Delta Stage; you achieved complete factoring mastery! "
                          "The Delta Stage was the final test, requiring you to instantly recognize and apply the most advanced formulas: the Algebraic Identities. "
                          "You have successfully completed every phase of the mission:\n\n"
                          "Alpha: Greatest Common Factor (GCF)\n"
                          "Beta: Algebraic Expression (Trinomials)\n"
                          "Gamma: Complex Coefficients\n"
                          "Delta: Special Products (Identities)\n\n"
                          "You are now equipped with the single most crucial skill for success in future math courses—you can break down any polynomial expression. Fantastic job, Factoring Master!",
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
                          // Don't restore orientation when continuing
                          _restoreOrientationOnDispose = false;
                          Navigator.of(context).pop();
                          Navigator.of(context).pop(true);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: spaceBlue,
                          foregroundColor: Colors.white,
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
  
  String _getAnswerLabel(int index) {
    return String.fromCharCode(65 + index);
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
      await _sharedBgmPlayer!.play(AssetSource('sounds/delta_bgm.mp3'));
      
      // Mark BGM as initialized
      _bgmInitialized = true;
    } catch (e) {
      debugPrint('Error playing background music: $e');
    }
  }
  
  // Static method to stop and dispose BGM (call when leaving delta stage completely)
  static void stopBgm() {
    _sharedBgmPlayer?.stop();
    _sharedBgmPlayer?.dispose();
    _sharedBgmPlayer = null;
    _bgmInitialized = false;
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
  
  void _showBackConfirmationDialog() {
    final spaceBlue = const Color(0xFF1E88E5);
    final darkSpace = const Color(0xFF0A0E27);
    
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
                  colors: [spaceBlue.withOpacity(0.95), darkSpace.withOpacity(0.9)],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: spaceBlue, width: 2),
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
                            await prefs.setBool('delta_level_${widget.level}_failed', true);
                            
                            // Deduct energy
                            final currentEnergy = prefs.getInt('totalLives') ?? widget.lives;
                            final newEnergy = (currentEnergy - 1).clamp(0, 999);
                            await prefs.setInt('totalLives', newEnergy);
                            widget.onStateChanged?.call(newEnergy, widget.hints);
                            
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
  
  @override
  Widget build(BuildContext context) {
    final spaceBlue = const Color(0xFF1E88E5);
    
    return PopScope(
      canPop: !_gameStarted, // Only allow pop if game not started
      onPopInvoked: (didPop) {
        if (didPop) return;
        if (_gameStarted) {
          _showBackConfirmationDialog();
        }
      },
      child: Scaffold(
      backgroundColor: const Color(0xFF0A0E27),
      body: Stack(
        children: [
          // Background
          _buildBackground(),
          
          // Main content
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Left Sidebar (POWER Panel) - extends to bottom
                    _buildLeftSidebar(spaceBlue, constraints.maxHeight),
                    
                    // Center Content
                    Expanded(
                      child: Column(
                        children: [
                          // Top Banner
                          _buildTopBanner(spaceBlue),
                          
                          SizedBox(height: (MediaQuery.of(context).size.height * 0.01).clamp(6.0, 12.0)),
                          
                          // Main Game Area
                          Expanded(
                            child: Stack(
                              clipBehavior: Clip.none, // Allow rocket to overflow if needed
                              children: [
                                // Main content column - add bottom padding to avoid overlap with rocket
                                Center(
                                  child: SingleChildScrollView(
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        bottom: (MediaQuery.of(context).size.height * 0.5).clamp(200.0, 800.0), // Space for rocket at bottom
                                      ),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          // Question Container (without rocket)
                                          _buildQuestionContainer(spaceBlue),
                                          
                                          // Feedback Message (show when answered)
                                          if (_showFeedback && _feedbackMessage != null) ...[
                                            SizedBox(height: (MediaQuery.of(context).size.height * 0.02).clamp(12.0, 20.0)),
                                            _buildFeedbackMessage(spaceBlue),
                                          ],
                                          
                                          // Answer Options (only show when game started)
                                          if (_gameStarted) ...[
                                            FadeTransition(
                                              opacity: _fadeOutAnimation,
                                              child: Builder(
                                                builder: (context) {
                                                  final screenWidth = MediaQuery.of(context).size.width;
                                                  final screenHeight = MediaQuery.of(context).size.height;
                                                  final spacing = (screenHeight * 0.03).clamp(20.0, 32.0);
                                                  final buttonPadding = EdgeInsets.symmetric(
                                                    horizontal: (screenWidth * 0.08).clamp(32.0, 48.0),
                                                    vertical: (screenHeight * 0.02).clamp(12.0, 20.0),
                                                  );
                                                  final buttonFontSize = (screenWidth * 0.035).clamp(16.0, 22.0);
                                                  final buttonBorderRadius = (screenWidth * 0.06).clamp(24.0, 36.0);
                                                  
                                                  return Column(
                                                    children: [
                                                      SizedBox(height: spacing * 0.8),
                                                      
                                                      Padding(
                                                        padding: EdgeInsets.symmetric(
                                                          horizontal: (screenWidth * 0.04).clamp(16.0, 24.0),
                                                        ),
                                                        child: _buildAnswerOptions(spaceBlue),
                                                      ),
                                                      
                                                      SizedBox(height: spacing),
                                                    ],
                                                  );
                                                },
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                // Rocket positioned at bottom of entire screen - ensure fully visible
                                if (_gameStarted)
                                  Positioned(
                                    bottom: 0,
                                    left: 0,
                                    right: 0,
                                    child: SlideTransition(
                                      position: _rocketFlyAnimation,
                                      child: Opacity(
                                        opacity: _isCorrect ? 1.0 : 0.3,
                                        child: Align(
                                          alignment: Alignment.bottomCenter,
                                          child: Image.asset(
                                            'assets/images/delta_rocket.png',
                                            height: (MediaQuery.of(context).size.height * 0.6).clamp(250.0, 1000.0), // Reduced to 60% to ensure full visibility
                                            fit: BoxFit.contain,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
                ],
                );
              },
            ),
          ),
        ],
      ),
    ),
    );
  }
  
  // Build background
  Widget _buildBackground() {
    return SizedBox.expand(
      child: Container(
        decoration: BoxDecoration(
          // Starry space background
          gradient: RadialGradient(
            center: Alignment.topCenter,
            radius: 1.5,
            colors: [
              const Color(0xFF0A0E27),
              const Color(0xFF1A1F3A),
            ],
          ),
        ),
      ),
    );
  }
  
  // Build left sidebar with stats
  Widget _buildLeftSidebar(Color spaceBlue, double maxHeight) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;
        final sidebarWidth = (screenWidth * 0.12).clamp(80.0, 120.0);
        final margin = (screenWidth * 0.01).clamp(3.0, 6.0);
        
        return Container(
          width: sidebarWidth,
          height: maxHeight > 0 ? maxHeight : screenHeight,
          margin: EdgeInsets.all(margin),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            spaceBlue.withOpacity(0.9),
            const Color(0xFF0A0E27).withOpacity(0.8),
          ],
        ),
        borderRadius: BorderRadius.circular((screenWidth * 0.02).clamp(10.0, 16.0)),
        border: Border.all(
          color: spaceBlue,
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
            // Back button
            Material(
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
                borderRadius: BorderRadius.circular((screenWidth * 0.05).clamp(20.0, 30.0)),
                child: Container(
                  padding: EdgeInsets.all((screenWidth * 0.012).clamp(4.0, 8.0)),
                  decoration: BoxDecoration(
                    color: spaceBlue.withOpacity(0.3),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white,
                      width: (screenWidth * 0.004).clamp(1.5, 2.5),
                    ),
                  ),
                  child: Icon(
                    Icons.arrow_back,
                    color: Colors.white,
                    size: (screenWidth * 0.03).clamp(18.0, 24.0),
                  ),
                ),
              ),
            ),
            SizedBox(height: (screenWidth * 0.015).clamp(6.0, 10.0)),
            
            // Time
            _buildStatItem(Icons.access_time, 'TIME', _formatTime(_timeRemaining), spaceBlue, screenWidth),
            SizedBox(height: (screenWidth * 0.012).clamp(4.0, 8.0)),
            
            // Attempts
            _buildStatItem(Icons.refresh, 'ATTEMPTS', '$_attempts', spaceBlue, screenWidth),
            SizedBox(height: (screenWidth * 0.012).clamp(4.0, 8.0)),
            
            // Points
            _buildStatItem(Icons.star, 'POINTS', _formatNumber(_points), spaceBlue, screenWidth),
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
                    backgroundColor: Colors.yellowAccent,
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
          ],
        ),
      ),
    );
      },
    );
  }
  
  Widget _buildStatItem(IconData icon, String label, String value, Color spaceBlue, double screenWidth) {
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: (screenWidth * 0.004).clamp(1.0, 3.0),
        horizontal: (screenWidth * 0.004).clamp(1.0, 3.0),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: Colors.white,
            size: (screenWidth * 0.025).clamp(14.0, 18.0),
          ),
          SizedBox(height: (screenWidth * 0.004).clamp(1.0, 3.0)),
          Text(
            label,
            style: TextStyle(
              color: Colors.white,
              fontSize: (screenWidth * 0.014).clamp(6.0, 9.0),
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: (screenWidth * 0.002).clamp(0.5, 2.0)),
          Text(
            value,
            style: TextStyle(
              color: spaceBlue,
              fontSize: (screenWidth * 0.022).clamp(10.0, 13.0),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
  
  // Build top banner
  // Assign random letter to word puzzle for this level
  Future<void> _assignLetterToPuzzle(int level) async {
    if (level > 30) return; // 30 levels total
    
    final prefs = await SharedPreferences.getInstance();
    final target = _wordPuzzle.toUpperCase(); // "GREATESTCOMMONFACTOR"
    
    // Check if letter already assigned for this level
    final assignedLetter = prefs.getString('delta_level_${level}_letter');
    if (assignedLetter != null) {
      if (assignedLetter.isEmpty) {
        // This level has no letter reward, don't assign anything
        return;
      }
      // Letter already assigned, just place it in the puzzle
      await _placeLetterInPuzzle(assignedLetter);
      return;
    }
    
    // Fixed letter assignments for Delta levels 1-30
    // GREATESTCOMMONFACTOR = G, R, E, A, T, E, S, T, C, O, M, M, O, N, F, A, C, T, O, R (20 letters)
    // 20 levels with letters, 10 levels without letters
    // Level 30 must always have a letter
    final fixedLetters = [
      'M', // Level 1
      'E', // Level 2
      '',  // Level 3 (no letter)
      'T', // Level 4
      'O', // Level 5
      '',  // Level 6 (no letter)
      'A', // Level 7
      'C', // Level 8
      'S', // Level 9
      '',  // Level 10 (no letter)
      'R', // Level 11
      'M', // Level 12
      'F', // Level 13
      '',  // Level 14 (no letter)
      'O', // Level 15
      'T', // Level 16
      '',  // Level 17 (no letter)
      'N', // Level 18
      'C', // Level 19
      '',  // Level 20 (no letter)
      'G', // Level 21
      'E', // Level 22
      '',  // Level 23 (no letter)
      'A', // Level 24
      'O', // Level 25
      '',  // Level 26 (no letter)
      'R', // Level 27
      '',  // Level 28 (no letter)
      '',  // Level 29 (no letter)
      'T', // Level 30 (last level - always has letter)
    ];
    
    // Get current puzzle state
    String slots =
        prefs.getString('delta_word_puzzle_slots') ??
        List.filled(target.length, ' ').join();
    final chars = slots.split('');
    
    // Get the letter for this level
    if (level < 1 || level > fixedLetters.length) return;
    final letter = fixedLetters[level - 1].toUpperCase();
    
    // If this level has no letter reward (empty slot), don't assign anything
    if (letter.isEmpty) {
      // Store empty string to mark this level has no letter
      await prefs.setString('delta_level_${level}_letter', '');
      return;
    }
    
    // Find the first empty position for this letter in the target word
    // IMPORTANT: One level = one letter, placed in the correct position only
    int positionToFill = -1;
    for (int i = 0; i < target.length; i++) {
      if (target[i] == letter && chars[i].trim().isEmpty) {
        positionToFill = i;
        break; // Only place ONE letter per level
      }
    }
    
    // If no correct position found for this letter, don't place it anywhere
    // This ensures letters are only placed in their correct positions
    if (positionToFill == -1) {
      debugPrint('⚠️ Delta Level $level: No available position for letter "$letter"');
      return; // Don't place letter if correct position is already filled
    }
    
    // Place the letter in the puzzle (ONE letter per level)
    chars[positionToFill] = letter;
    await prefs.setString('delta_word_puzzle_slots', chars.join());
    
    // Store which letter was assigned to this level (one letter per level)
    await prefs.setString('delta_level_${level}_letter', letter);
    debugPrint('✅ Delta Level $level: Letter "$letter" assigned to position $positionToFill (one letter per level)');
    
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
        prefs.getString('delta_word_puzzle_slots') ??
        List.filled(target.length, ' ').join();
    final chars = slots.split('');
    final upper = letter.toUpperCase();
    for (int i = 0; i < target.length; i++) {
      if (target[i] == upper && chars[i].trim().isEmpty) {
        chars[i] = upper;
        break;
      }
    }
    await prefs.setString('delta_word_puzzle_slots', chars.join());
    _collectedLettersCache = chars.join();
    if (mounted) {
      setState(() {}); // Trigger rebuild
    }
  }

  // Get collected letters for word puzzle (always fresh from SharedPreferences)
  Future<String> _getCollectedLetters() async {
    final prefs = await SharedPreferences.getInstance();
    final letters = prefs.getString('delta_word_puzzle_slots') ??
        List.filled(_wordPuzzle.length, ' ').join();
    _collectedLettersCache = letters; // Update cache for immediate display
    return letters;
  }
  
  // Refresh collected letters (call when coming back to screen)
  Future<void> _refreshCollectedLetters() async {
    final prefs = await SharedPreferences.getInstance();
    final letters = prefs.getString('delta_word_puzzle_slots') ??
        List.filled(_wordPuzzle.length, ' ').join();
    _collectedLettersCache = letters;
    if (mounted) {
      setState(() {}); // Trigger rebuild to show updated puzzle
    }
  }
  

  Widget _buildTopBanner(Color spaceBlue) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;
        final Color color = const Color(0xFF1E3A8A); // Navy blue for delta
        final Color borderColor = const Color(0xFF0A0E27); // Darker blue for border
        // Use spaceBlue if provided, otherwise use default color
        final Color bannerColor = spaceBlue;
        final Color bannerBorderColor = borderColor;
        
        final margin = (screenWidth * 0.01).clamp(3.0, 6.0);
        final padding = EdgeInsets.symmetric(
          horizontal: (screenWidth * 0.025).clamp(8.0, 12.0),
          vertical: (screenHeight * 0.01).clamp(4.0, 8.0),
        );
        final borderRadius = (screenWidth * 0.012).clamp(4.0, 8.0);
        final borderWidth = (screenWidth * 0.005).clamp(1.5, 2.5);
        final fontSize = (screenWidth * 0.028).clamp(9.0, 13.0);
        final puzzleBoxSize = (screenWidth * 0.06).clamp(20.0, 28.0);
        final puzzleFontSize = (screenWidth * 0.032).clamp(10.0, 16.0);
        
        return Container(
          margin: EdgeInsets.symmetric(horizontal: margin, vertical: margin * 0.8),
          padding: padding,
          decoration: BoxDecoration(
            color: bannerColor,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: bannerBorderColor, width: borderWidth),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: (screenWidth * 0.01).clamp(3.0, 8.0),
                offset: Offset(0, (screenWidth * 0.004).clamp(1.0, 3.0)),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                flex: 2,
                child: Text(
                  'DELTA STAGE:',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: fontSize,
                    fontWeight: FontWeight.bold,
                    shadows: [
                      Shadow(
                        color: Colors.black.withOpacity(0.5),
                        offset: Offset((screenWidth * 0.002).clamp(0.5, 1.5), (screenWidth * 0.002).clamp(0.5, 1.5)),
                      ),
                    ],
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
              SizedBox(width: (screenWidth * 0.02).clamp(6.0, 10.0)),
              // Word Puzzle Blocks - Use FutureBuilder with refresh, make it flexible and scrollable
              Flexible(
                flex: 3,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return FutureBuilder<String>(
                      future: _getCollectedLetters(),
                      builder: (context, snapshot) {
                        final letters = snapshot.data ?? 
                            (_collectedLettersCache.isNotEmpty 
                                ? _collectedLettersCache 
                                : List.filled(_wordPuzzle.length, ' ').join());
                        final targetLength = _wordPuzzle.length; // 20 for GREATESTCOMMONFACTOR
                        return SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minWidth: constraints.maxWidth,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (int i = 0; i < targetLength; i++)
                                  Container(
                                    margin: EdgeInsets.symmetric(horizontal: (screenWidth * 0.004).clamp(1.0, 3.0)),
                                    width: puzzleBoxSize,
                                    height: puzzleBoxSize,
                                    decoration: BoxDecoration(
                                      color: bannerColor,
                                      border: Border.all(
                                        color: bannerBorderColor,
                                        width: borderWidth,
                                      ),
                                      borderRadius: BorderRadius.circular((screenWidth * 0.006).clamp(2.0, 4.0)),
                                    ),
                                    child: Center(
                                      child: Text(
                                        i < letters.length ? letters[i] : ' ',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: puzzleFontSize,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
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
      },
    );
  }
  
  // Build question container with rocket
  Widget _buildQuestionContainer(Color spaceBlue) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;
        final padding = (screenWidth * 0.04).clamp(16.0, 24.0);
        final borderRadius = (screenWidth * 0.025).clamp(12.0, 18.0);
        final maxWidth = (screenWidth * 0.7).clamp(500.0, 800.0);
        
        return Stack(
          alignment: Alignment.center,
          children: [
            // Question container with fade animation
            FadeTransition(
              opacity: _fadeOutAnimation,
              child: Container(
              width: double.infinity,
              constraints: BoxConstraints(maxWidth: maxWidth),
              padding: EdgeInsets.all(padding),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1F2E).withOpacity(0.8),
                borderRadius: BorderRadius.circular(borderRadius),
                border: Border.all(
                  color: spaceBlue.withOpacity(0.8),
                  width: (screenWidth * 0.006).clamp(2.0, 4.0),
                ),
                boxShadow: [
                  BoxShadow(
                    color: spaceBlue.withOpacity(0.3),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                  BoxShadow(
                    color: Colors.black.withOpacity(0.5),
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: !_gameStarted
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.rocket_launch,
                            color: spaceBlue,
                            size: (screenWidth * 0.08).clamp(40.0, 56.0),
                          ),
                          SizedBox(height: (screenHeight * 0.02).clamp(12.0, 20.0)),
                          Text(
                            'Ready to Begin?',
                            style: TextStyle(
                              fontSize: (screenWidth * 0.04).clamp(16.0, 24.0),
                              fontWeight: FontWeight.bold,
                              color: spaceBlue,
                            ),
                          ),
                          SizedBox(height: (screenHeight * 0.03).clamp(20.0, 28.0)),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: spaceBlue,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.symmetric(
                                horizontal: (screenWidth * 0.05).clamp(20.0, 28.0),
                                vertical: (screenHeight * 0.02).clamp(14.0, 18.0),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(borderRadius),
                              ),
                              elevation: 5,
                            ),
                            onPressed: _startGame,
                            child: Text(
                              'START',
                              style: TextStyle(
                                fontSize: (screenWidth * 0.04).clamp(16.0, 20.0),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Center(
                      child: Text(
                        currentQuestion.question,
                        style: TextStyle(
                          fontSize: (screenWidth * 0.045).clamp(18.0, 28.0),
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                              color: spaceBlue.withOpacity(0.8),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
              ),
            ),
          ],
        );
      },
    );
  }
  
  // Build feedback message
  Widget _buildFeedbackMessage(Color spaceBlue) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;
        
        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: (screenWidth * 0.04).clamp(16.0, 24.0),
            vertical: (screenHeight * 0.015).clamp(10.0, 16.0),
          ),
          decoration: BoxDecoration(
            color: _isCorrect 
                ? Colors.green.withOpacity(0.2)
                : Colors.red.withOpacity(0.2),
            borderRadius: BorderRadius.circular((screenWidth * 0.02).clamp(10.0, 16.0)),
            border: Border.all(
              color: _isCorrect 
                  ? Colors.green
                  : Colors.red,
              width: (screenWidth * 0.004).clamp(1.5, 2.5),
            ),
          ),
          child: Text(
            _feedbackMessage ?? '',
            style: TextStyle(
              color: Colors.white,
              fontSize: (screenWidth * 0.03).clamp(14.0, 18.0),
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
        );
      },
    );
  }
  
  // Build answer options
  Widget _buildAnswerOptions(Color spaceBlue) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final containerWidth = constraints.maxWidth;
        final spacing = (screenWidth * 0.015).clamp(8.0, 12.0);
        final totalSpacing = spacing * 3;
        final availableWidth = containerWidth - totalSpacing;
        final optionWidth = (availableWidth / 4).clamp(100.0, double.infinity);
        
        return Wrap(
          alignment: WrapAlignment.center,
          spacing: spacing,
          runSpacing: spacing,
          children: _shuffledOptions.asMap().entries.map((entry) {
            final index = entry.key;
            final option = entry.value;
            final isSelected = _selectedAnswer == index;
            final isCorrect = index == _shuffledCorrectIndex;
            final isDisabled = _disabledOptions.contains(index);
            
            Color borderColor = spaceBlue.withOpacity(0.6);
            Color bgColor = const Color(0xFF1A1F2E).withOpacity(0.6);
            
            if (isDisabled) {
              borderColor = Colors.grey.withOpacity(0.3);
              bgColor = Colors.grey.withOpacity(0.1);
            } else if (_isAnswered && _isCorrect && isSelected) {
              // Only show green if user selected the correct answer
              borderColor = Colors.green;
              bgColor = Colors.green.withOpacity(0.2);
            } else if (_isAnswered && !_isCorrect && isSelected) {
              // Show red for wrong selected answer
              borderColor = Colors.red;
              bgColor = Colors.red.withOpacity(0.2);
            } else if (isSelected) {
              borderColor = spaceBlue;
              bgColor = spaceBlue.withOpacity(0.3);
            }
            
            final optionPadding = EdgeInsets.symmetric(
              vertical: (screenWidth * 0.03).clamp(12.0, 20.0),
              horizontal: (screenWidth * 0.025).clamp(10.0, 16.0),
            );
            final optionBorderRadius = (screenWidth * 0.04).clamp(16.0, 24.0);
            final optionBorderWidth = (screenWidth * 0.004).clamp(1.5, 2.5);
            
            return Opacity(
              opacity: isDisabled ? 0.4 : 1.0,
              child: SizedBox(
                width: optionWidth,
                child: GestureDetector(
                  onTap: () => _selectAnswer(index),
                  child: Container(
                    padding: optionPadding,
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(optionBorderRadius),
                      border: Border.all(
                        color: borderColor,
                        width: optionBorderWidth,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: borderColor.withOpacity(0.4),
                          blurRadius: 10,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Text(
                      option,
                      style: TextStyle(
                        fontSize: (screenWidth * 0.028).clamp(12.0, 18.0),
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        decoration: isDisabled ? TextDecoration.lineThrough : null,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
  
  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
  
  String _formatNumber(int number) {
    return number.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
  }
  
  // Show feedback dialog for correct or incorrect answers
  Future<void> _showFeedbackDialog({required bool isCorrect}) async {
    if (_currentQuestion == null) return;
    
    String explanation = '';
    String correctAnswer = '';
    
    if (isCorrect) {
      explanation = 'Excellent! You correctly identified the algebraic identity pattern. '
          'The solution successfully powers the spaceship and reveals coordinates to the next checkpoint.';
      correctAnswer = _currentQuestion!.options[_currentQuestion!.correctAnswer];
    } else {
      explanation = 'Not quite right. For algebraic identities, you need to recognize the pattern: '
          'Difference of Squares (a² - b² = (a-b)(a+b)), '
          'Perfect Square Trinomials (a² ± 2ab + b² = (a±b)²), '
          'or Sum/Difference of Cubes. The spaceship takes damage. Try again!';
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
                  isCorrect ? '✓ Correct Solution!' : '✗ Spaceship Damaged!',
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
                    onPressed: () {
                      Navigator.of(context).pop();
                      if (isCorrect && mounted) {
                        // Show completion dialog after feedback is closed
                        Future.delayed(const Duration(seconds: 1), () {
                          if (mounted) {
                            _showLevelCompleteDialog();
                          }
                        });
                      }
                    },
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

