import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import '../main.dart';
import '../data/game_questions.dart';
import 'screen_orientation_helper.dart';

// Reward types
enum RewardType { stars, energy, hints }

class AlphaLevelScreen extends StatefulWidget {
  final int level;
  final int lives;
  final int hints;
  final Function(int lives, int hints)? onStateChanged;
  final Function(int stars)? onStarsChanged;
  
  const AlphaLevelScreen({
    super.key,
    required this.level,
    this.lives = 3,
    this.hints = 3,
    this.onStateChanged,
    this.onStarsChanged,
  });

  @override
  State<AlphaLevelScreen> createState() => _AlphaLevelScreenState();
}

class _AlphaLevelScreenState extends State<AlphaLevelScreen> with WidgetsBindingObserver {
  late int _energy; // Energy (from widget.lives) - deducted only when game over
  late int _gameLives; // Game lives - always 3 per game, deducted on wrong matches
  late int _hints;
  bool _showInstructions = true; // Track if instructions dialog should be shown
  Timer? _instructionsTimer; // Timer to auto-hide instructions
  bool _rewardClaimed = false; // Track if reward has been claimed
  
  // Current reward data
  RewardType? _rewardType;
  int _rewardAmount = 0;
  
  // Word puzzle for alpha stage
  static const String _wordPuzzle = 'MONOMIAL'; // 8 letters
  
  // State to trigger word puzzle refresh
  String _collectedLettersCache = '';
  
  // Memory game state for level 1
  List<bool> _cardFlipped = [];
  List<int> _cardValues = [];
  List<bool> _cardMatched = [];
  List<List<Map<String, String>>> _factoringPairs = [];
  
  // Ensure card arrays are initialized with correct size
  void _ensureCardArraysInitialized() {
    final totalCards = _totalCards;
    if (_cardFlipped.length != totalCards) {
      _cardFlipped = List.generate(totalCards, (_) => false);
    }
    if (_cardMatched.length != totalCards) {
      _cardMatched = List.generate(totalCards, (_) => false);
    }
    if (_cardValues.length != totalCards) {
      // Initialize with placeholder values if not yet set
      _cardValues = List.generate(totalCards, (index) => index);
    }
  }
  int _firstCardIndex = -1;
  int _secondCardIndex = -1;
  int _matchesFound = 0;
  int get _totalPairs {
    // Progressive difficulty: 3 pairs for level 1, increasing by 1 every 2 levels
    // Levels 1-2: 3 pairs, Levels 3-4: 4 pairs, Levels 5-6: 5 pairs, Levels 7-8: 6 pairs, Levels 9-10: 7 pairs
    if (widget.level <= 2) return 3;
    if (widget.level <= 4) return 4;
    if (widget.level <= 6) return 5;
    if (widget.level <= 8) return 6;
    return 7; // Levels 9-10
  }
  int get _totalCards {
    // Higher levels have extra cards to increase difficulty
    // Levels 7-8: 6 pairs + 2 extra = 14 cards
    // Levels 9-10: 7 pairs + 2 extra = 16 cards
    if (widget.level >= 9) return 16; // 7 pairs + 2 extra
    if (widget.level >= 7) return 14; // 6 pairs + 2 extra
    return _totalPairs * 2; // Total cards = pairs * 2
  }
  bool _isProcessing = false;
  bool _isPreviewMode = false; // Only show preview when START is pressed
  bool _gameStarted = false; // Track if game has started
  bool _isPaused = false; // Track if game is paused
  // Game stats
  int get _initialTimerSeconds {
    // Progressive timer difficulty: decreasing time as levels increase
    // Level 1: 90s, Level 2: 85s, Level 3: 80s, Level 4: 75s, Level 5: 70s
    // Level 6: 65s, Level 7: 60s, Level 8: 55s, Level 9: 50s, Level 10: 45s
    if (widget.level == 1) return 90;
    if (widget.level == 2) return 85;
    if (widget.level == 3) return 80;
    if (widget.level == 4) return 75;
    if (widget.level == 5) return 70;
    if (widget.level == 6) return 65;
    if (widget.level == 7) return 60;
    if (widget.level == 8) return 55;
    if (widget.level == 9) return 50;
    return 45; // Level 10
  }
  static const int _previewSeconds = 5; // 5 seconds for preview
  late int _timerSeconds;
  int _previewTimerSeconds = _previewSeconds;
  int _score = 0;
  Timer? _gameTimer;
  Timer? _previewTimer;
  
  // Audio players for sound effects (use lowLatency mode for quick sound effects)
  final AudioPlayer _correctSoundPlayer = AudioPlayer();
  final AudioPlayer _wrongSoundPlayer = AudioPlayer();
  final AudioPlayer _cardFlipSoundPlayer = AudioPlayer();
  // Background music player (uses mediaPlayer mode to play continuously)
  final AudioPlayer _backgroundMusicPlayer = AudioPlayer();
  Duration _musicPosition = Duration.zero; // Store music position for resume

