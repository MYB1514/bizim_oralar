import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'words.dart';
import 'package:url_launcher/url_launcher.dart';

const String appVersion = '0.5.0';
const String themeKey = 'bizim_oralar_dark_mode';

/// Kelime tekrar kuralları
const int repeatGap = 2; // Çıkan kelime sonraki 2 oyunda gelmez
const int frequentLimit = 5; // Kelime 5 kez çıkınca...
const int frequentGap = 10; // ...sonraki 10 oyunda gelmez

/// Seçili tema (varsayılan: gece modu)
final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.dark);

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF1F6E6C),
      brightness: brightness,
    ),
    scaffoldBackgroundColor:
        dark ? const Color(0xFF111517) : const Color(0xFFF6F8F7),
    cardColor: dark ? const Color(0xFF1E2427) : Colors.white,
  );
}

Color rankColor(ThemeData theme) => theme.brightness == Brightness.dark
    ? Colors.amber
    : Colors.brown.shade700;

/// Puan seviyesi: alt sınır, unvan, kaçıncı padişah olduğu ve saltanat yılları
class Rank {
  final int minScore;
  final String name;
  final int order;
  final String years;
  final String tdvUrl;

  const Rank(
    this.minScore,
    this.name,
    this.order,
    this.years,
    this.tdvUrl,
  );
}

const List<Rank> ranks = [
  Rank(
    135,
    '1-Fatih Sultan Muhammed Han',
    7,
    '1444–1446, 1451–1481',
    'https://islamansiklopedisi.org.tr/mehmed-ii',
  ),
  Rank(
    120,
    '2-Sultan Selim Han',
    9,
    '1512–1520',
    'https://islamansiklopedisi.org.tr/yavuz-sultan-selim',
  ),
  Rank(
    100,
    '3-Sultan Süleyman Han',
    10,
    '1520–1566',
    'https://islamansiklopedisi.org.tr/kanuni-sultan-suleyman',
  ),
  Rank(
    80,
    '4-Sultan II. Abdülhamid Han',
    34,
    '1876-1909',
    'https://islamansiklopedisi.org.tr/abdulhamid-ii',
  ),
  Rank(
    60,
    '5-IV. Murad Han',
    17,
    '1623–1640',
    'https://islamansiklopedisi.org.tr/murad-iv',
  ),
  Rank(
    40,
    '6-Yıldırım Bayezid Han',
    4,
    '1389-1402',
    'https://islamansiklopedisi.org.tr/bayezid-i',
  ),
  Rank(
    0,
    '7-Osman Gazi',
    1,
    '1299–1324',
    'https://islamansiklopedisi.org.tr/osman-i',
  ),
];

/// Eksi puanlar en alt seviyede sayılır.
String rankFor(int score) => ranks
    .firstWhere((r) => score >= r.minScore, orElse: () => ranks.last)
    .name;

String scoreRangeOf(int index) {
  final min = ranks[index].minScore;
  if (index == 0) return '$min ve üzeri';
  final max = ranks[index - 1].minScore - 1;
  if (index == ranks.length - 1) return '$max ve altı';
  return '$min–$max';
}

/// Tüm seviyeleri listeler; [current] verilirse o seviye vurgulanır.
void showRanks(BuildContext context, {String? current}) {
  final theme = Theme.of(context);

  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Seviyeler'),
      contentPadding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: ranks.length,
          itemBuilder: (context, i) {
            final rank = ranks[i];

            return ListTile(
              dense: true,
              selected: rank.name == current,
              selectedTileColor: theme.colorScheme.primaryContainer,
              selectedColor: theme.colorScheme.onPrimaryContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Text(
                rank.name,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Puan: ${scoreRangeOf(i)}\n'
                    '${rank.order}. Sultan • ${rank.years}',
                  ),
                  const SizedBox(height: 4),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () async {
                      final uri = Uri.parse(rank.tdvUrl);

                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                    },
                    icon: const Icon(
                      Icons.open_in_new,
                      size: 15,
                    ),
                    label: const Text(
                      '--->',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Kapat'),
        ),
      ],
    ),
  );
}

