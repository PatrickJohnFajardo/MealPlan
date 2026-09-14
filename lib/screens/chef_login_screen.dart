import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chef_account.dart';
import '../providers/providers.dart';
import 'tier_selection_screen.dart';

class ChefLoginScreen extends ConsumerStatefulWidget {
  const ChefLoginScreen({super.key});

  @override
  ConsumerState<ChefLoginScreen> createState() => _ChefLoginScreenState();
}

class _ChefLoginScreenState extends ConsumerState<ChefLoginScreen> {
  ChefAccount? _selectedChef;
  String _enteredPin = '';
  String? _error;

  void _onSelectChef(ChefAccount chef) {
    setState(() {
      _selectedChef = chef;
      _enteredPin = '';
      _error = null;
    });
  }

  void _appendDigit(String digit) {
    if (_enteredPin.length >= 4) return;
    setState(() {
      _enteredPin += digit;
      _error = null;
    });
    if (_enteredPin.length == 4) {
      _verifyPin();
    }
  }

  void _backspace() {
    if (_enteredPin.isNotEmpty) {
      setState(() {
        _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
        _error = null;
      });
    }
  }

  void _clear() {
    setState(() {
      _enteredPin = '';
      _error = null;
    });
  }

  void _verifyPin() {
    if (_selectedChef == null) return;
    if (_enteredPin == _selectedChef!.pin) {
      ref.read(activeChefProvider.notifier).state = _selectedChef;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const TierSelectionScreen()),
      );
    } else {
      setState(() {
        _error = 'INVALID PIN';
        _enteredPin = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'CHEF PORTAL',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 3.0,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _selectedChef == null
                        ? 'SELECT PROFILE'
                        : 'ENTER 4-DIGIT PIN FOR ${_selectedChef!.name}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 12,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 36),

                  if (_selectedChef == null) ...[
                    // Chef 1 Button
                    _buildChefCard(ChefAccount.chef1),
                    const SizedBox(height: 16),
                    // Chef 2 Button
                    _buildChefCard(ChefAccount.chef2),
                  ] else ...[
                    // PIN Dots Indicator
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(4, (index) {
                        final filled = index < _enteredPin.length;
                        return Container(
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: filled ? Colors.white : Colors.transparent,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),

                    // Error text
                    SizedBox(
                      height: 20,
                      child: Text(
                        _error ?? '',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Numeric Keypad
                    _buildKeypad(),
                    const SizedBox(height: 20),

                    // Switch chef button
                    TextButton(
                      onPressed: () => setState(() {
                        _selectedChef = null;
                        _enteredPin = '';
                        _error = null;
                      }),
                      child: const Text(
                        'BACK TO PROFILES',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChefCard(ChefAccount chef) {
    return InkWell(
      onTap: () => _onSelectChef(chef),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.black,
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              chef.name,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 2.0,
              ),
            ),
            const Text(
              'SELECT >',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKeypad() {
    final keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['C', '0', '<'],
    ];

    return Column(
      children: keys.map((row) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: row.map((key) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: SizedBox(
                  width: 70,
                  height: 55,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white, width: 1.0),
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                    ),
                    onPressed: () {
                      if (key == 'C') {
                        _clear();
                      } else if (key == '<') {
                        _backspace();
                      } else {
                        _appendDigit(key);
                      }
                    },
                    child: Text(
                      key,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }
}
