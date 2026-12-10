import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../core/errors.dart';

class LocationService {
  /// Current position, asking for permission if needed. Throws [UserMessage]
  /// with advice when location is off or denied.
  static Future<LatLng> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const UserMessage('Turn on location services to use your current location.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const UserMessage('Location permission was denied.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw const UserMessage('Location is blocked for Easy Idama. Enable it in your phone settings.');
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return LatLng(position.latitude, position.longitude);
  }
}
