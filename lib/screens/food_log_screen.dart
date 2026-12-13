// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/food_log_service.dart';
import '../widgets/nutrition_graph_card.dart';
import 'food_log_card.dart';
import 'food_scanner_screen.dart';

class FoodLogScreen extends StatefulWidget {
  const FoodLogScreen({super.key});

  @override
  State<FoodLogScreen> createState() => _FoodLogScreenState();
}

class _FoodLogScreenState extends State<FoodLogScreen> {
  bool _isOpeningScanner = false;

  Future<void> _openScanner(BuildContext context) async {
    if (_isOpeningScanner) {
      return;
    }

    setState(() {
      _isOpeningScanner = true;
    });

    try {
      final added = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const FoodScannerScreen()),
      );
      if (!context.mounted || added != true) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Food logged.')));
    } finally {
      if (mounted) {
        setState(() {
          _isOpeningScanner = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F1EC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF4F1EC),
        elevation: 0,
        title: const Text('Food log'),
      ),
      body: Stack(
        children: [
          StreamBuilder<List<FoodLogEntry>>(
            stream: FoodLogService.instance.entriesStream,
            builder: (context, snapshot) {
              final entries = snapshot.data ?? const [];
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),
                children: [
                  const NutritionGraphCard(),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x12000000),
                          blurRadius: 22,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your meals',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: const Color(0xFF111111),
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          entries.isEmpty
                              ? 'No food logged yet.'
                              : 'Logged meals: ${entries.length}',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: const Color(0xFF6F6A64)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (entries.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x12000000),
                            blurRadius: 22,
                            offset: Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Text(
                        'Tap Scan below to add your first meal.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF6F6A64),
                        ),
                      ),
                    ),
                  if (entries.isNotEmpty)
                    ...entries.map((entry) => FoodLogCard(entry: entry)),
                ],
              );
            },
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFE9DB),
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x22000000),
                    blurRadius: 16,
                    offset: Offset(0, 8),
                  ),
                ],
                border: Border.all(color: const Color(0xFFFFD2B5)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFFFFB37A),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.qr_code_scanner_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Scan meal',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: const Color(0xFF111111),
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Log food quickly with the scanner.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: const Color(0xFF6F6A64)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _isOpeningScanner
                        ? null
                        : () => _openScanner(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFF8A4C),
                      foregroundColor: Colors.white,
                    ),
                    child: Text(_isOpeningScanner ? 'Opening...' : 'Scan'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
