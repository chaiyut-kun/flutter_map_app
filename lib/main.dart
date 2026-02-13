import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  LatLng userLocation = LatLng(0, 0);
  double userAccuracy = 0.0; // in meters
  MapController mapController = MapController();
  List<String> tileUrls = [
    "https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png",
    "https://{s}.tile.opentopomap.org/{z}/{x}/{y}.png",
    "https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png",
    "https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png",
    "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}",
  ];
  int currentTileIndex = 0;
  final TextEditingController _tileUrlController = TextEditingController();
  //get user location
  Future<void> getUserLocation() async {
    bool serviceEnabled;
    LocationPermission permission;
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }
    Position position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
    print(
      'User location: ${position.latitude}, ${position.longitude}, ${position.accuracy}',
    );
    setState(() {
      userLocation = LatLng(position.latitude, position.longitude);
      userAccuracy = position.accuracy; // meters
    });
    // Center the map on the user (keep current zoom)
    try {
      mapController.move(userLocation, mapController.camera.zoom);
    } catch (_) {}
  }

  // Convert a radius in meters to pixels at current zoom/latitude
  double _metersToPixels(double meters, LatLng latLng, double zoom) {
    if (meters <= 0 || zoom.isNaN) return 0.0;
    final lat = latLng.latitude;
    final metersPerPixel =
        cos(lat * pi / 180) * 2 * pi * 6378137 / (256 * pow(2, zoom));
    return meters / metersPerPixel;
  }

  void _cycleTile() {
    setState(() {
      if (tileUrls.isEmpty) return;
      currentTileIndex = (currentTileIndex + 1) % tileUrls.length;
    });
  }

  void _showAddTileDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add custom tile URL'),
          content: TextField(
            controller: _tileUrlController,
            decoration: const InputDecoration(
              hintText: 'https://{s}.tile.example.org/{z}/{x}/{y}.png',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                final url = _tileUrlController.text.trim();
                if (url.isNotEmpty) {
                  setState(() {
                    tileUrls.add(url);
                    currentTileIndex = tileUrls.length - 1;
                  });
                }
                _tileUrlController.clear();
                Navigator.of(context).pop();
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          title: const Text('Flutter Location Application'),
          actions: [
            IconButton(
              onPressed: _cycleTile,
              icon: const Icon(Icons.layers),
              tooltip: 'Cycle layer',
            ),
            IconButton(
              onPressed: _showAddTileDialog,
              icon: const Icon(Icons.add),
              tooltip: 'Add custom tile URL',
            ),
          ],
        ),
        body: Stack(
          children: [
            FlutterMap(
              mapController: mapController,
              options: MapOptions(
                initialCenter: const LatLng(17.80316, 102.74811),
                initialZoom: 14.0,
                // Rebuild when the map position changes (so circle pixel size updates)
                onPositionChanged: (MapCamera camera, bool hasGesture) {
                  setState(() {});
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: tileUrls.isNotEmpty
                      ? tileUrls[currentTileIndex]
                      : "https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png",
                  subdomains: ['a', 'b', 'c'],
                ),
                // Accuracy circle (rendered as a marker-sized container so it's pixel-based)
                if (!(userLocation.latitude == 0 &&
                        userLocation.longitude == 0) &&
                    userAccuracy > 0)
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: userLocation,
                        radius: userAccuracy,
                        useRadiusInMeter: true,
                        color: Colors.blue.withOpacity(0.2),
                        borderStrokeWidth: 2,
                        borderColor: Colors.blueAccent,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    userLocation.latitude == 0 && userLocation.longitude == 0
                        ? Marker(point: LatLng(0, 0), child: Container())
                        : Marker(
                            width: 40.0,
                            height: 40.0,
                            point: userLocation,
                            child: const Icon(
                              Icons.person_pin,
                              color: Colors.blueAccent,
                              size: 40,
                            ),
                          ),
                  ],
                ),
              ],
            ),
            // Accuracy display
            Positioned(
              top: 16,
              left: 16,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: const [
                    BoxShadow(blurRadius: 4, color: Colors.black26),
                  ],
                ),
                child: Text(
                  "Accuracy: ${userAccuracy.toStringAsFixed(2)} m",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
        floatingActionButton: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FloatingActionButton(
              onPressed: getUserLocation,
              tooltip: 'Get location',
              child: const Icon(Icons.my_location),
            ),
            const SizedBox(height: 8),
            FloatingActionButton(
              onPressed: _cycleTile,
              tooltip: 'Cycle tile layer',
              child: const Icon(Icons.layers),
            ),
            const SizedBox(height: 8),
            FloatingActionButton.small(
              onPressed: _showAddTileDialog,
              tooltip: 'Add custom tile',
              child: const Icon(Icons.add),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _tileUrlController.dispose();
    super.dispose();
  }
}
