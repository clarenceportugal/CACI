import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart'; // Import CaciColors from main.dart
import 'beta_level_screen.dart';

class BetaPage extends StatefulWidget {
  final int initialLives;
  final int initialHints;
  final int totalStars;
  final Function(int lives, int hints)? onStateChanged;
  final Function(int stars)? onStarsChanged;
  
  const BetaPage({
    super.key,
    this.initialLives = 30,
    this.initialHints = 3,
    this.totalStars = 0,
    this.onStateChanged,
    this.onStarsChanged,
  });

  @override
  State<BetaPage> createState() => _BetaPageState();
}

class _BetaPageState extends State<BetaPage> with WidgetsBindingObserver {
  late int _lives;
  late int _hints;
  int _countdownSeconds = 0;
  late int _totalStars;
  Timer? _countdownTimer;
  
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
      // Force rebuild to update UI immediately (including word puzzle)
      if (mounted) {
        setState(() {
          // Force word puzzle to refresh by triggering rebuild
        });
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
  
  // Check if instructions should be shown (first time only)
  Future<void> _checkAndShowInstructions() async {
    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final hasSeenInstructions = prefs.getBool('beta_instructions_seen') ?? false;
    
    if (!hasSeenInstructions) {
      final color = CaciColors.goldBrown;
      _showInstructionsDialog(context, color);
      await prefs.setBool('beta_instructions_seen', true);
    }
  }
  
  // Initialize and validate level status data (no longer caches, just validates)
  Future<void> _loadLevelStatus() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Check if this is first install - if instructions haven't been seen, clear ALL beta data
    final hasSeenInstructions = prefs.getBool('beta_instructions_seen') ?? false;
    if (!hasSeenInstructions) {
      // First install - clear ALL beta-related data to ensure fresh start
      for (int i = 1; i <= 15; i++) {
        await prefs.remove('beta_level_${i}_unlocked');
        await prefs.remove('beta_level_${i}_completed');
        await prefs.remove('beta_level_${i}_failed');
      }
    } else {
      // Not first install, but ensure unlock logic is correct
      // If level 1 is not completed, clear unlock flags for levels 2+
      final level1Completed = prefs.getBool('beta_level_1_completed') ?? false;
      if (!level1Completed) {
        for (int i = 2; i <= 15; i++) {
          await prefs.remove('beta_level_${i}_unlocked');
        }
      }
    }
    
    // No longer need to cache - data is read directly from SharedPreferences via FutureBuilder
    // Just trigger a rebuild to refresh UI
    if (mounted) {
      setState(() {});
    }
  }
  
