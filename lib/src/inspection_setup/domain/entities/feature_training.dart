enum TrainingStatus { running, succeeded, failed }

typedef TrainingSummary = ({
  int sampleCount,
  List<({String label, int count})> classCounts,
  double elapsedMs,
});

typedef FeatureTraining = ({
  String id,
  TrainingStatus status,
  String? activeModelId,
  TrainingSummary? summary,
  String? errorCode,
  String? error,
});
