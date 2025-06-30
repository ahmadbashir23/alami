import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:vibration/vibration.dart';

void main() => runApp(Alami());

class Alami extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Alami',
      home: FingerChooser3D(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class FingerChooser3D extends StatefulWidget {
  @override
  _FingerChooser3DState createState() => _FingerChooser3DState();
}

class _FingerChooser3DState extends State<FingerChooser3D> {
  final List<String> soundFiles = [
    'assets/sounds/6.m4a',
    'assets/sounds/7.m4a',
    'assets/sounds/8.m4a',
    'assets/sounds/9.m4a',
    'assets/sounds/10.m4a',
  ];

  final Map<int, Offset> activeFingers = {};
  final Map<int, DateTime> fingerTimestamps = {};
  final Set<int> selectedFingerIds = {};
  final Set<int> eliminatedFingerIds = {};
  final AudioPlayer _audioPlayer = AudioPlayer();
  Timer? _selectionTimer;
  int fingersToSelect = 2;
  String gameMode = 'random'; // random, first, elimination

  void _startSelectionTimer() {
    _selectionTimer?.cancel();
    _selectionTimer = Timer(Duration(seconds: 2), () async {
      if (activeFingers.isNotEmpty) {
        List<int> ids = activeFingers.keys.toList();
        List<int> selected = [];

        if (gameMode == 'first') {
          final sorted = fingerTimestamps.entries.toList()
            ..sort((a, b) => a.value.compareTo(b.value));
          selected = sorted.take(fingersToSelect).map((e) => e.key).toList();
        } else if (gameMode == 'elimination') {
          final remaining = ids
              .where((id) => !eliminatedFingerIds.contains(id))
              .toList();
          if (remaining.length > 1) {
            remaining.shuffle();
            int eliminated = remaining.first;
            eliminatedFingerIds.add(eliminated);
          }
          selected = ids
              .where((id) => !eliminatedFingerIds.contains(id))
              .toList();
        } else {
          ids.shuffle();
          selected = ids.take(min(fingersToSelect, ids.length)).toList();
        }

        setState(() {
          selectedFingerIds.clear();
          selectedFingerIds.addAll(selected);
        });

        try {
          String soundToPlay;
          if (gameMode == 'random' && fingersToSelect == 2) {
            soundToPlay = 'assets/sounds/7.m4a';
          } else {
            soundToPlay = soundFiles[Random().nextInt(soundFiles.length)];
          }
          await _audioPlayer.setAsset(soundToPlay);
          await _audioPlayer.play();
        } catch (e) {
          print("Audio error: $e");
        }

        if (await Vibration.hasVibrator() ?? false) {
          Vibration.vibrate(duration: 400);
        }
      }
    });
  }

  void _onTouch(PointerEvent details) {
    if (details is PointerDownEvent) {
      setState(() {
        activeFingers[details.pointer] = details.position;
        fingerTimestamps[details.pointer] = DateTime.now();
        selectedFingerIds.clear();
        _startSelectionTimer();
      });
    } else if (details is PointerMoveEvent) {
      setState(() {
        activeFingers[details.pointer] = details.position;
      });
    } else if (details is PointerUpEvent || details is PointerCancelEvent) {
      final pointerId = details.pointer;
      Future.delayed(Duration(seconds: 1), () {
        setState(() {
          activeFingers.remove(pointerId);
          fingerTimestamps.remove(pointerId);
          selectedFingerIds.clear();
          eliminatedFingerIds.remove(pointerId);
        });
      });
    }
  }

  Widget _buildFingerCircle(Offset position, bool isWinner, bool isEliminated) {
    return Positioned(
      left: position.dx - 60,
      top: position.dy - 60,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 300),
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          gradient: isEliminated
              ? RadialGradient(
                  colors: [Colors.red.shade200, Colors.red.shade800],
                  center: Alignment.center,
                  radius: 0.9,
                )
              : isWinner
              ? RadialGradient(
                  colors: [Colors.greenAccent, Colors.green],
                  center: Alignment(-0.2, -0.2),
                  radius: 0.9,
                )
              : RadialGradient(
                  colors: [Colors.grey.shade300, Colors.grey.shade900],
                  center: Alignment.topLeft,
                  radius: 0.9,
                ),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.6),
              blurRadius: 10,
              offset: Offset(4, 4),
            ),
          ],
        ),
        child: Center(
          child: isWinner
              ? Text('😊', style: TextStyle(fontSize: 48))
              : isEliminated
              ? Icon(Icons.close, color: Colors.white, size: 48)
              : null,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _selectionTimer?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onTouch,
        onPointerMove: _onTouch,
        onPointerUp: _onTouch,
        onPointerCancel: _onTouch,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  ...activeFingers.entries.map((entry) {
                    final isWinner = selectedFingerIds.contains(entry.key);
                    final isEliminated = eliminatedFingerIds.contains(
                      entry.key,
                    );
                    return _buildFingerCircle(
                      entry.value,
                      isWinner,
                      isEliminated,
                    );
                  }),
                  Positioned(
                    top: 40,
                    left: 0,
                    right: 0,
                    child: Text(
                      "Yalla",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Column(
                children: [
                  Text(
                    'Winners to select: $fingersToSelect',
                    style: TextStyle(color: Colors.white),
                  ),
                  Slider(
                    value: fingersToSelect.toDouble(),
                    min: 1,
                    max: 5,
                    divisions: 4,
                    label: '$fingersToSelect',
                    activeColor: Colors.greenAccent,
                    onChanged: (value) {
                      setState(() {
                        fingersToSelect = value.toInt();
                      });
                    },
                  ),
                  SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Mode: ', style: TextStyle(color: Colors.white)),
                      DropdownButton<String>(
                        dropdownColor: Colors.black,
                        value: gameMode,
                        onChanged: (String? newValue) {
                          if (newValue != null) {
                            setState(() {
                              gameMode = newValue;
                              eliminatedFingerIds.clear();
                            });
                          }
                        },
                        items: ['random', 'first', 'elimination'].map((mode) {
                          return DropdownMenuItem<String>(
                            value: mode,
                            child: Text(
                              mode.toUpperCase(),
                              style: TextStyle(color: Colors.white),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.blueAccent,
        child: Icon(Icons.refresh),
        onPressed: () {
          setState(() {
            activeFingers.clear();
            selectedFingerIds.clear();
            fingerTimestamps.clear();
            eliminatedFingerIds.clear();
          });
        },
      ),
    );
  }
}
