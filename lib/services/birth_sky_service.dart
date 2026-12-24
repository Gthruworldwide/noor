/// Service for generating birth sky (natal chart) data.
/// Uses the existing AstronomyRepository.calculator and events functions.
/// No personal interpretation or prediction fields — purely astronomical positions.
library;

import '../../astronomy/data/astronomy_repository.dart';
import '../../astronomy/models/sky_models.dart';

class BirthSkyService {
  BirthSkyService(this._repository);

  BirthSkyService.withRepository(AstronomyRepository repository)
    : _repository = repository;

  final AstronomyRepository _repository;

  Future<BirthSkyResult> generate(
    DateTime date,
    double latitude,
    double longitude,
  ) async {
    final input = BirthSkyInput(
      localDate: date,
      latitude: latitude,
      longitude: longitude,
    );
    return await _repository.birthSky(input);
  }
}
