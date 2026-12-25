import 'dart:ui' as ui;
import 'dart:math' show max;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:universal_html/html.dart' as html;

import '../../data/fairy_mood.dart';
import '../../services/garden_service.dart';
import '../../services/energy_service.dart';
import '../../services/fairy_reaction_service.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Единая точка сборки пути к ассетам сада.
/// При смене формата картинок (png -> webp -> ...) правится только эта строка.
String _flowerAsset(String name) => 'assets/flowers/$name.webp';

/// Домен для шарящейся карточки сада — правится в одном месте.
const String _appDomain = 'magic-workout.ru';

class GardenScreen extends StatefulWidget {
  final int profileId;
  const GardenScreen({super.key, required this.profileId});

  @override
  State<GardenScreen> createState() => _GardenScreenState();
}

class _GardenScreenState extends State<GardenScreen> {
  // Два слоя: пол (тропинки) и объекты. На одной клетке может быть
  // и тропинка, и объект одновременно.
  Map<int, Map<String, dynamic>> _gardenMap = {};
  Map<int, Map<String, dynamic>> _floorMap = {};
  int _energyBalance = 0;

  late TransformationController _transformationController;
  final GlobalKey _gardenKey = GlobalKey();

  bool _isCapturing = false;

  // размеры вьюпорта и защита от гонки клампинга
  double _viewportW = 0;
  double _viewportH = 0;
  bool _clamping = false;
  bool _cameraInitialized = false;

  // Размер клетки (логических пикселей)
  static const double cellSize = 25.0;

  // Размеры сетки (20 на 40)
  static const int totalCols = 20;
  static const int totalRows = 40;

  // Сила подсветки клеток.
  static const double _gridLineAlpha = 0.08;

  // Цвет фона под садом
  static const Color _backdropColor = Color(0xFF5A9E45);

