// Game Questions Data for all stages

class Question {
  final String question;
  final List<String> options;
  final int correctAnswer; // Index of correct answer (0-3)
  final String? rewardLetter; // Letter for word puzzle reward

  Question({
    required this.question,
    required this.options,
    required this.correctAnswer,
    this.rewardLetter,
  });
}

class GameQuestions {
  // ALPHA STAGE - Coefficient Questions (10 levels)
  static List<Question> getAlphaQuestions() {
    return [
      Question(
        question: 'What is the coefficient of x in the term 18x?',
        options: ['A. 1', 'B. x', 'C. 18', 'D. 8'],
        correctAnswer: 2,
        rewardLetter: 'M', // Level 1: M
      ),
      Question(
        question: 'What is the coefficient of m² in the term 5m²?',
        options: ['A. m', 'B. 2', 'C. 5', 'D. m²'],
        correctAnswer: 2,
        rewardLetter: 'O', // Level 2: O
      ),
      Question(
        question: 'Identify the coefficient of z in the expression z - 10.',
        options: ['A. -10', 'B. 0', 'C. 1', 'D. z'],
        correctAnswer: 2,
        rewardLetter: 'N', // Level 3: N
      ),
      Question(
        question: 'In the term -r³, what is the coefficient of r³?',
        options: ['A. 3', 'B. r', 'C. -1', 'D. 1'],
        correctAnswer: 2,
        rewardLetter: 'O', // Level 4: O
      ),
      Question(
        question: 'What is the coefficient of y in the term -11y?',
        options: ['A. 11', 'B. 1', 'C. y', 'D. -11'],
        correctAnswer: 3,
        rewardLetter: 'M', // Level 5: M
      ),
      Question(
        question: 'In the expression 9p² + 4p - 1, what is the coefficient of the term p?',
        options: ['A. 9', 'B. 4', 'C. -1', 'D. p²'],
        correctAnswer: 1,
        rewardLetter: 'I', // Level 6: I
      ),
      Question(
        question: 'What is the coefficient of w in the term 3/4 w?',
        options: ['A. 3', 'B. 4', 'C. 3/4', 'D. w'],
        correctAnswer: 2,
        rewardLetter: 'A', // Level 7: A
      ),
      Question(
        question: 'Consider the expression -2k⁴ + 7k - 5. What is the coefficient of the term k⁴?',
        options: ['A. 4', 'B. -2', 'C. 7', 'D. -5'],
        correctAnswer: 1,
        rewardLetter: 'L', // Level 8: L
      ),
      Question(
        question: 'In the expression 10ab - a + 3, what is the coefficient of the term a?',
        options: ['A. 10', 'B. b', 'C. 1', 'D. -1'],
        correctAnswer: 3,
        rewardLetter: 'S', // Level 9: S
      ),
      Question(
        question: 'What is the coefficient of the xy term in the expression -6x² + 1/2 xy - 9y?',
        options: ['A. -6', 'B. ½', 'C. -9', 'D. 2'],
        correctAnswer: 1,
        rewardLetter: '!', // Level 10: !
      ),
    ];
  }

