import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'lan_duel_service.dart';

// CACI Color Palette
class CaciColors {
  static const Color navyBlue = Color(0xFF1E3A8A);
  static const Color lightBlue = Color(0xFF3B82F6);
  static const Color teal = Color(0xFF14B8A6);
  static const Color beige = Color(0xFFF5F5DC);
  static const Color goldBrown = Color(0xFFD4AF37);
}
class ChallengeFriendPage extends StatefulWidget {
  const ChallengeFriendPage({super.key});

  @override
  State<ChallengeFriendPage> createState() => _ChallengeFriendPageState();
}

class _ChallengeFriendPageState extends State<ChallengeFriendPage> {
  final LanDuelService _lan = LanDuelService();
  late final TextEditingController nameController;
  late final TextEditingController codeController;
  String _status = 'Idle';

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController();
    codeController = TextEditingController();
    _lan.statusStream.listen((s) {
      if (mounted) setState(() => _status = s);
    });
  }

  @override
  void dispose() {
    _lan.dispose();
    nameController.dispose();
    codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeColor = CaciColors.teal;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: themeColor,
        foregroundColor: Colors.white,
        title: const Text('Challenge a Friend'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [themeColor.withOpacity(0.15), themeColor.withOpacity(0.05)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: themeColor.withOpacity(0.25), width: 1),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: themeColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: themeColor.withOpacity(0.2), width: 1),
                    ),
                    child: Icon(Icons.sports_kabaddi, color: themeColor, size: 30),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('Head-to-head on Wi‑Fi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        SizedBox(height: 6),
                        Text(
                          'Both players must be on the same Wi‑Fi. One hosts, the other joins.',
                          style: TextStyle(height: 1.35),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: themeColor.withOpacity(0.25), width: 1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.info_outline, size: 14, color: themeColor),
                        const SizedBox(width: 6),
                        Text(_status, style: TextStyle(color: themeColor, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            // Details card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: themeColor.withOpacity(0.12), width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.035),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Invite details', style: TextStyle(color: themeColor, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Friend name (optional)',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      prefixIcon: const Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: codeController,
                    decoration: InputDecoration(
                      labelText: 'Invite code (optional)',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      prefixIcon: const Icon(Icons.qr_code_2),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (kIsWeb)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: CaciColors.lightBlue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: CaciColors.lightBlue.withOpacity(0.3)),
                ),
                child: Column(
                  children: [
                    Icon(Icons.info_outline, color: CaciColors.lightBlue, size: 32),
                    const SizedBox(height: 8),
                    Text(
                      'Web Platform',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: CaciColors.navyBlue,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'LAN multiplayer is not supported on web browsers. Use the mobile app for local Wi-Fi challenges.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: CaciColors.navyBlue.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: CaciColors.lightBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () async {
                        await _lan.startHosting();
                      },
                      icon: const Icon(Icons.wifi_tethering),
                      label: const Text('Host on Wi‑Fi'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: CaciColors.goldBrown,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () async {
                        await _lan.discoverAndJoin();
                      },
                      icon: const Icon(Icons.wifi_find),
                      label: const Text('Join on Wi‑Fi'),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: themeColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: (kIsWeb || !(_status.toLowerCase().contains('connect') || _status.toLowerCase().contains('client')))
                    ? null
                    : () async {
                        _lan.send({'type': 'challenge', 'name': nameController.text.trim(), 'code': codeController.text.trim()});
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Challenge sent!'),
                            backgroundColor: themeColor,
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                icon: const Icon(Icons.send),
                label: const Text('Send Challenge'),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: themeColor.withOpacity(0.12), width: 1),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 18, color: themeColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Status: $_status — if join fails, ensure both devices are on the same Wi‑Fi and try Host again.',
                      style: const TextStyle(fontSize: 12, color: Colors.black54, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      backgroundColor: CaciColors.beige,
    );
  }
}
