// Base class for question-based level screens
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/game_questions.dart';

abstract class BaseQuestionScreen extends StatefulWidget {
  final int level;
  final int lives;
  final int hints;
  final Function(int lives, int hints)? onStateChanged;
  
  const BaseQuestionScreen({
    super.key,
    required this.level,
    this.lives = 3,
    this.hints = 3,
    this.onStateChanged,
  });
}

abstract class BaseQuestionScreenState<T extends BaseQuestionScreen> extends State<T> {
  int? _selectedAnswer;
  bool _isAnswered = false;
  bool _showFeedback = false;
  String? _feedbackMessage;
  bool _isCorrect = false;
  String? _rewardLetter;
  
  Question get currentQuestion;
  String get stageName;
  Color get stageColor;
  
  @override
  void initState() {
    super.initState();
  }
  
  void _selectAnswer(int index) {
    if (_isAnswered) return;
    
    setState(() {
      _selectedAnswer = index;
      _isAnswered = true;
      _isCorrect = index == currentQuestion.correctAnswer;
      _rewardLetter = currentQuestion.rewardLetter;
      
      if (_isCorrect) {
        _playCorrectSound();
        _feedbackMessage = _getCorrectFeedback();
        _handleCorrectAnswer();
      } else {
        _playWrongSound();
        _feedbackMessage = _getWrongFeedback();
        _handleWrongAnswer();
      }
      _showFeedback = true;
    });
    
    // Auto-advance after showing feedback
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        _handleNext();
      }
    });
  }
  
  void _handleCorrectAnswer() {
    // Save reward letter if any
    if (_rewardLetter != null) {
      _saveRewardLetter(_rewardLetter!);
    }
  }
  
  void _handleWrongAnswer() {
    // Handle wrong answer (e.g., deduct lives)
  }
  
  void _handleNext() {
    // Override in subclasses
  }
  
  String _getCorrectFeedback() {
    return "Correct! Great job!";
  }
  
  String _getWrongFeedback() {
    return "Incorrect. The correct answer is ${_getAnswerLabel(currentQuestion.correctAnswer)}.";
  }
  
  String _getAnswerLabel(int index) {
    return String.fromCharCode(65 + index); // A, B, C, D
  }
  
  Future<void> _saveRewardLetter(String letter) async {
    final prefs = await SharedPreferences.getInstance();
    final stageKey = '${stageName.toLowerCase()}_word_puzzle';
    final currentWord = prefs.getString(stageKey) ?? '';
    final newWord = currentWord + letter;
    await prefs.setString(stageKey, newWord);
  }
  
  void _playCorrectSound() {
    // Implement sound
  }
  
  void _playWrongSound() {
    // Implement sound
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: stageColor.withOpacity(0.1),
      appBar: AppBar(
        backgroundColor: stageColor,
        title: Text('$stageName - Level ${widget.level}'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Question
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      currentQuestion.question,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 40),
                    // Options
                    ...currentQuestion.options.asMap().entries.map((entry) {
                      final index = entry.key;
                      final option = entry.value;
                      final isSelected = _selectedAnswer == index;
                      final isCorrect = index == currentQuestion.correctAnswer;
                      
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: ElevatedButton(
                          onPressed: () => _selectAnswer(index),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isAnswered
                                ? (isCorrect ? Colors.green : (isSelected ? Colors.red : Colors.grey))
                                : (isSelected ? stageColor : Colors.white),
                            foregroundColor: _isAnswered
                                ? Colors.white
                                : (isSelected ? Colors.white : Colors.black),
                            minimumSize: const Size(double.infinity, 60),
                          ),
                          child: Text('${_getAnswerLabel(index)}. $option'),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            // Feedback
            if (_showFeedback)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _isCorrect ? Colors.green : Colors.red,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _feedbackMessage ?? '',
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