  // BETA STAGE - Trinomial Factoring Questions (15 levels)
  static List<Question> getBetaQuestions() {
    return [
      Question(
        question: 'A rogue wave is headed for the port side! You must factor the trinomial x² + 9x + 18 to find the correct coordinates for a defensive maneuver.',
        options: ['(x+6)(x+3)', '(x−6)(x−3)', '(x+3)(x+3)', '(x+9)(x+2)'],
        correctAnswer: 0,
        rewardLetter: 'C', // COEFFICIENT[0]
      ),
      Question(
        question: 'An enemy frigate is firing cannonballs! Factor the expression y² −10y+21 to aim your return fire.',
        options: ['(y−21)(y−1)', '(y+7)(y+3)', '(y−7)(y−3)', '(y+7)(y−3)'],
        correctAnswer: 2,
        rewardLetter: 'F', // Level 2: F (COEFFICIENT needs 2 F's)
      ),
      Question(
        question: 'A kraken has spotted you! To escape its grasp, factor the trinomial a²+3a−40.',
        options: ['(a+10)(a−4)', '(a+8)(a−5)', '(a−8)(a+5)', '(a+20)(a−2)'],
        correctAnswer: 1,
        rewardLetter: 'C', // Level 3: C (COEFFICIENT needs 2 C's)
      ),
      Question(
        question: 'You found a secret treasure map, but the coordinates are encrypted in this trinomial: m²−4m−12. Factor it to reveal the X!',
        options: ['(m−6)(m+2)', '(m−4)(m+3)', '(m−12)(m+1)', '(m+6)(m−2)'],
        correctAnswer: 0,
        rewardLetter: 'F', // Level 4: F
      ),
      Question(
        question: 'A sea serpent is trying to pull you under! Factor x² −14x+49 to engage the emergency sail speed.',
        options: ['(x−7)(x−7)', '(x+7)(x+7)', '(x−1)(x−49)', '(x−7)(x+7)'],
        correctAnswer: 0,
        rewardLetter: 'I', // Level 5: I (COEFFICIENT needs 2 I's)
      ),
      Question(
        question: 'You\'ve been boarded! You need the completely factored form of 4x² +12x−40 to activate the defensive shield.',
        options: ['4(x+5)(x−2)', '2(2x² +6x−20)', '4(x+10)(x−1)', '4(x−5)(x+2)'],
        correctAnswer: 0,
        // No reward letter for level 6 (one of 4 levels with no letter)
      ),
      Question(
        question: 'A massive wave is coming! You need the simplified factored form of 5a²−20a−60 to stabilize the ship.',
        options: ['5(a−4)(a+3)', '5(a−12)(a+1)', '5(a−6)(a−1)', '5(a−6)(a+2)'],
        correctAnswer: 0,
        rewardLetter: 'E', // Level 7: E (COEFFICIENT needs 2 E's)
      ),
      Question(
        question: 'The powder magazine is damp! Factor 2y²+14y+24 completely to dry the gunpowder.',
        options: ['2(y+6)(y+1)', '2(y+12)(y+1)', '2(y+4)(y+3)', '4(y+3)(y+2)'],
        correctAnswer: 3,
        rewardLetter: 'E', // Level 8: E
      ),
      Question(
        question: 'Factor the trinomial 3x²+16x+5 to find the velocity settings for a fast escape. (No GCF)',
        options: ['(3x+5)(x+3)', '(3x+5)(x+1)', '(3x+1)(x+5)', '(x+1)(3x+5)'],
        correctAnswer: 2,
        rewardLetter: 'O', // Level 9: O
      ),
      Question(
        question: 'Factor 5x² −17x+6 to set the course for a safe harbor. (No GCF)',
        options: ['(5x−3)(x−2)', '(5x−2)(x−3)', '(5x+2)(x+3)', '(5x−6)(x−1)'],
        correctAnswer: 2,
        rewardLetter: 'I', // Level 10: I
      ),
      Question(
        question: 'A massive sea creature is attacking the rudder! Factor the trinomial 2x²+9x−5 to fix the steering mechanism.',
        options: ['(2x+1)(x−5)', '(2x−1)(x+5)', '(x−1)(2x+5)', '(2x+5)(x−1)'],
        correctAnswer: 1,
        // No reward letter for level 11 (one of 4 levels with no letter)
      ),
      Question(
        question: 'The anchor chain is stuck! Factor 3x²−11x+6 to engage the emergency chain release.',
        options: ['(x−3)(3x−2)', '(3x−6)(x−1)', '(3x−1)(x−6)', '(3x−2)(x−3)'],
        correctAnswer: 1,
        rewardLetter: 'N', // Level 12: N
      ),
      Question(
        question: 'Enemy spotters are closing in! Factor 4a²−8a+3 to set a diversionary flare. (No GCF)',
        options: ['(4a−3)(a−1)', '(2a−3)(2a−1)', '(2a−3)(2a+1)', '(4a−1)(a−3)'],
        correctAnswer: 1,
        // No reward letter for level 13 (one of 4 levels with no letter)
      ),
      Question(
        question: 'The ship\'s food stores are low! Factor 9z²+30z+25 to reveal the location of hidden provisions.',
        options: ['9(z+5)(z+5)', '(3z+5)(3z+5)', '(3z+1)(3z+25)', '(9z+5)(z+5)'],
        correctAnswer: 1,
        // No reward letter for level 14 (one of 4 levels with no letter)
      ),
      Question(
        question: 'Final challenge! Factor the trinomial x²+7x+12 to complete your journey.',
        options: ['(x+3)(x+4)', '(x+2)(x+6)', '(x+1)(x+12)', '(x+5)(x+2)'],
        correctAnswer: 0,
        rewardLetter: 'T', // Level 15: T (last level always has letter)
      ),
    ];
  }

