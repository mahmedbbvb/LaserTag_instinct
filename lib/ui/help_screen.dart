import 'package:flutter/material.dart';

import 'strings.dart';
import 'theme.dart';

/// Help, in Egyptian Arabic, written for someone holding the phone.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          Ar.helpTitle,
          style: TextStyle(fontSize: 15, letterSpacing: 1.2),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: const <Widget>[
            _Section(Ar.helpHostTitle, Ar.helpHostBody, Icons.wifi_tethering),
            _Section(Ar.helpJoinTitle, Ar.helpJoinBody, Icons.link_off),
            _Section(Ar.helpAimTitle, Ar.helpAimBody, Icons.center_focus_strong),
            _Section(Ar.helpWeaponsTitle, Ar.helpWeaponsBody, Icons.gps_fixed),
            _Section(Ar.helpTuneTitle, Ar.helpTuneBody, Icons.tune),
            _Section(Ar.helpFairTitle, Ar.helpFairBody, Icons.people_outline),
            _Section(Ar.helpSafetyTitle, Ar.helpSafetyBody, Icons.warning_amber),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.body, this.icon);

  final String title;
  final String body;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 18, color: AppColors.accentAlt),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: const TextStyle(
              fontSize: 13,
              height: 1.7,
              color: Color(0xFFD6DBE6),
            ),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
          ),
        ],
      ),
    );
  }
}
