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
  String? _warningMessage;

  final GlobalKey _playAreaKey = GlobalKey();

  void _startSelectionTimer() {
    _selectionTimer?.cancel();
    _selectionTimer = Timer(Duration(seconds: 2), () async {
      if (activeFingers.isNotEmpty) {
        List<int> ids = activeFingers.keys.toList();
        List<int> selected = [];

        if (gameMode == 'first') {
          final sorted = fingerTimestamps.entries.toList()
            ..sort((a, b) => a.value.compareTo(b.value));
          if (sorted.length <= fingersToSelect) {
            setState(
              () => _warningMessage =
                  'Waiting for more fingers, or decrease the number of winners to select.',
            );
            Future.delayed(Duration(seconds: 2), () {
              setState(() => _warningMessage = null);
            });
            return;
          }
          final maxSelectable = fingersToSelect;
          selected = sorted.take(maxSelectable).map((e) => e.key).toList();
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
          if (ids.length <= fingersToSelect) {
            setState(
              () => _warningMessage =
                  'Waiting for more fingers, or decrease the number of winners to select.',
            );
            Future.delayed(Duration(seconds: 2), () {
              setState(() => _warningMessage = null);
            });
            return;
          }
          final maxSelectable = fingersToSelect;
          selected = ids.take(maxSelectable).toList();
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

  void _handleTouch(PointerEvent details) {
    final RenderBox? box =
        _playAreaKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;

    // Get position relative to play area
    final localPosition = box.globalToLocal(details.position);

    // Only track fingers inside the play area (ignore those outside)
    if (localPosition.dx < 0 ||
        localPosition.dy < 0 ||
        localPosition.dx > box.size.width ||
        localPosition.dy > box.size.height) {
      return;
    }

    if (details is PointerDownEvent) {
      setState(() {
        activeFingers[details.pointer] = localPosition;
        fingerTimestamps[details.pointer] = DateTime.now();
        selectedFingerIds.clear();
        _startSelectionTimer();
      });
    } else if (details is PointerMoveEvent) {
      setState(() {
        activeFingers[details.pointer] = localPosition;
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

  // -------- HELP DIALOG ---------
  Widget _buildHelpDialog(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: [
          Icon(Icons.help_outline, color: Colors.deepPurple),
          SizedBox(width: 8),
          Text('How to use', style: TextStyle(color: Colors.deepPurple)),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("1. All players place one finger on the play area.\n"),
            Text(
              "2. After 2 seconds, the app will randomly select the winner(s).",
            ),
            SizedBox(height: 12),
            Text("Game Modes:", style: TextStyle(fontWeight: FontWeight.bold)),
            Text(
              "• Random: Randomly selects the specified number of winners.\n"
              "• First: Picks the first fingers placed.\n"
              "• Elimination: One finger is eliminated each round until one winner remains.",
            ),
            SizedBox(height: 14),
            Text("Tips:", style: TextStyle(fontWeight: FontWeight.bold)),
            Text(
              "• Adjust number of winners with the slider (except in elimination mode).\n"
              "• You’ll see a warning if not enough fingers are placed.\n"
              "• Use different game modes for variety!",
            ),
            SizedBox(height: 14),
            Text(
              "Enjoy playing with friends!",
              style: TextStyle(
                fontStyle: FontStyle.italic,
                color: Colors.deepPurple,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          child: Text('Close', style: TextStyle(color: Colors.deepPurple)),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
  // -------- END HELP DIALOG ---------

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
      body: Column(
        children: [
          // 1. The entire play area
          Expanded(
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: _handleTouch,
              onPointerMove: _handleTouch,
              onPointerUp: _handleTouch,
              onPointerCancel: _handleTouch,
              child: Stack(
                key: _playAreaKey,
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
                  }).toList(),
                ],
              ),
            ),
          ),

          // 2. Warning message (if any)
          if (_warningMessage != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: AnimatedOpacity(
                opacity: 1.0,
                duration: Duration(milliseconds: 300),
                child: Material(
                  elevation: 6,
                  borderRadius: BorderRadius.circular(18),
                  color: Colors.orange[400],
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.black87,
                          size: 28,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _warningMessage!,
                            style: TextStyle(
                              color: Colors.black87,
                              fontWeight: FontWeight.w600,
                              fontSize: 17,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // 3. Configuration bar aligned right (bottom right)
          Container(
            width: double.infinity,
            color: Colors.black,
            padding: const EdgeInsets.only(
              top: 10,
              left: 20,
              right: 20,
              bottom: 0,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: gameMode,
                      dropdownColor: Colors.deepPurple,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                      onChanged: (String? newValue) {
                        if (newValue != null) {
                          setState(() {
                            gameMode = newValue;
                            eliminatedFingerIds.clear();
                            if (gameMode == 'elimination') {
                              fingersToSelect = 1;
                            }
                          });
                        }
                      },
                      items: ['random', 'first', 'elimination'].map((mode) {
                        return DropdownMenuItem<String>(
                          value: mode,
                          child: Text(mode.toUpperCase()),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 4. Winners slider at the very bottom
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Column(
              children: [
                Text(
                  'Winners to select: ${gameMode == 'elimination' ? 1 : fingersToSelect}',
                  style: TextStyle(color: Colors.white),
                ),
                Slider(
                  value: fingersToSelect.toDouble(),
                  min: 1,
                  max: 4,
                  divisions: 3,
                  label: '${gameMode == 'elimination' ? 1 : fingersToSelect}',
                  activeColor: Colors.greenAccent,
                  onChanged: gameMode == 'elimination'
                      ? null
                      : (value) {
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
      // Help button at bottom right, floating above content
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 80, right: 8),
        child: Align(
          alignment: Alignment.bottomRight,
          child: FloatingActionButton(
            mini: true,
            backgroundColor: Colors.deepPurple,
            child: Icon(Icons.help_outline, color: Colors.white),
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => _buildHelpDialog(context),
              );
            },
            tooltip: 'How to use',
          ),
        ),
      ),
    );
  }
}
