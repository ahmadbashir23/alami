import 'dart:async';
import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:vibration/vibration.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_analytics/observer.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MobileAds.instance.initialize();
  runApp(Alami());
}

class Alami extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Alami',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Color(0xFF6C63FF),
          brightness: Brightness.dark,
        ),
      ),
      home: FingerChooser3D(),
    );
  }
}

class FingerChooser3D extends StatefulWidget {
  @override
  _FingerChooser3DState createState() => _FingerChooser3DState();
}

class _FingerChooser3DState extends State<FingerChooser3D> {
  // State for game mode toggle buttons
  List<bool> _modeSelections = [true, false, false];
  // TEMPORARY DISABLING ADS
  //  late BannerAd _bannerAd;
  //  bool _isBannerAdReady = false;
  List<String> soundFiles = [
    'assets/sounds/6.m4a',
    'assets/sounds/7.m4a',
    'assets/sounds/8.m4a',
    'assets/sounds/9.m4a',
    'assets/sounds/10.m4a',
  ];
  // Queue for shuffled playback
  List<String> _remainingSounds = [];
  // ─── REWARDED AD FIELDS ─────────────────────────────────────────────
  RewardedAd? _rewardedAd;
  bool _isRewardedAdReady = false;
  bool _isRecordUnlocked = false;

  // ─── INTERSTITIAL AD FIELDS ─────────────────────────────────────────
  InterstitialAd? _interstitialAd;
  bool _isInterstitialAdReady = false;
  int _soundPlayCount = 0;
  // Store volume to restore after ads
  double _previousVolume = 1.0;

