import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart'; // Import CaciColors from main.dart
import 'gamma_level_screen.dart';

class GammaPage extends StatefulWidget {
  final int initialLives;
  final int initialHints;
  final int totalStars;
  final Function(int lives, int hints)? onStateChanged;
  final Function(int stars)? onStarsChanged;
  
  const GammaPage({
    super.key,
    this.initialLives = 30,
    this.initialHints = 3,
    this.totalStars = 0,
    this.onStateChanged,
    this.onStarsChanged,
  });

  @override
  State<GammaPage> createState() => _GammaPageState();
}

class _GammaPageState extends State<GammaPage> with WidgetsBindingObserver {
  late int _lives;
  late int _hints;
  int _countdownSeconds = 0;
  late int _totalStars;
  Timer? _countdownTimer;

  // No need for cache maps since we use FutureBuilder to read fresh data
  
  // Key to force FutureBuilder refresh for word puzzle
  int _wordPuzzleRefreshKey = 0;

  void _handleStateChanged(int lives, int hints) {
    setState(() {
      _lives = lives;
      _hints = hints;
    });
    widget.onStateChanged?.call(lives, hints);
  }

  // Removed _markLevelCompleted and _markLevelFailed - level screens handle saving to SharedPreferences directly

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
    final hasSeenInstructions = prefs.getBool('gamma_instructions_seen') ?? false;
    
