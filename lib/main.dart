import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:math_expressions/math_expressions.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(App(prefs: prefs));
}

class App extends StatelessWidget {
  const App({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFF030712);
    const cardBg = Color(0xFF0B1220);
    const border = Color(0xFF1F2937);
    const accent = Color(0xFF22D3EE);
    const accentSoft = Color(0xFF0E2230);

    final baseTheme = ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        primary: accent,
        onPrimary: Color(0xFF001018),
        secondary: Color(0xFF93C5FD),
        surface: cardBg,
        onSurface: Color(0xFFE2E8F0),
        surfaceContainerHighest: Color(0xFF111827),
      ),
      textTheme: ThemeData.dark().textTheme.apply(
        bodyColor: const Color(0xFFE2E8F0),
        displayColor: const Color(0xFFF8FAFC),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        foregroundColor: Color(0xFFE2E8F0),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: const CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Color(0xFF0F172A),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
          borderSide: BorderSide(color: Color(0xFF22D3EE)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardBg,
        indicatorColor: accentSoft,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected)
                ? accent
                : const Color(0xFF94A3B8),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith<Color?>(
            (states) => states.contains(WidgetState.selected)
                ? const Color(0xFF164E63)
                : const Color(0xFF0F172A),
          ),
          foregroundColor: WidgetStateProperty.resolveWith<Color?>(
            (_) => const Color(0xFFE2E8F0),
          ),
          side: const WidgetStatePropertyAll(BorderSide(color: border)),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(10)),
            ),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: const Color(0xFF001018),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFE2E8F0),
          side: const BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(color: border),
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Goofish Calc',
      theme: baseTheme,
      home: HomePage(prefs: prefs),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  static const _prefsKey = 'app_state_v1';
  static const _cbrUrl = 'https://www.cbr-xml-daily.ru/daily_json.js';
  static const _releasesApiUrl =
      'https://api.github.com/repos/zxzum/Goofish-Calculator/releases/latest';
  static const _releasesPageUrl =
      'https://github.com/zxzum/Goofish-Calculator/releases';
  static final RegExp _urlPattern = RegExp(
    'https?:\\/\\/[^\\s<>"\'）】」]+',
    caseSensitive: false,
  );
  static final RegExp _cjkPattern = RegExp(r'[\u4E00-\u9FFF]');
  static final RegExp _itemIdPattern = RegExp(
    r'(?:itemId=|item\?id=|[?&]id=)(?<id>\d{8,})',
    caseSensitive: false,
  );
  static const Map<String, String> _browserHeaders = <String, String>{
    'user-agent':
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36',
    'accept-language': 'ru-RU,ru;q=0.9,en;q=0.8',
  };

  final _rubFmt = NumberFormat.currency(
    locale: 'ru_RU',
    symbol: '₽',
    decimalDigits: 2,
  );

  late final TextEditingController _itemNameCtrl;
  late final TextEditingController _itemPriceCnyCtrl;
  late final TextEditingController _insurancePercentCtrl;
  late final TextEditingController _commissionCnyCtrl;
  late final TextEditingController _shippingCnyPerKgCtrl;
  late final TextEditingController _weightKgCtrl;
  late final TextEditingController _deliveryRubCtrl;
  late final TextEditingController _otherRubCtrl;
  late final TextEditingController _manualRateCtrl;
  late final TextEditingController _manualUsdRateCtrl;
  late final TextEditingController _cnyRateExtraCtrl;
  late final TextEditingController _usdRateExtraCtrl;
  late final TextEditingController _goofishUrlCtrl;

  late final List<TextEditingController> _controllers;
  Timer? _saveDebounce;

  bool _insuranceEnabled = false;
  bool _commissionEnabled = true;
  bool _shippingEnabled = false;
  bool _useLiveRate = false;
  bool _addMarginToCnyRate = true;
  bool _addMarginToUsdRate = true;
  bool _isFetchingRate = false;
  bool _isParsing = false;
  bool _isTranslatingDescription = false;
  bool _isParserDetailsOpen = false;
  bool _isCheckingUpdate = false;
  int _tabIndex = 0;

  double? _liveRate;
  double? _liveUsdRate;
  String _rateInfo = 'Ручной курс';
  String _parserStatus = 'Вставьте ссылку и нажмите "Парсить".';
  String _appVersion = '...';
  String _updateStatus = 'Нажмите "Проверить обновления".';

  ParsedItem? _parsedItem;
  ReleaseInfo? _releaseInfo;
  List<CustomCalcField> _customFields = CustomCalcField.defaultPreset();

  String _calcExpression = '';
  String _calcDisplay = '0';
  List<String> _calcHistory = <String>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _itemNameCtrl = TextEditingController(text: '');
    _itemPriceCnyCtrl = TextEditingController(text: '');
    _insurancePercentCtrl = TextEditingController(text: '2');
    _commissionCnyCtrl = TextEditingController(text: '250');
    _shippingCnyPerKgCtrl = TextEditingController(text: '0');
    _weightKgCtrl = TextEditingController(text: '1');
    _deliveryRubCtrl = TextEditingController(text: '0');
    _otherRubCtrl = TextEditingController(text: '0');
    _manualRateCtrl = TextEditingController(text: '12');
    _manualUsdRateCtrl = TextEditingController(text: '90');
    _cnyRateExtraCtrl = TextEditingController(text: '1');
    _usdRateExtraCtrl = TextEditingController(text: '1');
    _goofishUrlCtrl = TextEditingController(text: '');

    _controllers = <TextEditingController>[
      _itemNameCtrl,
      _itemPriceCnyCtrl,
      _insurancePercentCtrl,
      _commissionCnyCtrl,
      _shippingCnyPerKgCtrl,
      _weightKgCtrl,
      _deliveryRubCtrl,
      _otherRubCtrl,
      _manualRateCtrl,
      _manualUsdRateCtrl,
      _cnyRateExtraCtrl,
      _usdRateExtraCtrl,
      _goofishUrlCtrl,
    ];

    for (final controller in _controllers) {
      controller.addListener(_scheduleSave);
    }

    _loadState();
    unawaited(_loadAppVersion());
    unawaited(_checkUpdates(promptIfNew: true, silent: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _saveState();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveDebounce?.cancel();
    _saveState();
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _scheduleSave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 350), _saveState);
    if (mounted) {
      setState(() {});
    }
  }

  void _loadState() {
    final raw = widget.prefs.getString(_prefsKey);
    if (raw == null) {
      return;
    }

    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      _itemNameCtrl.text = (data['itemName'] as String?) ?? '';
      _itemPriceCnyCtrl.text = (data['itemPriceCny'] as String?) ?? '';
      _insurancePercentCtrl.text = (data['insurancePercent'] as String?) ?? '2';
      _commissionCnyCtrl.text = (data['commissionCny'] as String?) ?? '250';
      _shippingCnyPerKgCtrl.text = (data['shippingCnyPerKg'] as String?) ?? '0';
      _weightKgCtrl.text = (data['weightKg'] as String?) ?? '1';
      _deliveryRubCtrl.text = (data['deliveryRub'] as String?) ?? '0';
      _otherRubCtrl.text = (data['otherRub'] as String?) ?? '0';
      _manualRateCtrl.text = (data['manualRate'] as String?) ?? '12';
      _manualUsdRateCtrl.text = (data['manualUsdRate'] as String?) ?? '90';
      _cnyRateExtraCtrl.text = (data['cnyRateExtra'] as String?) ?? '1';
      _usdRateExtraCtrl.text = (data['usdRateExtra'] as String?) ?? '1';
      _goofishUrlCtrl.text = (data['goofishUrl'] as String?) ?? '';
      _insuranceEnabled = (data['insuranceEnabled'] as bool?) ?? false;
      _commissionEnabled = (data['commissionEnabled'] as bool?) ?? true;
      _shippingEnabled = (data['shippingEnabled'] as bool?) ?? false;
      _useLiveRate = (data['useLiveRate'] as bool?) ?? false;
      _addMarginToCnyRate = (data['addMarginToCnyRate'] as bool?) ?? true;
      _addMarginToUsdRate = (data['addMarginToUsdRate'] as bool?) ?? true;
      _tabIndex = (data['tabIndex'] as int?) ?? 0;
      _liveRate = (data['liveRate'] as num?)?.toDouble();
      _liveUsdRate = (data['liveUsdRate'] as num?)?.toDouble();
      _rateInfo = (data['rateInfo'] as String?) ?? _rateInfo;
      _parserStatus = (data['parserStatus'] as String?) ?? _parserStatus;
      _calcExpression = (data['calcExpression'] as String?) ?? '';
      _calcDisplay = (data['calcDisplay'] as String?) ?? '0';

      final history = data['calcHistory'];
      if (history is List) {
        _calcHistory = history.map((e) => '$e').toList();
      }

      final parsed = data['parsedItem'];
      if (parsed is Map<String, dynamic>) {
        _parsedItem = ParsedItem.fromJson(parsed);
      }
      final storedFields = data['customFields'];
      if (storedFields is List) {
        _customFields = storedFields
            .whereType<Map<String, dynamic>>()
            .map(CustomCalcField.fromJson)
            .toList();
      }
      if (_customFields.isEmpty) {
        _customFields = CustomCalcField.defaultPreset();
      }

      setState(() {});
      if (_useLiveRate) {
        unawaited(_fetchLiveRate(showSnack: false));
      }
    } catch (_) {}
  }

  void _saveState() {
    final data = <String, dynamic>{
      'itemName': _itemNameCtrl.text,
      'itemPriceCny': _itemPriceCnyCtrl.text,
      'insurancePercent': _insurancePercentCtrl.text,
      'commissionCny': _commissionCnyCtrl.text,
      'shippingCnyPerKg': _shippingCnyPerKgCtrl.text,
      'weightKg': _weightKgCtrl.text,
      'deliveryRub': _deliveryRubCtrl.text,
      'otherRub': _otherRubCtrl.text,
      'manualRate': _manualRateCtrl.text,
      'manualUsdRate': _manualUsdRateCtrl.text,
      'cnyRateExtra': _cnyRateExtraCtrl.text,
      'usdRateExtra': _usdRateExtraCtrl.text,
      'goofishUrl': _goofishUrlCtrl.text,
      'insuranceEnabled': _insuranceEnabled,
      'commissionEnabled': _commissionEnabled,
      'shippingEnabled': _shippingEnabled,
      'useLiveRate': _useLiveRate,
      'addMarginToCnyRate': _addMarginToCnyRate,
      'addMarginToUsdRate': _addMarginToUsdRate,
      'tabIndex': _tabIndex,
      'liveRate': _liveRate,
      'liveUsdRate': _liveUsdRate,
      'rateInfo': _rateInfo,
      'parserStatus': _parserStatus,
      'calcExpression': _calcExpression,
      'calcDisplay': _calcDisplay,
      'calcHistory': _calcHistory,
      'parsedItem': _parsedItem?.toJson(),
      'customFields': _customFields.map((e) => e.toJson()).toList(),
    };
    unawaited(widget.prefs.setString(_prefsKey, jsonEncode(data)));
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) {
        return;
      }
      setState(() {
        _appVersion = '${info.version}+${info.buildNumber}';
      });
    } catch (_) {}
  }

  int _compareVersionStrings(String left, String right) {
    List<int> parseNumbers(String input) {
      return RegExp(r'\d+')
          .allMatches(input)
          .map((m) => int.tryParse(m.group(0) ?? '0') ?? 0)
          .toList();
    }

    final l = parseNumbers(left);
    final r = parseNumbers(right);
    final len = l.length > r.length ? l.length : r.length;
    for (var i = 0; i < len; i++) {
      final lv = i < l.length ? l[i] : 0;
      final rv = i < r.length ? r[i] : 0;
      if (lv > rv) {
        return 1;
      }
      if (lv < rv) {
        return -1;
      }
    }
    return 0;
  }

  Future<void> _checkUpdates({
    bool promptIfNew = false,
    bool silent = false,
  }) async {
    if (_isCheckingUpdate) {
      return;
    }
    setState(() {
      _isCheckingUpdate = true;
      if (!silent) {
        _updateStatus = 'Проверяю latest release...';
      }
    });

    try {
      final response = await http.get(
        Uri.parse(_releasesApiUrl),
        headers: <String, String>{
          ..._browserHeaders,
          'accept': 'application/vnd.github+json',
        },
      );
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final payload = jsonDecode(response.body);
      if (payload is! Map<String, dynamic>) {
        throw Exception('Неверный формат ответа GitHub');
      }
      final release = ReleaseInfo.fromGithub(payload);
      final isNewer =
          _compareVersionStrings(release.versionTag, _appVersion) > 0;
      if (!mounted) {
        return;
      }
      setState(() {
        _releaseInfo = release;
        if (!silent) {
          _updateStatus = isNewer
              ? 'Доступно обновление: ${release.versionTag}'
              : 'Установлена актуальная версия.';
        }
      });
      if (isNewer && promptIfNew && mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Доступно обновление'),
            content: Text(
              'Найден релиз ${release.versionTag}. Открыть страницу загрузки APK?',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Позже'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _openExternalUrl(
                    release.apkUrl?.isNotEmpty == true
                        ? release.apkUrl!
                        : release.htmlUrl,
                  );
                },
                child: const Text('Обновить'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        if (!silent) {
          _updateStatus = 'Не удалось проверить обновления: $e';
        }
      });
    } finally {
      if (mounted) {
        setState(() => _isCheckingUpdate = false);
      }
    }
  }

  Future<void> _openExternalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return;
    }
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось открыть ссылку')),
      );
    }
  }

  Future<void> _fetchLiveRate({required bool showSnack}) async {
    if (_isFetchingRate) {
      return;
    }
    setState(() => _isFetchingRate = true);
    try {
      final response = await http.get(Uri.parse(_cbrUrl));
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final valute = data['Valute'] as Map<String, dynamic>;
      final cny = valute['CNY'] as Map<String, dynamic>;
      final usd = valute['USD'] as Map<String, dynamic>;
      final value = (cny['Value'] as num).toDouble();
      final nominal = (cny['Nominal'] as num).toDouble();
      final rate = value / nominal;
      final usdValue = (usd['Value'] as num).toDouble();
      final usdNominal = (usd['Nominal'] as num).toDouble();
      final usdRate = usdValue / usdNominal;
      final date = (data['Date'] as String?) ?? '';
      setState(() {
        _liveRate = rate;
        _liveUsdRate = usdRate;
        _rateInfo = 'ЦБ РФ: ${date.split('T').first}';
      });
      _saveState();
      if (showSnack && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'CNY ${rate.toStringAsFixed(4)} ₽, USD ${usdRate.toStringAsFixed(4)} ₽',
            ),
          ),
        );
      }
    } catch (e) {
      if (showSnack && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось загрузить курс: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isFetchingRate = false);
      }
    }
  }

  Future<void> _parseGoofish() async {
    final rawInput = _goofishUrlCtrl.text.trim();
    if (rawInput.isEmpty) {
      setState(() => _parserStatus = 'Нужна ссылка на товар.');
      return;
    }

    final urls = _extractUrlsFromText(rawInput);
    if (urls.isEmpty) {
      setState(() => _parserStatus = 'В тексте не найдена ссылка.');
      return;
    }

    final pickedUrl = _pickBestUrl(urls);
    final baseUri = Uri.tryParse(pickedUrl);
    if (baseUri == null || !baseUri.hasScheme) {
      setState(() => _parserStatus = 'Ссылка некорректная.');
      return;
    }

    setState(() {
      _isParsing = true;
      _isTranslatingDescription = false;
      _isParserDetailsOpen = false;
      _parserStatus = 'Нормализую ссылку...';
    });

    try {
      final normalizedUri = await _normalizeSourceUri(baseUri);
      final response = await http.get(normalizedUri, headers: _browserHeaders);
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }

      final body = response.body;
      final document = html_parser.parse(body);
      final itemId = _extractItemIdFromText(
        '$rawInput ${normalizedUri.toString()} $body',
      );
      final canonicalUrl = itemId != null
          ? 'https://www.goofish.com/item?id=$itemId'
          : normalizedUri.toString();

      var title = _extractTitle(document, rawInput);
      var images = _extractImages(document, body);
      var imageUrl = images.isEmpty ? null : images.first;
      var price = _extractPrice(document, body);
      var descriptionZh = _extractDescriptionZh(document, body);

      if ((price == null || images.isEmpty) && itemId != null) {
        try {
          final canonicalUri = Uri.parse(
            'https://www.goofish.com/item?id=$itemId',
          );
          final fallbackResponse = await http.get(
            canonicalUri,
            headers: _browserHeaders,
          );
          if (fallbackResponse.statusCode == 200) {
            final fallbackBody = fallbackResponse.body;
            final fallbackDoc = html_parser.parse(fallbackBody);
            final fallbackPrice = _extractPrice(fallbackDoc, fallbackBody);
            final fallbackImages = _extractImages(fallbackDoc, fallbackBody);
            final fallbackDesc = _extractDescriptionZh(
              fallbackDoc,
              fallbackBody,
            );
            final fallbackTitle = _extractTitle(fallbackDoc, rawInput);

            price = fallbackPrice ?? price;
            if (fallbackImages.isNotEmpty) {
              images = fallbackImages;
              imageUrl = fallbackImages.first;
            }
            descriptionZh = fallbackDesc ?? descriptionZh;
            if (fallbackTitle.trim().isNotEmpty) {
              title = fallbackTitle;
            }
          }
        } catch (_) {}
      }

      final parsed = ParsedItem(
        title: title,
        imageUrl: imageUrl,
        images: images,
        priceCny: price,
        sourceUrl: canonicalUrl,
        descriptionZh: descriptionZh,
        descriptionRu: null,
      );

      setState(() {
        _goofishUrlCtrl.text = normalizedUri.toString();
        _parsedItem = parsed;
        _parserStatus = price == null
            ? 'Карточка найдена: ${images.length} фото, цена не извлечена.'
            : 'Карточка распознана: ${images.length} фото, цена ${_formatNumber(price)} ¥.';
      });
      _saveState();

      if (descriptionZh != null && descriptionZh.isNotEmpty) {
        setState(() => _isTranslatingDescription = true);
        final descriptionRu = await _maybeTranslateZhToRu(descriptionZh);
        if (!mounted) {
          return;
        }
        setState(() {
          _isTranslatingDescription = false;
          _parsedItem = ParsedItem(
            title: parsed.title,
            sourceUrl: parsed.sourceUrl,
            priceCny: parsed.priceCny,
            imageUrl: parsed.imageUrl,
            images: parsed.images,
            descriptionZh: parsed.descriptionZh,
            descriptionRu: descriptionRu,
          );
        });
        _saveState();
      }
    } catch (e) {
      setState(() {
        _isTranslatingDescription = false;
        _parserStatus = 'Ошибка парсинга: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isParsing = false);
      }
    }
  }

  List<String> _extractUrlsFromText(String input) {
    return _urlPattern
        .allMatches(input)
        .map(
          (m) => (m.group(0) ?? '')
              .replaceAll('&amp;', '&')
              .replaceFirst(RegExp(r'[，。！？、\)\]】」]+$'), ''),
        )
        .where((e) => e.isNotEmpty)
        .toList();
  }

  String _pickBestUrl(List<String> urls) {
    for (final url in urls) {
      final uri = Uri.tryParse(url);
      if (uri != null && uri.host.toLowerCase().contains('goofish.com')) {
        return url;
      }
    }
    return urls.first;
  }

  String? _extractItemIdFromText(String text) {
    final match = _itemIdPattern.firstMatch(text);
    return match?.namedGroup('id');
  }

  Future<Uri> _normalizeSourceUri(Uri rawUri) async {
    final host = rawUri.host.toLowerCase();
    if (host.contains('goofish.com')) {
      return rawUri;
    }

    if (!_isLikelyShortAlibabaHost(host)) {
      return rawUri;
    }

    try {
      final response = await http.get(rawUri, headers: _browserHeaders);
      final redirected = response.request?.url ?? rawUri;
      if (redirected.host.toLowerCase().contains('goofish.com')) {
        return redirected;
      }

      final htmlLinks = _extractUrlsFromText(response.body);
      for (final htmlLink in htmlLinks) {
        if (htmlLink.contains('goofish.com')) {
          final parsed = Uri.tryParse(htmlLink);
          if (parsed != null) {
            return parsed;
          }
        }
      }

      for (final candidate in _extractGoofishLinksFromRaw(response.body)) {
        final parsed = Uri.tryParse(candidate);
        if (parsed != null) {
          return parsed;
        }
      }

      final decoded = _safeDecodePayload(response.body);
      for (final candidate in _extractGoofishLinksFromRaw(decoded)) {
        final parsed = Uri.tryParse(candidate);
        if (parsed != null) {
          return parsed;
        }
      }

      final itemId = _extractItemIdFromText('${response.body}\n$decoded');
      if (itemId != null) {
        return Uri.parse('https://www.goofish.com/item?id=$itemId');
      }

      return redirected;
    } catch (_) {
      return rawUri;
    }
  }

  bool _isLikelyShortAlibabaHost(String host) {
    final normalized = host.toLowerCase();
    return normalized.contains('m.tb.cn') ||
        normalized.endsWith('tb.cn') ||
        normalized.contains('taobao.com');
  }

  String _extractTitle(dom.Document document, String rawInput) {
    final fromIntro = RegExp(r'「(?<title>[^」]{5,120})」').firstMatch(rawInput);
    final introTitle = fromIntro?.namedGroup('title');
    if (introTitle != null && introTitle.trim().isNotEmpty) {
      return introTitle.trim();
    }

    final ogTitle = document
        .querySelector('meta[property="og:title"]')
        ?.attributes['content'];
    if (ogTitle != null && ogTitle.trim().isNotEmpty) {
      return ogTitle.trim();
    }

    final domTitle = document.querySelector('title')?.text.trim();
    if (domTitle != null && domTitle.isNotEmpty) {
      return domTitle.replaceAll('闲鱼 - 闲不住？上闲鱼！', 'GooFish').trim();
    }
    return 'Товар GooFish';
  }

  List<String> _extractImages(dom.Document document, String body) {
    final collected = <String>[];
    final selectors = <String>[
      '.item-main-window-list-item--gXUlMEkj img',
      '.carouselItem--jwFj0Jpa img',
      '.item-main-window-carousel--OJQgNH3d img',
      'img[class*="ant-image-img"]',
      'meta[property="og:image"]',
    ];

    for (final selector in selectors) {
      for (final node in document.querySelectorAll(selector)) {
        final raw = node.attributes['src'] ?? node.attributes['content'];
        if (raw == null || raw.trim().isEmpty) {
          continue;
        }
        final normalized = _normalizeImageUrl(raw.trim());
        _addIfMarketplaceImage(collected, normalized);
      }
    }

    final bodyCandidates = RegExp(
      "(https?:\\\\?/\\\\?/img\\.alicdn\\.com/[^\\s\"'<>]+|//img\\.alicdn\\.com/[^\\s\"'<>]+)",
      caseSensitive: false,
    ).allMatches(body);
    for (final match in bodyCandidates) {
      final raw = match.group(0);
      if (raw == null || raw.isEmpty) {
        continue;
      }
      _addIfMarketplaceImage(collected, _normalizeImageUrl(raw));
    }

    final byKey = <String, String>{};
    for (final image in collected) {
      final key = image
          .replaceAll(RegExp(r'_(220x10000Q90|790x10000Q90|Q90\.jpg_)'), '')
          .replaceAll(RegExp(r'\.webp$'), '')
          .replaceAll(RegExp(r'\.jpg$'), '');
      final current = byKey[key];
      if (current == null) {
        byKey[key] = image;
        continue;
      }
      if (_imageResolutionScore(image) < _imageResolutionScore(current)) {
        byKey[key] = image;
      }
    }

    final deduplicated = byKey.values.toList()
      ..sort(
        (a, b) => _imageResolutionScore(a).compareTo(_imageResolutionScore(b)),
      );
    return deduplicated;
  }

  String _summaryText(String text, {int maxChars = 170}) {
    final normalized = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.length <= maxChars) {
      return normalized;
    }
    return '${normalized.substring(0, maxChars)}...';
  }

  Future<void> _openParserDetails() async {
    final item = _parsedItem;
    if (item == null || _isParserDetailsOpen) {
      return;
    }
    _isParserDetailsOpen = true;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B1220),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.85,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            builder: (context, controller) {
              final description =
                  (item.descriptionRu ?? item.descriptionZh ?? '').trim();
              return ListView(
                controller: controller,
                padding: const EdgeInsets.all(14),
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Карточка товара',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Text(
                    item.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (item.priceCny != null)
                    Text(
                      '¥ ${_formatNumber(item.priceCny!)}',
                      style: const TextStyle(
                        color: Color(0xFF67E8F9),
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                      ),
                    ),
                  const SizedBox(height: 10),
                  if (item.images.isNotEmpty)
                    SizedBox(
                      height: 120,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: item.images.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              item.images[index],
                              width: 120,
                              height: 120,
                              fit: BoxFit.cover,
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (description.isNotEmpty)
                    Text(
                      description,
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(height: 1.45),
                    ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _openParsedSource,
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Открыть на GooFish'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
    _isParserDetailsOpen = false;
  }

  String? _extractPriceFromNodeText(String? text) {
    if (text == null) {
      return null;
    }
    final normalized = text.replaceAll(RegExp(r'[^0-9.,]'), '');
    return normalized.isEmpty ? null : normalized;
  }

  double? _extractPrice(dom.Document document, String body) {
    final valueNode = document.querySelector('.value--EyQBSInp');
    final valueText = _extractPriceFromNodeText(valueNode?.text);
    final valueNodeParsed = _toDouble(valueText);
    if (valueNodeParsed > 0) {
      return valueNodeParsed;
    }

    final selectors = <String>['.price--OEWLbcxC', '[class*="price--"]'];
    for (final selector in selectors) {
      final candidate = document.querySelector(selector);
      final raw = _extractPriceFromNodeText(candidate?.text);
      if (raw == null) {
        continue;
      }
      final parsed = _toDouble(raw);
      if (parsed > 0) {
        return parsed;
      }
    }

    final patterns = <RegExp>[
      RegExp(
        r'class="value--[^"]*".{0,300}?class="price--[^"]*">(?<value>\d+(?:\.\d+)?)<',
        dotAll: true,
      ),
      RegExp(r'class="price--[^"]*"\s*[^>]*>(?<value>\d+(?:\.\d+)?)<'),
      RegExp(r'"price"\s*:\s*"?(?<value>\d+(?:\.\d+)?)"?'),
      RegExp(r'"sellingPrice"\s*:\s*"?(?<value>\d+(?:\.\d+)?)"?'),
      RegExp(r'(?<value>\d+(?:\.\d+)?)\s*元'),
      RegExp(r'¥\s*(?<value>\d+(?:\.\d+)?)'),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(body);
      if (match == null) {
        continue;
      }
      final value = match.namedGroup('value');
      final parsed = _toDouble(value);
      if (parsed > 0) {
        return parsed;
      }
    }
    return null;
  }

  String _normalizeImageUrl(String url) {
    var normalized = url.trim();
    normalized = normalized.replaceAll(r'\/', '/');
    if (normalized.startsWith('//')) {
      normalized = 'https:$normalized';
    } else if (normalized.startsWith('https://\\/\\/')) {
      normalized = normalized.replaceFirst('https://\\/\\/', 'https://');
    } else if (normalized.startsWith('http://\\/\\/')) {
      normalized = normalized.replaceFirst('http://\\/\\/', 'http://');
    }
    normalized = normalized.replaceAll('\\u002F', '/');
    normalized = normalized.replaceAll('\\/', '/');
    if (normalized.contains('?')) {
      normalized = normalized.split('?').first;
    }
    return normalized.trim();
  }

  void _addIfMarketplaceImage(List<String> out, String normalized) {
    if (!normalized.contains('img.alicdn.com') &&
        !normalized.contains('goofish.com') &&
        !normalized.contains('taobao')) {
      return;
    }
    if (normalized.contains('video.goofish.com') ||
        normalized.contains('.mp4')) {
      return;
    }
    out.add(normalized);
  }

  int _imageResolutionScore(String url) {
    if (url.contains('_790x')) {
      return 0;
    }
    if (url.contains('_Q90') || url.contains('.webp')) {
      return 1;
    }
    return 2;
  }

  String _safeDecodePayload(String payload) {
    try {
      final decoded = Uri.decodeFull(payload);
      if (decoded.isNotEmpty) {
        return decoded;
      }
    } catch (_) {}
    return payload;
  }

  List<String> _extractGoofishLinksFromRaw(String text) {
    final normalized = text
        .replaceAll(r'\/', '/')
        .replaceAll('\\u002F', '/')
        .replaceAll('&amp;', '&');
    final matches = RegExp(
      "https?:\\/\\/(?:www\\.)?goofish\\.com\\/item\\?[^\\s\"'<>]+",
      caseSensitive: false,
    ).allMatches(normalized);
    return matches
        .map((m) => m.group(0) ?? '')
        .where((e) => e.isNotEmpty)
        .toList();
  }

  String? _extractDescriptionZh(dom.Document document, String body) {
    final selectors = <String>[
      '.desc--GaIUKUQY',
      '[class*="desc--"]',
      'meta[name="description"]',
    ];
    for (final selector in selectors) {
      final node = document.querySelector(selector);
      if (node == null) {
        continue;
      }
      final text = (node.attributes['content'] ?? node.text).trim();
      final normalized = text.replaceAll(RegExp(r'\s+'), ' ');
      if (normalized.isNotEmpty && _cjkPattern.hasMatch(normalized)) {
        return normalized;
      }
    }

    final regexMatch = RegExp(
      r'class="desc--[^"]*">\s*<span><span>(?<value>.*?)</span>',
      dotAll: true,
    ).firstMatch(body);
    final fallback = regexMatch?.namedGroup('value');
    if (fallback == null || fallback.trim().isEmpty) {
      return null;
    }
    return fallback
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('\n', ' ')
        .trim();
  }

  Future<String?> _maybeTranslateZhToRu(String input) async {
    final text = input.trim();
    if (text.isEmpty || !_cjkPattern.hasMatch(text)) {
      return null;
    }

    try {
      final uri = Uri.https('translate.googleapis.com', '/translate_a/single', {
        'client': 'gtx',
        'sl': 'zh-CN',
        'tl': 'ru',
        'dt': 't',
        'q': text.length > 1200 ? '${text.substring(0, 1200)}...' : text,
      });
      final response = await http.get(uri, headers: _browserHeaders);
      if (response.statusCode == 200) {
        final payload = jsonDecode(response.body);
        if (payload is List && payload.isNotEmpty && payload.first is List) {
          final chunks = <String>[];
          for (final row in payload.first as List) {
            if (row is List && row.isNotEmpty && row.first is String) {
              chunks.add((row.first as String).trim());
            }
          }
          final translated = chunks
              .join(' ')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
          if (translated.isNotEmpty && !_isMostlyCjk(translated)) {
            return translated;
          }
        }
      }
    } catch (_) {}

    try {
      final uri =
          Uri.https('api.mymemory.translated.net', '/get', <String, String>{
            'q': text.length > 450 ? '${text.substring(0, 450)}...' : text,
            'langpair': 'zh-CN|ru-RU',
          });
      final response = await http.get(uri, headers: _browserHeaders);
      if (response.statusCode != 200) {
        return null;
      }
      final payload = jsonDecode(response.body);
      if (payload is! Map<String, dynamic>) {
        return null;
      }
      final responseData = payload['responseData'];
      if (responseData is! Map<String, dynamic>) {
        return null;
      }
      final translated = (responseData['translatedText'] as String?)?.trim();
      if (translated == null || translated.isEmpty) {
        return null;
      }
      if (_isMostlyCjk(translated)) {
        return null;
      }
      return translated;
    } catch (_) {
      return null;
    }
  }

  bool _isMostlyCjk(String text) {
    if (text.isEmpty) {
      return false;
    }
    final cjkCount = _cjkPattern.allMatches(text).length;
    return cjkCount / text.length > 0.35;
  }

  void _applyParsedPrice() {
    final price = _parsedItem?.priceCny;
    if (price == null) {
      return;
    }
    setState(() => _itemPriceCnyCtrl.text = price.toStringAsFixed(2));
    _saveState();
  }

  void _applyParsedTitle() {
    final title = _parsedItem?.title;
    if (title == null || title.isEmpty) {
      return;
    }
    setState(() => _itemNameCtrl.text = title);
    _saveState();
  }

  Future<void> _openParsedSource() async {
    final source = _parsedItem?.sourceUrl;
    if (source == null || source.isEmpty) {
      return;
    }
    await _openExternalUrl(source);
  }

  void _applyPreset({
    required String insurancePercent,
    required String commissionCny,
    required String shippingPerKg,
    required String weightKg,
  }) {
    setState(() {
      _insuranceEnabled = true;
      _commissionEnabled = true;
      _shippingEnabled = true;
      _insurancePercentCtrl.text = insurancePercent;
      _commissionCnyCtrl.text = commissionCny;
      _shippingCnyPerKgCtrl.text = shippingPerKg;
      _weightKgCtrl.text = weightKg;
    });
    _saveState();
  }

  void _clearOrderInputs() {
    setState(() {
      _itemNameCtrl.text = '';
      _itemPriceCnyCtrl.text = '';
      _insurancePercentCtrl.text = '2';
      _commissionCnyCtrl.text = '250';
      _shippingCnyPerKgCtrl.text = '0';
      _weightKgCtrl.text = '1';
      _deliveryRubCtrl.text = '0';
      _otherRubCtrl.text = '0';
      _manualRateCtrl.text = '12';
      _manualUsdRateCtrl.text = '90';
      _cnyRateExtraCtrl.text = '1';
      _usdRateExtraCtrl.text = '1';
      _insuranceEnabled = false;
      _commissionEnabled = true;
      _shippingEnabled = false;
      _useLiveRate = false;
      _addMarginToCnyRate = true;
      _addMarginToUsdRate = true;
      _customFields = CustomCalcField.defaultPreset();
    });
    _saveState();
  }

  void _calcPress(String token) {
    if (token == 'C') {
      setState(() {
        _calcExpression = '';
        _calcDisplay = '0';
      });
      _saveState();
      return;
    }

    if (token == 'DEL') {
      if (_calcExpression.isEmpty) {
        return;
      }
      setState(() {
        _calcExpression = _calcExpression.substring(
          0,
          _calcExpression.length - 1,
        );
        _calcDisplay = _calcExpression.isEmpty ? '0' : _calcExpression;
      });
      _saveState();
      return;
    }

    if (token == '=') {
      _evaluateExpression();
      return;
    }

    setState(() {
      _calcExpression += token;
      _calcDisplay = _calcExpression;
    });
    _saveState();
  }

  void _evaluateExpression() {
    if (_calcExpression.isEmpty) {
      return;
    }
    try {
      final input = _calcExpression.replaceAll('×', '*').replaceAll('÷', '/');
      final expression = ShuntingYardParser().parse(input);
      final result = RealEvaluator(ContextModel()).evaluate(expression);
      final resultText = _formatNumber(result.toDouble());
      setState(() {
        _calcHistory = <String>[
          '$_calcExpression = $resultText',
          ..._calcHistory,
        ].take(12).toList();
        _calcDisplay = resultText;
        _calcExpression = resultText;
      });
      _saveState();
    } catch (_) {
      setState(() => _calcDisplay = 'Ошибка');
    }
  }

  double _toDouble(String? text) {
    if (text == null) {
      return 0;
    }
    final normalized = text.replaceAll(' ', '').replaceAll(',', '.').trim();
    return double.tryParse(normalized) ?? 0;
  }

  String _formatNumber(double value) {
    if (value % 1 == 0) {
      return value.toInt().toString();
    }
    return value
        .toStringAsFixed(4)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  double _effectiveCnyRate() {
    final base = _useLiveRate
        ? (_liveRate ?? _toDouble(_manualRateCtrl.text))
        : _toDouble(_manualRateCtrl.text);
    final extra = _addMarginToCnyRate ? _toDouble(_cnyRateExtraCtrl.text) : 0.0;
    return base + extra;
  }

  double _effectiveUsdRate() {
    final base = _useLiveRate
        ? (_liveUsdRate ?? _toDouble(_manualUsdRateCtrl.text))
        : _toDouble(_manualUsdRateCtrl.text);
    final extra = _addMarginToUsdRate ? _toDouble(_usdRateExtraCtrl.text) : 0.0;
    return base + extra;
  }

  void _addCustomField() {
    setState(() {
      _customFields = <CustomCalcField>[
        ..._customFields,
        CustomCalcField(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          name: 'Новое поле',
          value: '0',
          currency: CalcCurrency.cny,
          mode: CalcFieldMode.fixed,
          enabled: true,
        ),
      ];
    });
    _saveState();
  }

  void _removeCustomField(String id) {
    setState(() {
      _customFields = _customFields.where((f) => f.id != id).toList();
    });
    _saveState();
  }

  void _updateCustomField(
    String id, {
    String? name,
    String? value,
    CalcCurrency? currency,
    CalcFieldMode? mode,
    bool? enabled,
  }) {
    setState(() {
      _customFields = _customFields.map((field) {
        if (field.id != id) {
          return field;
        }
        return field.copyWith(
          name: name,
          value: value,
          currency: currency,
          mode: mode,
          enabled: enabled,
        );
      }).toList();
    });
    _saveState();
  }

  double _customFieldToRub({
    required CustomCalcField field,
    required double itemPriceCny,
    required double cnyRate,
    required double usdRate,
  }) {
    final numeric = _toDouble(field.value);
    if (numeric <= 0) {
      return 0;
    }
    final itemPriceRub = itemPriceCny * cnyRate;
    final itemPriceUsd = usdRate > 0 ? itemPriceRub / usdRate : 0.0;
    final baseByCurrency = switch (field.currency) {
      CalcCurrency.cny => itemPriceCny,
      CalcCurrency.usd => itemPriceUsd,
      CalcCurrency.rub => itemPriceRub,
    };
    final rawAmount = field.mode == CalcFieldMode.percent
        ? baseByCurrency * numeric / 100
        : numeric;

    return switch (field.currency) {
      CalcCurrency.cny => rawAmount * cnyRate,
      CalcCurrency.usd => rawAmount * usdRate,
      CalcCurrency.rub => rawAmount,
    };
  }

  OrderResult _calculateOrder() {
    final itemPrice = _toDouble(_itemPriceCnyCtrl.text);
    final insurancePercent = _insuranceEnabled
        ? _toDouble(_insurancePercentCtrl.text)
        : 0.0;
    final insuranceCny = itemPrice * insurancePercent / 100;
    final commission = _commissionEnabled
        ? _toDouble(_commissionCnyCtrl.text)
        : 0.0;
    final shippingCny = _shippingEnabled
        ? _toDouble(_shippingCnyPerKgCtrl.text) * _toDouble(_weightKgCtrl.text)
        : 0.0;
    final cnySubtotal = itemPrice + insuranceCny + commission + shippingCny;
    final deliveryRub = _toDouble(_deliveryRubCtrl.text);
    final otherRub = _toDouble(_otherRubCtrl.text);
    final cnyRate = _effectiveCnyRate();
    final usdRate = _effectiveUsdRate();

    final customBreakdown = <CustomChargeResult>[];
    var customFieldsRub = 0.0;
    for (final field in _customFields.where((f) => f.enabled)) {
      final rub = _customFieldToRub(
        field: field,
        itemPriceCny: itemPrice,
        cnyRate: cnyRate,
        usdRate: usdRate,
      );
      if (rub <= 0) {
        continue;
      }
      customFieldsRub += rub;
      customBreakdown.add(
        CustomChargeResult(
          label: field.name.trim().isEmpty ? 'Поле' : field.name.trim(),
          rubValue: rub,
          currency: field.currency,
          mode: field.mode,
          sourceValue: _toDouble(field.value),
        ),
      );
    }

    final convertedRub = cnySubtotal * cnyRate;
    final totalRub = convertedRub + customFieldsRub + deliveryRub + otherRub;

    return OrderResult(
      itemPriceCny: itemPrice,
      insuranceCny: insuranceCny,
      commissionCny: commission,
      shippingCny: shippingCny,
      cnySubtotal: cnySubtotal,
      cnyRate: cnyRate,
      usdRate: usdRate,
      convertedRub: convertedRub,
      customFieldsRub: customFieldsRub,
      customBreakdown: customBreakdown,
      deliveryRub: deliveryRub,
      otherRub: otherRub,
      totalRub: totalRub,
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = _calculateOrder();
    final tabs = <Widget>[
      _buildOrderTab(result),
      _buildParserTab(),
      _buildCalculatorTab(),
      _buildSettingsTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Goofish Calc'),
            SizedBox(height: 2),
            Text(
              'Расчет и парсинг',
              style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
            ),
          ],
        ),
        toolbarHeight: 68,
        actions: _tabIndex == 0
            ? <Widget>[
                IconButton(
                  tooltip: 'Очистить форму',
                  onPressed: _clearOrderInputs,
                  icon: const Icon(Icons.restart_alt),
                ),
                const SizedBox(width: 4),
              ]
            : const <Widget>[],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            transitionBuilder: (child, animation) {
              final slide = Tween<Offset>(
                begin: const Offset(0.04, 0),
                end: Offset.zero,
              ).animate(animation);
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(position: slide, child: child),
              );
            },
            child: KeyedSubtree(
              key: ValueKey<int>(_tabIndex),
              child: tabs[_tabIndex],
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) {
          setState(() => _tabIndex = index);
          _saveState();
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.calculate_outlined),
            selectedIcon: Icon(Icons.calculate),
            label: 'Расчет',
          ),
          NavigationDestination(
            icon: Icon(Icons.link_outlined),
            selectedIcon: Icon(Icons.link),
            label: 'Парсер',
          ),
          NavigationDestination(
            icon: Icon(Icons.pin_outlined),
            selectedIcon: Icon(Icons.pin),
            label: 'Кальк',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Еще',
          ),
        ],
      ),
    );
  }

  Widget _buildOrderTab(OrderResult result) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Итог к оплате',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  _rubFmt.format(result.totalRub),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _StatPill(
                        label: 'Сумма в CNY',
                        value: '${_formatNumber(result.cnySubtotal)} ¥',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatPill(
                        label: 'Курс CNY',
                        value: '${result.cnyRate.toStringAsFixed(4)} ₽/¥',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatPill(
                        label: 'Курс USD',
                        value: '${result.usdRate.toStringAsFixed(4)} ₽/\$',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Финальная сумма уже учитывает комиссии, доставку и прочие расходы.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Быстрые пресеты',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    ActionChip(
                      label: const Text('Лайт'),
                      onPressed: () => _applyPreset(
                        insurancePercent: '1',
                        commissionCny: '180',
                        shippingPerKg: '28',
                        weightKg: '0.6',
                      ),
                    ),
                    ActionChip(
                      label: const Text('Стандарт'),
                      onPressed: () => _applyPreset(
                        insurancePercent: '2',
                        commissionCny: '250',
                        shippingPerKg: '35',
                        weightKg: '1',
                      ),
                    ),
                    ActionChip(
                      label: const Text('Тяжелый заказ'),
                      onPressed: () => _applyPreset(
                        insurancePercent: '2.5',
                        commissionCny: '320',
                        shippingPerKg: '40',
                        weightKg: '2.5',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Параметры товара',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                _InputField(
                  label: 'Название товара',
                  hint: 'Например: iPhone 14 Pro 256 GB',
                  controller: _itemNameCtrl,
                  icon: Icons.inventory_2_outlined,
                ),
                const SizedBox(height: 10),
                _InputField(
                  label: 'Цена товара',
                  hint: 'Цена в юанях',
                  controller: _itemPriceCnyCtrl,
                  suffix: '¥',
                  keyboardType: TextInputType.number,
                  icon: Icons.sell_outlined,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Дополнительные расходы в CNY',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                _SwitchRow(
                  title: 'Страховка (%)',
                  value: _insuranceEnabled,
                  onChanged: (v) {
                    setState(() => _insuranceEnabled = v);
                    _saveState();
                  },
                ),
                if (_insuranceEnabled) ...<Widget>[
                  const SizedBox(height: 8),
                  _InputField(
                    label: 'Процент страховки',
                    hint: 'Обычно 1-3%',
                    controller: _insurancePercentCtrl,
                    suffix: '%',
                    keyboardType: TextInputType.number,
                    icon: Icons.security_outlined,
                  ),
                ],
                const SizedBox(height: 8),
                _SwitchRow(
                  title: 'Комиссия посредника',
                  subtitle: 'По умолчанию 250 ¥',
                  value: _commissionEnabled,
                  onChanged: (v) {
                    setState(() => _commissionEnabled = v);
                    _saveState();
                  },
                ),
                if (_commissionEnabled) ...<Widget>[
                  const SizedBox(height: 8),
                  _InputField(
                    label: 'Комиссия',
                    hint: 'Фикс в юанях',
                    controller: _commissionCnyCtrl,
                    suffix: '¥',
                    keyboardType: TextInputType.number,
                    icon: Icons.account_balance_wallet_outlined,
                  ),
                ],
                const SizedBox(height: 8),
                _SwitchRow(
                  title: 'Стоимость по весу',
                  value: _shippingEnabled,
                  onChanged: (v) {
                    setState(() => _shippingEnabled = v);
                    _saveState();
                  },
                ),
                if (_shippingEnabled) ...<Widget>[
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _InputField(
                          label: '¥ за кг',
                          hint: 'Тариф перевозки',
                          controller: _shippingCnyPerKgCtrl,
                          keyboardType: TextInputType.number,
                          icon: Icons.local_shipping_outlined,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _InputField(
                          label: 'Вес (кг)',
                          hint: 'Вес посылки',
                          controller: _weightKgCtrl,
                          keyboardType: TextInputType.number,
                          icon: Icons.scale_outlined,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Кастомные поля',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _addCustomField,
                      icon: const Icon(Icons.add),
                      label: const Text('Добавить'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_customFields.isEmpty)
                  Text(
                    'Нет дополнительных полей.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
                for (final field in _customFields) ...<Widget>[
                  const SizedBox(height: 8),
                  _CustomFieldEditor(
                    key: ValueKey<String>(field.id),
                    field: field,
                    onChanged: ({name, value, currency, mode, enabled}) {
                      _updateCustomField(
                        field.id,
                        name: name,
                        value: value,
                        currency: currency,
                        mode: mode,
                        enabled: enabled,
                      );
                    },
                    onDelete: () => _removeCustomField(field.id),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Курс и локальные расходы',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: SegmentedButton<bool>(
                        segments: const <ButtonSegment<bool>>[
                          ButtonSegment<bool>(
                            value: false,
                            label: Text('Ручной'),
                            icon: Icon(Icons.tune),
                          ),
                          ButtonSegment<bool>(
                            value: true,
                            label: Text('Актуальный'),
                            icon: Icon(Icons.sync),
                          ),
                        ],
                        selected: <bool>{_useLiveRate},
                        onSelectionChanged: (selection) {
                          final next = selection.first;
                          setState(() => _useLiveRate = next);
                          if (next) {
                            unawaited(_fetchLiveRate(showSnack: true));
                          }
                          _saveState();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Обновить курс',
                      onPressed: _isFetchingRate
                          ? null
                          : () => _fetchLiveRate(showSnack: true),
                      icon: _isFetchingRate
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _InputField(
                  label: 'Курс CNY → RUB',
                  hint: 'Сколько рублей за 1 юань',
                  controller: _manualRateCtrl,
                  suffix: '₽',
                  enabled: !_useLiveRate,
                  keyboardType: TextInputType.number,
                  icon: Icons.currency_exchange,
                ),
                const SizedBox(height: 8),
                _InputField(
                  label: 'Курс USD → RUB',
                  hint: 'Сколько рублей за 1 доллар',
                  controller: _manualUsdRateCtrl,
                  suffix: '₽',
                  enabled: !_useLiveRate,
                  keyboardType: TextInputType.number,
                  icon: Icons.attach_money,
                ),
                const SizedBox(height: 10),
                _SwitchRow(
                  title: 'Наценка к CNY курсу',
                  value: _addMarginToCnyRate,
                  onChanged: (v) {
                    setState(() => _addMarginToCnyRate = v);
                    _saveState();
                  },
                ),
                if (_addMarginToCnyRate) ...<Widget>[
                  const SizedBox(height: 8),
                  _InputField(
                    label: 'Добавить к CNY курсу',
                    hint: 'Например 1.0',
                    controller: _cnyRateExtraCtrl,
                    suffix: '₽',
                    keyboardType: TextInputType.number,
                    icon: Icons.add_circle_outline,
                  ),
                ],
                const SizedBox(height: 8),
                _SwitchRow(
                  title: 'Наценка к USD курсу',
                  value: _addMarginToUsdRate,
                  onChanged: (v) {
                    setState(() => _addMarginToUsdRate = v);
                    _saveState();
                  },
                ),
                if (_addMarginToUsdRate) ...<Widget>[
                  const SizedBox(height: 8),
                  _InputField(
                    label: 'Добавить к USD курсу',
                    hint: 'Например 1.0',
                    controller: _usdRateExtraCtrl,
                    suffix: '₽',
                    keyboardType: TextInputType.number,
                    icon: Icons.add_circle_outline,
                  ),
                ],
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _useLiveRate
                        ? 'Источник: $_rateInfo. CNY ${(_liveRate ?? 0).toStringAsFixed(4)} / USD ${(_liveUsdRate ?? 0).toStringAsFixed(4)}'
                        : 'Используется ручной курс.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _InputField(
                  label: 'Доставка до ПВЗ',
                  hint: 'Локальная доставка, ₽',
                  controller: _deliveryRubCtrl,
                  suffix: '₽',
                  keyboardType: TextInputType.number,
                  icon: Icons.home_outlined,
                ),
                const SizedBox(height: 8),
                _InputField(
                  label: 'Прочие расходы',
                  hint: 'Упаковка, комиссия банка',
                  controller: _otherRubCtrl,
                  suffix: '₽',
                  keyboardType: TextInputType.number,
                  icon: Icons.receipt_long_outlined,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Детализация',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _line('Товар', '${_formatNumber(result.itemPriceCny)} ¥'),
                _line('Страховка', '${_formatNumber(result.insuranceCny)} ¥'),
                _line('Комиссия', '${_formatNumber(result.commissionCny)} ¥'),
                _line(
                  'Весовая доставка',
                  '${_formatNumber(result.shippingCny)} ¥',
                ),
                _line('Сумма в CNY', '${_formatNumber(result.cnySubtotal)} ¥'),
                _line('Курс CNY', '${result.cnyRate.toStringAsFixed(4)} ₽/¥'),
                _line('Курс USD', '${result.usdRate.toStringAsFixed(4)} ₽/\$'),
                _line('Перевод CNY в RUB', _rubFmt.format(result.convertedRub)),
                _line('Кастомные поля', _rubFmt.format(result.customFieldsRub)),
                _line('Доставка по РФ', _rubFmt.format(result.deliveryRub)),
                _line('Прочее', _rubFmt.format(result.otherRub)),
                for (final field in result.customBreakdown)
                  _line(
                    field.label,
                    '${_rubFmt.format(field.rubValue)} (${field.mode.label} ${_formatNumber(field.sourceValue)} ${field.currency.symbol})',
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildParserTab() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Парсер карточки GooFish',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                _InputField(
                  label: 'Ссылка на GooFish',
                  hint: 'Можно вставлять весь текст из мессенджера с m.tb.cn',
                  controller: _goofishUrlCtrl,
                  keyboardType: TextInputType.multiline,
                  icon: Icons.link,
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _isParsing ? null : _parseGoofish,
                        icon: _isParsing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.travel_explore),
                        label: Text(_isParsing ? 'Парсинг...' : 'Парсить'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Очистить ссылку',
                      onPressed: () {
                        setState(() {
                          _goofishUrlCtrl.clear();
                          _parsedItem = null;
                          _parserStatus =
                              'Вставьте ссылку и нажмите "Парсить".';
                        });
                        _saveState();
                      },
                      icon: const Icon(Icons.clear),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _parserStatus,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: _parsedItem == null
              ? const SizedBox.shrink()
              : Card(
                  key: ValueKey<String>(_parsedItem!.sourceUrl),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Container(
                              width: 88,
                              height: 88,
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F172A),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFF1F2937),
                                ),
                              ),
                              child: _parsedItem!.imageUrl == null
                                  ? const Icon(
                                      Icons.image_not_supported_outlined,
                                    )
                                  : Image.network(
                                      _parsedItem!.imageUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const Icon(
                                        Icons.broken_image_outlined,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    _parsedItem!.title,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _parsedItem!.priceCny == null
                                        ? 'Цена не извлечена'
                                        : 'Цена: ${_formatNumber(_parsedItem!.priceCny!)} ¥',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF67E8F9),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (_parsedItem!.descriptionZh != null &&
                            _parsedItem!.descriptionZh!.isNotEmpty)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F172A),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFF1F2937),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Описание (перевод)',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                const SizedBox(height: 6),
                                if (_isTranslatingDescription)
                                  const Row(
                                    children: <Widget>[
                                      SizedBox(
                                        height: 14,
                                        width: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                      SizedBox(width: 8),
                                      Text('Перевожу с китайского...'),
                                    ],
                                  )
                                else
                                  Text(
                                    _summaryText(
                                      (_parsedItem!.descriptionRu ??
                                              _parsedItem!.descriptionZh ??
                                              '')
                                          .replaceAll('\n', ' '),
                                      maxChars: 170,
                                    ),
                                    maxLines: 4,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: const Color(0xFFCBD5E1),
                                          height: 1.4,
                                        ),
                                  ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _applyParsedTitle,
                                icon: const Icon(Icons.title),
                                label: const Text('В название'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _parsedItem!.priceCny == null
                                    ? null
                                    : _applyParsedPrice,
                                icon: const Icon(Icons.input),
                                label: const Text('В цену'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: () {
                                  _applyParsedTitle();
                                  _applyParsedPrice();
                                },
                                icon: const Icon(Icons.bolt),
                                label: const Text('Применить все'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _openParsedSource,
                                icon: const Icon(Icons.open_in_new),
                                label: const Text('Открыть'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _openParserDetails,
                                icon: const Icon(Icons.open_in_full),
                                label: const Text('Подробнее'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildSettingsTab() {
    final release = _releaseInfo;
    final releaseTitle = release == null
        ? 'Последний релиз: неизвестно'
        : 'Последний релиз: ${release.versionTag}';

    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Обновления приложения',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _line('Текущая версия', _appVersion),
                _line('Источник', 'GitHub Releases'),
                _line('Репозиторий', 'zxzum/Goofish-Calculator'),
                const SizedBox(height: 8),
                Text(
                  releaseTitle,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  _updateStatus,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _isCheckingUpdate ? null : _checkUpdates,
                        icon: _isCheckingUpdate
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.system_update_alt),
                        label: const Text('Проверить обновления'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _openExternalUrl(
                          release?.htmlUrl.isNotEmpty == true
                              ? release!.htmlUrl
                              : _releasesPageUrl,
                        ),
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('Открыть Releases'),
                      ),
                    ),
                    if (release?.apkUrl != null) ...<Widget>[
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () => _openExternalUrl(release!.apkUrl!),
                          icon: const Icon(Icons.download),
                          label: const Text('Скачать APK'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        if (release != null && release.notes.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Что нового',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _summaryText(release.notes, maxChars: 500),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFFCBD5E1),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCalculatorTab() {
    const buttons = <String>[
      'C',
      '(',
      ')',
      'DEL',
      '7',
      '8',
      '9',
      '÷',
      '4',
      '5',
      '6',
      '×',
      '1',
      '2',
      '3',
      '-',
      '0',
      '.',
      '=',
      '+',
    ];

    return Column(
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  _calcDisplay,
                  textAlign: TextAlign.right,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  _calcExpression,
                  textAlign: TextAlign.right,
                  style: Theme.of(context).textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: GridView.builder(
            itemCount: buttons.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.2,
            ),
            itemBuilder: (context, index) {
              final token = buttons[index];
              final isAccent = <String>{
                '+',
                '-',
                '×',
                '÷',
                '=',
                'C',
                'DEL',
              }.contains(token);
              return FilledButton.tonal(
                style: FilledButton.styleFrom(
                  backgroundColor: isAccent
                      ? const Color(0xFF123040)
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => _calcPress(token),
                child: Text(
                  token,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              );
            },
          ),
        ),
        if (_calcHistory.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          SizedBox(
            height: 120,
            child: Card(
              child: ListView.separated(
                padding: const EdgeInsets.all(10),
                itemCount: _calcHistory.length,
                itemBuilder: (context, index) => Text(_calcHistory[index]),
                separatorBuilder: (_, _) => const Divider(height: 8),
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
      ],
    );
  }

  Widget _line(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF1F2937)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: const Color(0xFF94A3B8)),
          ),
          const SizedBox(height: 3),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  const _InputField({
    required this.label,
    required this.controller,
    required this.icon,
    this.enabled = true,
    this.hint,
    this.suffix,
    this.keyboardType,
  });

  final String label;
  final TextEditingController controller;
  final IconData icon;
  final bool enabled;
  final String? hint;
  final String? suffix;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        suffixText: suffix,
        isDense: true,
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF1F2937)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _CustomFieldEditor extends StatelessWidget {
  const _CustomFieldEditor({
    super.key,
    required this.field,
    required this.onChanged,
    required this.onDelete,
  });

  final CustomCalcField field;
  final void Function({
    String? name,
    String? value,
    CalcCurrency? currency,
    CalcFieldMode? mode,
    bool? enabled,
  })
  onChanged;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF1F2937)),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: TextFormField(
                  initialValue: field.name,
                  decoration: const InputDecoration(
                    labelText: 'Название поля',
                    isDense: true,
                  ),
                  onChanged: (v) => onChanged(name: v),
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                value: field.enabled,
                onChanged: (v) => onChanged(enabled: v),
              ),
              IconButton(
                tooltip: 'Удалить поле',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: DropdownButtonFormField<CalcCurrency>(
                  initialValue: field.currency,
                  decoration: const InputDecoration(
                    labelText: 'Валюта',
                    isDense: true,
                  ),
                  items: CalcCurrency.values
                      .map(
                        (e) => DropdownMenuItem<CalcCurrency>(
                          value: e,
                          child: Text(e.label),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      onChanged(currency: v);
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<CalcFieldMode>(
                  initialValue: field.mode,
                  decoration: const InputDecoration(
                    labelText: 'Тип',
                    isDense: true,
                  ),
                  items: CalcFieldMode.values
                      .map(
                        (e) => DropdownMenuItem<CalcFieldMode>(
                          value: e,
                          child: Text(e.label),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      onChanged(mode: v);
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  initialValue: field.value,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: field.mode == CalcFieldMode.percent
                        ? 'Процент'
                        : 'Значение',
                    suffixText: field.mode == CalcFieldMode.percent
                        ? '%'
                        : field.currency.symbol,
                    isDense: true,
                  ),
                  onChanged: (v) => onChanged(value: v),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum CalcCurrency {
  cny('Юань (CNY)', '¥'),
  usd('Доллар (USD)', '\$'),
  rub('Рубль (RUB)', '₽');

  const CalcCurrency(this.label, this.symbol);
  final String label;
  final String symbol;

  static CalcCurrency fromValue(String raw) {
    return CalcCurrency.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => CalcCurrency.cny,
    );
  }
}

enum CalcFieldMode {
  fixed('Фикс'),
  percent('% от товара');

  const CalcFieldMode(this.label);
  final String label;

  static CalcFieldMode fromValue(String raw) {
    return CalcFieldMode.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => CalcFieldMode.fixed,
    );
  }
}

class CustomCalcField {
  const CustomCalcField({
    required this.id,
    required this.name,
    required this.value,
    required this.currency,
    required this.mode,
    required this.enabled,
  });

  final String id;
  final String name;
  final String value;
  final CalcCurrency currency;
  final CalcFieldMode mode;
  final bool enabled;

  CustomCalcField copyWith({
    String? id,
    String? name,
    String? value,
    CalcCurrency? currency,
    CalcFieldMode? mode,
    bool? enabled,
  }) {
    return CustomCalcField(
      id: id ?? this.id,
      name: name ?? this.name,
      value: value ?? this.value,
      currency: currency ?? this.currency,
      mode: mode ?? this.mode,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'value': value,
    'currency': currency.name,
    'mode': mode.name,
    'enabled': enabled,
  };

  factory CustomCalcField.fromJson(Map<String, dynamic> json) {
    return CustomCalcField(
      id:
          (json['id'] as String?) ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      name: (json['name'] as String?) ?? 'Поле',
      value: (json['value'] as String?) ?? '0',
      currency: CalcCurrency.fromValue((json['currency'] as String?) ?? 'cny'),
      mode: CalcFieldMode.fromValue((json['mode'] as String?) ?? 'fixed'),
      enabled: (json['enabled'] as bool?) ?? true,
    );
  }

  static List<CustomCalcField> defaultPreset() {
    return const <CustomCalcField>[
      CustomCalcField(
        id: 'customs_over_100',
        name: 'Растаможка > \$100',
        value: '0',
        currency: CalcCurrency.usd,
        mode: CalcFieldMode.percent,
        enabled: false,
      ),
    ];
  }
}

class CustomChargeResult {
  const CustomChargeResult({
    required this.label,
    required this.rubValue,
    required this.currency,
    required this.mode,
    required this.sourceValue,
  });

  final String label;
  final double rubValue;
  final CalcCurrency currency;
  final CalcFieldMode mode;
  final double sourceValue;
}

class ParsedItem {
  const ParsedItem({
    required this.title,
    required this.sourceUrl,
    this.priceCny,
    this.imageUrl,
    this.images = const <String>[],
    this.descriptionZh,
    this.descriptionRu,
  });

  final String title;
  final String sourceUrl;
  final double? priceCny;
  final String? imageUrl;
  final List<String> images;
  final String? descriptionZh;
  final String? descriptionRu;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'title': title,
    'sourceUrl': sourceUrl,
    'priceCny': priceCny,
    'imageUrl': imageUrl,
    'images': images,
    'descriptionZh': descriptionZh,
    'descriptionRu': descriptionRu,
  };

  factory ParsedItem.fromJson(Map<String, dynamic> json) {
    return ParsedItem(
      title: (json['title'] as String?) ?? 'Товар GooFish',
      sourceUrl: (json['sourceUrl'] as String?) ?? '',
      priceCny: (json['priceCny'] as num?)?.toDouble(),
      imageUrl: json['imageUrl'] as String?,
      images:
          (json['images'] as List<dynamic>?)?.map((e) => '$e').toList() ??
          const <String>[],
      descriptionZh: json['descriptionZh'] as String?,
      descriptionRu: json['descriptionRu'] as String?,
    );
  }
}

class ReleaseInfo {
  const ReleaseInfo({
    required this.versionTag,
    required this.htmlUrl,
    required this.notes,
    required this.publishedAt,
    this.apkUrl,
  });

  final String versionTag;
  final String htmlUrl;
  final String notes;
  final String publishedAt;
  final String? apkUrl;

  factory ReleaseInfo.fromGithub(Map<String, dynamic> json) {
    final assets = (json['assets'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .toList();

    String? chooseApk(List<Map<String, dynamic>> list) {
      for (final asset in list) {
        final name = (asset['name'] as String? ?? '').toLowerCase();
        final url = asset['browser_download_url'] as String?;
        if (url == null || url.isEmpty) {
          continue;
        }
        if (name.endsWith('.apk') && name.contains('arm64')) {
          return url;
        }
      }
      for (final asset in list) {
        final name = (asset['name'] as String? ?? '').toLowerCase();
        final url = asset['browser_download_url'] as String?;
        if (url == null || url.isEmpty) {
          continue;
        }
        if (name.endsWith('.apk')) {
          return url;
        }
      }
      return null;
    }

    return ReleaseInfo(
      versionTag:
          (json['tag_name'] as String?) ??
          (json['name'] as String?) ??
          'unknown',
      htmlUrl: (json['html_url'] as String?) ?? '',
      notes: (json['body'] as String?) ?? '',
      publishedAt: (json['published_at'] as String?) ?? '',
      apkUrl: chooseApk(assets),
    );
  }
}

class OrderResult {
  const OrderResult({
    required this.itemPriceCny,
    required this.insuranceCny,
    required this.commissionCny,
    required this.shippingCny,
    required this.cnySubtotal,
    required this.cnyRate,
    required this.usdRate,
    required this.convertedRub,
    required this.customFieldsRub,
    required this.customBreakdown,
    required this.deliveryRub,
    required this.otherRub,
    required this.totalRub,
  });

  final double itemPriceCny;
  final double insuranceCny;
  final double commissionCny;
  final double shippingCny;
  final double cnySubtotal;
  final double cnyRate;
  final double usdRate;
  final double convertedRub;
  final double customFieldsRub;
  final List<CustomChargeResult> customBreakdown;
  final double deliveryRub;
  final double otherRub;
  final double totalRub;
}
