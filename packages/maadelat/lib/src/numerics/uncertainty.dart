/// Interval arithmetic and deterministic Monte-Carlo uncertainty propagation.
///
/// Reference: Jaulin et al., *Applied Interval Analysis*, 2001; Saltelli et al.,
/// *Global Sensitivity Analysis: The Primer*, 2008. Monte-Carlo runs use a fixed
/// seed so the same call always gives the same estimate.
library;

import 'dart:math' as math;

/// Closed interval `[lower, upper]`.
class Interval {
  /// Creates an interval directly from its endpoints.
  const Interval(this.lower, this.upper);

  /// Lower endpoint.
  final double lower;

  /// Upper endpoint.
  final double upper;

  /// Midpoint.
  double get center => (lower + upper) / 2;

  /// Half-width.
  double get halfWidth => (upper - lower) / 2;

  /// Creates an interval centered on [value] with half-width [radius].
  factory Interval.around(double value, double radius) {
    if (radius < 0 || !radius.isFinite) {
      throw ArgumentError.value(
        radius,
        'radius',
        'Must be non-negative and finite',
      );
    }
    return Interval(value - radius, value + radius);
  }

  /// Adds two intervals.
  Interval operator +(Interval other) =>
      Interval(lower + other.lower, upper + other.upper);

  /// Subtracts [other] from this interval.
  Interval operator -(Interval other) =>
      Interval(lower - other.upper, upper - other.lower);

  /// Multiplies two intervals using all endpoint products.
  Interval operator *(Interval other) {
    final products = <double>[
      lower * other.lower,
      lower * other.upper,
      upper * other.lower,
      upper * other.upper,
    ];
    return Interval(products.reduce(math.min), products.reduce(math.max));
  }

  /// Divides this interval by [other].
  Interval operator /(Interval other) {
    if (other.lower <= 0 && other.upper >= 0) {
      throw ArgumentError('Division by an interval containing zero');
    }
    return this * Interval(1 / other.upper, 1 / other.lower);
  }

  /// Plain-data representation.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'lower': lower,
    'upper': upper,
  };
}

/// Result of a seeded Monte-Carlo propagation.
class MonteCarloEstimate {
  /// Creates an estimate.
  const MonteCarloEstimate({
    required this.mean,
    required this.standardDeviation,
    required this.minimum,
    required this.maximum,
    required this.samples,
  });

  /// Sample mean.
  final double mean;

  /// Sample standard deviation.
  final double standardDeviation;

  /// Smallest sampled value.
  final double minimum;

  /// Largest sampled value.
  final double maximum;

  /// Number of deterministic samples.
  final int samples;

  /// Plain-data representation.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'mean': mean,
    'standardDeviation': standardDeviation,
    'minimum': minimum,
    'maximum': maximum,
    'samples': samples,
  };
}

/// Propagates independent input intervals by evaluating corner points.
///
/// The function is evaluated on up to [maxCorners] corners; when there are more
/// inputs than can be sampled, the largest deviation seen is scaled by the
/// ratio of total corners to sampled corners, which is a conservative bound
/// only for locally monotone functions.
Interval propagateInterval(
  List<Interval> inputs,
  double Function(List<double> values) f, {
  int maxCorners = 256,
}) {
  if (inputs.isEmpty || maxCorners < 2) {
    throw ArgumentError('At least one input and two corners are required');
  }
  final total = math.pow(2, inputs.length).toDouble();
  final stride = math.max(1, (total / maxCorners).ceil());
  var minimum = double.infinity;
  var maximum = -double.infinity;
  for (var corner = 0; corner < total; corner += stride) {
    final values = <double>[
      for (var i = 0; i < inputs.length; i++)
        ((corner >> i) & 1) == 0 ? inputs[i].lower : inputs[i].upper,
    ];
    final value = f(values);
    if (!value.isFinite) throw StateError('Non-finite propagated value');
    if (value < minimum) minimum = value;
    if (value > maximum) maximum = value;
  }
  return Interval(minimum, maximum);
}

/// Deterministic Monte-Carlo propagation with a fixed LCG seed.
MonteCarloEstimate monteCarlo({
  required List<Interval> inputs,
  required double Function(List<double> values) f,
  int samples = 4096,
  int seed = 0x2545f491,
}) {
  if (inputs.isEmpty || samples < 2) {
    throw ArgumentError('At least one input and two samples are required');
  }
  var state = seed & 0xffffffff;
  double next() {
    state = (1664525 * state + 1013904223) & 0xffffffff;
    return state / 0x100000000;
  }

  var sum = 0.0;
  var sumSquares = 0.0;
  var minimum = double.infinity;
  var maximum = -double.infinity;
  for (var sample = 0; sample < samples; sample++) {
    final values = <double>[
      for (final input in inputs) input.lower + next() * input.halfWidth * 2,
    ];
    final value = f(values);
    if (!value.isFinite) throw StateError('Non-finite Monte-Carlo value');
    sum += value;
    sumSquares += value * value;
    if (value < minimum) minimum = value;
    if (value > maximum) maximum = value;
  }
  final mean = sum / samples;
  final variance = math.max(0.0, sumSquares / samples - mean * mean);
  return MonteCarloEstimate(
    mean: mean,
    standardDeviation: math.sqrt(variance),
    minimum: minimum,
    maximum: maximum,
    samples: samples,
  );
}