    if (!hasSeenInstructions) {
      final color = CaciColors.lightBlue;
      _showInstructionsDialog(context, color);
      await prefs.setBool('gamma_instructions_seen', true);
    }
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Reload level status when app comes back to foreground
    if (state == AppLifecycleState.resumed) {
      _refreshOnReturn();
    }
  }

  // Refresh level status and word puzzle when returning to this page
  Future<void> _refreshOnReturn() async {
    if (!mounted) return;
    await _loadLevelStatus();
    // Force rebuild to update word puzzle and level status
    if (mounted) {
      setState(() {
        _wordPuzzleRefreshKey++; // Force FutureBuilder to rebuild
      });
    }
  }
  
  // Initialize and validate level status data (no longer caches, just validates)
  Future<void> _loadLevelStatus() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Check if this is first install - if instructions haven't been seen, clear ALL gamma data
    final hasSeenInstructions = prefs.getBool('gamma_instructions_seen') ?? false;
    if (!hasSeenInstructions) {
      // First install - clear ALL gamma-related data to ensure fresh start
      for (int i = 1; i <= 20; i++) {
        await prefs.remove('gamma_level_${i}_unlocked');
        await prefs.remove('gamma_level_${i}_completed');
        await prefs.remove('gamma_level_${i}_failed');
      }
    } else {
      // Not first install, but ensure unlock logic is correct
      // If level 1 is not completed, clear unlock flags for levels 2+
      final level1Completed = prefs.getBool('gamma_level_1_completed') ?? false;
      if (!level1Completed) {
        for (int i = 2; i <= 20; i++) {
          await prefs.remove('gamma_level_${i}_unlocked');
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
    return prefs.getBool('gamma_level_${level}_completed') ?? false;
  }
  
  // Get level unlock status directly from SharedPreferences
  Future<bool> _isLevelUnlocked(int level) async {
    final prefs = await SharedPreferences.getInstance();
    if (level == 1) {
      // Level 1 is unlocked ONLY if Beta is completed (all 15 levels)
      // Check if all Beta levels are completed
      bool allBetaCompleted = true;
      for (int betaLevel = 1; betaLevel <= 15; betaLevel++) {
        if (!(prefs.getBool('beta_level_${betaLevel}_completed') ?? false)) {
          allBetaCompleted = false;
          break;
        }
      }
      return allBetaCompleted;
    } else {
      // Level is unlocked ONLY if previous level is completed
      final prevCompleted = prefs.getBool('gamma_level_${level - 1}_completed') ?? false;
      return prevCompleted;
    }
  }

  // Get level failed status directly from SharedPreferences
  Future<bool> _isLevelFailed(int level) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('gamma_level_${level}_failed') ?? false;
  }

  // Get collected letters for word puzzle
  Future<String> _getCollectedLetters() async {
    final prefs = await SharedPreferences.getInstance();
    const wordPuzzle = 'COMMONFACTOR'; // 12 letters
    final letters = prefs.getString('gamma_word_puzzle_slots') ??
        List.filled(wordPuzzle.length, ' ').join();
    return letters;
  }

  // Build word puzzle display widget
  Widget _buildWordPuzzle(Color color) {
    const wordPuzzle = 'COMMONFACTOR';
    final borderColor = color.withOpacity(0.6);
    
    return FutureBuilder<String>(
      key: ValueKey<int>(_wordPuzzleRefreshKey), // Force rebuild when key changes
      future: _getCollectedLetters(),
      builder: (context, snapshot) {
        final letters = snapshot.data ?? 
            List.filled(wordPuzzle.length, ' ').join();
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
    final Color color = CaciColors.lightBlue;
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
        title: SizedBox(
          width: double.infinity,
          child: Row(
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
                                Icons.psychology,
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
                                    'Gamma Stage',
                                    style: TextStyle(
                                      fontSize: titleFontSize,
                                      fontWeight: FontWeight.bold,
                                      color: CaciColors.navyBlue,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  SizedBox(height: (screenWidth * 0.015).clamp(4.0, 8.0)),
                                  Text(
                                    'Match the Pairs • 20 Challenges',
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
                  _buildWordPuzzle(CaciColors.lightBlue),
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
                      itemCount: 20,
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
    final Color mainColor = CaciColors.lightBlue;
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
        final levelFontSize = (screenWidth * 0.06).clamp(24.0, 40.0);
        final labelFontSize = (screenWidth * 0.02).clamp(8.0, 12.0);
        final iconSize = (screenWidth * 0.05).clamp(20.0, 32.0);
        final borderRadius = (screenWidth * 0.035).clamp(12.0, 18.0);
        final iconContainerSize = (screenWidth * 0.06).clamp(24.0, 36.0);
        
        return GestureDetector(
          onTap: isUnlocked ? () async {
            final result = await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => GammaLevelScreen(
                  level: level,
                  lives: _lives,
                  hints: _hints,
                  onStateChanged: _handleStateChanged,
                  onStarsChanged: (stars) {
                    setState(() {
                      _totalStars = stars;
                    });
                    widget.onStarsChanged?.call(stars);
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
              color: isCompleted 
                  ? levelColor
                  : isUnlocked 
                      ? Colors.white
                      : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: isCompleted 
                    ? levelColor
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
                          : isUnlocked 
                              ? levelColor.withOpacity(0.6)
                              : Colors.grey.shade500,
                      letterSpacing: 2,
                    ),
                  ),
                  SizedBox(height: (screenWidth * 0.015).clamp(4.0, 8.0)),
                  Text(
                    '$level',
                    style: TextStyle(
                      fontSize: levelFontSize,
                      fontWeight: FontWeight.bold,
                      color: isCompleted 
                          ? Colors.white
                          : isUnlocked 
                              ? levelColor
                              : Colors.grey.shade400,
                      height: 1,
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
                  isCompleted 
                      ? Icons.check_rounded
                      : isUnlocked
                          ? Icons.psychology
                          : Icons.lock,
                  color: isCompleted 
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
                      child: SizedBox.shrink(), // Removed text
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'MATCH THE PAIRS!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'This is a memory match game focused on factoring the Greatest Common Factor (GCF).',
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
                  'The goal is to find 6 matching pairs (12 cards total) that represent an equivalent algebraic expression.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Matching Rule (Common Factor):',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'A pair consists of one card with an expanded expression and one card with its factored form (by taking out the Greatest Common Factor, or GCF).',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Factoring Example: The card with 4x² - 16x would match a card with its factored form, 4x(x - 4).',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                    height: 1.5,
                    fontStyle: FontStyle.italic,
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
                        '• Tap two face-down cards to reveal them.',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        '• If they are an equivalent factored/expanded pair, they are matched and removed (or stay face-up).',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        '• If they do not match, they flip back over, and you must remember their positions.',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      Text(
                        '• This is random - if you make a mistake, a different memory game will appear next.',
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
                  'Find all 6 pairs before the timer runs out.',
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


