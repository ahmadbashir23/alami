import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:vibration/vibration.dart';

void main() => runApp(Chwazi3DApp());

class Chwazi3DApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chwazi 3D',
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
    'assets/sounds/1.m4a',
    'assets/sounds/2.m4a',
    'assets/sounds/3.m4a',
    'assets/sounds/4.m4a',
    'assets/sounds/5.m4a',
    'assets/sounds/winner.m4a',
  ];
  final Map<int, Offset> activeFingers = {};
  final Set<int> selectedFingerIds = {};
  final AudioPlayer _audioPlayer = AudioPlayer();
  Timer? _selectionTimer;
  int fingersToSelect = 2;

  void _startSelectionTimer() {
    _selectionTimer?.cancel();
    _selectionTimer = Timer(Duration(seconds: 2), () async {
      if (activeFingers.isNotEmpty) {
        final ids = activeFingers.keys.toList()..shuffle();
        setState(() {
          selectedFingerIds.clear();
          selectedFingerIds.addAll(ids.take(min(fingersToSelect, ids.length)));
        });

        try {
          final randomSound = soundFiles[Random().nextInt(soundFiles.length)];
          await _audioPlayer.setAsset(randomSound);
          await _audioPlayer.play();
        } catch (e) {
          print("Audio error: $e");
        }

        // ✅ VIBRATION after winner selection
        if (await Vibration.hasVibrator() ?? false) {
          Vibration.vibrate(duration: 400); // Vibration for 400ms
        }
      }
    });
  }

  void _onTouch(PointerEvent details) {
    if (details is PointerDownEvent) {
      setState(() {
        activeFingers[details.pointer] = details.position;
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
          selectedFingerIds.clear();
        });
      });
    }
  }

  Widget _buildFingerCircle(Offset position, bool isWinner) {
    return Positioned(
      left: position.dx - 60,
      top: position.dy - 60,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 300),
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          gradient: isWinner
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
          child: isWinner ? Text('😊', style: TextStyle(fontSize: 120)) : null,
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
                    return _buildFingerCircle(entry.value, isWinner);
                  }),
                  Positioned(
                    top: 40,
                    left: 0,
                    right: 0,
                    child: Text(
                      "Yalla BARSHHHHH",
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
          });
        },
      ),
    );
  }
}