String formatTime(Duration d) =>
    '${d.inMinutes.toString().padLeft(2, '0')}:'
    '${(d.inSeconds % 60).toString().padLeft(2, '0')}';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    final prefs = await SharedPreferences.getInstance();
    themeMode.value =
        (prefs.getBool(themeKey) ?? true) ? ThemeMode.dark : ThemeMode.light;

    await WordLoader.loadFromAsset('assets/Kelime_Listesi.xlsx');
    if (allWords.isEmpty) throw Exception('Excel okundu ama kelime bulunamadı');

    runApp(const BizimOralarApp());
  } catch (e, s) {
    debugPrint('$e\n$s');
    runApp(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: SelectableText('HATA:\n$e\n\n$s'),
        ),
      ),
    ));
  }
}

class BizimOralarApp extends StatelessWidget {
  const BizimOralarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeMode,
      builder: (context, mode, _) => MaterialApp(
        title: 'Bizim Oralar',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: mode,
        home: const ProfileScreen(),
      ),
    );
  }
}

/// Bir kelimenin bir oyuncuya kaç kez ve en son hangi oyunda sorulduğu
class WordStat {
  final int count;
  final int lastGame;

  const WordStat(this.count, this.lastGame);

  bool isAvailable(int gameNo) =>
      gameNo - lastGame > (count >= frequentLimit ? frequentGap : repeatGap);

  List<int> toJson() => [count, lastGame];

  factory WordStat.fromJson(List<dynamic> json) =>
      WordStat(json[0] as int, json[1] as int);
}

/// Oyuncu profili ve istatistik modeli
class UserProfile {
  final String name;
  int highScore;
  int gamesPlayed;
  int totalScore;

  /// Başlatılan oyun sayısı (yarıda bırakılanlar dahil)
  int gameNo;

  /// Sorulan kelimelerin geçmişi (kelime -> istatistik)
  final Map<String, WordStat> wordHistory;

  UserProfile({
    required this.name,
    this.highScore = 0,
    this.gamesPlayed = 0,
    this.totalScore = 0,
    this.gameNo = 0,
    Map<String, WordStat>? wordHistory,
  }) : wordHistory = wordHistory ?? {};

  double get averageScore => gamesPlayed == 0 ? 0.0 : totalScore / gamesPlayed;

  String get initial =>
      name.trim().isNotEmpty ? toUpperTr(name.trim()[0]) : '?';

  Map<String, dynamic> toJson() => {
        'name': name,
        'highScore': highScore,
        'gamesPlayed': gamesPlayed,
        'totalScore': totalScore,
        'gameNo': gameNo,
        'wordHistory':
            wordHistory.map((word, stat) => MapEntry(word, stat.toJson())),
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        name: json['name'] as String,
        highScore: json['highScore'] as int? ?? 0,
        gamesPlayed: json['gamesPlayed'] as int? ?? 0,
        totalScore: json['totalScore'] as int? ?? 0,
        gameNo: json['gameNo'] as int? ?? 0,
        wordHistory: (json['wordHistory'] as Map<String, dynamic>?)?.map(
          (word, stat) =>
              MapEntry(word, WordStat.fromJson(stat as List<dynamic>)),
        ),
      );
}

/// Her oyunda hangi uzunluktan kaç kelime sorulacağı (toplam 10).
/// 11 anahtarı "11 ve üzeri" anlamına gelir.
const Map<int, int> wordPlan = {
  4: 1,
  5: 2,
  6: 2,
  7: 1,
  8: 1,
  9: 1,
  10: 1,
  11: 1,
};

/// Telefon Türkçe Q klavye düzeni (3 satır)
const List<List<String>> turkishQRows = [
  ['E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P', 'Ğ', 'Ü'],
  ['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L', 'Ş', 'İ'],
  ['Z', 'C', 'V', 'B', 'N', 'M', 'Ö', 'Ç'],
];

String toUpperTr(String input) {
  return input
      .replaceAll('i', 'İ')
      .replaceAll('ı', 'I')
      .toUpperCase()
      .trim();
}

