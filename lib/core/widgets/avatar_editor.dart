import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show ImageByteFormat;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;

import '../api/auth_api.dart';
import '../motion/app_motion.dart';
import '../services/session_service.dart';
import '../theme/app_theme.dart';

/// Редактор аватара: файл → кадрирование/поворот → сохранение на сервер.
/// Возвращает true, если аватар изменился (вызывающий обновит профиль).
class AvatarEditor {
  const AvatarEditor._();

  static Future<bool> show(BuildContext context) async =>
      await showEclipseDialog<bool>(
        context: context,
        builder: (_) => const _AvatarEditorDialog(),
      ) ??
      false;
}

class _AvatarEditorDialog extends StatefulWidget {
  const _AvatarEditorDialog();

  @override
  State<_AvatarEditorDialog> createState() => _AvatarEditorDialogState();
}

class _AvatarEditorDialogState extends State<_AvatarEditorDialog> {
  final _boundary = GlobalKey();
  final _auth = AuthApi();

  Uint8List? _bytes;
  double _zoom = 1;
  double _rotation = 0;
  Offset _offset = Offset.zero;
  bool _saving = false;
  String? _error;

  Future<void> _pick() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
        dialogTitle: 'Выберите аватар',
      );
      final bytes = result?.files.single.bytes;
      if (bytes == null || !mounted) return;
      setState(() {
        _bytes = bytes;
        _zoom = 1;
        _rotation = 0;
        _offset = Offset.zero;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Не удалось открыть файл');
    }
  }

  Future<void> _save() async {
    if (_bytes == null || _saving) return;
    setState(() => _saving = true);
    try {
      final boundary = _boundary.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('Нет превью аватара');
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('Не удалось подготовить изображение');

      final session =
          await _auth.setAvatar(base64Encode(data.buffer.asUint8List()));
      if (session != null) {
        SessionService.avatarBase64.value = session.avatarBase64;
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _reset() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final session = await _auth.resetAvatar();
      if (session != null) {
        SessionService.avatarBase64.value = session.avatarBase64;
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.cardDark,
      title: const Text('Аватар'),
      content: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: _pick,
              child: Tooltip(
                message: 'Выбрать изображение',
                child: ClipOval(
                  child: RepaintBoundary(
                    key: _boundary,
                    child: SizedBox(
                      width: 180,
                      height: 180,
                      child: DecoratedBox(
                        decoration:
                            BoxDecoration(color: AppTheme.cardDarkSecondary),
                        child: _bytes == null
                            ? Icon(Icons.add_a_photo,
                                color: AppTheme.goldAccent, size: 42)
                            : OverflowBox(
                                maxWidth: 400,
                                maxHeight: 400,
                                child: Transform.translate(
                                  offset: _offset,
                                  child: Transform.rotate(
                                    angle: _rotation,
                                    child: Transform.scale(
                                      scale: _zoom,
                                      child: Image.memory(
                                        _bytes!,
                                        width: 260,
                                        height: 260,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Slider(
                    value: _zoom.clamp(1, 3),
                    min: 1,
                    max: 3,
                    onChanged: _bytes == null
                        ? null
                        : (v) => setState(() => _zoom = v),
                  ),
                ),
                IconButton(
                  tooltip: 'Повернуть на 90°',
                  onPressed: _bytes == null
                      ? null
                      : () => setState(() => _rotation += 1.5707963267948966),
                  icon: const Icon(Icons.rotate_right),
                  color: AppTheme.goldAccent,
                ),
              ],
            ),
            if (_bytes != null)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Влево',
                    onPressed: () =>
                        setState(() => _offset += const Offset(10, 0)),
                    icon: const Icon(Icons.arrow_back),
                    color: AppTheme.textSecondary,
                  ),
                  IconButton(
                    tooltip: 'Вправо',
                    onPressed: () =>
                        setState(() => _offset -= const Offset(10, 0)),
                    icon: const Icon(Icons.arrow_forward),
                    color: AppTheme.textSecondary,
                  ),
                  IconButton(
                    tooltip: 'Вверх',
                    onPressed: () =>
                        setState(() => _offset += const Offset(0, 10)),
                    icon: const Icon(Icons.arrow_upward),
                    color: AppTheme.textSecondary,
                  ),
                  IconButton(
                    tooltip: 'Вниз',
                    onPressed: () =>
                        setState(() => _offset -= const Offset(0, 10)),
                    icon: const Icon(Icons.arrow_downward),
                    color: AppTheme.textSecondary,
                  ),
                ],
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _error!,
                  style: TextStyle(color: AppTheme.errorRed, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Отмена'),
        ),
        TextButton(
          onPressed: _saving ? null : _reset,
          child: const Text('Из Telegram'),
        ),
        FilledButton(
          onPressed: _saving || _bytes == null ? null : _save,
          child: Text(_saving ? 'Сохраняем…' : 'Сохранить'),
        ),
      ],
    );
  }
}