  // Масштаб текстуры травы: 0.6 делает травинки мельче,
  // без уменьшения самого фона (каймы больше нет).
  static const double _grassScale = 0.6;

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController();
    _transformationController.addListener(_clampTransformation);
    _loadGarden();
  }

  @override
  void dispose() {
    _transformationController.removeListener(_clampTransformation);
    _transformationController.dispose();
    super.dispose();
  }

  void _clampTransformation() {
    if (_clamping || _viewportW <= 0 || _viewportH <= 0) return;
    _clamping = true;
    try {
      const double gardenW = totalCols * cellSize;
      const double gardenH = totalRows * cellSize;

      final value = _transformationController.value;
      final double scale = value.getMaxScaleOnAxis();
      final double minScale = max(_viewportW / gardenW, _viewportH / gardenH);
      final double maxScale = max(4.0, minScale);
      final double s = scale.clamp(minScale, maxScale);

      final double w = gardenW * s;
      final double h = gardenH * s;
      double tx = value.storage[12];
      double ty = value.storage[13];

      tx = w >= _viewportW ? tx.clamp(_viewportW - w, 0.0) : (_viewportW - w) / 2;
      ty = h >= _viewportH ? ty.clamp(_viewportH - h, 0.0) : (_viewportH - h) / 2;

      final clamped = Matrix4.identity()
        ..translate(tx, ty)
        ..scale(s);
      if (clamped != value) {
        _transformationController.value = clamped;
      }
    } finally {
      _clamping = false;
    }
  }

  Future<void> _loadGarden() async {
    final items = await GardenService.getGarden(widget.profileId);
    final balance = await EnergyService.getBalance(widget.profileId);

    if (!mounted) return;

    final objects = <int, Map<String, dynamic>>{};
    final floors = <int, Map<String, dynamic>>{};
    for (final item in items) {
      if ((item['flowerType'] as String?) == 'stone') {
        floors[item['slotIndex'] as int] = item;
      } else {
        objects[item['slotIndex'] as int] = item;
      }
    }

    setState(() {
      _gardenMap = objects;
      _floorMap = floors;
      _energyBalance = balance;
    });
  }

  Future<void> _shareGarden() async {
    try {
      setState(() => _isCapturing = true);

      // Дожидаемся окончания текущего кадра, чтобы RepaintBoundary
      // успел отрисоваться без сетки (isCapturing = true скрывает border).
      await WidgetsBinding.instance.endOfFrame;

      final boundary =
      _gardenKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        setState(() => _isCapturing = false);
        return;
      }

      // 👇 ФИКС: pixelRatio 3.0 — сад чётче на увеличенной карточке.
      final gardenImage = await boundary.toImage(pixelRatio: 3.0);

      setState(() => _isCapturing = false);

      // Иконка приложения оставлена в PNG: она нужна системе
      // (лаунчер, стор) и в webp выгоды не даёт.
      final iconBytes = await rootBundle.load('assets/icon/icon.png');
      final iconCodec =
      await ui.instantiateImageCodec(iconBytes.buffer.asUint8List());
      final iconImage = (await iconCodec.getNextFrame()).image;

      // Безопасная загрузка сезонной феи (пути живут в fairy_mood.dart)
      ByteData fairyBytes;
      try {
        fairyBytes = await rootBundle.load(FairyMood.wink.seasonAsset);
      } catch (_) {
        fairyBytes = await rootBundle.load(FairyMood.wink.asset);
      }

      final fairyCodec =
      await ui.instantiateImageCodec(fairyBytes.buffer.asUint8List());
      final fairyImage = (await fairyCodec.getNextFrame()).image;

      const double canvasWidth = 1080.0;
      const double canvasHeight = 1920.0;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      // 1. Фиолетовый градиентный фон
      final bgPaint = Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 0),
          const Offset(0, canvasHeight),
          [
            const Color(0xFF4A3CB0),
            const Color(0xFF6C5CE7),
            const Color(0xFF8C7AE6)
          ],
          [0.0, 0.5, 1.0],
        );
      canvas.drawRect(
          const Rect.fromLTWH(0, 0, canvasWidth, canvasHeight), bgPaint);

      // 2. Вписываем сад по центру — рамка = фактический контур сада.
      // 👇 ФИКС: maxH 1320 — сад крупнее, поля сверху и снизу меньше.
      const double maxW = 960.0;
      const double maxH = 1320.0;

      final double srcRatio = gardenImage.width / gardenImage.height;

      double drawWidth;
      double drawHeight;
      if (srcRatio > maxW / maxH) {
        drawWidth = maxW;
        drawHeight = drawWidth / srcRatio;
      } else {
        drawHeight = maxH;
        drawWidth = drawHeight * srcRatio;
      }

      final double drawX = (canvasWidth - drawWidth) / 2;
      final double drawY = (canvasHeight - drawHeight) / 2;

      final Rect srcRect = Rect.fromLTWH(
        0,
        0,
        gardenImage.width.toDouble(),
        gardenImage.height.toDouble(),
      );
      final Rect dstRect = Rect.fromLTWH(drawX, drawY, drawWidth, drawHeight);

      // Тень под карточкой
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(drawX, drawY + 10, drawWidth, drawHeight),
            const Radius.circular(40)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.2)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20),
      );

      // Сам сад, обрезанный по скруглённому контуру
      canvas.save();
      final RRect roundedFrame =
      RRect.fromRectAndRadius(dstRect, const Radius.circular(40));
      canvas.clipRRect(roundedFrame);
      canvas.drawImageRect(gardenImage, srcRect, dstRect,
          Paint()..filterQuality = FilterQuality.high);
      canvas.restore();

      // Белая рамка — точно по контуру сада (deflate на половину strokeWidth,
      // чтобы линия лежала внутри и не выходила за край).
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          dstRect.deflate(4),
          const Radius.circular(40),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..color = Colors.white,
      );

      // 3. Иконка и Фея сверху
      double iconSize = 120;
      canvas.drawImageRect(
        iconImage,
        Rect.fromLTWH(
            0, 0, iconImage.width.toDouble(), iconImage.height.toDouble()),
        Rect.fromLTWH(80, 80, iconSize, iconSize),
        Paint()..filterQuality = FilterQuality.high,
      );

      canvas.drawImageRect(
        fairyImage,
        Rect.fromLTWH(
            0, 0, fairyImage.width.toDouble(), fairyImage.height.toDouble()),
        Rect.fromLTWH(canvasWidth - 80 - iconSize, 80, iconSize, iconSize),
        Paint()..filterQuality = FilterQuality.high,
      );

      // 4. Текст сверху
      final titlePainter = TextPainter(
        text: const TextSpan(
            text: 'Magic Workout',
            style: TextStyle(
                color: Colors.white,
                fontSize: 64,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2)),
        textDirection: TextDirection.ltr,
      )..layout();
      titlePainter.paint(
          canvas, Offset((canvasWidth - titlePainter.width) / 2, 100));

      final subtitlePainter = TextPainter(
        text: const TextSpan(
            text: '🌸 Мой Сад Феи 🌸',
            style: TextStyle(
                color: Colors.white70,
                fontSize: 40,
                fontWeight: FontWeight.w500)),
        textDirection: TextDirection.ltr,
      )..layout();
      subtitlePainter.paint(
          canvas, Offset((canvasWidth - subtitlePainter.width) / 2, 180));

      // 5. Текст снизу
      final footerText1 = TextPainter(
        text: const TextSpan(
            text: 'Вырасти свой собственный сад!',
            style: TextStyle(
                color: Colors.white,
                fontSize: 36,
                fontWeight: FontWeight.w500)),
        textDirection: TextDirection.ltr,
      )..layout();
      footerText1.paint(
          canvas,
          Offset((canvasWidth - footerText1.width) / 2, canvasHeight - 220));

      // Реальный домен вместо заглушки.
      final footerText2 = TextPainter(
        text: const TextSpan(
            text: _appDomain,
            style: TextStyle(
                color: Color(0xFFFDCB6E),
                fontSize: 48,
                fontWeight: FontWeight.bold)),
        textDirection: TextDirection.ltr,
      )..layout();
      footerText2.paint(
          canvas,
          Offset((canvasWidth - footerText2.width) / 2, canvasHeight - 150));

      final picture = recorder.endRecording();
      final finalImage =
      await picture.toImage(canvasWidth.toInt(), canvasHeight.toInt());
      final byteData =
      await finalImage.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        if (mounted) setState(() => _isCapturing = false);
        return;
      }

      final bytes = byteData.buffer.asUint8List();
      if (bytes.isEmpty) {
        if (mounted) {
          setState(() => _isCapturing = false);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Ошибка: PNG не сформирован'),
              backgroundColor: Colors.red));
        }
        return;
      }

      // Сохранение для веба
      if (kIsWeb) {
        final body = html.document.body;
        if (body != null) {
          final blob = html.Blob([bytes], 'image/png');
          final url = html.Url.createObjectUrlFromBlob(blob);
          final anchor = html.document.createElement('a') as html.AnchorElement
            ..href = url
            ..style.display = 'none'
            ..download = 'my_garden_story.png';
          body.children.add(anchor);
          anchor.click();
          body.children.remove(anchor);
          html.Url.revokeObjectUrl(url);

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Сад сохранен в Загрузки! 🌸'),
                backgroundColor: Colors.green));
          }
        }
        return;
      }

      // Сохранение для мобилок
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/my_garden_story.png');
      await file.writeAsBytes(bytes, flush: true);

      final size = await file.length();
      debugPrint('PNG size: $size bytes');
      if (size == 0) {
        if (mounted) {
          setState(() => _isCapturing = false);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Ошибка: пустой PNG'),
              backgroundColor: Colors.red));
        }
        return;
      }

      final xFile = XFile(file.path);

      final isMale = FairyReactionService().profileGender == 'male';
      await Share.shareXFiles(
        [xFile],
        text: isMale
            ? 'Смотри, какой сад я вырастил! 🌿✨ $_appDomain'
            : 'Смотри, какой сад я вырастила! 🌸✨ $_appDomain',
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isCapturing = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Не удалось сохранить: $e'),
            backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _onCellTap(int index) async {
    final object = _gardenMap[index];
    if (object != null) {
      _showItemMenu(index, object);
      return;
    }
    final floor = _floorMap[index];
    if (floor != null) {
      _showItemMenu(index, floor);
      return;
    }
    _showGardenMenu(index);
  }

  void _showItemMenu(int index, Map<String, dynamic> item) {
    final String type = item['flowerType'] ?? '';

    if (type == 'wilted') {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Завядший цветок 🥀'),
          content: const Text(
            'Этот цветок завял — челлендж остался незавершённым.\n\nОживить его за 30 ⚡️ Жизненной Энергии?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Позже'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                final error = await GardenService.reviveWiltedFlower(
                    profileId: widget.profileId, slotIndex: index);
                if (!mounted) return;
                if (error == null) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Цветок ожил! Сад снова цветёт 🌸'),
                    backgroundColor: Color(0xFF00B894),
                  ));
                  _loadGarden();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(error),
                    backgroundColor: Colors.red,
                  ));
                }
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00B894)),
              child: Text('Оживить за ${GardenService.reviveCost} ⚡️'),
            ),
          ],
        ),
      );
      return;
    }

    final String title = _itemTitle(type);
    final int refund = GardenService.refundFor(type);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        final sheetTheme = Theme.of(ctx);
        return Material(
          color: sheetTheme.colorScheme.surface,
          borderRadius:
          const BorderRadius.vertical(top: Radius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                if (type == 'legendary') ...[
                  // Золотой лотос — награда, не товар: убрать нельзя,
                  // чтобы случайно не потерять навсегда.
                  Text(
                    'Золотой лотос — особая награда за легендарные упражнения. Его нельзя купить или убрать.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 14,
                        color: sheetTheme.colorScheme.onSurface
                            .withValues(alpha: 0.6)),
                  ),
                  const SizedBox(height: 16),
                ] else ...[
                  Text(
                    'Зажми этот предмет пальцем и перетащи на свободную клетку, чтобы переместить его.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 14,
                        color: sheetTheme.colorScheme.onSurface
                            .withValues(alpha: 0.5)),
                  ),
                  const SizedBox(height: 20),
                ],
                if (type != 'stone' && !_floorMap.containsKey(index))
                  ListTile(
                    leading: const Icon(Icons.grid_on_rounded,
                        color: Colors.brown),
                    title: const Text('Положить тропинку под предмет'),
                    subtitle: const Text('10 ⚡️'),
                    onTap: () async {
                      Navigator.pop(ctx);
                      final String? error = await GardenService.placeDecor(
                          profileId: widget.profileId,
                          slotIndex: index,
                          type: 'stone');
                      if (!mounted) return;
                      if (error == null) {
                        _loadGarden();
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(error),
                          backgroundColor: Colors.red,
                        ));
                      }
                    },
                  ),
                if (type != 'legendary')
                  ListTile(
                    leading: const Icon(Icons.delete_outline_rounded,
                        color: Colors.red),
                    title: Text('Убрать (вернуть $refund ⚡️)'),
                    onTap: () async {
                      Navigator.pop(ctx);
                      if (_gardenMap.containsKey(index)) {
                        setState(() => _gardenMap.remove(index));
                      }
                      await GardenService.removeItem(
                          widget.profileId, index, refund,
                          type: type);
                      if (!mounted) return;
                      _loadGarden();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  static const Map<String, String> _itemTitles = {
    'arch': 'Розовая арка',
    'pond': 'Магический пруд',
    'lamp': 'Волшебный фонарь',
    'tree': 'Волшебное дерево',
    'fountain': 'Фонтан',
    'pavilion': 'Беседка',
    'swing': 'Качели',
    'bush': 'Цветущий куст',
    'bench': 'Скамейка',
    'stone': 'Тропинка',
    'normal': 'Лотос',
    'legendary': 'Золотой Лотос 🌟',
    'wilted': 'Завядший цветок',
  };

  String _itemTitle(String type) => _itemTitles[type] ?? 'Растение';

  void _showGardenMenu(int index) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final sheetTheme = Theme.of(ctx);
        return Container(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.8),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: sheetTheme.colorScheme.surface,
            borderRadius:
            const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(20),
          child: Material(
            color: sheetTheme.colorScheme.surface,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                    child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(2)))),
                const SizedBox(height: 16),
                Center(
                    child: Text(
                        'Создай свой сад (Баланс: $_energyBalance ⚡️)',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold))),
                const SizedBox(height: 16),
                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      children: [
                        _buildBuyTile(ctx, index, 'Посадить лотос', '15',
                            'flower_normal', 'normal'),
                        const Divider(height: 1),
                        _buildBuyTile(ctx, index, 'Тропинка', '10',
                            'stone', 'stone'),
                        _buildBuyTile(ctx, index, 'Скамейка', '20',
                            'bench', 'bench'),
                        _buildBuyTile(ctx, index, 'Цветущий куст', '25',
                            'bush', 'bush'),
                        _buildBuyTile(ctx, index, 'Качели', '30',
                            'swing', 'swing'),
                        _buildBuyTile(ctx, index, 'Беседка', '40',
                            'pavilion', 'pavilion'),
                        _buildBuyTile(ctx, index, 'Фонтан', '50',
                            'fountain', 'fountain'),
                        _buildBuyTile(ctx, index, 'Волшебное дерево', '60',
                            'tree', 'tree'),
                        _buildBuyTile(ctx, index, 'Волшебный фонарь', '70',
                            'lamp', 'lamp'),
                        _buildBuyTile(ctx, index, 'Магический пруд', '80',
                            'pond', 'pond'),
                        _buildBuyTile(ctx, index, 'Розовая арка', '100',
                            'arch', 'arch'),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBuyTile(BuildContext ctx, int index, String title,
      String price, String image, String type) {
    return ListTile(
      leading: Image.asset(
        _flowerAsset(image),
        width: 40,
        height: 40,
        cacheWidth: 80,
        errorBuilder: (context, error, stackTrace) =>
        const Icon(Icons.broken_image, color: Colors.red, size: 40),
      ),
      title: Text(title),
      subtitle: Text('$price ⚡️'),
      onTap: () async {
        Navigator.pop(ctx);
        String? error;
        if (type == 'normal') {
          error = await GardenService.buyFlowerAtSlot(
              profileId: widget.profileId, slotIndex: index);
        } else {
          error = await GardenService.placeDecor(
              profileId: widget.profileId, slotIndex: index, type: type);
        }

        if (!mounted) return;
        if (error == null) {
          _loadGarden();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(error),
            backgroundColor: Colors.red,
          ));
        }
      },
    );
  }

  // Клетка, где лежит тропинка и БЕЗ объекта. Именно её тап открывает
  // меню тропинки, и именно её предмет тащит как «пол».
  bool _isFloorOnly(int index) =>
      _floorMap.containsKey(index) && !_gardenMap.containsKey(index);

  // Имена файлов без расширения: формат добавляет _flowerAsset.
  static const Map<String, ({String image, double? overflow, double drag})>
  _itemVisuals = {
    'normal': (image: 'flower_normal', overflow: null, drag: 38),
    'legendary': (image: 'flower_gold', overflow: null, drag: 38),
    'wilted': (image: 'flower_wilted', overflow: null, drag: 38),
    'stone': (image: 'stone', overflow: null, drag: 38),
    'bush': (image: 'bush', overflow: 80, drag: 80),
    'bench': (image: 'bench', overflow: 85, drag: 85),
    'swing': (image: 'swing', overflow: 90, drag: 90),
    'fountain': (image: 'fountain', overflow: 100, drag: 100),
    'lamp': (image: 'lamp', overflow: 90, drag: 130),
    'pavilion': (image: 'pavilion', overflow: 110, drag: 110),
    'tree': (image: 'tree', overflow: 120, drag: 120),
    'pond': (image: 'pond', overflow: 120, drag: 120),
    'arch': (image: 'arch', overflow: 130, drag: 130),
  };

  Widget _getItemImage(String type) {
    Widget buildImage(String fileName) {
      return Image.asset(
        _flowerAsset(fileName),
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) =>
        const Icon(Icons.broken_image, color: Colors.red, size: 30),
      );
    }

    // 👇 ФИКС: явный Image вместо пустого контейнера. Контейнер без
    // размеров в drag-фидбэке (внутри FittedBox) сжимался в ноль —
    // перетаскиваемая тропинка была невидимой.
    if (type == 'stone') {
      return Image.asset(
        _flowerAsset('stone'),
        fit: BoxFit.fill,
        errorBuilder: (context, error, stackTrace) =>
        const Icon(Icons.broken_image, color: Colors.red, size: 30),
      );
    }

    final visuals = _itemVisuals[type];
    if (visuals == null) return buildImage('flower_normal');

    if (visuals.overflow != null) {
      if (type == 'lamp') {
        return OverflowBox(
            maxWidth: 90, maxHeight: 130, child: buildImage(visuals.image));
      }
      return OverflowBox(
          maxWidth: visuals.overflow!,
          maxHeight: visuals.overflow!,
          child: buildImage(visuals.image));
    }
    return buildImage(visuals.image);
  }

  double _dragSizeFor(String type) => _itemVisuals[type]?.drag ?? 38;

  Widget _buildStoneLayer() {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      scrollCacheExtent: const ScrollCacheExtent.pixels(0),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: totalCols,
      ),
      itemCount: totalCols * totalRows,
      itemBuilder: (context, index) {
        final floor = _floorMap[index];

        if (floor != null) {
          final imageWidget = _getItemImage('stone');
          return DragTarget<int>(
            // Принимаем только перетаскиваемые ОБЪЕКТЫ: тропинку на
            // тропинку класть нельзя, а объект поверх объекта — тоже.
            onWillAcceptWithDetails: (details) =>
            details.data != index &&
                !_isFloorOnly(details.data) &&
                !_gardenMap.containsKey(index),
            onAcceptWithDetails: (details) async {
              await GardenService.moveItem(widget.profileId, details.data, index);
              if (!mounted) return;
              _loadGarden();
            },
            builder: (context, candidateData, rejectedData) {
              final isHovering = candidateData.isNotEmpty;
              return LongPressDraggable<int>(
                data: index,
                feedback: Material(
                  color: Colors.transparent,
                  child: SizedBox(
                    width: _dragSizeFor('stone'),
                    height: _dragSizeFor('stone'),
                    child: FittedBox(child: imageWidget),
                  ),
                ),
                childWhenDragging: Opacity(opacity: 0.3, child: imageWidget),
                child: GestureDetector(
                  onTap: () => _onCellTap(index),
                  child: Stack(children: [
                    imageWidget,
                    if (isHovering)
                      Positioned.fill(
                        child: Container(
                            color: Colors.white.withValues(alpha: 0.5)),
                      ),
                  ]),
                ),
              );
            },
          );
        }

        if (_gardenMap.containsKey(index)) {
          return const SizedBox.shrink();
        }

        return DragTarget<int>(
          // Свободная клетка: сюда можно тащить и тропинку, и объект —
          // занятость дальше проверяет сервис в своём слое.
          onWillAcceptWithDetails: (details) => details.data != index,
          onAcceptWithDetails: (details) async {
            await GardenService.moveItem(widget.profileId, details.data, index);
            if (!mounted) return;
            _loadGarden();
          },
          builder: (context, candidateData, rejectedData) {
            final isHovering = candidateData.isNotEmpty;
            return GestureDetector(
              onTap: () => _onCellTap(index),
              child: Container(
                decoration: BoxDecoration(
                  color: isHovering
                      ? Colors.white.withValues(alpha: 0.5)
                      : Colors.transparent,
                  border: _isCapturing
                      ? null
                      : Border.all(
                    color: Colors.white.withValues(alpha: _gridLineAlpha),
                    width: 1,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildObjectLayer() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final entry in _gardenMap.entries)
          if (entry.value['flowerType'] != 'stone')
            Positioned(
              left: (entry.key % totalCols) * cellSize,
              top: (entry.key ~/ totalCols) * cellSize,
              width: cellSize,
              height: cellSize,
              child: _buildObjectCell(entry.key, entry.value),
            ),
      ],
    );
  }

  Widget _buildObjectCell(int index, Map<String, dynamic> item) {
    final type = item['flowerType'] ?? 'normal';
    final imageWidget = _getItemImage(type);
    return LongPressDraggable<int>(
      data: index,
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: _dragSizeFor(type),
          height: _dragSizeFor(type),
          child: FittedBox(child: imageWidget),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: imageWidget),
      child: DragTarget<int>(
        // 👇 ФИКС: на клетку с объектом кладём ТОЛЬКО тропинку.
        // Раньше объект, стоящий на тропинке, считался «тропинкой»
        // (его клетка есть в _floorMap) — и драг тихо проваливался.
        onWillAcceptWithDetails: (details) =>
        details.data != index &&
            _isFloorOnly(details.data) &&
            !_floorMap.containsKey(index),
        onAcceptWithDetails: (details) async {
          await GardenService.moveItem(widget.profileId, details.data, index);
          if (!mounted) return;
          _loadGarden();
        },
        builder: (context, candidateData, rejectedData) {
          final isHovering = candidateData.isNotEmpty;
          return GestureDetector(
            onTap: () => _onCellTap(index),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Center(child: imageWidget),
                if (isHovering)
                  Positioned.fill(
                    child: Container(
                        color: Colors.white.withValues(alpha: 0.5)),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Сад Феи',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF6C5CE7),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Поделиться садом',
            icon: const Icon(Icons.share_rounded, color: Colors.white),
            onPressed: _shareGarden,
          ),
          IconButton(
            tooltip: 'Очистить сад',
            icon: const Icon(Icons.delete_sweep_rounded, color: Colors.white),
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Очистить сад?'),
                  content: const Text(
                      'Все посаженные цветы и декор будут удалены, энергия за них не вернётся. Начать заново?'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Отмена')),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Очистить',
                            style: TextStyle(color: Colors.red))),
                  ],
                ),
              );
              if (confirm == true) {
                await GardenService.clearGarden(widget.profileId);
                if (!mounted) return;
                _loadGarden();
              }
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Center(
              child: Text('⚡️ $_energyBalance',
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.amber)),
            ),
          )
        ],
      ),
      body: Container(
        color: _backdropColor,
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: const Color(0xFF6C5CE7),
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: const Text(
                'Нажимай на свободные клетки и создавай свой сад',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  shadows: [
                    Shadow(
                        color: Color(0xFF1E5631),
                        blurRadius: 4,
                        offset: Offset(0, 2))
                  ],
                ),
                textAlign: TextAlign.center,
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, viewport) {
                  _viewportW = viewport.maxWidth;
                  _viewportH = viewport.maxHeight;

                  const double gardenW = totalCols * cellSize;
                  const double gardenH = totalRows * cellSize;

                  final double minScale = max(
                    _viewportW / gardenW,
                    _viewportH / gardenH,
                  );
                  final double maxScale = max(4.0, minScale);

                  if (!_cameraInitialized) {
                    _cameraInitialized = true;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      _transformationController.value = Matrix4.identity()
                        ..translate(
                          (_viewportW - gardenW * minScale) / 2,
                          (_viewportH - gardenH * minScale) / 2,
                        )
                        ..scale(minScale);
                    });
                  }

                  return InteractiveViewer(
                    transformationController: _transformationController,
                    constrained: false,
                    minScale: minScale,
                    maxScale: maxScale,
                    boundaryMargin: EdgeInsets.all(double.infinity),
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(
                      width: gardenW,
                      height: gardenH,
                      child: RepaintBoundary(
                        key: _gardenKey,
                        child: Stack(
                          children: [
                            // 👇 ФИКС: фон травы занимает весь холст напрямую,
                            // без Transform.scale — прозрачной каймы больше нет,
                            // и белая рамка на карточке идёт по контуру сада.
                            // Размер травинок задаёт scale в DecorationImage.
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  image: DecorationImage(
                                    image: AssetImage(
                                        _flowerAsset('grass_bg')),
                                    repeat: ImageRepeat.repeat,
                                    scale: _grassScale,
                                  ),
                                ),
                              ),
                            ),
                            _buildStoneLayer(),
                            _buildObjectLayer(),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
