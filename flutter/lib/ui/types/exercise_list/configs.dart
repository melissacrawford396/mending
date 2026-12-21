/// One use of the exercise list: the Exercises tab, or Add from a routine.
class ExerciseListConfig {
  const ExerciseListConfig({
    required this.picking,
    this.title,
    required this.confirmLabel,
    required this.confirmKey,
  });

  /// Add returns the checked ids. The tab offers a new routine.
  final bool picking;

  /// Set when the list is its own route. The tab uses the shell title.
  final String? title;

  final String confirmLabel;
  final String confirmKey;
}

/// The Exercises tab. A tap opens the exercise. Checked rows make a routine.
const exercisesTabConfig = ExerciseListConfig(
  picking: false,
  confirmLabel: 'Make new routine',
  confirmKey: 'make-routine-from-selection',
);

/// Add exercise from the routine editor. Add returns the checked ids.
const pickExerciseConfig = ExerciseListConfig(
  picking: true,
  title: 'Add exercise',
  confirmLabel: 'Add',
  confirmKey: 'add-picked',
);
