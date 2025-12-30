import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart'; // Import CaciColors and notification functions from main.dart
import 'alpha_question_screen.dart';

class AlphaPage extends StatefulWidget {
  final int initialLives;
  final int initialHints;
  final int totalStars;
  final Function(int lives, int hints)? onStateChanged;
  final Function(int stars)? onStarsChanged;
  
  const AlphaPage({
    super.key,
    this.initialLives = 30,
    this.initialHints = 3,
    this.totalStars = 0,
    this.onStateChanged,
    this.onStarsChanged,
  });

  @override
  State<AlphaPage> createState() => _AlphaPageState();
}

class _AlphaPageState extends State<AlphaPage> with WidgetsBindingObserver {
  late int _lives;
  late int _hints;
  int _countdownSeconds = 0;
  late int _totalStars;
  Timer? _countdownTimer;
  
  // Note: Level status is now read directly from SharedPreferences (like word puzzle)
  // No need for cache maps since we use FutureBuilder to read fresh data

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lives = widget.initialLives;
    _hints = widget.initialHints;
    _totalStars = widget.totalStars;
    _restoreCountdown();
    _loadLevelStatus();
    
    // Show instructions dialog on first open
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndShowInstructions();
    });
  }
  
  // Check if instructions should be shown (first time only)
  Future<void> _checkAndShowInstructions() async {
    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final hasSeenInstructions = prefs.getBool('alpha_instructions_seen') ?? false;
    
    if (!hasSeenInstructions) {
      final color = const Color(0xFF5A189A);
      _showInstructionsDialog(context, color);
      await prefs.setBool('alpha_instructions_seen', true);
    }
  }
  
  // Initialize and validate level status data (no longer caches, just validates)
  Future<void> _loadLevelStatus() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Check if this is first install - if instructions haven't been seen, clear ALL alpha data
    final hasSeenInstructions = prefs.getBool('alpha_instructions_seen') ?? false;
    if (!hasSeenInstructions) {
      // First install - clear ALL alpha-related data to ensure fresh start
      for (int i = 1; i <= 10; i++) {
        await prefs.remove('alpha_level_${i}_unlocked');
        await prefs.remove('alpha_level_${i}_completed');
        await prefs.remove('alpha_level_${i}_failed');
        await prefs.remove('alpha_level_${i}_letter'); // Clear letter assignments
        await prefs.remove('alpha_level_${i}_correct'); // Clear correct answer counts
      }
      // Clear word puzzle data
      await prefs.remove('alpha_word_puzzle_slots');
      await prefs.remove('alpha_shuffled_letters'); // Clear shuffled order
    } else {
      // Not first install, but ensure unlock logic is correct
      // If level 1 is not completed, clear unlock flags for levels 2+
      final level1Completed = prefs.getBool('alpha_level_1_completed') ?? false;
      if (!level1Completed) {
        for (int i = 2; i <= 10; i++) {
          await prefs.remove('alpha_level_${i}_unlocked');
        }
      }
    }
    
    // No longer need to cache - data is read directly from SharedPreferences via FutureBuilder
    // Just trigger a rebuild to refresh UI
    if (mounted) {
      setState(() {});
    }
  }
  
  // Reload stars from SharedPreferences
  Future<void> _reloadStars() async {
    final prefs = await SharedPreferences.getInstance();
    final updatedStars = prefs.getInt('totalStars') ?? widget.totalStars;
    if (updatedStars != _totalStars) {
      setState(() {
        _totalStars = updatedStars;
      });
      // Notify parent about updated stars if there's a callback
      // Note: onStateChanged only handles lives and hints, so we'll update through widget
      if (widget.totalStars != updatedStars) {
        // The parent will reload when it rebuilds
      }
    }
  }
  
  // Get level status directly from SharedPreferences (like word puzzle)
  Future<bool> _isLevelCompleted(int level) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('alpha_level_${level}_completed') ?? false;
  }
  
  // Get level unlock status directly from SharedPreferences
  Future<bool> _isLevelUnlocked(int level) async {
    if (level == 1) return true; // Level 1 is always unlocked
    
    final prefs = await SharedPreferences.getInstance();
    // Level is unlocked if previous level is completed
    final prevCompleted = prefs.getBool('alpha_level_${level - 1}_completed') ?? false;
    return prevCompleted;
  }

  // Get level failed status directly from SharedPreferences
  Future<bool> _isLevelFailed(int level) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('alpha_level_${level}_failed') ?? false;
  }

  // Get collected letters for word puzzle
  Future<String> _getCollectedLetters() async {
    final prefs = await SharedPreferences.getInstance();
    const wordPuzzle = 'MONOMIAL'; // 8 letters
    final letters = prefs.getString('alpha_word_puzzle_slots') ??
        List.filled(wordPuzzle.length, ' ').join();
    return letters;
  }

  // Build word puzzle display widget
  Widget _buildWordPuzzle(Color color) {
    const wordPuzzle = 'MONOMIAL';
    const borderColor = Color(0xFF3C096C); // Darker purple for border
    
    return FutureBuilder<String>(
      future: _getCollectedLetters(),
      builder: (context, snapshot) {
        final letters = snapshot.data ?? 
            List.filled(wordPuzzle.length, ' ').join();
        final targetLength = wordPuzzle.length;
        
        // Make responsive based on screen width to prevent overflow
        final screenWidth = MediaQuery.of(context).size.width;
        final margin = (screenWidth * 0.02).clamp(8.0, 16.0); // Responsive margin
        final padding = (screenWidth * 0.02).clamp(8.0, 16.0); // Responsive padding
        
        return Center(
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: margin, vertical: 12),
            padding: EdgeInsets.symmetric(horizontal: padding, vertical: 12),
            constraints: BoxConstraints(
              maxWidth: screenWidth * 0.95, // Prevent overflow
            ),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withOpacity(0.3), width: 2),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Word Puzzle',
                  style: TextStyle(
                    color: color,
                    fontSize: (MediaQuery.of(context).size.width * 0.03).clamp(12.0, 16.0),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Builder(
                  builder: (context) {
                    // Make responsive based on screen width to prevent overflow
                    final screenWidth = MediaQuery.of(context).size.width;
                    final boxSize = (screenWidth * 0.06).clamp(24.0, 36.0); // Responsive box size
                    final spacing = (screenWidth * 0.01).clamp(4.0, 8.0); // Responsive spacing
                    final fontSize = (boxSize * 0.5).clamp(12.0, 16.0); // Responsive font size
                    
                    return Wrap(
                      alignment: WrapAlignment.center,
                      spacing: spacing,
                      runSpacing: spacing,
                      children: [
                        for (int i = 0; i < targetLength; i++)
                          Container(
                            width: boxSize,
                            height: boxSize,
                            decoration: BoxDecoration(
                              color: letters[i].trim().isNotEmpty 
                                  ? color 
                                  : Colors.white,
                              border: Border.all(
                                color: letters[i].trim().isNotEmpty 
                                    ? borderColor 
                                    : Colors.grey.shade300,
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Center(
                              child: Text(
                                i < letters.length && letters[i].trim().isNotEmpty 
                                    ? letters[i] 
                                    : ' ',
                                style: TextStyle(
                                  color: letters[i].trim().isNotEmpty 
                                      ? Colors.white 
                                      : Colors.transparent,
                                  fontSize: fontSize,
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
          ),
        );
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reload level status when route becomes active (e.g., when navigating back)
    // Use post-frame callback to ensure it happens after the route is fully active
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshOnReturn();
    });
  }
  
  // Refresh all data when returning to the page
  Future<void> _refreshOnReturn() async {
    if (mounted) {
      await _loadLevelStatus();
      await _reloadStars();
      // Force rebuild to update UI immediately
      if (mounted) {
        setState(() {});
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Reload level status when app comes back to foreground
    if (state == AppLifecycleState.resumed) {
      _refreshOnReturn();
    }
  }

  @override
  void didUpdateWidget(AlphaPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Update lives and hints when widget is updated (e.g., when energy is used from My Bag)
    if (widget.initialLives != oldWidget.initialLives) {
      setState(() {
        // Only update if new value is greater (energy was added from My Bag)
        // This ensures energy from My Bag is added, not replaced
        if (widget.initialLives > _lives) {
          _lives = widget.initialLives;
        } else if (widget.initialLives < _lives) {
          // Don't decrease energy - keep the higher value
          // This prevents energy from being reduced
        } else {
          _lives = widget.initialLives;
        }
        // Check if timer should run based on new energy value
        _checkAndManageTimer();
      });
    }
    if (widget.initialHints != oldWidget.initialHints) {
      setState(() {
        _hints = widget.initialHints;
      });
    }
  }
  
  // Check if timer should run and manage it accordingly
  void _checkAndManageTimer() {
    if (_lives >= 30) {
      // Energy is 30 or more, stop timer
      _countdownTimer?.cancel();
      _countdownSeconds = 0;
      _clearCountdownStartTime();
    } else if (_lives < 30 && _countdownSeconds == 0) {
      // Energy is less than 30 and no timer running, start timer
      _startCountdownIfNeeded();
    }
  }

  Future<void> _restoreCountdown() async {
    final prefs = await SharedPreferences.getInstance();
    // Use shared timer key for all modes
    final countdownStartTimeString = prefs.getString('energy_countdown_start_time');
    
    if (countdownStartTimeString != null) {
      final countdownStartTime = DateTime.parse(countdownStartTimeString);
      final now = DateTime.now();
      final elapsedSeconds = now.difference(countdownStartTime).inSeconds;
      const totalCountdownSeconds = 600; // 10 minutes
      
      // Get saved lives from when countdown started
      final savedLives = prefs.getInt('energy_lives') ?? _lives;
      // Only use saved lives if current lives is less than or equal to saved lives
      // This prevents overwriting energy that was added from My Bag
      // IMPORTANT: Always keep the higher value to preserve energy from My Bag
      if (_lives <= savedLives) {
        _lives = savedLives;
      }
      // If current lives is greater than saved (energy was added from My Bag), keep current
      // This ensures energy from My Bag is never overwritten
      
      // Calculate how many lives should be gained (10 energy per 10 minutes)
      final livesGained = (elapsedSeconds ~/ totalCountdownSeconds) * 10;
      
      if (livesGained > 0) {
        // Lives were gained while app was closed
        // Only add lives if current lives is 30 or less (countdown only works for max 30)
        if (_lives <= 30) {
          _lives = (_lives + livesGained).clamp(0, 30);
          _countdownSeconds = 0;
          
          // If still not at max, calculate remaining time for next countdown
          if (_lives < 30) {
            final remainingSeconds = elapsedSeconds % totalCountdownSeconds;
            if (remainingSeconds < totalCountdownSeconds) {
              _countdownSeconds = totalCountdownSeconds - remainingSeconds;
              // Update start time to reflect the remaining countdown
              final newStartTime = now.subtract(Duration(seconds: totalCountdownSeconds - _countdownSeconds));
              await prefs.setString('energy_countdown_start_time', newStartTime.toIso8601String());
              await prefs.setInt('energy_lives', _lives);
              _startCountdownFromRemaining();
            } else {
              await prefs.remove('energy_countdown_start_time');
              _startCountdownIfNeeded();
            }
          } else {
            // Max lives reached, clear countdown
            await prefs.remove('energy_countdown_start_time');
            cancelEnergyRestorationNotification();
          }
        } else {
          // Lives is more than 30 (from My Bag), clear countdown
          _countdownSeconds = 0;
          await prefs.remove('energy_countdown_start_time');
          cancelEnergyRestorationNotification();
        }
      } else {
        // Countdown still active - restore remaining time
        _countdownSeconds = totalCountdownSeconds - elapsedSeconds;
        if (_countdownSeconds > 0) {
          // Only save and start countdown if lives is 30 or less (countdown only works for max 30)
          if (_lives <= 30) {
            await prefs.setInt('energy_lives', _lives);
            _startCountdownFromRemaining();
          } else {
            // If lives is more than 30 (from My Bag), clear countdown
            await prefs.remove('energy_countdown_start_time');
            cancelEnergyRestorationNotification();
          }
        } else {
          // Just completed - only add energy if current lives is 30 or less
          if (_lives <= 30) {
            _lives = (_lives + 10).clamp(0, 30);
            _countdownSeconds = 0;
            await prefs.remove('energy_countdown_start_time');
            if (_lives < 30) {
              _startCountdownIfNeeded();
            }
          } else {
            // Lives is more than 30, clear countdown
            _countdownSeconds = 0;
            await prefs.remove('energy_countdown_start_time');
            cancelEnergyRestorationNotification();
          }
        }
      }
      
      // Notify parent about restored lives
      widget.onStateChanged?.call(_lives, _hints);
    } else {
      // No saved countdown, check if timer should run
      _checkAndManageTimer();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    // Save countdown state before disposing
    _saveCountdownStartTime();
    // Restore orientation to all orientations when leaving
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  void _startCountdownIfNeeded() {
    // Only start timer if energy is less than 30
    if (_lives < 30 && _countdownSeconds == 0) {
      _countdownSeconds = 600; // 10 minutes = 600 seconds
      _saveCountdownStartTime();
      // Schedule notification when timer completes
      scheduleEnergyRestorationNotification(Duration(seconds: _countdownSeconds));
      _startCountdownTimer();
    } else if (_lives >= 30) {
      // Energy is 30 or more, don't start timer
      _countdownTimer?.cancel();
      _countdownSeconds = 0;
      _clearCountdownStartTime();
    }
  }

  void _startCountdownFromRemaining() {
    if (_countdownSeconds > 0) {
      // Schedule notification when timer completes
      scheduleEnergyRestorationNotification(Duration(seconds: _countdownSeconds));
      _startCountdownTimer();
    }
  }

  void _startCountdownTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        // Check if energy is still less than 30 before continuing timer
        if (_lives >= 30) {
          // Energy reached 30 or more, stop timer
          timer.cancel();
          _countdownTimer = null;
          _countdownSeconds = 0;
          _clearCountdownStartTime();
          cancelEnergyRestorationNotification();
          return;
        }
        
        _countdownSeconds--;
        if (_countdownSeconds <= 0) {
          // Only add energy if still less than 30
          if (_lives < 30) {
            _lives = (_lives + 10).clamp(0, 30);
          }
          _countdownSeconds = 0;
          timer.cancel();
          _countdownTimer = null;
          _clearCountdownStartTime();
          // Cancel notification since timer completed
          cancelEnergyRestorationNotification();
          // Notify parent about state change
          widget.onStateChanged?.call(_lives, _hints);
          
          // If still not at max, start next countdown
          if (_lives < 30) {
            _startCountdownIfNeeded();
          }
        }
      });
      // Save countdown state every 10 seconds (to persist even if app closes)
      if (_countdownSeconds % 10 == 0) {
        _saveCountdownStartTime();
      }
    });
  }

  Future<void> _saveCountdownStartTime() async {
    if (_countdownSeconds > 0 && _lives < 30) {
      final prefs = await SharedPreferences.getInstance();
      final startTime = DateTime.now().subtract(Duration(seconds: 600 - _countdownSeconds));
      await prefs.setString('energy_countdown_start_time', startTime.toIso8601String());
      await prefs.setInt('energy_lives', _lives);
    }
  }

  Future<void> _clearCountdownStartTime() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('energy_countdown_start_time');
    // Cancel notification when clearing countdown
    cancelEnergyRestorationNotification();
  }

  void _useLife() {
    if (_lives > 0) {
      setState(() {
        _lives--;
        _clearCountdownStartTime(); // Clear old countdown when using life
        _startCountdownIfNeeded();
      });
      // Notify parent about state change
      widget.onStateChanged?.call(_lives, _hints);
    }
  }

  void _useHint() {
    if (_hints > 0) {
      setState(() {
        _hints--;
      });
      // Notify parent about state change
      widget.onStateChanged?.call(_lives, _hints);
    }
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  Widget _buildLevelBox(int level, {required bool isUnlocked, required bool isCompleted}) {
    final Color mainColor = const Color(0xFF5A189A); // Dark purple
    // Get failed status directly from SharedPreferences using FutureBuilder
    return FutureBuilder<bool>(
      future: _isLevelFailed(level),
      builder: (context, failedSnapshot) {
        final isFailed = failedSnapshot.data ?? false;
        final Color levelColor = isCompleted 
            ? mainColor
            : isFailed
                ? Colors.redAccent
                : isUnlocked 
                    ? mainColor
                    : Colors.grey.shade400;
        
        return LayoutBuilder(
          builder: (context, constraints) {
            final screenWidth = MediaQuery.of(context).size.width;
            final levelFontSize = (screenWidth * 0.08).clamp(28.0, 48.0);
            final labelFontSize = (screenWidth * 0.025).clamp(9.0, 13.0);
            final iconSize = (screenWidth * 0.06).clamp(24.0, 36.0);
            final borderRadius = (screenWidth * 0.04).clamp(14.0, 20.0);
            final iconContainerSize = (screenWidth * 0.07).clamp(28.0, 40.0);
            
            return GestureDetector(
              onTap: isUnlocked ? () async {
                // FIXED: Use await and properly handle the result
                final result = await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => AlphaQuestionScreen(
                      level: level,
                      lives: _lives,
                      hints: _hints,
                      onStateChanged: (lives, hints) {
                        setState(() {
                          _lives = lives;
                          _hints = hints;
                        });
                        widget.onStateChanged?.call(_lives, _hints);
                      },
                      onStarsChanged: (stars) {
                        widget.onStarsChanged?.call(stars);
                      },
                    ),
                  ),
                );
        
        // FIXED: Always refresh when returning, regardless of result
          // Use post-frame callback to ensure refresh happens after navigation completes
          if (mounted) {
            WidgetsBinding.instance.addPostFrameCallback((_) async {
              if (mounted) {
                // Force rebuild first
                setState(() {});
                
                // Then reload data
                await _loadLevelStatus();
                await _reloadStars();
                
                // Force another rebuild to ensure UI updates
                if (mounted) {
                  setState(() {});
                }
              }
            });
          }
            } : null,
            child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            decoration: BoxDecoration(
              color: isCompleted 
                  ? levelColor
                  : isFailed
                      ? Colors.red.shade50
                      : isUnlocked 
                          ? Colors.white
                          : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: isCompleted 
                    ? levelColor
                    : isFailed
                        ? Colors.redAccent
                        : isUnlocked 
                            ? levelColor.withOpacity(0.3)
                            : Colors.grey.shade300,
                width: (screenWidth * 0.006).clamp(2.0, 3.0),
              ),
            boxShadow: [
            if (isCompleted)
            BoxShadow(
                color: levelColor.withOpacity(0.3),
                blurRadius: 12,
                offset: const Offset(0, 4),
              )
            else if (isFailed)
            BoxShadow(
                color: Colors.redAccent.withOpacity(0.2),
                blurRadius: 8,
                offset: const Offset(0, 2),
              )
            else if (isUnlocked)
            BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 8,
              offset: const Offset(0, 2),
              )
            else
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 4,
                offset: const Offset(0, 1),
            ),
            ],
          ),
          child: Stack(
          children: [
            if (isCompleted)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(borderRadius),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        levelColor,
                        levelColor.withOpacity(0.8),
                      ],
                    ),
                  ),
                ),
              ),
            
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'LEVEL',
                      style: TextStyle(
                        fontSize: labelFontSize,
                        fontWeight: FontWeight.w600,
                        color: isCompleted 
                            ? Colors.white.withOpacity(0.9)
                            : isFailed
                                ? Colors.redAccent.withOpacity(0.7)
                                : isUnlocked 
                                    ? levelColor.withOpacity(0.6)
                                    : Colors.grey.shade500,
                        letterSpacing: 2,
                      ),
                    ),
                    SizedBox(height: (screenWidth * 0.01).clamp(2.0, 4.0)),
                    Text(
                      '$level',
                      style: TextStyle(
                        fontSize: levelFontSize,
                        fontWeight: FontWeight.bold,
                        color: isCompleted 
                            ? Colors.white
                            : isFailed
                                ? Colors.redAccent
                                : isUnlocked 
                                    ? levelColor
                                    : Colors.grey.shade400,
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            Positioned(
              top: (screenWidth * 0.025).clamp(8.0, 12.0),
              right: (screenWidth * 0.025).clamp(8.0, 12.0),
              child: Container(
                width: iconContainerSize,
                height: iconContainerSize,
                decoration: BoxDecoration(
                  color: isCompleted 
                      ? Colors.white.withOpacity(0.25)
                      : isFailed
                          ? Colors.redAccent.withOpacity(0.15)
                          : isUnlocked
                              ? levelColor.withOpacity(0.1)
                              : Colors.grey.shade200,
                  shape: BoxShape.circle,
                  border: isCompleted 
                      ? Border.all(color: Colors.white.withOpacity(0.4), width: (screenWidth * 0.005).clamp(1.5, 2.5))
                      : isFailed
                          ? Border.all(color: Colors.redAccent.withOpacity(0.4), width: (screenWidth * 0.005).clamp(1.5, 2.5))
                          : null,
                ),
                child: Icon(
                  isCompleted 
                      ? Icons.check_rounded
                      : isFailed
                          ? Icons.close_rounded
                          : isUnlocked
                              ? Icons.auto_awesome
                              : Icons.lock,
                  color: isCompleted 
                      ? Colors.white
                      : isFailed
                          ? Colors.redAccent
                          : isUnlocked
                              ? levelColor
                              : Colors.grey.shade500,
                  size: iconSize * 0.5,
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
    );
  }


  @override
  Widget build(BuildContext context) {
    // Wizard's Door theme - mystical purple
    final Color color = const Color(0xFF5A189A);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: color,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () => _showInstructionsDialog(context, color),
            tooltip: 'Instructions',
          ),
        ],
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Hearts/Lives Counter
            GestureDetector(
              onTap: _useLife,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.25),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.bolt, 
                      color: _lives > 0 ? Colors.white : Colors.white.withOpacity(0.5), 
                      size: 16
                    ),
                    const SizedBox(width: 6),
                    // Always show current lives count
                    Text(
                      '$_lives',
                      style: TextStyle(
                        color: _lives > 0 ? Colors.white : Colors.white.withOpacity(0.5), 
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    // Show timer if countdown is active
                    if (_countdownSeconds > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _formatTime(_countdownSeconds),
                          style: TextStyle(
                            color: Colors.white, 
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 20),
            // Stars Counter
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.25),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star, color: Colors.amber, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    '$_totalStars',
                    style: TextStyle(
                      color: Colors.white, 
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 20),
            // Hints Counter
            GestureDetector(
              onTap: _useHint,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.25),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lightbulb_outline, 
                      color: _hints > 0 ? Colors.white : Colors.white.withOpacity(0.5), 
                      size: 16
                    ),
                    const SizedBox(width: 6),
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
          ],
        ),
        centerTitle: true,
      ),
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
            final screenWidth = MediaQuery.of(context).size.width;
            final padding = (screenWidth * 0.05).clamp(16.0, 24.0);
            final cardPadding = (screenWidth * 0.06).clamp(20.0, 28.0);
            final titleFontSize = (screenWidth * 0.06).clamp(20.0, 28.0);
            final subtitleFontSize = (screenWidth * 0.038).clamp(12.0, 18.0);
            final iconSize = (screenWidth * 0.14).clamp(48.0, 64.0);
            final iconContainerSize = (screenWidth * 0.14).clamp(48.0, 64.0);
            final borderRadius = (screenWidth * 0.05).clamp(16.0, 24.0);
            
            return Padding(
              padding: EdgeInsets.all(padding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Progress Header Card
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(cardPadding),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(borderRadius),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 20,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: iconContainerSize,
                              height: iconContainerSize,
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(borderRadius * 0.8),
                              ),
                              child: Icon(
                                Icons.auto_awesome,
                                color: color,
                                size: iconSize * 0.5,
                              ),
                            ),
                            SizedBox(width: (screenWidth * 0.04).clamp(12.0, 20.0)),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Alpha Stage',
                                    style: TextStyle(
                                      fontSize: titleFontSize,
                                      fontWeight: FontWeight.bold,
                                      color: CaciColors.navyBlue,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  SizedBox(height: (screenWidth * 0.015).clamp(4.0, 8.0)),
                                  Text(
                                    'The Wizard\'s Door • 10 Challenges',
                                    style: TextStyle(
                                      fontSize: subtitleFontSize,
                                      color: CaciColors.navyBlue.withOpacity(0.6),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: (screenWidth * 0.05).clamp(16.0, 24.0)),
                        // Progress Bar
                        Container(
                          height: (screenWidth * 0.015).clamp(4.0, 8.0),
                          decoration: BoxDecoration(
                            color: Colors.grey.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: 0.0,
                            child: Container(
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: (screenWidth * 0.04).clamp(12.0, 20.0)),
                  // Word Puzzle below header
                  _buildWordPuzzle(color),
                  SizedBox(height: (screenWidth * 0.04).clamp(12.0, 20.0)),
              // Grid Level Layout (10 levels)
              Expanded(
                child: SingleChildScrollView(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final screenWidth = MediaQuery.of(context).size.width;
                          // Responsive grid: 2 columns for small screens, 3 for medium, 4 for large
                          final crossAxisCount = screenWidth < 400 ? 2 : screenWidth < 600 ? 3 : 4;
                          final spacing = (screenWidth * 0.04).clamp(12.0, 20.0);
                          
                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: crossAxisCount,
                              crossAxisSpacing: spacing,
                              mainAxisSpacing: spacing,
                              childAspectRatio: 1.0,
                            ),
                            itemCount: 10,
                            itemBuilder: (context, index) {
                              final level = index + 1;
                              // Use FutureBuilder to read fresh data from SharedPreferences
                              return FutureBuilder<Map<String, bool>>(
                                future: Future.wait([
                                  _isLevelUnlocked(level),
                                  _isLevelCompleted(level),
                                  _isLevelFailed(level),
                                ]).then((results) => {
                                  'unlocked': results[0],
                                  'completed': results[1],
                                  'failed': results[2],
                                }),
                                builder: (context, snapshot) {
                                  final isUnlocked = snapshot.data?['unlocked'] ?? (level == 1);
                                  final isCompleted = snapshot.data?['completed'] ?? false;
                                  return _buildLevelBox(
                                    level,
                                    isUnlocked: isUnlocked,
                                    isCompleted: isCompleted,
                                  );
                                },
                              );
                            },
                          );
                        },
                      ),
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
    );
  }

  void _showInstructionsDialog(BuildContext context, Color color) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.9,
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          padding: const EdgeInsets.all(20),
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
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color, width: 2),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'ALPHA STAGE: COEFFICIENT CHALLENGE',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'THE WIZARD\'S DOOR',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'This stage focuses on identifying the coefficient in algebraic terms and expressions. Players learn to recognize the numerical value that multiplies the variable (e.g., in 7x, the coefficient is 7). If no number appears, the coefficient is understood to be 1 or –1.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Objective:',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Correctly identify the coefficient in each expression to "charge the wizard\'s seal" and unlock the enchanted door, allowing you to advance through the puzzles and uncover letters of the PUZZLE WORD.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Problem Rule (Identifying Coefficients):',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'You must choose the number attached to the variable. This number tells how many times the variable is multiplied.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '• In 6x, the coefficient is 6',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        '• In –x², the coefficient is –1',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        '• In 4x² – 2x, the coefficient of x² is 4',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Gameplay:',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '• A term or expression appears (e.g., "What is the coefficient of x in 12x – 1?").',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        '• Select the correct coefficient from the provided choices to activate the wizard\'s seal.',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        '• Every correct answer reveals a piece of the PUZZLE WORD.',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Win Condition:',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Break the enchantment by completing all coefficient challenges and revealing the full PUZZLE WORD to open the Wizard\'s Door and finish the Alpha Stage.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: color,
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                    child: const Text(
                      'Got it!',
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


