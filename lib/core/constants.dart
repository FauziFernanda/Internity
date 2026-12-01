class AppConstants {
  static const String baseUrl = String.fromEnvironment(
    'SISMEDIKA_API_BASE_URL',
    defaultValue: 'http://1.131.5.101/sismedika_api/api',
  );

  // Titik Koordinat Kantor (PT. Sismedika - Ruko Barcelona, Serpong)
  static const double officeLatitude = -6.3064587;
  static const double officeLongitude = 106.6853194;
  static const double geofenceRadiusMeters = 50.0;
}