  final Map<int, Offset> activeFingers = {};
  final Map<int, DateTime> fingerTimestamps = {};
  final Set<int> selectedFingerIds = {};
  final Set<int> eliminatedFingerIds = {};
  final AudioPlayer _audioPlayer = AudioPlayer();
  final Record _recorder = Record();
  bool _isRecording = false;
  Future<void> _toggleRecording() async {
    if (await _recorder.hasPermission()) {
      if (!_isRecording) {
        final dir = await getApplicationDocumentsDirectory();
        final path =
            '${dir.path}/custom_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await _recorder.start(
          path: path,
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          samplingRate: 44100,
        );
        setState(() => _isRecording = true);
      } else {
        final path = await _recorder.stop();
        setState(() {
          _isRecording = false;
          if (path != null) {
            soundFiles.add(path);
            // Also enqueue new custom recordings at front
            _remainingSounds.insert(0, path);
          }
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Recording saved')));
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Microphone permission not granted')),
      );
    }
  }

  /// Load existing custom recordings from disk.
  Future<void> _loadSavedRecordings() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final files = Directory(dir.path)
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.m4a') && f.path.contains('custom_'))
          .toList();
      if (files.isNotEmpty) {
        final paths = files.map((f) => f.path).toList();
        setState(() {
          soundFiles.addAll(paths);
          _remainingSounds.addAll(paths);
        });
      }
    } catch (e) {
      print('Error loading saved recordings: $e');
    }
  }

  Timer? _selectionTimer;
  int fingersToSelect = 1;
  String gameMode = 'random'; // random, first, elimination
  String? _warningMessage;

  final GlobalKey _playAreaKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // TEMP: disable banner ad
    // _bannerAd = BannerAd(
    //   adUnitId: 'ca-app-pub-9642174538864145/4375804175', // test ad unit
    //   request: AdRequest(),
    //   size: AdSize.largeBanner,
    //   listener: BannerAdListener(
    //     onAdLoaded: (_) {
    //       setState(() {
    //         _isBannerAdReady = true;
    //       });
    //     },
    //     onAdFailedToLoad: (ad, error) {
    //       ad.dispose();
    //     },
    //   ),
    // )..load();
    // Load rewarded ad for unlocking recording
    //TEMPORARLY DISABLING ADS
    // _loadRewardedAd();
    // Load and include saved recordings
    _remainingSounds = List.from(soundFiles);
    _loadSavedRecordings().then((_) {
      setState(() => _remainingSounds.shuffle());
    });
    // Load interstitial ad for after 3 sounds
    //TEMPORARLY DISABLING ADS
    //_loadInterstitialAd();
  }

  // ─── LOAD A REWARDED AD ──────────────────────────────────────────────
  void _loadRewardedAd() {
    RewardedAd.load(
      adUnitId: 'ca-app-pub-9642174538864145/9955212147',
      request: AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (RewardedAd ad) {
          setState(() {
            _rewardedAd = ad;
            _isRewardedAdReady = true;
          });
        },
        onAdFailedToLoad: (LoadAdError error) {
          print('RewardedAd failed to load: $error');
        },
      ),
    );
  }

  // ─── LOAD AN INTERSTITIAL AD ─────────────────────────────────────────
  void _loadInterstitialAd() {
    InterstitialAd.load(
      adUnitId: 'ca-app-pub-9642174538864145/6519649571',
      request: AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (InterstitialAd ad) {
          setState(() {
            _interstitialAd = ad;
            _isInterstitialAdReady = true;
          });
        },
        onAdFailedToLoad: (LoadAdError error) {
          print('InterstitialAd failed to load: $error');
        },
      ),
    );
  }

  void _startSelectionTimer() {
    _selectionTimer?.cancel();
    _selectionTimer = Timer(Duration(seconds: 2), () async {
      if (activeFingers.isNotEmpty) {
        if (gameMode == 'elimination' && activeFingers.length < 2) {
          setState(
            () => _warningMessage =
                'Please place at least two fingers for elimination mode.',
          );
          Future.delayed(Duration(seconds: 2), () {
            setState(() => _warningMessage = null);
          });
          return;
        }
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
        if (await Vibration.hasVibrator() ?? false) {
          Vibration.vibrate(duration: 400);
        }
        try {
          // Draw next sound from queue; reshuffle when empty
          if (_remainingSounds.isEmpty) {
            _remainingSounds = List.from(soundFiles)..shuffle();
          }
          String soundToPlay = _remainingSounds.removeAt(0);
          await _audioPlayer.setAsset(soundToPlay);
          _audioPlayer.play();
          _audioPlayer.processingStateStream
              .firstWhere((state) => state == ProcessingState.completed)
              .then((_) {
                // Save current volume
                _previousVolume = _audioPlayer.volume;
                // Increment play count and show interstitial every 3 plays
                _soundPlayCount++;
                if (_soundPlayCount % 3 == 0 &&
                    _isInterstitialAdReady &&
                    _interstitialAd != null) {
                  _interstitialAd!.fullScreenContentCallback =
                      FullScreenContentCallback(
                        onAdDismissedFullScreenContent: (ad) {
                          ad.dispose();
                          _loadInterstitialAd();
                          // Restore previous volume
                          _audioPlayer.setVolume(_previousVolume);
                        },
                        onAdFailedToShowFullScreenContent: (ad, err) {
                          ad.dispose();
                          _loadInterstitialAd();
                          // Restore previous volume
                          _audioPlayer.setVolume(_previousVolume);
                        },
                      );
                  //TEMPORARY DISABLING ADS
                  //_interstitialAd!.show();
                }
              });
        } catch (e) {
          print("Audio error: $e");
        }
      }
    });
    selectedFingerIds.clear();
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

  // Colors for each finger based on its pointer ID
  final List<Color> _fingerColors = [
    Colors.red,
    Colors.blue,
    Colors.green,
    Colors.orange,
    Colors.purple,
    Colors.teal,
    Colors.yellow,
    Colors.pink,
  ];

  Widget _buildFingerCircle(
    int id,
    Offset position,
    bool isWinner,
    bool isEliminated,
  ) {
    final baseColor = _fingerColors[id % _fingerColors.length];
    return Positioned(
      left: position.dx - 60,
      top: position.dy - 60,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Outer circle
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: baseColor.withOpacity(0.3),
              shape: BoxShape.circle,
            ),
          ),
          // Middle circle
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              color: baseColor.withOpacity(0.6),
              shape: BoxShape.circle,
            ),
          ),
          // Inner circle
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: baseColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.4),
                  blurRadius: 6,
                  offset: Offset(2, 2),
                ),
              ],
            ),
          ),
          // Winner or elimination icon
          if (isWinner)
            Text('😊', style: TextStyle(fontSize: 32))
          else if (isEliminated)
            Icon(Icons.close, color: Colors.white, size: 32),
        ],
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
        child: DefaultTextStyle(
          style: TextStyle(color: Colors.deepPurple),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("1. All players place one finger on the play area.\n"),
              Text(
                "2. After 2 seconds, the app will randomly select the winner(s).",
              ),
              SizedBox(height: 12),
              Text(
                "Game Modes:",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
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
                "Add your own voice:",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                "• Tap the Record button to record custom audio.\n"
                "• Your recording will play alongside preset sounds.",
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
    //TEMPORARY DISABLING ADS
    // _bannerAd.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 600),
          child: Column(
            children: [
              Expanded(
                child: Column(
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
                            ...activeFingers.entries
                                .where(
                                  (entry) =>
                                      selectedFingerIds.isEmpty ||
                                      selectedFingerIds.contains(entry.key),
                                )
                                .map((entry) {
                                  final isWinner = selectedFingerIds.contains(
                                    entry.key,
                                  );
                                  return _buildFingerCircle(
                                    entry.key,
                                    entry.value,
                                    isWinner,
                                    false,
                                  );
                                })
                                .toList(),
                          ],
                        ),
                      ),
                    ),

                    // 2. Warning message (if any)
                    if (_warningMessage != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        child: AnimatedOpacity(
                          opacity: 1.0,
                          duration: Duration(milliseconds: 300),
                          child: Material(
                            elevation: 6,
                            borderRadius: BorderRadius.circular(18),
                            color: Colors.orange[400],
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 18,
                              ),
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
                      color: Theme.of(context).colorScheme.surface,
                      padding: const EdgeInsets.only(
                        top: 10,
                        left: 20,
                        right: 20,
                        bottom: 0,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Game mode toggle buttons with gradient background
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF6C63FF), Color(0xFF00C8B3)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 8,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ToggleButtons(
                              isSelected: _modeSelections,
                              onPressed: (index) {
                                setState(() {
                                  // Update toggle selection
                                  for (
                                    int i = 0;
                                    i < _modeSelections.length;
                                    i++
                                  ) {
                                    _modeSelections[i] = i == index;
                                  }
                                  // Set game mode
                                  gameMode = [
                                    'random',
                                    'first',
                                    'elimination',
                                  ][index];
                                  eliminatedFingerIds.clear();
                                  if (gameMode == 'elimination') {
                                    fingersToSelect = 1;
                                  }
                                });
                              },
                              borderRadius: BorderRadius.circular(16),
                              fillColor: Theme.of(context).colorScheme.primary,
                              selectedColor: Theme.of(
                                context,
                              ).colorScheme.onPrimary,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              splashColor: Theme.of(
                                context,
                              ).colorScheme.primaryContainer,
                              borderColor: Theme.of(
                                context,
                              ).colorScheme.primary,
                              selectedBorderColor: Theme.of(
                                context,
                              ).colorScheme.primary,
                              borderWidth: 2,
                              children: [
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: Text(
                                    'Random',
                                    style: TextStyle(fontSize: 14),
                                  ),
                                ),
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: Text(
                                    'First',
                                    style: TextStyle(fontSize: 14),
                                  ),
                                ),
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: Text(
                                    'Elimination',
                                    style: TextStyle(fontSize: 14),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AnimatedScale(
                            scale: _isRecording ? 1.2 : 1.0,
                            duration: Duration(milliseconds: 300),
                            child: RawMaterialButton(
                              onPressed: () async {
                                // existing onPressed logic remains unchanged
                                if (!_isRecordUnlocked) {
                                  // Ask the user if they want to watch an ad
                                  final bool? unlock = await showDialog<bool>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: Text('Unlock Recording'),
                                      content: Text(
                                        //'Watch a video to unlock recording?',
                                        'Press again to start recording',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.of(context).pop(false),
                                          child: Text('No'),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.of(context).pop(true),
                                          child: Text('Yes'),
                                        ),
                                      ],
                                    ),
                                  );
                                  // If the user chose to watch the ad, show it
                                  if (unlock == true) {
                                    if (_isRewardedAdReady &&
                                        _rewardedAd != null) {
                                      // Save current volume
                                      _previousVolume = _audioPlayer.volume;
                                      _rewardedAd!.fullScreenContentCallback =
                                          FullScreenContentCallback(
                                            onAdDismissedFullScreenContent:
                                                (ad) {
                                                  ad.dispose();
                                                  _loadRewardedAd();
                                                  // Restore previous volume
                                                  _audioPlayer.setVolume(
                                                    _previousVolume,
                                                  );
                                                },
                                            onAdFailedToShowFullScreenContent:
                                                (ad, err) {
                                                  ad.dispose();
                                                  _loadRewardedAd();
                                                  // Restore previous volume
                                                  _audioPlayer.setVolume(
                                                    _previousVolume,
                                                  );
                                                },
                                          );
                                      // DISABLING TEMPORARY ADS
                                      /*
                                      _rewardedAd!.show(
                                        onUserEarnedReward: (ad, reward) {
                                          setState(() => _isRecordUnlocked = true);
                                          // ScaffoldMessenger.of(context).showSnackBar(
                                          //   SnackBar(content: Text('Recording unlocked!')),
                                          // );
                                        },
                                      );
                                      */
                                    } else {
                                      // Ad failed or not ready: unlock recording anyway
                                      setState(() => _isRecordUnlocked = true);
                                      //ScaffoldMessenger.of(
                                      //  context,
                                      //).showSnackBar(
                                      //SnackBar(
                                      //content: Text(
                                      // 'Ad failed to load; recording unlocked!',
                                      //  ),
                                      // ),
                                      //);
                                    }
                                  } else {
                                    // User declined: return to home screen
                                    Navigator.of(
                                      context,
                                    ).popUntil((route) => route.isFirst);
                                  }
                                } else {
                                  _toggleRecording();
                                }
                              },
                              fillColor: _isRecording
                                  ? Theme.of(context).colorScheme.error
                                  : Theme.of(context).colorScheme.primary,
                              constraints: BoxConstraints.tight(Size(60, 60)),
                              shape: CircleBorder(),
                              child: Icon(
                                _isRecording ? Icons.stop : Icons.mic,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                          ),
                          SizedBox(width: 16),
                          RawMaterialButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => SoundEditorScreen(
                                    sounds: soundFiles,
                                    onRemove: (path) {
                                      setState(() {
                                        soundFiles.remove(path);
                                        _remainingSounds.remove(path);
                                      });
                                    },
                                  ),
                                ),
                              );
                            },
                            fillColor: Theme.of(context).colorScheme.primary,
                            constraints: BoxConstraints.tight(Size(60, 60)),
                            shape: CircleBorder(),
                            child: Icon(
                              Icons.edit,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 4. Winners slider at the very bottom
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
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
                            label:
                                '${gameMode == 'elimination' ? 1 : fingersToSelect}',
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
              ),
              // DISABLED BANNERs TEMPORARLY
              //if (_isBannerAdReady)
              //  Container(
              //    height: _bannerAd.size.height.toDouble(),
              //    width: _bannerAd.size.width.toDouble(),
              //    child: AdWidget(ad: _bannerAd),
              //  ),
            ],
          ),
        ),
      ),
      // Help button at top right, floating above content
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(top: 80, right: 8),
        child: Align(
          alignment: Alignment.topRight,
          child: FloatingActionButton(
            mini: true,
            backgroundColor: Theme.of(context).colorScheme.secondary,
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

// Screen to list and remove sounds
class SoundEditorScreen extends StatefulWidget {
  final List<String> sounds;
  final void Function(String path) onRemove;
  SoundEditorScreen({required this.sounds, required this.onRemove});
  @override
  _SoundEditorScreenState createState() => _SoundEditorScreenState();
}

class _SoundEditorScreenState extends State<SoundEditorScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Edit Sounds')),
      body: ListView.builder(
        itemCount: widget.sounds.length,
        itemBuilder: (context, index) {
          final path = widget.sounds[index];
          final name = path.split('/').last;
          final isAsset = path.startsWith('assets/');
          return Dismissible(
            key: Key(path),
            direction: isAsset
                ? DismissDirection.none
                : DismissDirection.endToStart,
            onDismissed: (direction) async {
              // Remove from list
              widget.onRemove(path);
              // Delete file if custom
              if (!isAsset) {
                try {
                  await File(path).delete();
                } catch (_) {}
              }
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('$name removed')));
            },
            background: Container(
              color: Colors.red,
              alignment: Alignment.centerRight,
              padding: EdgeInsets.only(right: 16),
              child: Icon(Icons.delete, color: Colors.white),
            ),
            child: ListTile(
              title: Text(name),
              trailing: isAsset ? null : Icon(Icons.delete),
            ),
          );
        },
      ),
    );
  }
}
