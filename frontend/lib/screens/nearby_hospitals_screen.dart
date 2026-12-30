import 'package:flutter/material.dart';

import '../widgets/nearby_care_map.dart';

class NearbyHospitalsScreen extends StatelessWidget {
  const NearbyHospitalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Nearby Hospitals')),
      body: const SafeArea(
        child: SingleChildScrollView(
          physics: BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: NearbyCareMapSection(
            title: 'Nearby Care',
            subtitle: 'Open Google Maps to find care near you',
          ),
        ),
      ),
    );
  }
}
