/// Valid single dart values: 1-20 plus the outer bull (25).
final List<int> singleValues = [
  for (var i = 1; i <= 20; i++) i,
  25,
];

/// Valid double values: 2,4,...,40 plus the bullseye (50).
final List<int> doubleValues = [
  for (var i = 2; i <= 40; i += 2) i,
  50,
];

/// Valid triple values: 3,6,...,60. There is no triple bull in standard darts.
final List<int> tripleValues = [for (var i = 3; i <= 60; i += 3) i];

/// Every value a single dart can score, in descending order (used to search
/// for the fewest-darts checkout greedily from the highest-scoring darts).
final List<int> allDartValuesDescending =
    ({...singleValues, ...doubleValues, ...tripleValues}.toList()
      ..sort((a, b) => b.compareTo(a)));