/// 1. EKRAN: Kullanıcı Seçimi ve Yeni Kullanıcı Ekleme (Maks 3 Kullanıcı)
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const String _storageKey = 'bizim_oralar_profiles_v1';
  List<UserProfile> _profiles = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadProfiles();
  }

  Future<void> _loadProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null) {
      final List decoded = jsonDecode(raw);
      _profiles = decoded.map((e) => UserProfile.fromJson(e)).toList();
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _saveProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_profiles.map((e) => e.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }

  Future<void> _showAddProfileDialog() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Yeni Oyuncu'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'İsim',
            hintText: '',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (val) => Navigator.pop(context, val.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Ekle'),
          ),
        ],
      ),
    );

    if (name != null && name.isNotEmpty && _profiles.length < 3) {
      setState(() {
        _profiles.add(UserProfile(name: name));
      });
      await _saveProfiles();
    }
  }

  Future<void> _confirmDeleteProfile(UserProfile profile) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Oyuncuyu Sil'),
        content: Text(
          '"${profile.name}" adlı oyuncu, en iyi puan ve tüm istatistikleriyle '
          'birlikte silinecek. Bu işlem geri alınamaz. Emin misin?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade700,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _profiles.remove(profile));
    await _saveProfiles();
  }

  Future<void> _toggleTheme() async {
    final dark = themeMode.value != ThemeMode.dark;
    themeMode.value = dark ? ThemeMode.dark : ThemeMode.light;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(themeKey, dark);
  }

  Future<void> _openGame(int index) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          user: _profiles[index],
          onStatsUpdated: () async {
            await _saveProfiles();
            if (mounted) setState(() {});
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: theme.brightness == Brightness.dark
                      ? 'Gündüz moduna geç'
                      : 'Gece moduna geç',
                  icon: Icon(
                    theme.brightness == Brightness.dark
                        ? Icons.light_mode
                        : Icons.dark_mode,
                  ),
                  onPressed: _toggleTheme,
                ),
              ),
              Text(
                'Bizim Oralar',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _profiles.isEmpty
                    ? 'Başlamak için + işaretine basıp oyuncu ekle'
                    : 'Devam etmek için bir oyuncu seç',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 20,
                  runSpacing: 20,
                  children: [
                    ...List.generate(_profiles.length, (i) {
                      final p = _profiles[i];
                      return Stack(
                        children: [
                          InkWell(
                            onTap: () => _openGame(i),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              width: 145,
                              padding: const EdgeInsets.symmetric(
                                vertical: 16,
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: theme.cardColor,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: theme.colorScheme.primary
                                      .withOpacity(0.25),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                    radius: 34,
                                    backgroundColor: theme.colorScheme.primary,
                                    child: Text(
                                      p.initial,
                                      style: TextStyle(
                                        fontSize: 30,
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.onPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'En iyi: ${p.highScore}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                  if (p.highScore > 0)
                                    InkWell(
                                      onTap: () => showRanks(
                                        context,
                                        current: p.gamesPlayed == 0
                                            ? null
                                            : rankFor(p.highScore),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 2,
                                        ),
                                        child: Text(
                                          p.gamesPlayed == 0
                                              ? 'Seviyeler'
                                              : rankFor(p.highScore),
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: rankColor(theme),
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                        ),
                                      ),
                                    ),
                                  const SizedBox(height: 0),
                                  Text(
                                    'Oyun: ${p.gamesPlayed}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Ort: ${p.averageScore.toStringAsFixed(1)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            top: 0,
                            right: 0,
                            child: IconButton(
                              tooltip: 'Oyuncuyu sil',
                              icon: const Icon(Icons.delete_outline, size: 20),
                              color: theme.colorScheme.onSurfaceVariant,
                              onPressed: () => _confirmDeleteProfile(p),
                            ),
                          ),
                        ],
                      );
                    }),
                    if (_profiles.length < 3)
                      InkWell(
                        onTap: _showAddProfileDialog,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 145,
                          height: 200,
                          decoration: BoxDecoration(
                            color: theme.cardColor,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: theme.colorScheme.primary.withOpacity(0.4),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              CircleAvatar(
                                radius: 34,
                                backgroundColor:
                                    theme.colorScheme.primaryContainer,
                                child: Icon(
                                  Icons.add,
                                  size: 36,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _profiles.isEmpty ? 'Oyuncu Ekle' : 'Yeni',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              const Spacer(),
              Text(
                'Her oyunda ${allWords.length} kelimeden 10 soru bulunur.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 4),
              const Text(
                'BABATÜRK - Sürüm $appVersion',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 2. EKRAN: Oyun Ekranı
class GameScreen extends StatefulWidget {
  final UserProfile user;
  final Future<void> Function() onStatsUpdated;

  const GameScreen({
    super.key,
    required this.user,
    required this.onStatsUpdated,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final Random _random = Random();
  final AudioPlayer _audioPlayer = AudioPlayer();

  void _playSound(String name) {
    // Her oyun olayı için ayrı kısa ses dosyası kullanılır.
    unawaited(
      _audioPlayer.stop().then(
        (_) => _audioPlayer.play(AssetSource('audio/$name.wav')),
      ),
    );
  }

  /// Harf açma sınırı: tahminle bulunan (mavi) harfler düşüldükten sonra
  /// kalan harf sayısının yarısı (yukarı yuvarlanır).
  int get _maxRevealCount =>
      ((_currentWord.word.length - _correctIndices.length) / 2).ceil();

  late List<WordItem> _gameWords;
  int _currentIndex = 0;
  int _currentScore = 0;

  // Açılan harflerin indeksleri ve kullanıcı girişleri (index -> harf)
  Set<int> _revealedIndices = {};
  Map<int, String> _typedLetters = {};

  bool _isTransitioning = false;
  bool _gameFinished = false;

  // Doğru bilinen sorudan kazanılan puan (henüz bilinmediyse null)
  int? _earned;

  // Klavye tuş renkleri (harf -> renk)
  Map<String, Color> _keyColors = {};

  // 1 saniyelik popup durumu
  String? _popupText;
  Color _popupColor = Colors.green;
  Timer? _popupTimer;

  // Soru ve toplam süre
  final Stopwatch _questionWatch = Stopwatch();
  final Stopwatch _totalWatch = Stopwatch();
  Timer? _clockTimer;

  // Kutu renkleri (indeks -> renk). Mavi olanlar kelime bitene kadar kilitli.
  Map<int, Color> _feedback = {};
  Set<int> _correctIndices = {};
  bool _showingWrong = false;

  @override
  void initState() {
    super.initState();
    _startNewGame();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_gameFinished) setState(() {});
    });
  }

  @override
  void dispose() {
    _popupTimer?.cancel();
    _clockTimer?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  void _startNewGame() {
    _popupTimer?.cancel();
    _playSound('new_game');
    widget.user.gameNo += 1;
    final gameNo = widget.user.gameNo;
    final history = widget.user.wordHistory;

    List<WordItem> pick(int length, int count) {
      final list = allWords
          .where((w) => length >= 11 ? w.length >= 11 : w.length == length)
          .toList()
        ..shuffle(_random);

      bool available(WordItem w) =>
          history[w.word]?.isAvailable(gameNo) ?? true;

      final fresh = list.where(available).toList();
      // Uygun kelime yetmezse en uzun süredir sorulmayanlarla tamamlanır.
      final blocked = list.where((w) => !available(w)).toList()
        ..sort((a, b) =>
            history[a.word]!.lastGame.compareTo(history[b.word]!.lastGame));
      return [...fresh, ...blocked].take(count).toList();
    }

    // Sorular kısadan uzuna doğru gelir.
    _gameWords = [
      for (final entry in wordPlan.entries) ...pick(entry.key, entry.value),
    ];

    _currentIndex = 0;
    _currentScore = 0;
    _revealedIndices = {};
    _typedLetters = {};
    _isTransitioning = false;
    _gameFinished = false;
    _popupText = null;
    _feedback = {};
    _correctIndices = {};
    _showingWrong = false;
    _earned = null;
    _keyColors = {};
    _totalWatch
      ..reset()
      ..start();
    _questionWatch
      ..reset()
      ..start();
    _recordAskedWord();
    setState(() {});
  }

  WordItem get _currentWord => _gameWords[_currentIndex];

  /// Ekrana gelen kelimeyi oyuncunun geçmişine yazar ve kaydeder.
  void _recordAskedWord() {
    final history = widget.user.wordHistory;
    final old = history[_currentWord.word];
    // 5'e ulaşıp cezasını çeken kelimenin sayacı baştan başlar.
    final count =
        (old == null || old.count >= frequentLimit) ? 1 : old.count + 1;
    history[_currentWord.word] = WordStat(count, widget.user.gameNo);
    unawaited(widget.onStatsUpdated());
  }

  void _showTimedPopup(
    String text,
    Color color, {
    VoidCallback? onComplete,
    Duration duration = const Duration(seconds: 1),
  }) {
    _popupTimer?.cancel();
    setState(() {
      _popupText = text;
      _popupColor = color;
    });

    _popupTimer = Timer(duration, () {
      if (!mounted) return;
      setState(() => _popupText = null);
      onComplete?.call();
    });
  }

  Future<void> _advanceToNextOrFinish() async {
    if (_currentIndex < _gameWords.length - 1) {
      setState(() {
        _currentIndex++;
        _revealedIndices = {};
        _typedLetters = {};
        _feedback = {};
        _correctIndices = {};
        _showingWrong = false;
        _isTransitioning = false;
        _earned = null;
        _keyColors = {};
      });
      _recordAskedWord();
      _questionWatch
        ..reset()
        ..start();
      _totalWatch.start();
      _playSound('new_question');
    } else {
      widget.user.gamesPlayed += 1;
      widget.user.totalScore += _currentScore;
      final isNewRecord = _currentScore > widget.user.highScore;
      if (isNewRecord) {
        widget.user.highScore = _currentScore;
      }
      _playSound('game_over');
      if (isNewRecord) {
        Future.delayed(const Duration(milliseconds: 1100), () {
          if (mounted) _playSound('personal_record');
        });
      }
      await widget.onStatsUpdated();
      if (mounted) {
        setState(() {
          _isTransitioning = false;
          _gameFinished = true;
        });
      }
    }
  }

  void _revealLetter() {
    if (_isTransitioning || _gameFinished) return;

    // Harf açma sınırına ulaşıldıysa pas geç.
    if (_revealedIndices.length >= _maxRevealCount) {
      _skipQuestion(_currentWord.word);
      return;
    }

    final target = _currentWord.word;
    final hidden = <int>[];
    for (int i = 0; i < target.length; i++) {
      if (!_revealedIndices.contains(i) && !_correctIndices.contains(i)) {
        hidden.add(i);
      }
    }
    if (hidden.isEmpty) {
      _skipQuestion(_currentWord.word);
      return;
    }
    _clearFeedback();

    final chosen = hidden[_random.nextInt(hidden.length)];
    final updatedRevealed = {..._revealedIndices, chosen};
    final updatedTyped = {..._typedLetters}..remove(chosen);

    setState(() {
      _revealedIndices = updatedRevealed;
      _typedLetters = updatedTyped;
      _keyColors[toUpperTr(target)[chosen]] = Colors.blue.shade700;
    });
    _playSound('letter');

    // Güvenlik: sınır dolduğunda sonraki dokunuş Pas Geç olarak çalışır.
  }

  void _skipQuestion(String word) {
    if (_isTransitioning || _gameFinished) return;
    _isTransitioning = true;
    _stopClocks();
    _playSound('skip');
    _showTimedPopup(
      '0 puan • $word',
      Colors.orange.shade800,
      duration: const Duration(seconds: 2),
      onComplete: _advanceToNextOrFinish,
    );
  }

  void _stopClocks() {
    _questionWatch.stop();
    _totalWatch.stop();
  }

  /// Yanlış tahminden sonraki ilk dokunuşta mavi harfler dışındakileri siler.
  void _clearFeedback() {
    if (!_showingWrong) return;
    setState(() {
      _showingWrong = false;
      _typedLetters.removeWhere((i, _) => !_correctIndices.contains(i));
      _feedback.removeWhere((i, _) => !_correctIndices.contains(i));
    });
  }

  /// Mavi: harf doğru yerde. Kırmızı: harf kelimede var ama yeri yanlış.
  Map<int, Color> _evaluate(String guess, String answer) {
    final result = <int, Color>{};
    final remaining = <String, int>{};
    for (int i = 0; i < answer.length; i++) {
      if (_revealedIndices.contains(i)) continue;
      if (guess[i] == answer[i]) {
        result[i] = Colors.blue.shade700;
      } else {
        remaining[answer[i]] = (remaining[answer[i]] ?? 0) + 1;
      }
    }
    for (int i = 0; i < answer.length; i++) {
      if (_revealedIndices.contains(i) || result.containsKey(i)) continue;
      final left = remaining[guess[i]] ?? 0;
      if (left > 0) {
        result[i] = Colors.red.shade700;
        remaining[guess[i]] = left - 1;
      }
    }
    for (int i = 0; i < answer.length; i++) {
      if (!_revealedIndices.contains(i) && !result.containsKey(i)) {
        result[i] = Colors.grey.shade700;
      }
    }
    return result;
  }

  /// Klavyeyi tahmine göre boyar. Mavi olan tuş bir daha renk değiştirmez.
  void _updateKeyColors(String guess, String answer) {
    for (int i = 0; i < answer.length; i++) {
      final letter = guess[i];
      if (letter == answer[i]) {
        _keyColors[letter] = Colors.blue.shade700;
      } else if (_keyColors[letter] != Colors.blue.shade700) {
        _keyColors[letter] = answer.contains(letter)
            ? Colors.red.shade700
            : Colors.grey.shade700;
      }
    }
  }

  void _onKeyTap(String letter) {
    if (_isTransitioning || _gameFinished) return;
    _clearFeedback();
    final wordLen = _currentWord.word.length;

    for (int i = 0; i < wordLen; i++) {
      if (!_revealedIndices.contains(i) && !_typedLetters.containsKey(i)) {
        setState(() => _typedLetters[i] = letter);
        _playSound('key');
        return;
      }
    }
  }

  void _onBackspace() {
    if (_isTransitioning || _gameFinished) return;
    if (_showingWrong) {
      _clearFeedback();
      return;
    }
    final wordLen = _currentWord.word.length;

    for (int i = wordLen - 1; i >= 0; i--) {
      if (!_revealedIndices.contains(i) &&
          !_correctIndices.contains(i) &&
          _typedLetters.containsKey(i)) {
        setState(() => _typedLetters.remove(i));
        return;
      }
    }
  }

  String _buildCurrentGuess() {
    final answer = toUpperTr(_currentWord.word);
    final buffer = StringBuffer();
    for (int i = 0; i < answer.length; i++) {
      if (_revealedIndices.contains(i)) {
        buffer.write(answer[i]);
      } else {
        buffer.write(_typedLetters[i] ?? '');
      }
    }
    return buffer.toString();
  }

  void _submitGuess() {
    if (_isTransitioning || _gameFinished || _showingWrong) return;
    final answer = toUpperTr(_currentWord.word);
    final guess = _buildCurrentGuess();
    if (guess.length < answer.length) return;

    if (guess == answer) {
      _playSound('correct');
      final remainingLetters = answer.length - _revealedIndices.length;
      final earned =
          _revealedIndices.isEmpty ? answer.length * 2 : remainingLetters;
      _isTransitioning = true;
      _stopClocks();
      setState(() {
        _earned = earned;
        _currentScore += earned;
        _updateKeyColors(guess, answer);
        _revealedIndices = Set.from(List.generate(answer.length, (i) => i));
        _typedLetters.clear();
      });
      _showTimedPopup(
        'Doğru! +$earned puan',
        Colors.green.shade700,
        onComplete: _advanceToNextOrFinish,
      );
    } else {
      _playSound('wrong');
      setState(() {
        _currentScore -= 1;
        _feedback = _evaluate(guess, answer);
        _updateKeyColors(guess, answer);
        _correctIndices = {
          for (int i = 0; i < answer.length; i++)
            if (!_revealedIndices.contains(i) && guess[i] == answer[i]) i,
        };
        _showingWrong = true;
      });
      _showTimedPopup(
        'Yanlış! -1 puan',
        Colors.red.shade700,
      );
    }
  }

  Widget _legendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }

  Widget _letterKey(ThemeData theme, String letter) {
    final color = _keyColors[letter];
    final absent = color == Colors.grey.shade700;
    final background = (color == null || absent) ? theme.cardColor : color;
    final foreground = absent
        ? theme.colorScheme.onSurface.withOpacity(0.22)
        : (color == null ? theme.colorScheme.onSurface : Colors.white);

    return ElevatedButton(
      onPressed: _isTransitioning ? null : () => _onKeyTap(letter),
      style: ElevatedButton.styleFrom(
        padding: EdgeInsets.zero,
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: background,
        disabledForegroundColor: foreground,
        elevation: absent ? 0 : 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(7),
        ),
      ),
      child: Text(
        letter,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = _currentWord;
    final wordLen = current.word.length;
    final isSkipMode =
        _earned == null && _revealedIndices.length >= _maxRevealCount;
    final potentialPoints = _revealedIndices.isEmpty
        ? wordLen * 2
        : wordLen - _revealedIndices.length;
    final highlight = _earned != null || _revealedIndices.isEmpty;
    final pointsText = _earned != null
        ? 'Kazanılan Puan: +$_earned'
        : _revealedIndices.isEmpty
            ? 'Kazanılacak Puan: $potentialPoints\n(x2 Bonus!)'
            : 'Kazanılacak Puan: $potentialPoints';

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.user.name),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'En iyi: ${widget.user.highScore}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            _gameFinished
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Card(
                        color: theme.cardColor,
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.emoji_events,
                                size: 64,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Oyun Tamamlandı!',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Bu Oyun Puanı: $_currentScore',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: () => showRanks(
                                  context,
                                  current: rankFor(_currentScore),
                                ),
                                icon: Icon(
                                  Icons.info_outline,
                                  color: rankColor(theme),
                                ),
                                label: Text(
                                  'Seviye: ${rankFor(_currentScore)}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: rankColor(theme),
                                  ),
                                ),
                              ),
                              Text(
                                'Toplam süre: ${formatTime(_totalWatch.elapsed)}',
                              ),
                              const SizedBox(height: 12),
                              Text('En iyi: ${widget.user.highScore}'),
                              Text('Toplam Oyun: ${widget.user.gamesPlayed}'),
                              Text(
                                'Ortalama Puan: ${widget.user.averageScore.toStringAsFixed(1)}',
                              ),
                              const SizedBox(height: 24),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  OutlinedButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('Ana Ekran'),
                                  ),
                                  const SizedBox(width: 12),
                                  FilledButton(
                                    onPressed: _startNewGame,
                                    child: const Text('Tekrar Oyna'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Üst bilgi çubuğu
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Soru ${_currentIndex + 1} / ${_gameWords.length} ($wordLen Harf)',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Puan: $_currentScore',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Soru süresi: ${formatTime(_questionWatch.elapsed)}',
                            ),
                            Text(
                              'Toplam süre: ${formatTime(_totalWatch.elapsed)}',
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Sözlük açıklaması kartı
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: theme.cardColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color:
                                  theme.colorScheme.primary.withOpacity(0.2),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Sözlük Anlamı',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                current.description,
                                style: const TextStyle(
                                  fontSize: 17,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Kazanılacak / kazanılan puan göstergesi
                        Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 14,
                          ),
                          decoration: BoxDecoration(
                            color: highlight
                                ? (theme.brightness == Brightness.dark
                                    ? Colors.green.shade900
                                    : Colors.green.shade50)
                                : theme.colorScheme.primaryContainer
                                    .withOpacity(0.55),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            pointsText,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: highlight
                                  ? (theme.brightness == Brightness.dark
                                      ? Colors.green.shade100
                                      : Colors.green.shade800)
                                  : theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),

                        // Harf kutuları: uzun kelimelerde küçülür, sığmazsa alt satıra geçer
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final gap = wordLen > 8 ? 4.0 : 7.0;
                            final boxWidth =
                                ((constraints.maxWidth - gap * (wordLen - 1)) /
                                        wordLen)
                                    .clamp(28.0, 44.0)
                                    .toDouble();
                            return Wrap(
                              alignment: WrapAlignment.center,
                              spacing: gap,
                              runSpacing: 7,
                              children: List.generate(wordLen, (i) {
                                final isRevealed = _revealedIndices.contains(i);
                                final ch = isRevealed
                                    ? current.word[i]
                                    : (_typedLetters[i] ?? '');
                                return Container(
                                  width: boxWidth,
                                  height: boxWidth + 10,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: isRevealed
                                        ? theme.colorScheme.primary
                                        : (_feedback[i] ?? theme.cardColor),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isRevealed
                                          ? theme.colorScheme.primary
                                          : (ch.isNotEmpty
                                              ? theme.colorScheme.secondary
                                              : Colors.grey.shade400),
                                      width: 1.6,
                                    ),
                                  ),
                                  child: Text(
                                    ch,
                                    style: TextStyle(
                                      fontSize: boxWidth * 0.5,
                                      fontWeight: FontWeight.bold,
                                      color: isRevealed
                                          ? theme.colorScheme.onPrimary
                                          : (_feedback.containsKey(i)
                                              ? Colors.white
                                              : theme.colorScheme.onSurface),
                                    ),
                                  ),
                                );
                              }),
                            );
                          },
                        ),
                        const SizedBox(height: 20),

                        // Harf Aç ve Tahmin Et butonları
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed:
                                    _isTransitioning ? null : _revealLetter,
                                icon: Icon(
                                  isSkipMode
                                      ? Icons.skip_next
                                      : Icons.lightbulb_outline,
                                ),
                                label: Text(
                                  isSkipMode ? 'Geç' : 'Harf Aç',
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 13,
                                  ),
                                  foregroundColor: isSkipMode
                                      ? Colors.white
                                      : theme.colorScheme.primary,
                                  backgroundColor: isSkipMode
                                      ? Colors.orange
                                      : Colors.transparent,
                                  side: BorderSide(
                                    color: isSkipMode
                                        ? Colors.orange
                                        : theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed:
                                    _isTransitioning ? null : _submitGuess,
                                icon: const Icon(Icons.check),
                                label: const Text('Tahmin Et'),
                                style: FilledButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 13),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),

                        // Telefon Türkçe Q Klavye
                        ...turkishQRows.map((row) {
                          final isLastRow = row == turkishQRows.last;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                ...row.map((letter) {
                                  return Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 2,
                                      ),
                                      child: SizedBox(
                                        height: 46,
                                        child: _letterKey(theme, letter),
                                      ),
                                    ),
                                  );
                                }),
                                if (isLastRow) ...[
                                  const SizedBox(width: 4),
                                  SizedBox(
                                    width: 52,
                                    height: 46,
                                    child: OutlinedButton(
                                      onPressed: _isTransitioning
                                          ? null
                                          : _onBackspace,
                                      style: OutlinedButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(7),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.backspace_outlined,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: theme.cardColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 12,
                            runSpacing: 6,
                            children: [
                              _legendItem(
                                Colors.blue.shade700,
                                'Doğru yerde',
                              ),
                              _legendItem(
                                Colors.red.shade700,
                                'Kelimenin içinde, yeri yanlış',
                              ),
                              _legendItem(
                                Colors.grey.shade500,
                                'Kelimenin içinde yok',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

            // 1 saniyede otomatik kapanan popup
            if (_popupText != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Material(
                      elevation: 10,
                      borderRadius: BorderRadius.circular(18),
                      color: _popupColor,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 18,
                        ),
                        child: Text(
                          _popupText!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}