  // DELTA STAGE - Algebraic Identities (30 levels)
  static List<Question> getDeltaQuestions() {
    return [
      Question(
        question: 'The energy differential of an antimatter reaction is 4x² - 25. Factor the energy components to find the stable output.',
        options: ['(2x-5)²', '(4x-5)(x+5)', '(2x-5)(2x+5)', '(4x-25)(x+1)'],
        correctAnswer: 2,
      ),
      Question(
        question: 'The stellar stability index of a planet is 4w² + 4w + 1. Factor the index to find the stability factors.',
        options: ['(2w+1)(2w-1)', '(4w+1)(w+1)', '(2w+1)²', '(4w+1)²'],
        correctAnswer: 2,
      ),
      Question(
        question: 'The final fusion reactor capacity is 54x³ - 2y³. Factor this completely (Hint: factor the GCF first).',
        options: ['2(3x-y)(9x²+3xy+y²)', '2(3x-y)(9x²-3xy+y²)', '2(27x³-y³)', '2(3x+y)(9x²-3xy+y²)'],
        correctAnswer: 1,
      ),
      Question(
        question: 'The mass defect calculation is 8a³ - 27. Factor the calculation to find the component expressions.',
        options: ['(2a-3)(4a² + 6a + 9)', '(2a+3)(4a² - 6a + 9)', '(8a-3)(a²+27)', '(2a-3)(4a² - 6a + 9)'],
        correctAnswer: 0,
      ),
      Question(
        question: 'The complexity of the power output formula is y⁴ - 8y² + 16. Factor this completely.',
        options: ['(y²-4)²', '(y²+4)²', '(y-2)²(y+2)²', '(y²-4)(y+4)'],
        correctAnswer: 0,
      ),
      Question(
        question: 'A newly synthesized cosmic material has a density factor of x³ + 27. Factor the density components.',
        options: ['(x+3)(x² - 3x + 9)', '(x+3)(x² + 3x + 9)', '(x-3)(x² + 3x + 9)', '(x+3)³'],
        correctAnswer: 0,
      ),
      Question(
        question: 'The fuel capacity of a warp cell is x¹⁰ - 9. Factor this capacity into its primary Difference of Squares components.',
        options: ['(x⁵-3)(x⁵+3)', '(x⁵-9)(x⁵+1)', '(x¹⁰ -3)(x¹⁰+3)', '(x-3)(x⁹+3)'],
        correctAnswer: 0,
      ),
      Question(
        question: 'A cryogenic unit\'s temperature gradient is x³ - 1. Factor the gradient components to normalize the temperature.',
        options: ['(x-1)(x² + x + 1)', '(x-1)(x² - x + 1)', '(x+1)(x² - x + 1)', '(x-1)³'],
        correctAnswer: 0,
      ),
      Question(
        question: 'The orbital path density is modeled by x² + 14x + 49. Find the factored expression for the linear path.',
        options: ['(x+7)(x-7)', '(x+14)²', '(x+7)²', '(x+1)(x+49)'],
        correctAnswer: 2,
      ),
      Question(
        question: 'The fusion reactor capacity is 16a⁴ – b⁴. Factor this expression completely.',
        options: ['(4a²-b²)(4a²+b²)', '(2a-b)(2a+b)(4a²+b²)', '(4a-b)(4a+b)', '(2a²-b)(2a²+b)'],
        correctAnswer: 1,
      ),
      Question(
        question: 'The cosmic material structure is 16k² + 8k + 1. Find the single binomial factor that defines the structure.',
        options: ['(16k+1)²', '(4k+1)(4k-1)', '(8k+1)²', '(4k+1)²'],
        correctAnswer: 3,
      ),
      Question(
        question: 'The atmospheric pressure on a gas giant is a³ + 125. Factor the pressure components.',
        options: ['(a+5)(a² + 5a + 25)', '(a+5)(a² - 5a + 25)', '(a-5)(a² + 5a + 25)', '(a+25)(a²+5)'],
        correctAnswer: 1,
      ),
      Question(
        question: 'The complex trajectory path of a comet is 9p² - 42p + 49. Factor the rate into its simplest form.',
        options: ['(3p+7)²', '(3p-7)²', '(9p-7)(p-7)', '(3p-7)(3p+7)'],
        correctAnswer: 1,
      ),
      Question(
        question: 'The warp core stability formula is 8y³ + 1. Factor the stability formula to activate the core.',
        options: ['(2y+1)(4y² - 2y + 1)', '(2y-1)(4y² + 2y + 1)', '(2y+1)(4y² + 2y + 1)', '(8y+1)(y²-1)'],
        correctAnswer: 0,
      ),
      Question(
        question: 'The gravitational field\'s variance is 1 - 81r². Factor the variance components to stabilize the field.',
        options: ['(1-9r)(1+9r)', '(1-r)(1+81r)', '(9r-1)(9r+1)', '(1-9r)²'],
        correctAnswer: 0,
      ),
      Question(
        question: 'The orbital mechanics equation is z³ + 1000. Factor the equation components to plot the trajectory.',
        options: ['(z+10)(z² + 10z + 100)', '(z+10)(z² - 10z + 100)', '(z-10)(z² + 10z + 100)', '(z+100)(z²-10)'],
        correctAnswer: 1,
      ),
      Question(
        question: 'A nebula\'s ionization potential is 27m³ + 8. Factor the potential components to determine the energy output.',
        options: ['(3m+2)(9m² + 6m + 4)', '(3m+2)(9m² - 6m + 4)', '(3m-2)(9m² + 6m + 4)', '(3m+4)(9m² - 6m + 2)'],
        correctAnswer: 1,
      ),
      Question(
        question: 'The black hole singularity factor is 1000r³ - 1. Factor the singularity components for safe transit.',
        options: ['(10r-1)(100r² + 10r + 1)', '(100r-1)(10r²+10r+1)', '(10r+1)(100r² - 10r + 1)', '(10r-1)(100r² - 10r + 1)'],
        correctAnswer: 0,
      ),
      Question(
        question: 'The fuel capacity of a warp cell is x¹⁰ - 9. Factor this capacity into its primary Difference of Squares components.',
        options: ['(x⁵-3)(x⁵+3)', '(x⁵-9)(x⁵+1)', '(x¹⁰-3)(x¹⁰+3)', '(x-3)(x⁹+3)'],
        correctAnswer: 0,
      ),
      Question(
        question: 'The time dilation factor in a nebula is p⁶ - 1. Factor this expression completely.',
        options: ['(p²-1)(p⁴ + p² + 1)', '(p²+1)(p⁴ – p² + 1)', '(p-1)(p+1)', '(p³-1)(p³+1)'],
        correctAnswer: 3,
      ),
      Question(
        question: 'The escape velocity potential of a ship is 2x² - 72. Factor this completely (Hint: factor the GCF first).',
        options: ['2(x²-36)', '2(x-6)(x+6)', '(2x-12)(x+6)', '2(x-6)²'],
        correctAnswer: 1,
      ),
      Question(
        question: 'The black hole singularity factor is 1000r³ - 1. Factor the singularity components for safe transit.',
        options: ['(10r-1)(100r² + 10r + 1)', '(100r-1)(10r²+10r+1)', '(10r+1)(100r² - 10r + 1)', '(10r-1)(100r² - 10r + 1)'],
        correctAnswer: 0,
      ),
      Question(
        question: 'The error margin in a quantum computer is 36m² - 1. Factor the margin to find the two factors that define the error limit.',
        options: ['(6m-1)(6m+1)', '(6m-1)²', '(36m-1)(m+1)', '(6m)(6m-1)'],
        correctAnswer: 0,
      ),
      Question(
        question: 'The alien cloaking signal is a⁴ - 16. Factor this expression completely.',
        options: ['(a²-4)(a²+4)', '(a-4)(a+4)', '(a-2)²(a+2)²', '(a-2)(a+2)(a²+4)'],
        correctAnswer: 3,
      ),
      Question(
        question: 'A stealth field\'s signature is t² - 20t + 100. Factor this perfect square to find the core binomial component.',
        options: ['(t+10)²', '(t-10)(t+10)', '(t-20)(t+5)', '(t-10)²'],
        correctAnswer: 3,
      ),
      Question(
        question: 'The cross-sectional area of a time conduit is 16a² - 121b². Find the factored expressions for the conduit\'s internal path geometry.',
        options: ['(4a-11b)²', '(16a-b)(a+121b)', '(4a-11b)(4a+11b)', '(16a-121b)(a+b)'],
        correctAnswer: 2,
      ),
      Question(
        question: 'The starship\'s core displacement is 64k³ - 125. Factor the displacement components.',
        options: ['(4k-5)(16k² - 20k + 25)', '(4k-5)(16k² + 20k + 25)', '(4k+5)(16k² - 20k + 25)', '(64k-5)(k²+25)'],
        correctAnswer: 1,
      ),
      Question(
        question: 'The lunar gravity field is x³ + 3x² + 3x + 1. Factor this as a Perfect Cube Trinomial to find the stabilizing factor.',
        options: ['(x+1)(x²+1)', '(x+1)³', '(x-1)³', '(x+1)(x²+3x+1)'],
        correctAnswer: 1,
      ),
      Question(
        question: 'The mass defect calculation is 8a³ - 27. Factor the calculation to find the component expressions.',
        options: ['(2a-3)(4a² + 6a + 9)', '(2a+3)(4a² - 6a + 9)', '(8a-3)(a²+27)', '(2a-3)(4a² - 6a + 9)'],
        correctAnswer: 0,
      ),
      Question(
        question: 'The crystalline energy output of a Martian artifact is 125p³ + 64. Factor the output into its primary expressions.',
        options: ['(5p+4)(25p² + 20p + 16)', '(5p-4)(25p² + 20p + 16)', '(5p+4)(25p² - 20p + 16)', '(125p+8)(p²+8)'],
        correctAnswer: 2,
      ),
    ];
  }

