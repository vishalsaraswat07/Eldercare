import 'package:geolocator/geolocator.dart';

/// Result of a location attempt. Location may legitimately be unavailable, and
/// the app must communicate that rather than inventing coordinates.
class LocationResult {
  const LocationResult({
    required this.available,
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    this.timestamp,
    this.message = '',
    this.fromLastKnown = false,
  });

  final bool available;
  final double? latitude;
  final double? longitude;
  final double? accuracyMeters;
  final DateTime? timestamp;
  final String message;
  final bool fromLastKnown;

  String? get mapsUrl {
    if (!available || latitude == null || longitude == null) return null;
    return 'https://maps.google.com/?q=$latitude,$longitude';
  }

  String get displayText {
    if (!available) return message.isEmpty ? 'Location unavailable' : message;
    final String accuracy = accuracyMeters == null
        ? ''
        : ' (±${accuracyMeters!.round()} m)';
    final String age = fromLastKnown ? ' Last known' : '';
    return '$latitude, $longitude$accuracy$age';
  }

  factory LocationResult.unavailable(String message) =>
      LocationResult(available: false, message: message);
}

class LocationService {
  const LocationService();

  Future<LocationResult> getCurrentLocation({
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationResult.unavailable(
        'Location services are turned off on this phone.',
      );
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      return LocationResult.unavailable('Location permission was denied.');
    }
    if (permission == LocationPermission.deniedForever) {
      return LocationResult.unavailable(
        'Location permission is permanently denied. Enable it in Android '
        'settings to share a location.',
      );
    }

    try {
      final Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: timeout,
      );
      return LocationResult(
        available: true,
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
        timestamp: position.timestamp,
      );
    } catch (_) {
      final Position? last = await Geolocator.getLastKnownPosition();
      if (last != null) {
        return LocationResult(
          available: true,
          latitude: last.latitude,
          longitude: last.longitude,
          accuracyMeters: last.accuracy,
          timestamp: last.timestamp,
          message: 'Showing the last known location; a fresh GPS fix failed.',
          fromLastKnown: true,
        );
      }
      return LocationResult.unavailable(
        'Could not get a GPS fix. Move near a window or go outdoors and retry.',
      );
    }
  }
}