  @override
  void initState() {
    super.initState();
    // Add lifecycle observer to handle app background/foreground
    WidgetsBinding.instance.addObserver(this);
    _energy = widget.lives; // Energy from parent
    _gameLives = 3; // Game lives always start at 3 per game
    _hints = widget.hints;
    _factoringPairs = GameQuestions.getGammaPairs();
    _timerSeconds = _initialTimerSeconds; // Initialize timer based on level
    
    // Initialize memory game for all levels (but don't start preview yet)
    if (widget.level >= 1 && widget.level <= 10) {
      _initializeMemoryGame();
      // Don't start preview mode automatically - wait for START button
    }
    
    // Show instructions dialog after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showInstructionsDialog();
    });
    
    // Refresh word puzzle when screen loads
    _refreshCollectedLetters();
    
    // Configure sound effects first, then start background music
    _configureSoundEffects();
    _startBackgroundMusic();
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh word puzzle when screen becomes visible again
    _refreshCollectedLetters();
  }
  
  // Show instructions dialog
  void _showInstructionsDialog() {
    if (!_showInstructions || !mounted) return;
    
    // Show dialog first
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (context) => _buildInstructionsDialog(),
    );
    
    // Auto-hide after 5 seconds
    _instructionsTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && _showInstructions) {
        setState(() {
          _showInstructions = false;
        });
        Navigator.of(context).pop(); // Close the dialog
      }
    });
  }
  
  // Build instructions dialog
  Widget _buildInstructionsDialog() {
    // Wizard's Door theme
    final Color color = const Color(0xFF5A189A);
    
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 400),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              CaciColors.lightBlue.withOpacity(0.1),
              color.withOpacity(0.05),
            ],
            stops: const [0.0, 0.5, 1.0],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: color.withOpacity(0.3),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.2),
              blurRadius: 20,
              offset: const Offset(0, 8),
              spreadRadius: 2,
            ),
          ],
        ),
        child: Stack(
          children: [
            // Close button (X)
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: Icon(
                  Icons.close,
                  color: CaciColors.navyBlue.withOpacity(0.6),
                  size: 24,
                ),
                onPressed: () {
                  _instructionsTimer?.cancel();
                  setState(() {
                    _showInstructions = false;
                  });
                  Navigator.of(context).pop();
                },
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ),
            // Content
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title
                Padding(
                  padding: const EdgeInsets.only(right: 40, bottom: 16),
                  child: Text(
                    'Instructions',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ),
                // Instructions text
                _buildInstructionItem('Tap two cards to flip them.'),
                const SizedBox(height: 12),
                _buildInstructionItem('Look carefully at each card and try to remember its position.'),
                const SizedBox(height: 12),
                _buildInstructionItem('If the two cards match, they stay open.'),
                const SizedBox(height: 12),
                _buildInstructionItem('If they don\'t match, they will flip back.'),
                const SizedBox(height: 12),
                _buildInstructionItem('Continue until all pairs are matched.'),
                const SizedBox(height: 12),
                _buildInstructionItem('Finish the game with the fewest mistakes or in the shortest time.'),
              ],
            ),
          ],
        ),
      ),
    );
  }
  
  // Build instruction item with bullet point
  Widget _buildInstructionItem(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 8, right: 12),
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: CaciColors.teal,
            shape: BoxShape.circle,
          ),
        ),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              color: CaciColors.navyBlue.withOpacity(0.8),
              height: 1.5,
            ),
          ),
        ),
      ],
    );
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
      await _cardFlipSoundPlayer.setAudioContext(soundEffectsContext);
      
      // Set sound effects to lowLatency mode (doesn't interfere with background music)
      await _correctSoundPlayer.setPlayerMode(PlayerMode.lowLatency);
      await _wrongSoundPlayer.setPlayerMode(PlayerMode.lowLatency);
      await _cardFlipSoundPlayer.setPlayerMode(PlayerMode.lowLatency);
    } catch (e) {
      debugPrint('Error configuring sound effects: $e');
    }
  }
  
  // Start background music
  Future<void> _startBackgroundMusic() async {
    try {
      // Check if background music is enabled
      final prefs = await SharedPreferences.getInstance();
      final backgroundMusicEnabled = prefs.getBool('backgroundMusicEnabled') ?? true;
      if (!backgroundMusicEnabled) {
        // Stop music if it's playing
        await _backgroundMusicPlayer.stop();
        return;
      }
      
      // Configure audio context for background music
      // Use gain for permanent audio focus so music continues playing
      await _backgroundMusicPlayer.setAudioContext(
        AudioContext(
          android: AudioContextAndroid(
            audioFocus: AndroidAudioFocus.gain, // Permanent focus
            stayAwake: false,
            contentType: AndroidContentType.music,
          ),
        ),
      );
      
      // Use mediaPlayer mode for background music (allows it to play continuously)
      await _backgroundMusicPlayer.setPlayerMode(PlayerMode.mediaPlayer);
      // Set to loop mode so music continues playing
      await _backgroundMusicPlayer.setReleaseMode(ReleaseMode.loop);
      // Set volume (0.0 to 1.0) - adjust if needed
      await _backgroundMusicPlayer.setVolume(0.7);
      // Play the background music
      await _backgroundMusicPlayer.play(AssetSource('sounds/alpha_bgm.mp3'));
    } catch (e) {
      debugPrint('Error playing background music: $e');
    }
  }
  
  // Save current music position before stopping
  Future<void> _saveMusicPosition() async {
    try {
      _musicPosition = await _backgroundMusicPlayer.getCurrentPosition() ?? Duration.zero;
    } catch (e) {
      debugPrint('Error getting music position: $e');
    }
  }

  @override
  void didUpdateWidget(AlphaLevelScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Update energy and hints when widget is updated (e.g., when energy is used from My Bag)
    if (widget.lives != oldWidget.lives) {
      setState(() {
        _energy = widget.lives;
      });
    }
    if (widget.hints != oldWidget.hints) {
      setState(() {
        _hints = widget.hints;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Stop background music when app goes to background
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive || state == AppLifecycleState.detached) {
      // Save current position before stopping
      _saveMusicPosition();
      _backgroundMusicPlayer.stop();
    } else if (state == AppLifecycleState.resumed) {
      // Resume music when app comes back to foreground from saved position
      // Music should continue as long as level screen is open
      _startBackgroundMusic();
    }
  }

  @override
  void dispose() {
    // Remove lifecycle observer
    WidgetsBinding.instance.removeObserver(this);
    // Cancel timers
    _instructionsTimer?.cancel();
    _gameTimer?.cancel();
    _previewTimer?.cancel();
    // Stop and dispose audio players
    // Reset music position when leaving level
    _musicPosition = Duration.zero;
    _backgroundMusicPlayer.stop();
    _backgroundMusicPlayer.dispose();
    _correctSoundPlayer.dispose();
    _wrongSoundPlayer.dispose();
    _cardFlipSoundPlayer.dispose();
    // Restore to portrait orientation immediately when leaving
    _restorePortraitOrientation();
    super.dispose();
  }

  void _useHint() {
    // Only allow using hint during game (not in preview mode, not paused, game must be started)
    if (_hints <= 0 || _isPreviewMode || _isPaused || !_gameStarted) {
      return;
    }
    
    // Find an unmatched pair to reveal
    int? firstCardIndex;
    int? secondCardIndex;
    
    // Find first unmatched card
    for (int i = 0; i < _totalCards; i++) {
      if (!_cardMatched[i] && !_cardFlipped[i]) {
        firstCardIndex = i;
        break;
      }
    }
    
    if (firstCardIndex == null) return;
    
    // Find its matching pair
    final firstValue = _cardValues[firstCardIndex];
    for (int i = 0; i < _totalCards; i++) {
      if (i != firstCardIndex && 
          !_cardMatched[i] && 
          !_cardFlipped[i] && 
          _isValidPair(firstValue, _cardValues[i])) {
        secondCardIndex = i;
        break;
      }
    }
    
    if (secondCardIndex == null) return;
    
    // Reveal the pair briefly - play flip sounds when opening
    _playCardFlipSound();
    Future.delayed(const Duration(milliseconds: 100), () {
      _playCardFlipSound();
    });
    
    setState(() {
      _hints--;
      _cardFlipped[firstCardIndex!] = true;
      _cardFlipped[secondCardIndex!] = true;
    });
    
    widget.onStateChanged?.call(_energy, _hints);
    
    // Hide them after 2 seconds - play flip sounds when closing
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && !_cardMatched[firstCardIndex!] && !_cardMatched[secondCardIndex!]) {
        // Play flip sounds before closing
        _playCardFlipSound();
        Future.delayed(const Duration(milliseconds: 100), () {
          _playCardFlipSound();
        });
        
        // Wait for flip sounds to finish (~400ms) before closing cards
        Future.delayed(const Duration(milliseconds: 400), () {
          if (mounted && !_cardMatched[firstCardIndex!] && !_cardMatched[secondCardIndex!]) {
            setState(() {
              _cardFlipped[firstCardIndex!] = false;
              _cardFlipped[secondCardIndex!] = false;
            });
          }
        });
      }
    });
  }
  
  // Initialize memory game
  void _initializeMemoryGame() {
    final pairs = _totalPairs;
    
    // Generate card values based on level
    // For each pair, we have an angle (0 to pairs-1) and a chord (pairs to 2*pairs-1)
    // Higher levels (7+) have extra cards that don't match
    _cardValues = [];
    
    // Add matching pairs: angles and their corresponding chords
    for (int i = 0; i < pairs; i++) {
      _cardValues.add(i); // Angle card
      _cardValues.add(i + pairs); // Matching chord card
    }
    
    // For levels 7+, add 2 extra cards that don't match
    if (widget.level >= 7) {
      _cardValues.add(2 * pairs); // Extra card 1 (no match)
      _cardValues.add(2 * pairs + 1); // Extra card 2 (no match)
    }
    
    _cardValues.shuffle(); // Shuffle cards
    
    // Reset all game state
    _cardFlipped = List.generate(_totalCards, (_) => false);
    _cardMatched = List.generate(_totalCards, (_) => false);
    _matchesFound = 0;
    _firstCardIndex = -1;
    _secondCardIndex = -1;
    _isProcessing = false;
    _isPreviewMode = false; // Don't show preview until START is pressed
    _gameStarted = false; // Reset game started state
    _isPaused = false; // Reset pause state
    _gameLives = 3; // Reset game lives to 3 per game
    _timerSeconds = _initialTimerSeconds; // Reset timer
    _previewTimerSeconds = _previewSeconds; // Reset preview timer
    _score = 0; // Reset score
    
    // Debug: verify card values are valid
    debugPrint('Memory game initialized with ${_cardValues.length} cards, values: $_cardValues');
  }

  String _cardLabel(int value) {
    final pairs = _totalPairs;
    final levelIndex = (widget.level - 1).clamp(0, _factoringPairs.length - 1);
    final pairsForLevel = _factoringPairs.isNotEmpty
        ? _factoringPairs[levelIndex % _factoringPairs.length]
        : const <Map<String, String>>[];

    String fallbackExpanded(int i) => 'Expr ${i + 1}';
    String fallbackFactored(int i) => 'Factored ${i + 1}';

    if (value < pairs && value < pairsForLevel.length) {
      return pairsForLevel[value]['expanded'] ?? fallbackExpanded(value);
    }

    final factoredIndex = value - pairs;
    if (value >= pairs && factoredIndex < pairsForLevel.length) {
      return pairsForLevel[factoredIndex]['factored'] ?? fallbackFactored(factoredIndex);
    }

    return '?';
  }
  
  // Start preview mode - show all cards, then flip them
  void _startPreviewMode() {
    // Reset preview timer
    _previewTimerSeconds = _previewSeconds;
    
    setState(() {
      // Show all cards initially
      _isPreviewMode = true;
      _cardFlipped = List.generate(_totalCards, (_) => true);
    });
    
    // Start 5-second preview timer
    _previewTimer?.cancel();
    _previewTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _previewTimerSeconds--;
          
          // After 5 seconds, flip cards and start main timer
          if (_previewTimerSeconds <= 0) {
            timer.cancel();
            _previewTimer = null;
            _isPreviewMode = false;
            _cardFlipped = List.generate(6, (_) => false);
            // Now start the main game timer (1:30)
            _startTimer();
          }
        });
      } else {
        timer.cancel();
      }
    });
  }
  
  // Start game timer (countdown from 1:30)
  void _startTimer() {
    _gameTimer?.cancel();
    _timerSeconds = _initialTimerSeconds;
    _gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _timerSeconds--;
          // Update score based on matches and time
          _updateScore();
          
          // Game over when timer reaches 0
          if (_timerSeconds <= 0) {
            timer.cancel();
            _gameTimer = null;
            _showGameOverDialog(isTimeUp: true);
          }
        });
      } else {
        timer.cancel();
      }
    });
  }
  
  // Update score based on matches and time (as percentage, max 100%)
  void _updateScore() {
    // Calculate percentage based on matches and time
    // Base percentage from matches: (matchesFound / totalPairs) * 100
    // Penalty for time used: reduce by (timeUsed / initialTime) * 20 (max 20% penalty)
    final timeUsed = _initialTimerSeconds - _timerSeconds;
    final matchPercentage = (_matchesFound / _totalPairs) * 100;
    final timePenalty = (timeUsed / _initialTimerSeconds) * 20; // Max 20% penalty
    _score = (matchPercentage - timePenalty).round();
    // Cap at 0-100%
    if (_score < 0) _score = 0;
    if (_score > 100) _score = 100;
  }
  
  // Show game over dialog
  void _showGameOverDialog({bool isTimeUp = false}) async {
    _gameTimer?.cancel();
    _previewTimer?.cancel();
    _gameTimer = null;
    _previewTimer = null;
    
    // Track wrong answer attempt (level failed)
    final prefs = await SharedPreferences.getInstance();
    final currentWrong = prefs.getInt('alpha_level_${widget.level}_wrong') ?? 0;
    await prefs.setInt('alpha_level_${widget.level}_wrong', currentWrong + 1);
    
    // Deduct energy only if they failed (game over)
    if (_energy > 0) {
      _energy--;
      widget.onStateChanged?.call(_energy, _hints);
    }
    
    // Wizard's Door theme
    final Color color = const Color(0xFF5A189A);
    
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.7),
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        child: Container(
          width: 200,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                color.withOpacity(0.95),
                color.withOpacity(0.85),
                CaciColors.navyBlue.withOpacity(0.9),
              ],
              stops: const [0.0, 0.5, 1.0],
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: color,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.2),
                blurRadius: 15,
                offset: const Offset(0, 5),
                spreadRadius: 1,
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isTimeUp 
                        ? [
                            Colors.orange.shade300,
                            Colors.orange.shade600,
                          ]
                        : [
                            Colors.red.shade300,
                            Colors.red.shade600,
                          ],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: (isTimeUp ? Colors.orange : Colors.red).withOpacity(0.4),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(
                  isTimeUp ? Icons.access_time : Icons.favorite,
                  size: 20,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              // Title
              Text(
                isTimeUp ? 'Time\'s Up!' : 'Game Over!',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              // Content - simplified
              Text(
                'Matches: $_matchesFound/$_totalPairs\nScore: $_score%',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withOpacity(0.9),
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 12),
              // Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        side: BorderSide(
                          color: Colors.white.withOpacity(0.5),
                          width: 1,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Close',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        setState(() {
                          _gameStarted = false;
                        });
                        _initializeMemoryGame();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: color,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        elevation: 4,
                        shadowColor: color.withOpacity(0.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Play Again',
                        style: TextStyle(
                          fontSize: 12,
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
    );
  }
  
  // Handle card flip
  void _flipCard(int index) {
    // Don't allow flipping during preview mode
    if (_isPreviewMode) {
      return;
    }
    
    // Don't allow flipping if game is paused
    if (_isPaused) {
      return;
    }
    
    // Don't allow flipping if lives are out (game over)
    if (_gameLives <= 0) {
      return;
    }
    
    // Don't allow flipping if timer is up (game over)
    if (_timerSeconds <= 0 || _gameTimer == null) {
      return;
    }
    
    if (_isProcessing || _cardFlipped[index] || _cardMatched[index]) {
      return;
    }
    
    // Play card flip sound when opening card
    _playCardFlipSound();
    
    setState(() {
      _cardFlipped[index] = true;
      
      if (_firstCardIndex == -1) {
        _firstCardIndex = index;
      } else if (_secondCardIndex == -1) {
        _secondCardIndex = index;
        _isProcessing = true;
        
        // Check if cards match
        Future.delayed(const Duration(milliseconds: 1000), () {
          if (_isValidPair(_cardValues[_firstCardIndex], _cardValues[_secondCardIndex])) {
            // Match found! Play correct sound
            _playCorrectSound();
            
            setState(() {
              _cardMatched[_firstCardIndex] = true;
              _cardMatched[_secondCardIndex] = true;
              _matchesFound++;
              _firstCardIndex = -1;
              _secondCardIndex = -1;
              _isProcessing = false;
              // Update score when match is found
              _updateScore();
            });
            
            // Check if game is complete
            if (_matchesFound == _totalPairs) {
              _gameTimer?.cancel();
              _updateScore();
              _showGameCompleteDialog();
            }
          } else {
            // No match, play wrong sound first
            _playWrongSound();
            
            // Wait for wrong sound to finish (~800ms), then play flip sounds
            Future.delayed(const Duration(milliseconds: 800), () {
              // Play flip sound for first card
              _playCardFlipSound();
              // Play flip sound for second card with slight delay
              Future.delayed(const Duration(milliseconds: 100), () {
                _playCardFlipSound();
              });
              
              // Wait for flip sounds to finish (~400ms: 100ms delay + ~300ms sound duration)
              Future.delayed(const Duration(milliseconds: 400), () {
                if (mounted) {
                  setState(() {
                    _cardFlipped[_firstCardIndex] = false;
                    _cardFlipped[_secondCardIndex] = false;
                    _firstCardIndex = -1;
                    _secondCardIndex = -1;
                    _isProcessing = false;
                    // Deduct one game life when cards don't match
                    if (_gameLives > 0) {
                      _gameLives--;
                      
                      // Game over if lives reach 0
                      if (_gameLives <= 0) {
                        _gameTimer?.cancel();
                        _previewTimer?.cancel();
                        _gameTimer = null;
                        _previewTimer = null;
                        _showGameOverDialog();
                      }
                    }
                  });
                }
              });
            });
          }
        });
      }
    });
  }
  
  // Play correct sound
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
    } catch (e) {
      debugPrint('Error playing correct sound: $e');
    }
  }
  
  // Play wrong sound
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
    } catch (e) {
      debugPrint('Error playing wrong sound: $e');
    }
  }
  
  // Play card flip sound
  Future<void> _playCardFlipSound() async {
    try {
      // Check if sound effects are enabled
      final prefs = await SharedPreferences.getInstance();
      final soundEffectsEnabled = prefs.getBool('soundEffectsEnabled') ?? true;
      if (!soundEffectsEnabled) return;
      
      // Stop any currently playing sound to ensure it plays
      await _cardFlipSoundPlayer.stop();
      // Play the card flip sound
      await _cardFlipSoundPlayer.play(AssetSource('sounds/cardflip_sound.mp3'));
    } catch (e) {
      debugPrint('Error playing card flip sound: $e');
    }
  }
  
  // Save level completion and unlock next level
  Future<void> _saveLevelCompletion() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Track correct answer attempt (level completed successfully)
      final currentCorrect = prefs.getInt('alpha_level_${widget.level}_correct') ?? 0;
      await prefs.setInt('alpha_level_${widget.level}_correct', currentCorrect + 1);
      
      // Mark current level as completed
      await prefs.setBool('alpha_level_${widget.level}_completed', true);
      
      // Unlock next level
      final nextLevel = widget.level + 1;
      await prefs.setBool('alpha_level_${nextLevel}_unlocked', true);
      
      // Assign random letter to puzzle when level is completed (all 10 levels)
      if (widget.level <= 10) {
        await _assignLetterToPuzzle(widget.level);
      }
      
      debugPrint('✅ Level ${widget.level} completed, Level $nextLevel unlocked');
    } catch (e) {
      debugPrint('❌ Error saving level completion: $e');
    }
  }
  
  // Calculate reward based on level and score - returns random reward type
  void _calculateReward() {
    // Base reward per level: Level 1 = 10, Level 2 = 20, Level 3 = 30
    int baseReward = widget.level * 10;
    
    // Bonus based on score (higher score = more bonus)
    // Score is 0-100%, so bonus can be up to 10
    int scoreBonus = (_score ~/ 10); // 0-10 bonus
    
    _rewardAmount = baseReward + scoreBonus;
    
    // Randomly select reward type (stars or energy)
    final random = DateTime.now().millisecondsSinceEpoch % 2;
    switch (random) {
      case 0:
        _rewardType = RewardType.stars;
        break;
      case 1:
        _rewardType = RewardType.energy;
        // Energy rewards are typically smaller (divide by 2)
        _rewardAmount = (_rewardAmount / 2).round().clamp(1, 20);
        break;
    }
  }
  
  // Get reward display text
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
  
  // Get reward icon
  IconData _getRewardIcon() {
    if (_rewardType == null) return Icons.star;
    
    switch (_rewardType!) {
      case RewardType.stars:
        return Icons.star;
      case RewardType.energy:
        return Icons.bolt;
      case RewardType.hints:
        return Icons.bolt;
    }
  }
  
  // Get reward color
  Color _getRewardColor() {
    if (_rewardType == null) return Colors.amber;
    
    switch (_rewardType!) {
      case RewardType.stars:
        return Colors.amber;
      case RewardType.energy:
        return Colors.orange;
      case RewardType.hints:
        return Colors.orange;
    }
  }
  
  // Get reward color for gradient (lighter shades)
  List<Color> _getRewardGradientColors() {
    if (_rewardType == null) return [Colors.amber.shade50, Colors.amber.shade100];
    
    switch (_rewardType!) {
      case RewardType.stars:
        return [Colors.amber.shade50, Colors.amber.shade100];
      case RewardType.energy:
        return [Colors.orange.shade50, Colors.orange.shade100];
      case RewardType.hints:
        return [Colors.orange.shade50, Colors.orange.shade100];
    }
  }
  
  // Get reward border color
  Color _getRewardBorderColor() {
    if (_rewardType == null) return Colors.amber.shade300;
    
    switch (_rewardType!) {
      case RewardType.stars:
        return Colors.amber.shade300;
      case RewardType.energy:
        return Colors.orange.shade300;
      case RewardType.hints:
        return Colors.orange.shade300;
    }
  }
  
  // Get reward text color
  Color _getRewardTextColor() {
    if (_rewardType == null) return Colors.amber.shade900;
    
    switch (_rewardType!) {
      case RewardType.stars:
        return Colors.amber.shade900;
      case RewardType.energy:
        return Colors.orange.shade900;
      case RewardType.hints:
        return Colors.orange.shade900;
    }
  }
  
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
    
    // If no position found, try to find any empty position (for cases where we have duplicate letters)
    if (positionToFill == -1) {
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

  // Claim reward and save to SharedPreferences
  Future<void> _claimReward() async {
    // Safety check: If reward wasn't calculated, calculate it now
    if (_rewardType == null || _rewardAmount <= 0) {
      debugPrint('⚠️ Alpha Level ${widget.level}: Reward not calculated, calculating now...');
      _calculateReward();
    }
    
    if (_rewardType == null || _rewardAmount <= 0) {
      debugPrint('❌ Alpha Level ${widget.level}: Still no reward type/amount after calculation. Type: $_rewardType, Amount: $_rewardAmount');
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
          debugPrint('✅ Alpha Level ${widget.level}: Reward claimed: +$_rewardAmount stars. Old: $currentStars, New: $newTotal, Verified: $verifiedStars');
          // Notify parent about stars change - use verified value
          if (widget.onStarsChanged != null) {
            widget.onStarsChanged!(verifiedStars);
            debugPrint('✅ Alpha Level ${widget.level}: onStarsChanged callback called with $verifiedStars');
          } else {
            debugPrint('⚠️ Alpha Level ${widget.level}: onStarsChanged callback is null!');
          }
          break;
        case RewardType.energy:
          // Get current energy from SharedPreferences to ensure we add to the total
          final currentEnergy = prefs.getInt('totalLives') ?? _energy;
          final newEnergy = (currentEnergy + _rewardAmount).clamp(0, 999);
          _energy = newEnergy;
          await prefs.setInt('totalLives', newEnergy);
          widget.onStateChanged?.call(newEnergy, _hints);
          debugPrint('✅ Alpha Level ${widget.level}: Reward claimed: +$_rewardAmount energy. Old: $currentEnergy, New: $newEnergy');
          break;
        case RewardType.hints:
          // Get current energy from SharedPreferences to ensure we add to the total
          final currentEnergy = prefs.getInt('totalLives') ?? _energy;
          final newEnergy = (currentEnergy + _rewardAmount).clamp(0, 999);
          _energy = newEnergy;
          await prefs.setInt('totalLives', newEnergy);
          widget.onStateChanged?.call(newEnergy, _hints);
          debugPrint('✅ Alpha Level ${widget.level}: Reward claimed: +$_rewardAmount energy (hints). Old: $currentEnergy, New: $newEnergy');
          break;
      }
      setState(() {
        _rewardClaimed = true;
      });
    } catch (e, stackTrace) {
      debugPrint('❌ Alpha Level ${widget.level}: Error claiming reward: $e');
      debugPrint('Stack trace: $stackTrace');
    }
  }
  
  // Show game complete dialog
  void _showGameCompleteDialog() {
    // Wizard's Door theme
    final Color color = const Color(0xFF5A189A);
    
    // Don't deduct energy if level is completed - energy stays the same
    
    // Calculate reward (random type)
    _calculateReward();
    
    // Automatically claim the reward
    _claimReward();
    
    // Reset reward claimed flag
    _rewardClaimed = false;
    
    // Save level completion and unlock next level
    _saveLevelCompletion();
    
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.7),
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.5,
              maxHeight: MediaQuery.of(context).size.height * 0.6,
            ),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  color.withOpacity(0.95),
                  color.withOpacity(0.85),
                  CaciColors.navyBlue.withOpacity(0.9),
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: color,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.2),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                  spreadRadius: 1,
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                  // Title
                  Text(
                    'Congratulations!',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  // Message
                  Text(
                    'You completed the game!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withOpacity(0.9),
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Content - simplified
                  Text(
                    'Matches: $_matchesFound/$_totalPairs\nScore: $_score%',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withOpacity(0.9),
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Reward section
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: _rewardClaimed
                        ? [
                            Colors.green.shade50,
                            Colors.green.shade100,
                          ]
                        : _getRewardGradientColors(),
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _rewardClaimed
                        ? Colors.green.shade300
                        : _getRewardBorderColor(),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _rewardClaimed ? Icons.check_circle : _getRewardIcon(),
                          color: _rewardClaimed
                              ? Colors.green.shade700
                              : _getRewardColor(),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _rewardClaimed
                              ? 'Reward Claimed!'
                              : 'Reward: ${_getRewardText()}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: _rewardClaimed
                                ? Colors.green.shade900
                                : _getRewardTextColor(),
                          ),
                        ),
                      ],
                    ),
                    if (!_rewardClaimed) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            // Claim the reward
                            _claimReward().then((_) {
                              setDialogState(() {
                                _rewardClaimed = true;
                              });
                            });
                          },
                          icon: const Icon(Icons.card_giftcard, size: 16),
                          label: const Text(
                            'Claim Reward',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _getRewardColor(),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            elevation: 3,
                            shadowColor: _getRewardColor().withOpacity(0.5),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                  ),
                ),
                const SizedBox(height: 12),
                // Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _rewardClaimed ? () {
                        Navigator.of(context).pop();
                      } : null,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        side: BorderSide(
                          color: _rewardClaimed 
                              ? Colors.white.withOpacity(0.5)
                              : Colors.white.withOpacity(0.3),
                          width: 1,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'Close',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _rewardClaimed 
                              ? Colors.white
                              : Colors.white.withOpacity(0.5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _rewardClaimed ? () {
                        Navigator.of(context).pop();
                        // Navigate to next level or go back to level selection
                        Navigator.of(context).pop();
                        // The parent (AlphaPage) will handle level progression
                      } : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _rewardClaimed 
                            ? color
                            : Colors.grey.shade400,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        elevation: _rewardClaimed ? 4 : 0,
                        shadowColor: _rewardClaimed 
                            ? color.withOpacity(0.5)
                            : null,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Next Level',
                        style: TextStyle(
                          fontSize: 12,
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
  }

  // Build memory game UI
  Widget _buildMemoryGame(Color color) {
    // Ensure card arrays are initialized before building
    _ensureCardArraysInitialized();
    
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final spacing = (screenWidth * 0.012).clamp(6.0, 12.0); // Reduced spacing for bigger cards
        
        // Dynamically calculate rows and columns based on total cards
        final totalCards = _totalCards;
        // Calculate optimal grid layout: aim for roughly square-ish grid
        // For landscape orientation, prefer more columns than rows
        int columns;
        int rows;
        
        if (totalCards <= 6) {
          columns = 3;
          rows = 2;
        } else if (totalCards <= 8) {
          columns = 4;
          rows = 2;
        } else if (totalCards <= 12) {
          columns = 4;
          rows = 3;
        } else if (totalCards <= 14) {
          columns = 4;
          rows = 4; // 4 rows with 3-4 cards in last row
        } else {
          // 16 cards (levels 9-10)
          columns = 4;
          rows = 4;
        }
        
        final availableWidth = constraints.maxWidth;
        final availableHeight = constraints.maxHeight;
        
        // Use more of the available space (95% to ensure no overflow)
        final usableWidth = availableWidth * 0.95;
        final usableHeight = availableHeight * 0.95;
        
        // Calculate card size based on available space
        // For 2 rows: need (cardHeight * 2) + spacing
        // For columns: need (cardWidth * columns) + (spacing * (columns - 1))
        
        // Calculate from width first
        final spacingTotal = spacing * (columns - 1);
        final cardWidthFromWidth = (usableWidth - spacingTotal) / columns;
        final cardHeightFromWidth = cardWidthFromWidth / 0.75;
        final gridHeightFromWidth = (cardHeightFromWidth * rows) + spacing;
        
        // Calculate from height
        final maxGridHeight = usableHeight;
        final maxCardHeightFromHeight = (maxGridHeight - spacing) / rows;
        final maxCardWidthFromHeight = maxCardHeightFromHeight * 0.75;
        
        // Use the constraint that gives smaller cards to ensure everything fits
        double cardWidth;
        double cardHeight;
        
        // Ensure we have positive values
        if (availableWidth <= spacingTotal || availableHeight <= spacing) {
          // Not enough space, use minimum sizes
          cardWidth = 50.0;
          cardHeight = 66.67;
        } else if (gridHeightFromWidth <= maxGridHeight && cardWidthFromWidth > 0) {
          // Width constraint allows it to fit in height
          cardWidth = cardWidthFromWidth;
          cardHeight = cardHeightFromWidth;
        } else if (maxCardHeightFromHeight > 0) {
          // Height is the limiting factor
          cardHeight = maxCardHeightFromHeight;
          cardWidth = maxCardWidthFromHeight;
          
          // Double check width constraint
          final totalWidth = (cardWidth * columns) + spacingTotal;
          if (totalWidth > usableWidth && usableWidth > spacingTotal) {
            final scale = (usableWidth - spacingTotal) / (cardWidth * columns);
            cardWidth = (cardWidth * scale).clamp(50.0, double.infinity);
            cardHeight = cardWidth / 0.75;
          }
        } else {
          // Fallback to minimum sizes
          cardWidth = 50.0;
          cardHeight = 66.67;
        }
        
        // Final safety check - ensure minimum sizes
        cardWidth = cardWidth.clamp(50.0, double.infinity);
        cardHeight = cardHeight.clamp(66.67, double.infinity);
        
        final gridHeight = (cardHeight * rows) + (spacing * (rows - 1));
        final gridTopPadding = ((availableHeight - gridHeight) / 2).clamp(0.0, double.infinity);
        
        return Stack(
          children: [
            // Cards grid - same position as before
            Column(
              mainAxisSize: MainAxisSize.max,
              children: [
                // Spacer to center the grid (same as before - cards stay in same position)
                SizedBox(height: gridTopPadding.clamp(0.0, double.infinity)),
                // Memory game grid using Column/Row for better control
                SizedBox(
                  height: gridHeight,
                  width: availableWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(rows, (rowIndex) {
                      // Calculate how many cards in this row
                      final cardsInPreviousRows = rowIndex * columns;
                      final cardsRemaining = totalCards - cardsInPreviousRows;
                      final cardsInThisRow = cardsRemaining > columns ? columns : cardsRemaining;
                      
                      return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                          if (rowIndex > 0) SizedBox(height: spacing),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                            children: List.generate(cardsInThisRow, (colIndex) {
                              final cardIndex = cardsInPreviousRows + colIndex;
                          return Padding(
                            padding: EdgeInsets.only(
                              left: colIndex > 0 ? spacing : 0,
                            ),
                            child: SizedBox(
                              width: cardWidth,
                              height: cardHeight,
                              child: _buildMemoryCard(cardIndex, color),
                            ),
                          );
                        }),
                      ),
                        ],
                          );
                        }),
                  ),
                ),
                // Spacer to fill remaining space
                const Spacer(),
              ],
            ),
            // Preview mode indicator - text only, overlayed above grid
            if (_isPreviewMode)
              Positioned(
                top: (gridTopPadding - 180).clamp(10.0, double.infinity),
                left: 0,
                right: 0,
                child: Center(
                  child: Text(
                    'Memorize the cards!',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange[800],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
  
  // Build stats panel
  Widget _buildStatsPanel(Color color) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final statsWidth = (screenWidth * 0.18).clamp(180.0, 250.0);
        final padding = (screenWidth * 0.015).clamp(8.0, 16.0);
        final spacing = (screenWidth * 0.01).clamp(6.0, 12.0);
        
        return Container(
          width: statsWidth,
          padding: EdgeInsets.all(padding),
          child: Column(
            mainAxisSize: MainAxisSize.max,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Timer - show preview timer during preview, main timer otherwise
              _buildStatRow(
                icon: Icons.access_time,
                label: _isPreviewMode 
                    ? _formatTime(_previewTimerSeconds)
                    : _formatTime(_timerSeconds),
                color: color,
                isResponsive: true,
              ),
              SizedBox(height: spacing),
              // Matches
              _buildStatRow(
                icon: Icons.emoji_events,
                label: 'MATCHES: $_matchesFound / $_totalPairs',
                color: color,
                isResponsive: true,
              ),
              SizedBox(height: spacing),
              // Score
              _buildStatRow(
                icon: Icons.stars,
                label: 'SCORE: $_score%',
                color: color,
                isResponsive: true,
              ),
              const Spacer(),
              // Use Hint Button - above START/PAUSE button
              if (_hints > 0 && _gameStarted && !_isPreviewMode && !_isPaused)
                Padding(
                  padding: EdgeInsets.only(bottom: spacing),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _useHint,
                      icon: const Icon(Icons.auto_awesome, size: 18),
                      label: const Text(
                        'USE HINT',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber.shade400,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(
                          horizontal: padding,
                          vertical: spacing,
                        ),
                        elevation: 4,
                        shadowColor: Colors.amber.withOpacity(0.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ),
              // Start button or Pause/Resume button
              SizedBox(
                width: double.infinity,
                child: _gameStarted
                    ? ElevatedButton.icon(
                        onPressed: () {
                          setState(() {
                            _isPaused = !_isPaused;
                            if (_isPaused) {
                              // Pause timers
                              _gameTimer?.cancel();
                              _previewTimer?.cancel();
                            } else {
                              // Resume timers
                              if (_isPreviewMode) {
                                // Resume preview timer
                                _previewTimer?.cancel();
                                _previewTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
                                  if (mounted) {
                                    setState(() {
                                      _previewTimerSeconds--;
                                      if (_previewTimerSeconds <= 0) {
                                        timer.cancel();
                                        _previewTimer = null;
                                        _isPreviewMode = false;
                                        _cardFlipped = List.generate(_totalCards, (_) => false);
                                        _startTimer();
                                      }
                                    });
                                  } else {
                                    timer.cancel();
                                  }
                                });
                              } else {
                                // Resume game timer
                                _startTimer();
                              }
                            }
                          });
                        },
                        icon: Icon(_isPaused ? Icons.play_arrow : Icons.pause, size: 18),
                        label: Text(
                          _isPaused ? 'RESUME' : 'PAUSE',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: color,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(
                            horizontal: padding,
                            vertical: spacing,
                          ),
                          elevation: 4,
                          shadowColor: color.withOpacity(0.5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      )
                    : ElevatedButton.icon(
                        onPressed: _energy > 0 ? () {
                          // Don't deduct energy when starting - only deduct if they fail
                          _gameTimer?.cancel();
                          _previewTimer?.cancel();
                          _initializeMemoryGame();
                          // Set game started state AFTER initializing
                          setState(() {
                            _gameStarted = true;
                            _isPaused = false;
                          });
                          // Start preview mode (which will start 5-second preview timer)
                          _startPreviewMode();
                        } : null,
                        icon: const Icon(Icons.play_arrow, size: 18),
                        label: const Text(
                          'START',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _energy > 0 ? color : Colors.grey.shade400,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(
                            horizontal: padding,
                            vertical: spacing,
                          ),
                          elevation: _energy > 0 ? 4 : 0,
                          shadowColor: _energy > 0 ? color.withOpacity(0.5) : null,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
  
  // Format time as MM : SS
  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')} : ${secs.toString().padLeft(2, '0')}';
  }
  
  // Build stat row widget
  Widget _buildStatRow({
    required IconData icon,
    required String label,
    required Color color,
    bool isResponsive = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final horizontalPadding = isResponsive 
            ? (screenWidth * 0.015).clamp(8.0, 16.0)
            : 12.0;
        final verticalPadding = isResponsive 
            ? (screenWidth * 0.012).clamp(6.0, 12.0)
            : 10.0;
        final iconSize = isResponsive 
            ? (screenWidth * 0.03).clamp(20.0, 28.0)
            : 24.0;
        final fontSize = isResponsive 
            ? (screenWidth * 0.016).clamp(10.0, 14.0)
            : 12.0;
        final iconSpacing = isResponsive 
            ? (screenWidth * 0.015).clamp(8.0, 14.0)
            : 12.0;
        final borderRadius = isResponsive 
            ? (screenWidth * 0.015).clamp(8.0, 14.0)
            : 12.0;
        
        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding,
          ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color.withOpacity(0.9),
              CaciColors.lightBlue.withOpacity(0.85),
              color.withOpacity(0.8),
            ],
            stops: const [0.0, 0.5, 1.0],
          ),
          borderRadius: BorderRadius.circular(borderRadius),
          border: Border.all(
            color: Colors.white.withOpacity(0.3),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.4),
              blurRadius: 12,
              spreadRadius: 1,
              offset: const Offset(0, 4),
            ),
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                color: Colors.white,
                size: iconSize,
              ),
              SizedBox(width: iconSpacing),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: fontSize,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.clip,
                  softWrap: true,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
  
  // Get image path based on level
  String _getLevelImagePath(int level) {
    switch (level) {
      case 1:
        return 'assets/images/circle a.jpg';
      case 2:
        return 'assets/images/circle_b.jpg';
      case 3:
        return 'assets/images/circle_c.jpg';
      default:
        return 'assets/images/circle a.jpg';
    }
  }
  
  // Check if two card values form a valid pair
  // Dynamic matching: angle i pairs with chord (i + pairs)
  bool _isValidPair(int value1, int value2) {
    final pairs = _totalPairs;
    
    // Extra cards (for levels 7+) don't match with anything
    final extraCardStart = 2 * pairs;
    if (value1 >= extraCardStart || value2 >= extraCardStart) {
      return false;
    }
    
    // Matching logic: angle i (0 to pairs-1) pairs with chord (i + pairs)
    // So angle 0 pairs with chord pairs, angle 1 pairs with chord (pairs+1), etc.
    for (int i = 0; i < pairs; i++) {
      final angleValue = i;
      final chordValue = i + pairs;
      
      // Check if value1 is angle and value2 is its matching chord, or vice versa
      if ((value1 == angleValue && value2 == chordValue) || 
          (value1 == chordValue && value2 == angleValue)) {
        return true;
      }
    }
    
    return false;
  }
  
  // Build individual memory card
  Widget _buildMemoryCard(int index, Color color) {
    // Safety check: ensure index is valid
    if (index >= _cardFlipped.length || index >= _cardMatched.length || index >= _cardValues.length) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.grey[300],
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Center(
          child: Icon(Icons.error_outline, color: Colors.red),
        ),
      );
    }
    
    final isFlipped = _cardFlipped[index];
    final isMatched = _cardMatched[index];
    final cardValue = _cardValues[index];
    
    return GestureDetector(
      onTap: () => _flipCard(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isMatched 
                ? Colors.green 
                : isFlipped 
                    ? color 
                    : color.withOpacity(0.3),
            width: isMatched ? 3 : 2,
          ),
          boxShadow: [
            BoxShadow(
              color: isMatched 
                  ? Colors.green.withOpacity(0.4)
                  : color.withOpacity(0.2),
              blurRadius: isMatched ? 12 : 8,
              offset: const Offset(0, 4),
              spreadRadius: isMatched ? 1 : 0,
            ),
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          transitionBuilder: (Widget child, Animation<double> animation) {
            return _FlipTransition(
              animation: animation,
              child: child,
            );
          },
          child: isMatched
              ? Stack(
                  key: const ValueKey('matched'),
                  children: [
                    // Card content (still visible)
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: _buildChordPattern(cardValue, color),
                      ),
                    ),
                    // Subtle overlay to indicate matched
                    Container(
                      decoration: BoxDecoration(
                        color: CaciColors.teal.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: CaciColors.teal.withOpacity(0.4),
                          width: 2,
                        ),
                      ),
                    ),
                    // Small check mark in corner
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              CaciColors.teal,
                              CaciColors.lightBlue,
                            ],
                          ),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: CaciColors.teal.withOpacity(0.4),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                )
              : isFlipped
                  ? Container(
                      key: const ValueKey('flipped'),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: _buildChordPattern(cardValue, color),
                      ),
                    )
                  : ClipRRect(
                      key: const ValueKey('back'),
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        'assets/images/b_card.png',
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        errorBuilder: (context, error, stackTrace) {
                          debugPrint('❌ Image load error for b_card.png: $error');
                          return Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  color.withOpacity(0.2),
                                  color.withOpacity(0.1),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: Icon(
                                Icons.help_outline,
                                color: color.withOpacity(0.6),
                                size: 40,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ),
    );
  }
  
  // Flip transition widget for card animation
  Widget _FlipTransition({
    required Animation<double> animation,
    required Widget child,
  }) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final value = animation.value;
        // Create a 3D flip effect using rotation around Y-axis
        final angle = value * 3.14159; // 0 to π (180 degrees)
        
        // Fix mirroring by flipping back when past 90 degrees
        final isFlipped = angle > 1.5708; // π/2 (90 degrees)
        
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001) // Perspective for 3D effect
            ..rotateY(angle)
            ..scale(isFlipped ? -1.0 : 1.0, 1.0, 1.0), // Flip horizontally to fix mirroring
          child: Opacity(
            opacity: value < 0.5 
                ? 1.0 - (value * 2) // Fade out first half
                : (value - 0.5) * 2, // Fade in second half
            child: child,
          ),
        );
      },
      child: child,
    );
  }
  
  // Build chord pattern for different card values
  Widget _buildChordPattern(int value, Color color) {
    final pairs = _totalPairs;
    final extraCardStart = 2 * pairs;
    
    // Determine if this is an angle or chord
    // Angles: 0 to (pairs-1)
    // Chords: pairs to (2*pairs-1)
    // Extra cards: 2*pairs and above (display as angles but don't match)
    final isAngle = value < pairs || value >= extraCardStart;
    final isExtraCard = value >= extraCardStart;
    
    // Generate labels dynamically
    String label;
    if (isExtraCard) {
      // Extra cards that don't match
      label = '∠EXT${(value - extraCardStart + 1).toInt()}';
    } else if (isAngle) {
      // Angle card
      final angleIndex = value.toInt();
      final letters = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'];
      final letter1 = letters[angleIndex % letters.length];
      final letter2 = letters[(angleIndex + 1) % letters.length];
      final letter3 = letters[(angleIndex + 2) % letters.length];
      label = '∠$letter1$letter2$letter3';
    } else {
      // Chord card
      final chordIndex = (value - pairs).toInt();
      final letters = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'];
      final letter1 = letters[chordIndex % letters.length];
      final letter2 = letters[(chordIndex + 2) % letters.length];
      label = 'Chord $letter1$letter2';
    }
    
    return Container(
      color: Colors.white,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Circle representation
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: color,
                  width: 2,
                ),
              ),
              child: Center(
                child: Text(
                  'O',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: CaciColors.navyBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _restorePortraitOrientation() {
    // Immediately restore to portrait when going back
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    
    // Also unlock screen orientation (for web)
    unlockScreenOrientation();
    
    // After a short delay, allow all orientations again
    Future.delayed(const Duration(milliseconds: 300), () {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    });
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
              'ALPHA STAGE: COEFFICIENT MEMORY GAME',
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

  @override
  Widget build(BuildContext context) {
    // Wizard's Door theme - mystical purple
    final Color color = const Color(0xFF5A189A);
    final screenSize = MediaQuery.of(context).size;
    final isLandscape = screenSize.width > screenSize.height;
    
    return PopScope(
      canPop: !(_gameStarted || _isPreviewMode || _gameTimer != null || _previewTimer != null), // Prevent back if game is in progress
      onPopInvoked: (didPop) async {
        if (didPop) {
          _restorePortraitOrientation();
        } else if (_gameStarted || _isPreviewMode || _gameTimer != null || _previewTimer != null) {
          // Show confirmation dialog when trying to go back
          final shouldExit = await showDialog<bool>(
            context: context,
            barrierColor: Colors.black.withOpacity(0.7),
            builder: (context) {
              // Wizard's Door theme
    final Color color = const Color(0xFF5A189A);
              return Dialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Container(
                  width: 200,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white,
                        color.withOpacity(0.1),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: color.withOpacity(0.3),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.15),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Icon
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.warning_amber_rounded,
                          size: 20,
                          color: Colors.orange[800],
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Title
                      Text(
                        'Exit Game?',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: CaciColors.navyBlue,
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Message
                      Text(
                        'Progress will be lost.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: CaciColors.navyBlue.withOpacity(0.7),
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Buttons
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.of(context).pop(false);
                              },
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                side: BorderSide(
                                  color: Colors.grey.withOpacity(0.5),
                                  width: 1,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: const Text(
                                'Cancel',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: CaciColors.navyBlue,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.of(context).pop(true);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                elevation: 2,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: const Text(
                                'Exit',
                                style: TextStyle(
                                  fontSize: 12,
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
          );
          
          if (shouldExit == true && mounted) {
            _restorePortraitOrientation();
            Navigator.of(context).pop();
          }
        }
      },
      child: Scaffold(
      backgroundColor: const Color(0xFFF5F3FF), // Light lavender background
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF240046).withOpacity(0.3), // Dark purple
              const Color(0xFF3C096C).withOpacity(0.2), // Medium purple
              const Color(0xFF5A189A).withOpacity(0.1), // Lighter purple
              const Color(0xFFE0AAFF).withOpacity(0.05), // Light lavender
            ],
            stops: const [0.0, 0.3, 0.6, 1.0],
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Portrait layout for alpha levels - vertical layout
            return Padding(
              padding: EdgeInsets.fromLTRB(
                MediaQuery.of(context).size.width * 0.025,
                MediaQuery.of(context).size.height * 0.05,
                MediaQuery.of(context).size.width * 0.025,
                MediaQuery.of(context).size.height * 0.025,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Banner with Word Puzzle
                  _buildTopBanner(),
                  const SizedBox(height: 8),
                  // Left side - Level info with header
                  Expanded(
                    flex: 1,
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white,
                            CaciColors.lightBlue.withOpacity(0.08),
                            color.withOpacity(0.05),
                          ],
                          stops: const [0.0, 0.5, 1.0],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: color.withOpacity(0.2),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: color.withOpacity(0.25),
                            blurRadius: 25,
                            offset: const Offset(0, 8),
                            spreadRadius: 2,
                          ),
                          BoxShadow(
                            color: CaciColors.lightBlue.withOpacity(0.15),
                            blurRadius: 15,
                            offset: const Offset(0, 4),
                          ),
                          BoxShadow(
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // Header with back button, energy, and hints
                          Container(
                            width: double.infinity,
                            height: isLandscape ? 45 : 50,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  color,
                                  CaciColors.lightBlue,
                                  color,
                                ],
                                stops: const [0.0, 0.5, 1.0],
                              ),
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(24),
                                topRight: Radius.circular(24),
                                bottomLeft: Radius.zero,
                                bottomRight: Radius.zero,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: color.withOpacity(0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.arrow_back, size: 20),
                                  padding: const EdgeInsets.all(8),
                                  constraints: const BoxConstraints(),
                                  color: Colors.white,
                                  onPressed: () {
                                    // Show confirmation if game is in progress (started or in preview mode)
                                    if (_gameStarted || _isPreviewMode || _gameTimer != null || _previewTimer != null) {
                                      showDialog(
                                        context: context,
                                        barrierColor: Colors.black.withOpacity(0.7),
                                        builder: (context) => Dialog(
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(24),
                                          ),
                                          child: Container(
                                            width: 200,
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                                colors: [
                                                  Colors.white,
                                                  color.withOpacity(0.1),
                                                ],
                                              ),
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(
                                                color: color.withOpacity(0.3),
                                                width: 1.5,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black.withOpacity(0.15),
                                                  blurRadius: 10,
                                                  offset: const Offset(0, 5),
                                                ),
                                              ],
                                            ),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                // Icon
                                                Container(
                                                  width: 40,
                                                  height: 40,
                                                  decoration: BoxDecoration(
                                                    gradient: LinearGradient(
                                                      begin: Alignment.topLeft,
                                                      end: Alignment.bottomRight,
                                                      colors: [
                                                        Colors.orange.shade300,
                                                        Colors.orange.shade600,
                                                      ],
                                                    ),
                                                    shape: BoxShape.circle,
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: Colors.orange.withOpacity(0.4),
                                                        blurRadius: 8,
                                                        offset: const Offset(0, 3),
                                                      ),
                                                    ],
                                                  ),
                                                  child: const Icon(
                                                    Icons.warning_amber_rounded,
                                                    size: 20,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                // Title
                                                Text(
                                                  'Exit Game?',
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.bold,
                                                    color: CaciColors.navyBlue,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                // Message
                                                Text(
                                                  'Progress will be lost.',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: CaciColors.navyBlue.withOpacity(0.7),
                                                    height: 1.3,
                                                  ),
                                                ),
                                                const SizedBox(height: 12),
                                                // Buttons
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    Expanded(
                                                      child: OutlinedButton(
                                                        onPressed: () {
                                                          Navigator.of(context).pop();
                                                        },
                                                        style: OutlinedButton.styleFrom(
                                                          padding: const EdgeInsets.symmetric(vertical: 8),
                                                          side: BorderSide(
                                                            color: Colors.grey.withOpacity(0.5),
                                                            width: 1,
                                                          ),
                                                          shape: RoundedRectangleBorder(
                                                            borderRadius: BorderRadius.circular(8),
                                                          ),
                                                        ),
                                                        child: const Text(
                                                          'Cancel',
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            fontWeight: FontWeight.w600,
                                                            color: CaciColors.navyBlue,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: ElevatedButton(
                                                        onPressed: () {
                                                          Navigator.of(context).pop();
                                                          _restorePortraitOrientation();
                                                          Navigator.of(context).pop();
                                                        },
                                                        style: ElevatedButton.styleFrom(
                                                          backgroundColor: Colors.red.shade600,
                                                          foregroundColor: Colors.white,
                                                          padding: const EdgeInsets.symmetric(vertical: 8),
                                                          elevation: 4,
                                                          shadowColor: Colors.red.withOpacity(0.5),
                                                          shape: RoundedRectangleBorder(
                                                            borderRadius: BorderRadius.circular(8),
                                                          ),
                                                        ),
                                                        child: const Text(
                                                          'Exit',
                                                          style: TextStyle(
                                                            fontSize: 12,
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
                                      );
                                    } else {
                                      _restorePortraitOrientation();
                                      Navigator.of(context).pop();
                                    }
                                  },
                                ),
                                const Spacer(),
                                // Lives Counter - Show 3 hearts
                                Flexible(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 2),
                                  child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Colors.white.withOpacity(0.3),
                                          Colors.white.withOpacity(0.2),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.white.withOpacity(0.4), width: 1.5),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.white.withOpacity(0.2),
                                          blurRadius: 6,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: List.generate(3, (index) {
                                        final isFilled = index < _gameLives;
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 2),
                                          child: Icon(
                                            Icons.favorite,
                                            color: isFilled 
                                                ? Colors.red 
                                                : Colors.white.withOpacity(0.3),
                                            size: 16,
                                          ),
                                        );
                                      }),
                                    ),
                                    ),
                                  ),
                                ),
                                // Hints Counter
                                Flexible(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 2),
                                  child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Colors.white.withOpacity(0.3),
                                          Colors.white.withOpacity(0.2),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.white.withOpacity(0.4), width: 1.5),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.white.withOpacity(0.2),
                                          blurRadius: 6,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.lightbulb_outline,
                                          color: _hints > 0 ? Colors.white : Colors.white.withOpacity(0.5),
                                          size: 16,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '$_hints',
                                          style: TextStyle(
                                            color: _hints > 0 ? Colors.white : Colors.white.withOpacity(0.5),
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Content area
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                              child: (widget.level == 1 || widget.level == 2 || widget.level == 3)
                                  ? // For all levels, show the image
                                  Center(
                                      child: Container(
                                        width: 200,
                                        height: 200,
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: color.withOpacity(0.3),
                                            width: 2,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withOpacity(0.1),
                                              blurRadius: 8,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(10),
                                          child: Image.asset(
                                            _getLevelImagePath(widget.level),
                                            key: ValueKey('level_image_${widget.level}'),
                                            fit: BoxFit.contain,
                                            errorBuilder: (context, error, stackTrace) {
                                              debugPrint('❌ Image load error for level ${widget.level} image: $error');
                                              return Container(
                                                color: Colors.grey[200],
                                                child: Column(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    Icon(
                                                      Icons.image_not_supported,
                                                      color: Colors.grey[400],
                                                      size: 40,
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      'Image\nError',
                                                      textAlign: TextAlign.center,
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        color: Colors.grey[600],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                    )
                                  : // For other levels (if any), show the normal content
                                  SingleChildScrollView(
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          // Level badge with icon
                                          Container(
                                            width: 80,
                                            height: 80,
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                                colors: [
                                                  color,
                                                  color.withOpacity(0.8),
                                                ],
                                              ),
                                              shape: BoxShape.circle,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: color.withOpacity(0.3),
                                                  blurRadius: 15,
                                                  offset: const Offset(0, 5),
                                                ),
                                              ],
                                            ),
                                            child: Icon(
                                              Icons.school,
                                              size: 40,
                                              color: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(height: 20),
                                          // Level number
                                          Text(
                                            'LEVEL',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 2,
                                              color: CaciColors.navyBlue.withOpacity(0.6),
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            '${widget.level}',
                                            style: TextStyle(
                                              fontSize: 48,
                                              fontWeight: FontWeight.bold,
                                              color: color,
                                              height: 1.0,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          // Mode badge
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: color.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(20),
                                              border: Border.all(
                                                color: color.withOpacity(0.3),
                                                width: 1,
                                              ),
                                            ),
                                            child: Text(
                                              'Alpha Mode',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: color,
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 24),
                                          // Divider
                                          Container(
                                            height: 1,
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                colors: [
                                                  Colors.transparent,
                                                  color.withOpacity(0.3),
                                                  Colors.transparent,
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 24),
                                          // Action buttons
                                          Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              SizedBox(
                                                width: double.infinity,
                                                child: ElevatedButton.icon(
                                                  onPressed: _useHint,
                                                  icon: Icon(
                                                    Icons.lightbulb_outline,
                                                    size: 20,
                                                  ),
                                                  label: const Text(
                                                    'Use Hint',
                                                    style: TextStyle(
                                                      fontSize: 16,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: color,
                                                    foregroundColor: Colors.white,
                                                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                                                    elevation: 4,
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius: BorderRadius.circular(16),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              SizedBox(
                                                width: double.infinity,
                                                child: OutlinedButton.icon(
                                                  onPressed: () {
                                                    _restorePortraitOrientation();
                                                    Navigator.of(context).pop();
                                                  },
                                                  icon: const Icon(
                                                    Icons.close,
                                                    size: 20,
                                                  ),
                                                  label: const Text(
                                                    'Exit',
                                                    style: TextStyle(
                                                      fontSize: 16,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                  style: OutlinedButton.styleFrom(
                                                    foregroundColor: CaciColors.navyBlue,
                                                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                                                    side: BorderSide(
                                                      color: Colors.grey.withOpacity(0.3),
                                                      width: 1.5,
                                                    ),
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius: BorderRadius.circular(16),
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
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Game area
                  Expanded(
                    flex: 2,
                    child: (widget.level == 1 || widget.level == 2 || widget.level == 3)
                        ? LayoutBuilder(
                            builder: (context, constraints) {
                              final screenWidth = MediaQuery.of(context).size.width;
                              final spacing = (screenWidth * 0.012).clamp(6.0, 12.0); // Reduced spacing
                              final containerPadding = (screenWidth * 0.02).clamp(8.0, 16.0); // Reduced padding
                              
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Stats panel outside container
                                  _buildStatsPanel(color),
                                  SizedBox(width: spacing),
                                  // Memory game container - aligned with header
                                  Expanded(
                                    child: Container(
                                      padding: EdgeInsets.fromLTRB(
                                        containerPadding,
                                        containerPadding * 0.2,
                                        containerPadding,
                                        containerPadding * 0.2,
                                      ),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            Colors.white,
                                            color.withOpacity(0.03),
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(24),
                                        border: Border.all(
                                          color: color.withOpacity(0.2),
                                          width: 1.5,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: color.withOpacity(0.15),
                                            blurRadius: 20,
                                            offset: const Offset(0, 8),
                                            spreadRadius: 2,
                                          ),
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.05),
                                            blurRadius: 10,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: _buildMemoryGame(color),
                                    ),
                                  ),
                                ],
                              );
                            },
                          )
                        : Container(
                            padding: const EdgeInsets.all(32),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Colors.white,
                                  color.withOpacity(0.03),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: color.withOpacity(0.2),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: color.withOpacity(0.15),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                  spreadRadius: 2,
                                ),
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Game area icon with background
                                  Container(
                                    width: 120,
                                    height: 120,
                                    decoration: BoxDecoration(
                                      color: color.withOpacity(0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.extension,
                                      size: 60,
                                      color: color,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    'Game Area',
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      color: CaciColors.navyBlue,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: CaciColors.beige,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      'Level ${widget.level} content will be here',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: CaciColors.navyBlue.withOpacity(0.7),
                                        fontWeight: FontWeight.w500,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      ),
    );
  }
}