  // GAMMA STAGE - Common Factor Memory Match Pairs (20 levels)
  // Each level has 6 pairs (12 cards) of expanded/factored expressions
  static List<List<Map<String, String>>> getGammaPairs() {
    return [
      // Level 1
      [
        {'expanded': '2x + 4', 'factored': '2(x + 2)'},
        {'expanded': '3y + 6', 'factored': '3(y + 2)'},
        {'expanded': '5a - 10', 'factored': '5(a - 2)'},
        {'expanded': '4x + 8', 'factored': '4(x + 2)'},
        {'expanded': 'x^2 + 3x', 'factored': 'x(x + 3)'},
        {'expanded': '6y - 9', 'factored': '3(2y - 3)'},
      ],
      // Level 2
      [
        {'expanded': '7y + 7', 'factored': '7(y + 1)'},
        {'expanded': '2a - 8', 'factored': '2(a - 4)'},
        {'expanded': '9x + 3', 'factored': '3(3x + 1)'},
        {'expanded': '4b - 20', 'factored': '4(b - 5)'},
        {'expanded': '5x - 15', 'factored': '5(x - 3)'},
        {'expanded': 'y^2 - 4y', 'factored': 'y(y - 4)'},
      ],
      // Level 3
      [
        {'expanded': '10x + 2', 'factored': '2(5x + 1)'},
        {'expanded': '7a - 21', 'factored': '7(a - 3)'},
        {'expanded': '4y + 12', 'factored': '4(y + 3)'},
        {'expanded': 'b^2 + 5b', 'factored': 'b(b + 5)'},
        {'expanded': '3x - 18', 'factored': '3(x - 6)'},
        {'expanded': '8a + 8', 'factored': '8(a + 1)'},
      ],
      // Level 4
      [
        {'expanded': '11x + 11', 'factored': '11(x + 1)'},
        {'expanded': '20y - 5', 'factored': '5(4y - 1)'},
        {'expanded': '4a + 24', 'factored': '4(a + 6)'},
        {'expanded': 'z^2 - 10z', 'factored': 'z(z - 10)'},
        {'expanded': '6b + 30', 'factored': '6(b + 5)'},
        {'expanded': '10x - 40', 'factored': '10(x - 4)'},
      ],
      // Level 5
      [
        {'expanded': '3y + 9', 'factored': '3(y + 3)'},
        {'expanded': '2x - 10', 'factored': '2(x - 5)'},
        {'expanded': 'a^2 + a', 'factored': 'a(a + 1)'},
        {'expanded': '5b + 25', 'factored': '5(b + 5)'},
        {'expanded': '4z - 8', 'factored': '4(z - 2)'},
        {'expanded': 'x^2 - 6x', 'factored': 'x(x - 6)'},
      ],
      // Level 6
      [
        {'expanded': '12x + 6', 'factored': '6(2x + 1)'},
        {'expanded': '5y - 30', 'factored': '5(y - 6)'},
        {'expanded': '9a + 9', 'factored': '9(a + 1)'},
        {'expanded': '2b + 14', 'factored': '2(b + 7)'},
        {'expanded': 'z^2 + 8z', 'factored': 'z(z + 8)'},
        {'expanded': '7c - 35', 'factored': '7(c - 5)'},
      ],
      // Level 7
      [
        {'expanded': '15y + 5', 'factored': '5(3y + 1)'},
        {'expanded': '6a - 24', 'factored': '6(a - 4)'},
        {'expanded': '3x + 21', 'factored': '3(x + 7)'},
        {'expanded': '4b - 16', 'factored': '4(b - 4)'},
        {'expanded': 'c^2 + 10c', 'factored': 'c(c + 10)'},
        {'expanded': '9z - 45', 'factored': '9(z - 5)'},
      ],
      // Level 8
      [
        {'expanded': '5x + 35', 'factored': '5(x + 7)'},
        {'expanded': '2y - 18', 'factored': '2(y - 9)'},
        {'expanded': '6a + 6', 'factored': '6(a + 1)'},
        {'expanded': '10b - 50', 'factored': '10(b - 5)'},
        {'expanded': 'c^2 + 12c', 'factored': 'c(c + 12)'},
        {'expanded': '3z + 15', 'factored': '3(z + 5)'},
      ],
      // Level 9
      [
        {'expanded': '2x + 12', 'factored': '2(x + 6)'},
        {'expanded': '4y - 28', 'factored': '4(y - 7)'},
        {'expanded': '7a + 7', 'factored': '7(a + 1)'},
        {'expanded': '5b - 40', 'factored': '5(b - 8)'},
        {'expanded': 'c^2 + 9c', 'factored': 'c(c + 9)'},
        {'expanded': '3z + 24', 'factored': '3(z + 8)'},
      ],
      // Level 10
      [
        {'expanded': '4x + 32', 'factored': '4(x + 8)'},
        {'expanded': '5y - 25', 'factored': '5(y - 5)'},
        {'expanded': '2a + 2', 'factored': '2(a + 1)'},
        {'expanded': '9b - 18', 'factored': '9(b - 2)'},
        {'expanded': 'c^2 + 7c', 'factored': 'c(c + 7)'},
        {'expanded': '3z + 12', 'factored': '3(z + 4)'},
      ],
      // Level 11
      [
        {'expanded': '8x + 16', 'factored': '8(x + 2)'},
        {'expanded': '5y - 25', 'factored': '5(y - 5)'},
        {'expanded': '3a^2 + 6a', 'factored': '3a(a + 2)'},
        {'expanded': '10b - 20', 'factored': '10(b - 2)'},
        {'expanded': '4z + 2', 'factored': '2(2z + 1)'},
        {'expanded': '12m - 18', 'factored': '6(2m - 3)'},
      ],
      // Level 12
      [
        {'expanded': '15x + 30', 'factored': '15(x + 2)'},
        {'expanded': '2y - 12', 'factored': '2(y - 6)'},
        {'expanded': '7a + 14', 'factored': '7(a + 2)'},
        {'expanded': 'b^2 - 9b', 'factored': 'b(b - 9)'},
        {'expanded': '6z - 24', 'factored': '6(z - 4)'},
        {'expanded': '18m + 9', 'factored': '9(2m + 1)'},
      ],
      // Level 13
      [
        {'expanded': '4x + 16', 'factored': '4(x + 4)'},
        {'expanded': '9y - 9', 'factored': '9(y - 1)'},
        {'expanded': '5a^3 + 5a^2', 'factored': '5a^2(a + 1)'},
        {'expanded': '20b + 10', 'factored': '10(2b + 1)'},
        {'expanded': '3z - 15', 'factored': '3(z - 5)'},
        {'expanded': '11m + 33', 'factored': '11(m + 3)'},
      ],
      // Level 14
      [
        {'expanded': '14x + 7', 'factored': '7(2x + 1)'},
        {'expanded': '6y - 30', 'factored': '6(y - 5)'},
        {'expanded': '12a + 24', 'factored': '12(a + 2)'},
        {'expanded': 'b^2 - 12b', 'factored': 'b(b - 12)'},
        {'expanded': '8z + 40', 'factored': '8(z + 5)'},
        {'expanded': '33m - 11', 'factored': '11(3m - 1)'},
      ],
      // Level 15
      [
        {'expanded': '20x + 5', 'factored': '5(4x + 1)'},
        {'expanded': '16y - 8', 'factored': '8(2y - 1)'},
        {'expanded': '4a + 32', 'factored': '4(a + 8)'},
        {'expanded': '9b^2 + 18b', 'factored': '9b(b + 2)'},
        {'expanded': '10z - 50', 'factored': '10(z - 5)'},
        {'expanded': '15m + 5', 'factored': '5(3m + 1)'},
      ],
      // Level 16
      [
        {'expanded': '7x + 35', 'factored': '7(x + 5)'},
        {'expanded': '4y - 20', 'factored': '4(y - 5)'},
        {'expanded': '13a + 13', 'factored': '13(a + 1)'},
        {'expanded': '2b - 14', 'factored': '2(b - 7)'},
        {'expanded': '5z^2 - 10z', 'factored': '5z(z - 2)'},
        {'expanded': '18m + 6', 'factored': '6(3m + 1)'},
      ],
      // Level 17
      [
        {'expanded': '12x + 36', 'factored': '12(x + 3)'},
        {'expanded': '3y - 27', 'factored': '3(y - 9)'},
        {'expanded': '8a + 4', 'factored': '4(2a + 1)'},
        {'expanded': '11b - 44', 'factored': '11(b - 4)'},
        {'expanded': '9z + 81', 'factored': '9(z + 9)'},
        {'expanded': '7m^2 - 7m', 'factored': '7m(m - 1)'},
      ],
      // Level 18
      [
        {'expanded': '25x + 10', 'factored': '5(5x + 2)'},
        {'expanded': '6y - 42', 'factored': '6(y - 7)'},
        {'expanded': '10a + 100', 'factored': '10(a + 10)'},
        {'expanded': '3b - 9', 'factored': '3(b - 3)'},
        {'expanded': '2z^2 + 16z', 'factored': '2z(z + 8)'},
        {'expanded': '14m - 28', 'factored': '14(m - 2)'},
      ],
      // Level 19
      [
        {'expanded': '4x + 28', 'factored': '4(x + 7)'},
        {'expanded': '12y - 6', 'factored': '6(2y - 1)'},
        {'expanded': '9a + 45', 'factored': '9(a + 5)'},
        {'expanded': '5b - 5', 'factored': '5(b - 1)'},
        {'expanded': '16z^3 + 8z^2', 'factored': '8z^2(2z + 1)'},
        {'expanded': '22m + 11', 'factored': '11(2m + 1)'},
      ],
      // Level 20
      [
        {'expanded': '3x + 30', 'factored': '3(x + 10)'},
        {'expanded': '8y - 56', 'factored': '8(y - 7)'},
        {'expanded': '6a + 36', 'factored': '6(a + 6)'},
        {'expanded': '4b - 4', 'factored': '4(b - 1)'},
        {'expanded': '15z + 60', 'factored': '15(z + 4)'},
        {'expanded': '10m^2 - 20m', 'factored': '10m(m - 2)'},
      ],
    ];
  }
}

