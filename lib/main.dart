// PROTOTYPE - throwaway code for Wayfinder issue #8:
// "Does a Flutter click wheel feel the same as the Swift one on both phones?"
// Not production code.

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'click_wheel_prototype.dart';

void main() {
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: ClickWheelTestScreen(),
  ));
}

enum ClickerMode { both, haptic, sound, off }

enum TickHapticStyle { selectionClick, lightImpact, mediumImpact, heavyImpact }

class ClickWheelTestScreen extends StatefulWidget {
  const ClickWheelTestScreen({super.key});

  @override
  State<ClickWheelTestScreen> createState() => _ClickWheelTestScreenState();
}

class _ClickWheelTestScreenState extends State<ClickWheelTestScreen> {
  static const int _itemCount = 40;
  static const double _rowHeight = 34;

  final ScrollController _scrollController = ScrollController();
  int _selectedIndex = 0;
  int _stepDegrees = 15; // Swift default: pi/12 = 15°
  ClickerMode _clickerMode = ClickerMode.both;
  TickHapticStyle _hapticStyle = TickHapticStyle.selectionClick;

  String _lastEvent = 'Ready — spin wheel or tap zones';
  int _tickCount = 0;
  int _pressCount = 0;
  int _longPressCount = 0;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _triggerTickFeedback({required bool isPress}) {
    if (_clickerMode == ClickerMode.haptic || _clickerMode == ClickerMode.both) {
      if (isPress) {
        HapticFeedback.mediumImpact();
      } else {
        switch (_hapticStyle) {
          case TickHapticStyle.selectionClick:
            HapticFeedback.selectionClick();
          case TickHapticStyle.lightImpact:
            HapticFeedback.lightImpact();
          case TickHapticStyle.mediumImpact:
            HapticFeedback.mediumImpact();
          case TickHapticStyle.heavyImpact:
            HapticFeedback.heavyImpact();
        }
      }
    }
    if (_clickerMode == ClickerMode.sound || _clickerMode == ClickerMode.both) {
      SystemSound.play(SystemSoundType.click);
    }
  }

  void _onRotate(int step) {
    final next = (_selectedIndex + step).clamp(0, _itemCount - 1);
    if (next == _selectedIndex) return;

    _triggerTickFeedback(isPress: false);
    setState(() {
      _selectedIndex = next;
      _tickCount++;
      _lastEvent = 'rotate(${step > 0 ? '+1' : '-1'}) -> item #${next + 1}';
    });
    _ensureVisible(next);
  }

  void _ensureVisible(int index) {
    if (!_scrollController.hasClients) return;
    final viewport = _scrollController.position.viewportDimension;
    final offset = _scrollController.offset;
    final itemTop = index * _rowHeight;
    final itemBottom = itemTop + _rowHeight;

    if (itemTop < offset) {
      _scrollController.jumpTo(itemTop);
    } else if (itemBottom > offset + viewport) {
      _scrollController.jumpTo(itemBottom - viewport);
    }
  }

  void _onPress(WheelZone zone) {
    _triggerTickFeedback(isPress: true);
    setState(() {
      _pressCount++;
      _lastEvent = 'press(${zone.name}) at #${_selectedIndex + 1}';
    });
  }

  void _onLongPressCenter() {
    HapticFeedback.heavyImpact();
    setState(() {
      _longPressCount++;
      _lastEvent = 'longPressCenter (500ms) at #${_selectedIndex + 1}';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFDCDCE2),
      body: SafeArea(
        child: Column(
          children: [
            // LCD Screen
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF6F7FA),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF9E9EA8), width: 2),
                ),
                child: Column(
                  children: [
                    // Status header
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: const BoxDecoration(
                        color: Color(0xFFE4E6EE),
                        border: Border(bottom: BorderSide(color: Color(0xFFC4C6D0))),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'PROTOTYPE #8',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${_selectedIndex + 1}/$_itemCount  •  ticks:$_tickCount  press:$_pressCount  hold:$_longPressCount',
                            style: const TextStyle(fontSize: 11, color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                    // Telemetry banner
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      color: const Color(0xFFEDF0F7),
                      child: Text(
                        _lastEvent,
                        style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    // Scrolling list
                    Expanded(
                      child: ListView.builder(
                        controller: _scrollController,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _itemCount,
                        itemExtent: _rowHeight,
                        itemBuilder: (context, i) {
                          final selected = i == _selectedIndex;
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.centerLeft,
                            color: selected ? const Color(0xFF2B6CE6) : Colors.transparent,
                            child: Text(
                              'Track ${i + 1} — Click Wheel Parity Test',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                                color: selected ? Colors.white : Colors.black87,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Live tuning controls for side-by-side comparison
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.center,
                children: [
                  ChoiceChip(
                    label: Text('Step: $_stepDegrees°'),
                    selected: false,
                    onSelected: (_) => setState(() {
                      _stepDegrees = _stepDegrees == 15 ? 10 : (_stepDegrees == 10 ? 20 : 15);
                    }),
                  ),
                  ChoiceChip(
                    label: Text('Clicker: ${_clickerMode.name}'),
                    selected: false,
                    onSelected: (_) => setState(() {
                      _clickerMode = ClickerMode.values[(_clickerMode.index + 1) % ClickerMode.values.length];
                    }),
                  ),
                  ChoiceChip(
                    label: Text('Haptic: ${_hapticStyle.name}'),
                    selected: false,
                    onSelected: (_) => setState(() {
                      _hapticStyle = TickHapticStyle.values[(_hapticStyle.index + 1) % TickHapticStyle.values.length];
                    }),
                  ),
                ],
              ),
            ),

            // Click wheel
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: ClickWheelPrototype(
                diameter: 240,
                stepAngleRadians: _stepDegrees * math.pi / 180,
                onRotate: _onRotate,
                onPress: _onPress,
                onLongPressCenter: _onLongPressCenter,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
