import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await WakelockPlus.enable();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const ImageSliderScreen(),
    );
  }
}

enum SlideMode {
  horizontalLTR,
  horizontalRTL,
  verticalTTB,
  verticalBTT,
  fade
}

class ImageSliderScreen extends StatefulWidget {
  const ImageSliderScreen({super.key});

  @override
  State<ImageSliderScreen> createState() => _ImageSliderScreenState();
}

class _ImageSliderScreenState extends State<ImageSliderScreen> with WidgetsBindingObserver {
  late PageController _pageController;
  late List<String> _images;
  int _currentPage = 0;
  Timer? _timer;
  bool _isAutoPlay = false;
  SlideMode _slideMode = SlideMode.horizontalLTR;
  String _bgImage = 'assets/backgrounds/bg2.png'; // Default background image
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _isKeyboardVisible = false;
  Duration _autoPlayInterval = const Duration(seconds: 3);

  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isMusicPlaying = false;
  final List<String> _audioTracks = [
    'audio/bg_music.mp3',
    'audio/bg_music2.mp3',
    'audio/bg_music3.mp3',
  ];
  int _selectedTrackIndex = 0;

  bool get _isFade => _slideMode == SlideMode.fade;
  Axis get _scrollDirection =>
      _slideMode == SlideMode.verticalTTB || _slideMode == SlideMode.verticalBTT
          ? Axis.vertical
          : Axis.horizontal;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchFocusNode.addListener(_handleFocusChange);
    _images = List.generate(72, (index) => 'assets/Godnames/${index + 1}.png');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (var imagePath in _images) {
        precacheImage(AssetImage(imagePath), context);
      }
      // Precache background images
      precacheImage(AssetImage('assets/backgrounds/bg1.png'), context);
      precacheImage(AssetImage('assets/backgrounds/bg2.png'), context);
    });
    _setupController();
    _audioPlayer.onPlayerComplete.listen((event) {
      setState(() => _isMusicPlaying = false);
    });
  }

  void _handleFocusChange() {
    if (!_searchFocusNode.hasFocus && _isKeyboardVisible) {
      setState(() => _isKeyboardVisible = false);
    }
  }

  @override
  void didChangeMetrics() {
    final bottomInset = WidgetsBinding.instance.window.viewInsets.bottom;
    final newKeyboardVisible = bottomInset > 0.0;
    if (newKeyboardVisible != _isKeyboardVisible) {
      setState(() => _isKeyboardVisible = newKeyboardVisible);
    }
  }

  void _setupController() {
    _pageController = PageController(initialPage: _currentPage);
  }

  void _startAutoPlay() {
    _timer?.cancel();
    _timer = Timer.periodic(_autoPlayInterval, (_) {
      if (!mounted) return;
      if (_isFade) {
        setState(() => _currentPage = (_currentPage + 1) % _images.length);
      } else if (_pageController.hasClients) {
        int nextPage = (_currentPage + 1) % _images.length;
        _pageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOutQuad,
        );
        setState(() => _currentPage = nextPage);
      }
    });
  }

  void _stopAutoPlay() {
    _timer?.cancel();
  }

  void _toggleAutoPlay() {
    setState(() {
      _isAutoPlay = !_isAutoPlay;
      _isAutoPlay ? _startAutoPlay() : _stopAutoPlay();
    });
  }

  void _changeSlideMode(SlideMode mode, String bgImage, {bool resetPage = true}) {
    setState(() {
      _slideMode = mode;
      _bgImage = bgImage;
      if (resetPage) {
        _currentPage = 0;
      }
      _setupController();
    });
  }

  Future<void> _refresh() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _images = List.generate(72, (index) => 'assets/Godnames/${index + 1}.png');
      _currentPage = 0;
      _searchController.clear();
      if (!_isFade && _pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
    });
  }

  Future<void> _openListMenu() async {
    try {
      String fileContent = await DefaultAssetBundle.of(context).loadString('assets/list.txt');
      List<String> lines = fileContent
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .toList();

      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: Colors.grey[900],
          title: const Text("Menu List", style: TextStyle(color: Colors.white)),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: lines.length,
              itemBuilder: (_, index) => ListTile(
                title: Text(lines[index], style: const TextStyle(color: Colors.white)),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Close", style: TextStyle(color: Colors.white)),
            )
          ],
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading list.txt: $e')),
      );
    }
  }

  Future<void> _toggleMusic() async {
    try {
      if (_isMusicPlaying) {
        await _audioPlayer.pause();
      } else {
        await _audioPlayer.setReleaseMode(ReleaseMode.loop);
        await _audioPlayer.play(
          AssetSource(_audioTracks[_selectedTrackIndex]),
          volume: 0.5,
        );
      }
      setState(() => _isMusicPlaying = !_isMusicPlaying);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error playing audio: $e')),
      );
    }
  }

  void _handleSearch() {
    FocusScope.of(context).unfocus();
    int num = int.tryParse(_searchController.text) ?? 0;
    if (num > 0 && num <= _images.length) {
      if (!_isFade && _pageController.hasClients) {
        _pageController.jumpToPage(num - 1);
      }
      setState(() {
        _currentPage = num - 1;
        _searchController.clear();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopAutoPlay();
    _pageController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final double iconSize = screenWidth * 0.06;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Container(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: AssetImage(_bgImage),
              fit: BoxFit.cover,
              colorFilter: ColorFilter.mode(
                Colors.black.withOpacity(0.3),
                BlendMode.darken,
              ),
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                AppBar(
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  actions: [
                    IconButton(
                      icon: Icon(Icons.menu, size: iconSize),
                      onPressed: _openListMenu,
                    ),
                    IconButton(
                      icon: Icon(Icons.settings, size: iconSize),
                      onPressed: () async {
                        final result = await Navigator.push<Map<String, dynamic>>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SettingsPage(
                              selectedTrackIndex: _selectedTrackIndex,
                              currentMode: _slideMode,
                              currentImage: _bgImage,
                              currentInterval: _autoPlayInterval.inSeconds,
                            ),
                          ),
                        );
                        if (result != null) {
                          final newTrackIndex = result['selectedTrackIndex'] ?? 0;
                          final newMode = result['mode'] as SlideMode;
                          final newImage = result['image'] as String;
                          final newInterval = result['interval'] ?? 5;

                          setState(() {
                            _selectedTrackIndex = newTrackIndex;
                            if (newMode != _slideMode || newImage != _bgImage) {
                              _changeSlideMode(newMode, newImage, resetPage: true);
                            }
                            _autoPlayInterval = Duration(seconds: newInterval);
                          });

                          if (_isMusicPlaying && newTrackIndex != _selectedTrackIndex) {
                            await _audioPlayer.stop();
                            setState(() => _isMusicPlaying = false);
                          }

                          if (_isAutoPlay && (newInterval != _autoPlayInterval.inSeconds || newMode != _slideMode)) {
                            _stopAutoPlay();
                            _startAutoPlay();
                          }
                        }
                      },
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return Column(
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 3,
                            alignment: WrapAlignment.center,
                            children: [
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: constraints.maxWidth * 0.4,
                                  minWidth: 80,
                                ),
                                child: TextField(
                                  controller: _searchController,
                                  focusNode: _searchFocusNode,
                                  decoration: InputDecoration(
                                    labelText: 'Enter (1–72)',
                                    border: const OutlineInputBorder(),
                                    suffixIcon: IconButton(
                                      icon: Icon(Icons.search, size: iconSize),
                                      onPressed: _handleSearch,
                                    ),
                                  ),
                                  keyboardType: TextInputType.number,
                                  onSubmitted: (_) => _handleSearch(),
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  _isAutoPlay ? Icons.pause : Icons.play_arrow,
                                  size: iconSize,
                                ),
                                onPressed: _toggleAutoPlay,
                              ),
                              IconButton(
                                icon: Icon(
                                  _isMusicPlaying ? Icons.music_note : Icons.music_off,
                                  size: iconSize,
                                ),
                                onPressed: _toggleMusic,
                              ),
                              IconButton(
                                icon: Icon(Icons.refresh, size: iconSize),
                                onPressed: _refresh,
                              ),
                            ],
                          ),

                        ],
                      );
                    },
                  ),
                ),
                Expanded(
                  child: _isFade
                      ? AnimatedSwitcher(
                    duration: const Duration(milliseconds: 700),
                    transitionBuilder: (Widget child, Animation<double> animation) {
                      return FadeTransition(opacity: animation, child: child);
                    },
                    child: Image.asset(
                      _images[_currentPage],
                      key: ValueKey(_currentPage),
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => const Center(
                        child: Text(
                          'Failed to load image',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    ),
                  )
                      : PageView.builder(
                    controller: _pageController,
                    scrollDirection: _scrollDirection,
                    itemCount: _images.length,
                    onPageChanged: (index) => setState(() => _currentPage = index),
                    itemBuilder: (_, index) => Image.asset(
                      _images[index],
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => const Center(
                        child: Text(
                          'Failed to load image',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    ),
                  ),
                ),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: Icon(Icons.arrow_back_ios, size: iconSize),
                      onPressed: () {
                        if (_currentPage > 0) {
                          int prevPage = _currentPage - 1;
                          if (!_isFade && _pageController.hasClients) {
                            _pageController.animateToPage(
                              prevPage,
                              duration: const Duration(milliseconds: 500),
                              curve: Curves.easeInOutQuad,
                            );
                          }
                          setState(() => _currentPage = prevPage);
                        }
                      },
                    ),
                    const SizedBox(width: 170),
                    IconButton(
                      icon: Icon(Icons.arrow_forward_ios, size: iconSize),
                      onPressed: () {
                        if (_currentPage < _images.length - 1) {
                          int nextPage = _currentPage + 1;
                          if (!_isFade && _pageController.hasClients) {
                            _pageController.animateToPage(
                              nextPage,
                              duration: const Duration(milliseconds: 500),
                              curve: Curves.easeInOutQuad,
                            );
                          }
                          setState(() => _currentPage = nextPage);
                        }
                      },
                    ),
                  ],
                ),


                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      '<<<-----------------',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    // const SizedBox(height: 24),

                    const Text(
                      'Scanning Direction',
                      style: TextStyle(
                        color: Colors.yellow,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 5),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SettingsPage extends StatefulWidget {
  final SlideMode currentMode;
  final String currentImage;
  final int selectedTrackIndex;
  final int currentInterval;

  const SettingsPage({
    super.key,
    required this.currentMode,
    required this.currentImage,
    required this.selectedTrackIndex,
    required this.currentInterval,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late SlideMode _selectedMode;
  late String _selectedImage;
  late int _selectedTrack;
  late int _interval;

  final List<Map<String, dynamic>> _modeOptions = [
    {'label': 'Horizontal LTR', 'mode': SlideMode.horizontalLTR},
    {'label': 'Horizontal RTL', 'mode': SlideMode.horizontalRTL},
    {'label': 'Vertical TTB', 'mode': SlideMode.verticalTTB},
    {'label': 'Vertical BTT', 'mode': SlideMode.verticalBTT},
    {'label': 'Fade', 'mode': SlideMode.fade},
  ];

  final List<String> _imageOptions = [
    'assets/backgrounds/bg1.png',
    'assets/backgrounds/bg2.png',
  ];

  final List<String> _audioTracks = [
    'audio/bg_music.mp3',
    'audio/bg_music2.mp3',
    'audio/bg_music3.mp3',
  ];

  @override
  void initState() {
    super.initState();
    _selectedMode = widget.currentMode;
    _selectedImage = widget.currentImage;
    _selectedTrack = widget.selectedTrackIndex;
    _interval = widget.currentInterval;
  }

  void adjustAutoPlayInterval(double value) {
    setState(() => _interval = value.toInt());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[900],
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text("Slide Mode", style: TextStyle(color: Colors.white, fontSize: 18)),
          Wrap(
            spacing: 8,
            children: _modeOptions.map((option) {
              return ChoiceChip(
                label: Text(option['label'], style: const TextStyle(color: Colors.white)),
                selected: _selectedMode == option['mode'],
                onSelected: (_) => setState(() => _selectedMode = option['mode']),
                selectedColor: Colors.deepOrange,
                backgroundColor: Colors.grey,
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          const Text("Background Image", style: TextStyle(color: Colors.white, fontSize: 18)),
          Wrap(
            spacing: 8,
            children: _imageOptions.asMap().entries.map((entry) {
              int index = entry.key;
              String imagePath = entry.value;
              return ChoiceChip(
                label: Text('Background ${index + 1}', style: const TextStyle(color: Colors.white)),
                selected: _selectedImage == imagePath,
                onSelected: (_) => setState(() => _selectedImage = imagePath),
                selectedColor: Colors.deepOrange,
                backgroundColor: Colors.grey,
                avatar: CircleAvatar(
                  backgroundImage: AssetImage(imagePath),
                  radius: 15,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          const Text("Music Track", style: TextStyle(color: Colors.white, fontSize: 18)),
          Column(
            children: List.generate(_audioTracks.length, (index) {
              return RadioListTile<int>(
                title: Text(_audioTracks[index], style: const TextStyle(color: Colors.white)),
                value: index,
                groupValue: _selectedTrack,
                onChanged: (val) => setState(() => _selectedTrack = val!),
              );
            }),
          ),
          const SizedBox(height: 20),
          const Text("Autoplay Interval (seconds)", style: TextStyle(color: Colors.white, fontSize: 18)),
          Slider(
            value: _interval.toDouble(),
            min: 1,
            max: 10,
            divisions: 9,
            label: _interval.toString(),
            onChanged: adjustAutoPlayInterval,
          ),
          const SizedBox(height: 30),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context, {
                'mode': _selectedMode,
                'image': _selectedImage,
                'selectedTrackIndex': _selectedTrack,
                'interval': _interval,
              });
            },
            child: const Text("Apply Settings"),
          ),
        ],
      ),
    );
  }
}