  // Get level status directly from SharedPreferences (like word puzzle)
  Future<bool> _isLevelCompleted(int level) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('beta_level_${level}_completed') ?? false;
  }
  
  // Get level unlock status directly from SharedPreferences
  Future<bool> _isLevelUnlocked(int level) async {
    final prefs = await SharedPreferences.getInstance();
    if (level == 1) {
      // Level 1 is unlocked ONLY if Alpha is completed (all 10 levels)
      // Check if all Alpha levels are completed
      bool allAlphaCompleted = true;
      for (int alphaLevel = 1; alphaLevel <= 10; alphaLevel++) {
        if (!(prefs.getBool('alpha_level_${alphaLevel}_completed') ?? false)) {
          allAlphaCompleted = false;
          break;
        }
      }
      return allAlphaCompleted;
    } else {
      // Level is unlocked ONLY if previous level is completed
      final prevCompleted = prefs.getBool('beta_level_${level - 1}_completed') ?? false;
      return prevCompleted;
    }
  }

  // Get level failed status directly from SharedPreferences
  Future<bool> _isLevelFailed(int level) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('beta_level_${level}_failed') ?? false;
  }

  // Get collected letters for word puzzle
  Future<String> _getCollectedLetters() async {
    final prefs = await SharedPreferences.getInstance();
    const wordPuzzle = 'COEFFICIENT'; // 11 letters
    final letters = prefs.getString('beta_word_puzzle_slots') ??
        List.filled(wordPuzzle.length, ' ').join();
    return letters;
  }

  // Build word puzzle display widget
  Widget _buildWordPuzzle(Color color) {
    const wordPuzzle = 'COEFFICIENT';
    final borderColor = color.withOpacity(0.6);
    
    return FutureBuilder<String>(
      future: _getCollectedLetters(),
      builder: (context, snapshot) {
        // Get letters from snapshot or default to empty
        String lettersString = snapshot.data ?? 
            List.filled(wordPuzzle.length, ' ').join();
        
        // Ensure correct length
        if (lettersString.length != wordPuzzle.length) {
          lettersString = List.filled(wordPuzzle.length, ' ').join();
        }
        
        final letters = lettersString.split('');
        final targetLength = wordPuzzle.length;
        
        // Make responsive - calculate box size to fit in one line on small screens
        final screenWidth = MediaQuery.of(context).size.width;
        final margin = (screenWidth * 0.02).clamp(8.0, 16.0);
        final padding = (screenWidth * 0.02).clamp(8.0, 16.0);
        final availableWidth = screenWidth - (margin * 2) - (padding * 2) - 4; // Account for borders
        final spacing = (screenWidth * 0.01).clamp(3.0, 6.0);
        // Calculate max box size to fit all boxes in one line
        final maxBoxSize = ((availableWidth - (spacing * (targetLength - 1))) / targetLength).clamp(20.0, 32.0);
        final boxSize = maxBoxSize;
        final fontSize = (boxSize * 0.5).clamp(10.0, 14.0);
        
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
                    fontSize: (screenWidth * 0.03).clamp(12.0, 16.0),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < targetLength; i++)
                        Padding(
                          padding: EdgeInsets.only(
                            right: i < targetLength - 1 ? spacing : 0,
                          ),
                          child: Container(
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
                                    ? letters[i].toUpperCase() 
                                    : ' ',
                                style: TextStyle(
                                  color: (i < letters.length && letters[i].trim().isNotEmpty)
                                      ? Colors.white 
                                      : Colors.transparent,
                                  fontSize: fontSize,
                                  fontWeight: FontWeight.bold,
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
        );
      },
    );
  }

  Future<void> _restoreCountdown() async {
    final prefs = await SharedPreferences.getInstance();
    final countdownStartTimeString = prefs.getString('energy_countdown_start_time');
    
    if (countdownStartTimeString != null) {
      final countdownStartTime = DateTime.parse(countdownStartTimeString);
      final now = DateTime.now();
      final elapsedSeconds = now.difference(countdownStartTime).inSeconds;
      const totalCountdownSeconds = 600; // 10 minutes
      
      final savedLives = prefs.getInt('energy_lives') ?? _lives;
      _lives = savedLives;
      
      final livesGained = (elapsedSeconds ~/ totalCountdownSeconds) * 10;
      
      if (livesGained > 0) {
        _lives = (_lives + livesGained).clamp(0, 30);
        _countdownSeconds = 0;
        
        if (_lives < 30) {
          final remainingSeconds = elapsedSeconds % totalCountdownSeconds;
          if (remainingSeconds < totalCountdownSeconds) {
            _countdownSeconds = totalCountdownSeconds - remainingSeconds;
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
        _countdownSeconds = totalCountdownSeconds - elapsedSeconds;
        if (_countdownSeconds > 0) {
          await prefs.setInt('energy_lives', _lives);
          _startCountdownFromRemaining();
        } else {
          _lives = (_lives + 10).clamp(0, 30);
          _countdownSeconds = 0;
          await prefs.remove('energy_countdown_start_time');
          if (_lives < 30) {
            _startCountdownIfNeeded();
          }
        }
      }
      
      widget.onStateChanged?.call(_lives, _hints);
    } else {
      _startCountdownIfNeeded();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _saveCountdownStartTime();
    super.dispose();
  }

  void _startCountdownIfNeeded() {
    if (_lives < 30 && _countdownSeconds == 0) {
      _countdownSeconds = 600; // 10 minutes = 600 seconds
      _saveCountdownStartTime();
      // Schedule notification when timer completes
      scheduleEnergyRestorationNotification(Duration(seconds: _countdownSeconds));
      _startCountdownTimer();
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
          _lives = (_lives + 10).clamp(0, 30);
          _countdownSeconds = 0;
          timer.cancel();
          _clearCountdownStartTime();
          // Cancel notification since timer completed
          cancelEnergyRestorationNotification();
          widget.onStateChanged?.call(_lives, _hints);
          if (_lives < 30) {
            _startCountdownIfNeeded();
          }
        }
      });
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
        _clearCountdownStartTime();
        _startCountdownIfNeeded();
      });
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

  @override
  Widget build(BuildContext context) {
    final Color color = CaciColors.goldBrown;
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
        title: LayoutBuilder(
          builder: (context, constraints) {
            return Row(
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
          );
        },
      ),
      centerTitle: true,
    ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withOpacity(0.1),
              CaciColors.beige,
            ],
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
                                Icons.sailing,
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
                                    'Beta Stage',
                                    style: TextStyle(
                                      fontSize: titleFontSize,
                                      fontWeight: FontWeight.bold,
                                      color: CaciColors.navyBlue,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  SizedBox(height: (screenWidth * 0.015).clamp(4.0, 8.0)),
                                  Text(
                                    'Defend Ship • 15 Challenges',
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
                  SizedBox(height: (screenWidth * 0.06).clamp(20.0, 28.0)),
                  // Word Puzzle below header
                  _buildWordPuzzle(color),
                  SizedBox(height: (screenWidth * 0.06).clamp(20.0, 28.0)),
              // Level Grid
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final screenWidth = MediaQuery.of(context).size.width;
                    // Responsive grid: 2 columns for small screens, 3 for medium, 4 for large
                    final crossAxisCount = screenWidth < 400 ? 2 : screenWidth < 600 ? 3 : 4;
                    final spacing = (screenWidth * 0.04).clamp(12.0, 20.0);
                    
                    return GridView.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: spacing,
                        mainAxisSpacing: spacing,
                        childAspectRatio: 1,
                      ),
                      itemCount: 15,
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
                            final isFailed = snapshot.data?['failed'] ?? false;
                            return _buildLevelBox(level, isUnlocked: isUnlocked, isCompleted: isCompleted, isFailed: isFailed);
                          },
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
        ),
      ),
    );
  }

  Widget _buildLevelBox(int level, {required bool isUnlocked, required bool isCompleted, required bool isFailed}) {
    final Color mainColor = CaciColors.goldBrown;
    final Color levelColor = isFailed
        ? Colors.red.shade700
        : isCompleted 
        ? mainColor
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
            final result = await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => BetaLevelScreen(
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
                ),
              ),
            );
            if (mounted) {
              WidgetsBinding.instance.addPostFrameCallback((_) async {
                if (mounted) {
                  setState(() {});
                  await _loadLevelStatus();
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
              color: isFailed
                  ? Colors.red.shade50
                  : isCompleted 
                  ? levelColor
                  : isUnlocked 
                      ? Colors.white
                      : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: isFailed
                    ? Colors.red.shade700
                    : isCompleted 
                    ? levelColor
                    : isUnlocked 
                        ? levelColor.withOpacity(0.3)
                        : Colors.grey.shade300,
                width: (screenWidth * 0.006).clamp(2.0, 3.0),
              ),
                          boxShadow: [
            if (isFailed)
              BoxShadow(
                color: Colors.red.withOpacity(0.3),
                blurRadius: 12,
                offset: const Offset(0, 4),
              )
            else if (isCompleted)
              BoxShadow(
                color: levelColor.withOpacity(0.3),
                blurRadius: 12,
                offset: const Offset(0, 4),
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
            if (isFailed)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(borderRadius),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.red.shade700,
                        Colors.red.shade800,
                      ],
                    ),
                  ),
                ),
              )
            else if (isCompleted)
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
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      'LEVEL',
                      style: TextStyle(
                        fontSize: labelFontSize,
                        fontWeight: FontWeight.w600,
                        color: isFailed
                            ? Colors.white.withOpacity(0.9)
                            : isCompleted 
                            ? Colors.white.withOpacity(0.9)
                            : isUnlocked 
                                ? levelColor.withOpacity(0.6)
                                : Colors.grey.shade500,
                        letterSpacing: 2,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                  SizedBox(height: (screenWidth * 0.01).clamp(2.0, 5.0)),
                  Flexible(
                    child: Text(
                      '$level',
                      style: TextStyle(
                        fontSize: levelFontSize,
                        fontWeight: FontWeight.bold,
                        color: isFailed
                            ? Colors.white
                            : isCompleted 
                            ? Colors.white
                            : isUnlocked 
                                ? levelColor
                                : Colors.grey.shade400,
                        height: 1,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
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
                      : isUnlocked
                          ? levelColor.withOpacity(0.1)
                          : Colors.grey.shade200,
                  shape: BoxShape.circle,
                  border: isCompleted 
                      ? Border.all(color: Colors.white.withOpacity(0.4), width: (screenWidth * 0.005).clamp(1.5, 2.5))
                      : null,
                ),
                child: Icon(
                  isFailed
                      ? Icons.close_rounded
                      : isCompleted 
                      ? Icons.check_rounded
                      : isUnlocked
                          ? Icons.sailing
                          : Icons.lock,
                  color: isFailed
                      ? Colors.white
                      : isCompleted 
                      ? Colors.white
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
                        'BETA STAGE: ALGEBRAIC EXPRESSION',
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
                  'DEFEND SHIP!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'This stage is a problem-solving game focused on factoring algebraic expressions (trinomials) to defend your ship from enemy attacks.',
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
                  'Correctly factor the trinomials presented on the Question Scroll to successfully defend your ship and prevent its Health (Ship Health 99%) from reaching 0.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Problem Rule (Factoring Trinomials):',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'You must find the two binomials that multiply together (expand) to equal the trinomial on the scroll.',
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
                        '• The Expression: The question presents a trinomial algebraic expression (e.g., x² + 5x + 6).',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        '• The Answer: You must choose the correct factored form (e.g., (x+2)(x+3)).',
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
                        '• A factoring question appears on the scroll.',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        '• Select one of the multiple-choice options (the possible factored forms).',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        '• Correct Answer (Successful Defense): The ship successfully defends, the text "CORRECT: FIRE" is displayed, and your SCORE increases.',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        '• Incorrect Answer (Ship Damaged): The ship takes damage, and your SHIP HEALTH percentage decreases.',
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
                  'Successfully answer enough questions (survive the wave of attacks) to maintain your ship\'s health and complete the Beta Stage.',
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


