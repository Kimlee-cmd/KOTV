import 'dart:async';

import 'package:flutter/material.dart';

import '../player/kotv_playback.dart';
import '../theme/kotv_theme.dart';

/// 进度条：拖动只改 UI，松手才 [KotvPlayback.seek]。
///
/// seek 完成前钉住目标位置，避免播放器短暂回报 0 导致进度条闪回开头。
/// 钉住清除必须听 [KotvPlayback.positionStream]：桌面 MPV（MediaKit）不因
/// position 调 [ChangeNotifier.notifyListeners]。
///
/// 遥控：本控件不再参与焦点（不绘制焦点光标）；左右键 seek 由全屏宿主统一
/// 处理成长按连续拖动，这里只负责显示与指针拖拽。
class KotvSeekSlider extends StatefulWidget {
  const KotvSeekSlider({
    super.key,
    required this.player,
    required this.maxMs,
    this.secondaryMs,
    this.enabled = true,
    this.onInteraction,
    this.theme,
  });

  final KotvPlayback player;
  final double maxMs;
  final double? secondaryMs;
  final bool enabled;
  final VoidCallback? onInteraction;
  final SliderThemeData? theme;

  @override
  State<KotvSeekSlider> createState() => _KotvSeekSliderState();
}

class _KotvSeekSliderState extends State<KotvSeekSlider> {
  double? _scrubMs;
  double? _pendingSeekMs;
  StreamSubscription<Duration>? _posSub;

  @override
  void initState() {
    super.initState();
    _wirePosition(widget.player);
  }

  @override
  void didUpdateWidget(covariant KotvSeekSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.player != widget.player) {
      _unwirePosition();
      _wirePosition(widget.player);
      _scrubMs = null;
      _pendingSeekMs = null;
    }
  }

  @override
  void dispose() {
    _unwirePosition();
    super.dispose();
  }

  void _unwirePosition() {
    _posSub?.cancel();
    _posSub = null;
  }

  void _wirePosition(KotvPlayback player) {
    _posSub = player.positionStream.listen((_) {
      final pending = _pendingSeekMs;
      if (pending == null || !mounted) return;
      final max = widget.maxMs <= 0 ? 1.0 : widget.maxMs;
      final live = player.position.inMilliseconds.toDouble().clamp(0.0, max);
      if ((live - pending).abs() <= 1500) {
        setState(() => _pendingSeekMs = null);
      }
    });
  }

  double get _max => widget.maxMs <= 0 ? 1.0 : widget.maxMs;

  double get _value {
    final live = widget.player.position.inMilliseconds.toDouble().clamp(0.0, _max);
    return (_scrubMs ?? _pendingSeekMs ?? live).clamp(0.0, _max);
  }

  @override
  Widget build(BuildContext context) {
    final max = _max;
    final value = _value;
    final live = widget.player.position.inMilliseconds.toDouble().clamp(0.0, max);
    final secondary = (widget.secondaryMs ?? live).clamp(0.0, max);

    final slider = ExcludeFocus(
      child: Slider(
        value: value,
        secondaryTrackValue: secondary < value ? value : secondary,
        max: max,
        onChangeStart: widget.enabled
            ? (v) {
                setState(() {
                  _pendingSeekMs = null;
                  _scrubMs = v;
                });
                widget.onInteraction?.call();
              }
            : null,
        onChanged: widget.enabled
            ? (v) {
                setState(() => _scrubMs = v);
                widget.onInteraction?.call();
              }
            : null,
        onChangeEnd: widget.enabled
            ? (v) {
                setState(() {
                  _scrubMs = null;
                  _pendingSeekMs = v;
                });
                widget.player.seek(Duration(milliseconds: v.round()));
                widget.onInteraction?.call();
              }
            : null,
      ),
    );

    final themed = widget.theme != null
        ? SliderTheme(data: widget.theme!, child: slider)
        : SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
              activeTrackColor: KotvColors.primary,
              inactiveTrackColor: Colors.white24,
              secondaryActiveTrackColor: Colors.white38,
              thumbColor: Colors.white,
            ),
            child: slider,
          );

    // skipTraversal + canRequestFocus=false：遥控焦点不会落到进度条上，
    // 因此不会出现「光标高亮/回弹」；左右键统一由全屏宿主做连续 seek。
    return Focus(
      skipTraversal: true,
      canRequestFocus: false,
      descendantsAreFocusable: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: themed,
      ),
    );
  }
}
