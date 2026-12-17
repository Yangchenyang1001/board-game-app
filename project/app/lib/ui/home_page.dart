/// P1 首页：编辑海报风（v5 首页基准）。
/// 规范见 docs/05-design/ui-style-spec.md；骨架：顶栏 / Hero 纸面板 + 2.5D 骰子 /
/// 主操作 / 游戏库分组标题 / 票据卡 / 底部提示 / 底部墨栏。
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../sfx/sfx.dart';
import '../state/app_store.dart';
import '../state/match_history.dart';
import '../theme/poster_theme.dart';
import 'die_button.dart';
import 'game_shell.dart';
import 'history_page.dart';
import 'join_page.dart';
import 'poster_icons.dart';
import 'poster_ui.dart';
import 'rules_page.dart';
import 'settings_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  // 悬停/滚动模式判断：顶栏~分组标题的固定高度与游戏库最小高度（卡片 334 + 提示间距 4 + tip 24）。
  static const double _fixedAboveLibrary = 366;
  static const double _libraryMin = 358;
  static const double _topPadding = 14;
  /// 首页“上局未结束”条（卡片 60 + 下方间距 12）。
  static const double _resumeStripExtra = 72;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final mq = MediaQuery.of(context);
    final dockHeight = Poster.dockHeight + mq.padding.bottom;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Material(
        color: Poster.orange,
        child: Stack(
          children: [
            const Positioned.fill(
              child: ExcludeSemantics(
                child: CustomPaint(painter: _PosterBackdropPainter()),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity: 0.5,
                    child: Image.asset(
                      'assets/art/backgrounds/home.png',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.only(bottom: dockHeight),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final resume = store.homeResumeRecord;
                    final contentHeight = constraints.maxHeight - _topPadding;
                    final scroll = contentHeight <
                        _fixedAboveLibrary + _libraryMin + (resume == null ? 0 : _resumeStripExtra);
                    final column = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _TopBar(store: store),
                        const SizedBox(height: 12),
                        SizedBox(height: 190, child: _HeroPanel(store: store)),
                        const SizedBox(height: 12),
                        SizedBox(height: 54, child: _ActionsRow(store: store)),
                        const SizedBox(height: 14),
                        if (resume != null) ...[
                          _ResumeStrip(record: resume),
                          const SizedBox(height: 12),
                        ],
                        const SizedBox(height: 30, child: _SectionHeader()),
                        const SizedBox(height: 10),
                        if (scroll)
                          _Library(store: store, expand: false)
                        else
                          Expanded(child: _Library(store: store, expand: true)),
                      ],
                    );
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(Poster.pagePadding, _topPadding, Poster.pagePadding, 0),
                      child: scroll ? SingleChildScrollView(child: column) : column,
                    );
                  },
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: PosterDock(active: PosterTab.home, onSelect: (tab) => _goTab(context, tab)),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 背景：橙底 + 竖条 + 纸颗粒 ──

class _PosterBackdropPainter extends CustomPainter {
  const _PosterBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Poster.orange);
    final stripe = Paint()..color = Poster.ink.withValues(alpha: 0.055);
    for (double x = 28; x < size.width + 4; x += 32) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 4, size.height), stripe);
    }
    final rng = math.Random(7);
    final dark = Paint()..color = Poster.ink.withValues(alpha: 0.05);
    final light = Paint()..color = Poster.cream.withValues(alpha: 0.06);
    for (var i = 0; i < 900; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final r = 0.4 + rng.nextDouble() * 0.8;
      canvas.drawCircle(Offset(x, y), r, i.isEven ? dark : light);
    }
  }

  @override
  bool shouldRepaint(covariant _PosterBackdropPainter old) => false;
}

// ── 通用按压反馈（茶杯头式按压：90ms 缩到 0.94）──

class _Pressable extends StatefulWidget {
  const _Pressable({required this.onTap, required this.child}) : scale = 0.94;
  final VoidCallback? onTap;
  final Widget child;
  final double scale;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

// ── 顶栏：本地联机标签 + 静音键 ──

class _TopBar extends StatelessWidget {
  const _TopBar({required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: Poster.ink,
                borderRadius: BorderRadius.circular(Poster.radiusTag),
                border: Border.all(color: Poster.ink, width: Poster.border),
                boxShadow: const [
                  BoxShadow(color: Poster.ink, offset: Offset(2, 2.5), spreadRadius: 1.5),
                  BoxShadow(color: Poster.cream, spreadRadius: 1.5),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(color: Poster.red, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  const _WifiGlyph(size: 15, color: Poster.cream),
                  const SizedBox(width: 6),
                  Text('本地联机', style: PosterText.label.copyWith(color: Poster.cream, letterSpacing: 0.5)),
                ],
              ),
            ),
          ),
          const Spacer(),
          PosterIconButton(
            icon: store.muted ? Icons.volume_off : Icons.volume_up,
            label: store.muted ? '取消静音' : '静音',
            size: 34,
            iconSize: 18,
            glossy: true,
            onTap: () => store.setMuted(!store.muted),
          ),
        ],
      ),
    );
  }
}

// ── Hero 纸面板：标题 + tagline + 骰子 + HOME/01 ──

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: PosterDecoration.panel(shadow: Poster.shadowHero),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 18, 14),
              child: LayoutBuilder(
                builder: (context, c) => Align(
                  alignment: Alignment.topLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: c.maxWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(right: 96),
                            child: Text(
                              'SINCE 2026 · 联机桌游大厅',
                              style: PosterText.caption,
                              maxLines: 2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Padding(
                            padding: EdgeInsets.only(left: 1),
                            child: Text.rich(
                              TextSpan(
                                style: PosterText.hero,
                                children: [
                                  TextSpan(text: '局域网\n桌游'),
                                  TextSpan(text: '派对', style: TextStyle(color: Poster.accent)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: PosterDecoration.sticker(),
                            child: const Text('和好友在同一 Wi-Fi 下开局', style: PosterText.sticker, maxLines: 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: -4,
            top: 2,
            child: DieButton(
              size: 104,
              onRoll: () => store.sfx.play(SfxKind.dice),
            ),
          ),
          Positioned(
            right: 14,
            bottom: 16,
            child: Transform.rotate(
              angle: -5 * math.pi / 180,
              child: Container(
                clipBehavior: Clip.antiAlias,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Poster.glossMiniTop, Poster.ink],
                  ),
                  borderRadius: BorderRadius.all(Radius.circular(7)),
                  border: Border.fromBorderSide(BorderSide(color: Poster.ink, width: 2)),
                  boxShadow: [
                    BoxShadow(color: Poster.accent, offset: Offset(2, 2), spreadRadius: 1.5),
                    BoxShadow(color: Poster.cream, spreadRadius: 1.5),
                  ],
                ),
                child: const Text('HOME / 01', style: PosterText.heroTab),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── 主操作 ──

class _ActionsRow extends StatelessWidget {
  const _ActionsRow({required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: PosterGlossButton(
            label: '创建房间',
            icon: Icons.add_box_outlined,
            background: Poster.ink,
            foreground: Poster.cream,
            iconColor: Poster.yellow,
            onTap: () => _createDialog(context, store),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: PosterGlossButton(
            label: '加入房间',
            icon: Icons.login_rounded,
            background: Poster.yellow,
            foreground: Poster.ink,
            iconColor: Poster.ink,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const JoinPage())),
          ),
        ),
      ],
    );
  }
}

// ── 分组标题 ──

class _SectionHeader extends StatelessWidget {
  const _SectionHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ExcludeSemantics(
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            decoration: PosterDecoration.tag(),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PosterIcon(icon: Icons.casino_outlined, size: 15, color: Poster.ink),
                SizedBox(width: 6),
                Text('游戏库', style: PosterText.sectionTag),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        const Flexible(
          flex: 2,
          fit: FlexFit.loose,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('COLLECTION', style: PosterText.data, maxLines: 1),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: 2,
            child: PosterDashed(color: Poster.ink.withValues(alpha: 0.55), thickness: 2, dash: 4, gap: 4),
          ),
        ),
        const SizedBox(width: 8),
        const Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('02', style: PosterText.countNum),
            SizedBox(width: 4),
            Text('款桌游', style: PosterText.label),
          ],
        ),
      ],
    );
  }
}

// ── 游戏库：两张票据卡 + 底部提示 ──

class _Library extends StatelessWidget {
  const _Library({required this.store, required this.expand});
  final AppStore store;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TicketCard(
          stubNo: 'NO.01',
          stubCode: 'MA',
          serial: 'T-0001',
          stripeLight: Poster.yellow,
          stripeDeep: Poster.yellowDeep,
          stubFg: Poster.ink,
          title: '胡闹运动会',
          en: 'MAGICAL ATHLETE',
          desc: '轮抽运动员、暗选派员、掷骰竞速，\n四场争夺金银铜。',
          players: '2–6 人',
          onRules: () => _openRules(context, 'magical_athlete'),
          onCreate: () => store.hostRoom('magical_athlete'),
        ),
        const SizedBox(height: 10),
        _TicketCard(
          stubNo: 'NO.02',
          stubCode: 'SD',
          serial: 'T-0002',
          stripeLight: Poster.blue,
          stripeDeep: Poster.blueDeep,
          stubFg: Poster.cream,
          title: '璀璨宝石对决',
          en: 'SPLENDOR DUEL',
          desc: '拿筹码、购珠宝卡、攒声望与王冠，\n三条胜利路线。',
          players: '2 人',
          onRules: () => _openRules(context, 'splendor_duel'),
          onCreate: () => store.hostRoom('splendor_duel'),
        ),
        if (expand) const Spacer() else const SizedBox(height: 4),
        const _Tip(),
      ],
    );
  }
}

class _TicketCard extends StatefulWidget {
  const _TicketCard({
    required this.stubNo,
    required this.stubCode,
    required this.serial,
    required this.stripeLight,
    required this.stripeDeep,
    required this.stubFg,
    required this.title,
    required this.en,
    required this.desc,
    required this.players,
    required this.onRules,
    required this.onCreate,
  });

  final String stubNo;
  final String stubCode;
  final String serial;
  final Color stripeLight;
  final Color stripeDeep;
  final Color stubFg;
  final String title;
  final String en;
  final String desc;
  final String players;
  final VoidCallback onRules;
  final VoidCallback onCreate;

  @override
  State<_TicketCard> createState() => _TicketCardState();
}

class _TicketCardState extends State<_TicketCard> with SingleTickerProviderStateMixin {
  static const double _height = 162;
  static const double _stubWidth = 70;
  static const double _holeR = 4.8;

  late final AnimationController _tear = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
  );
  late final Animation<double> _fly = CurvedAnimation(
    parent: _tear,
    curve: const Cubic(0.25, 0.7, 0.3, 1),
  );
  late final Animation<double> _fade = CurvedAnimation(parent: _tear, curve: Curves.easeIn);
  bool _tearing = false;

  @override
  void dispose() {
    _tear.dispose();
    super.dispose();
  }

  void _tearAndOpen() {
    if (_tearing) return;
    if (MediaQuery.of(context).disableAnimations) {
      widget.onRules();
      return;
    }
    setState(() => _tearing = true);
    _tear.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() => _tearing = false);
      _tear.reset();
      widget.onRules();
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cardW = c.maxWidth;
        final bodyW = cardW - 2 * Poster.border - _stubWidth;
        final bodyH = _height - 2 * Poster.border;
        final cardSize = Size(cardW, _height);
        final bodyContent = _CardBodyContent(
          title: widget.title,
          en: widget.en,
          desc: widget.desc,
          players: widget.players,
          onCreate: widget.onCreate,
        );
        return SizedBox(
          height: _height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: const _TicketFramePainter(radius: Poster.radiusPanel, stacked: true, holeR: _holeR),
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(Poster.border),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: _stubWidth,
                        child: ClipPath(
                          clipper: _TicketPaperClipper(radius: Poster.radiusPanel, holeR: _holeR, cardSize: cardSize),
                          child: _TicketStub(
                            stubNo: widget.stubNo,
                            stubCode: widget.stubCode,
                            serial: widget.serial,
                            stripeLight: widget.stripeLight,
                            stripeDeep: widget.stripeDeep,
                            stubFg: widget.stubFg,
                          ),
                        ),
                      ),
                      if (!_tearing)
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _tearAndOpen,
                            child: bodyContent,
                          ),
                        )
                      else
                        const Spacer(),
                    ],
                  ),
                ),
              ),
              const Positioned(
                left: Poster.border + 68,
                top: Poster.border,
                bottom: Poster.border,
                width: 2,
                child: PosterDashed(axis: Axis.vertical, color: Poster.ink, thickness: 2, dash: 4, gap: 4),
              ),
              const Positioned(left: Poster.border + 63, top: Poster.border - 7, child: _Notch()),
              const Positioned(left: Poster.border + 63, bottom: Poster.border - 7, child: _Notch()),
              if (_tearing)
                Positioned(
                  left: Poster.border + _stubWidth,
                  top: Poster.border,
                  width: bodyW,
                  height: bodyH,
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _tear,
                      builder: (context, child) {
                        final t = _fly.value;
                        return Opacity(
                          opacity: (1 - _fade.value).clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(58 * t, 20 * t),
                            child: Transform.rotate(
                              angle: 5 * math.pi / 180 * t,
                              alignment: Alignment.centerLeft,
                              child: child,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Poster.paper,
                          boxShadow: [BoxShadow(color: Poster.ink, offset: Offset(4, 5))],
                        ),
                        child: bodyContent,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _TicketStub extends StatelessWidget {
  const _TicketStub({
    required this.stubNo,
    required this.stubCode,
    required this.serial,
    required this.stripeLight,
    required this.stripeDeep,
    required this.stubFg,
  });
  final String stubNo;
  final String stubCode;
  final String serial;
  final Color stripeLight;
  final Color stripeDeep;
  final Color stubFg;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(painter: _StripePainter(light: stripeLight, deep: stripeDeep)),
        ),
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 9),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(stubNo, style: PosterText.stubNo.copyWith(color: stubFg)),
                Text(stubCode, style: PosterText.stubCode.copyWith(color: stubFg)),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 34,
                      height: 11,
                      child: CustomPaint(painter: _BarcodePainter(color: stubFg)),
                    ),
                    const SizedBox(height: 3),
                    Text(serial, style: PosterText.serial.copyWith(color: stubFg)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CardBodyContent extends StatelessWidget {
  const _CardBodyContent({
    required this.title,
    required this.en,
    required this.desc,
    required this.players,
    required this.onCreate,
  });
  final String title;
  final String en;
  final String desc;
  final String players;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: PosterText.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 4),
              Transform.rotate(
                angle: -4 * math.pi / 180,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Poster.glossMiniTop, Poster.ink],
                    ),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Poster.ink, width: 1.5),
                    boxShadow: const [
                      BoxShadow(color: Poster.accent, offset: Offset(2, 2), spreadRadius: 1.5),
                      BoxShadow(color: Poster.cream, spreadRadius: 1.5),
                    ],
                  ),
                  child: const Text('ADMIT ONE', style: PosterText.admit),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(en, style: PosterText.cardEn, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 5),
          Text(desc, style: PosterText.body, maxLines: 2),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Pill(text: players, dotColor: Poster.blue),
                      const SizedBox(width: 4),
                      const _Pill(text: '约 30 分钟', dotColor: Poster.red),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 5),
              PosterMiniButton(label: '创建', primary: true, onTap: onCreate),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.dotColor});
  final String text;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 23,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: PosterDecoration.pill(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle)),
          const SizedBox(width: 2),
          Text(text, style: PosterText.pill, maxLines: 1),
        ],
      ),
    );
  }
}

/// v7 票卡边框：左缘邮票齿孔（墨层 r=4.8 + 纸层内缩 2.5、孔 r=7.3，节距 12），
/// 右缘圆角 14、2.5 墨描边、硬投影 (4,5)；`stacked` 时底部/右侧再露两层错位票纸。
class _TicketFramePainter extends CustomPainter {
  const _TicketFramePainter({
    required this.radius,
    this.stacked = false,
    this.holeR = 4.8,
    this.paperColor = Poster.paper,
  });

  final double radius;
  final bool stacked;
  final double holeR;
  final Color paperColor;

  static const double _b = Poster.border;
  static const double _pitch = 12.0;
  static const double _firstHole = 6.0;

  List<double> _holes(double h) {
    final ys = <double>[];
    for (double y = _firstHole; y <= h + 0.01; y += _pitch) {
      ys.add(y);
    }
    return ys;
  }

  Path _body(Rect rect, double r) => Path()
    ..addRRect(
      RRect.fromRectAndCorners(
        rect,
        topRight: Radius.circular(r),
        bottomRight: Radius.circular(r),
      ),
    );

  Path _withHoles(Path base, double h, double holeR) {
    final holes = Path();
    for (final y in _holes(h)) {
      holes.addOval(Rect.fromCircle(center: Offset(0, y), radius: holeR));
    }
    return Path.combine(PathOperation.difference, base, holes);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final ink = Paint()..color = Poster.ink;
    final paper = Paint()..color = paperColor;
    const off = Offset(4, 5);

    final inkPath = _withHoles(_body(Offset.zero & size, radius), h, holeR);
    final paperRect = Rect.fromLTRB(_b, _b, w - _b, h - _b);
    final paperPath = _withHoles(_body(paperRect, radius - _b), h, holeR + _b);

    final sheets = <RRect>[];
    if (stacked) {
      sheets.add(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(4, 4, w + 4, h + 4),
          topRight: Radius.circular(radius),
          bottomRight: Radius.circular(radius),
        ),
      );
      sheets.add(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(8, 8, w + 9, h + 8),
          topRight: Radius.circular(radius),
          bottomRight: Radius.circular(radius),
        ),
      );
    }
    // 所有投影先画：叠票阴影 + 主票阴影
    for (final s in sheets) {
      canvas.drawRRect(s.shift(off), ink);
    }
    canvas.drawPath(inkPath.shift(off), ink);
    // 叠票纸面（paper 底 + 2.5 墨描边）
    for (final s in sheets) {
      canvas.drawRRect(s, paper);
      canvas.drawRRect(
        s.deflate(_b / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _b
          ..color = Poster.ink,
      );
    }
    // 主体：墨层 → 纸层
    canvas.drawPath(inkPath, ink);
    canvas.drawPath(paperPath, paper);
  }

  @override
  bool shouldRepaint(covariant _TicketFramePainter old) =>
      old.radius != radius || old.stacked != stacked || old.holeR != holeR || old.paperColor != paperColor;
}

/// 票根内容裁剪（纸面路径 + 齿孔，局部坐标原点在卡片内缩 2.5 后）。
class _TicketPaperClipper extends CustomClipper<Path> {
  const _TicketPaperClipper({required this.radius, required this.holeR, required this.cardSize});

  final double radius;
  final double holeR;
  final Size cardSize;

  @override
  Path getClip(Size size) {
    const b = Poster.border;
    final base = RRect.fromRectAndCorners(
      Rect.fromLTWH(0, 0, size.width, size.height),
      topRight: Radius.circular(radius - b),
      bottomRight: Radius.circular(radius - b),
    );
    final holes = Path();
    for (double y = 6; y <= cardSize.height + 0.01; y += 12) {
      holes.addOval(Rect.fromCircle(center: Offset(-b, y - b), radius: holeR + b));
    }
    return Path.combine(PathOperation.difference, Path()..addRRect(base), holes);
  }

  @override
  bool shouldReclip(covariant _TicketPaperClipper old) =>
      old.radius != radius || old.holeR != holeR || old.cardSize != cardSize;
}

class _Notch extends StatelessWidget {
  const _Notch();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: Poster.orange,
        shape: BoxShape.circle,
        border: Border.all(color: Poster.ink, width: 2),
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 24,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(width: 22, child: PosterDashed(color: Poster.ink, thickness: 2, dash: 4, gap: 4)),
          SizedBox(width: 7),
          _WifiGlyph(size: 13, color: Poster.ink),
          SizedBox(width: 7),
          Text('同一 Wi-Fi 下自动发现房间', style: PosterText.label),
          SizedBox(width: 7),
          SizedBox(width: 22, child: PosterDashed(color: Poster.ink, thickness: 2, dash: 4, gap: 4)),
        ],
      ),
    );
  }
}

// ── 小图形 ──

class _WifiGlyph extends StatelessWidget {
  const _WifiGlyph({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _WifiPainter(color));
}

class _WifiPainter extends CustomPainter {
  _WifiPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawPath(
      Path()
        ..moveTo(3, 9)
        ..arcToPoint(const Offset(21, 9), radius: const Radius.circular(13), clockwise: true),
      p,
    );
    canvas.drawPath(
      Path()
        ..moveTo(6, 12.5)
        ..arcToPoint(const Offset(18, 12.5), radius: const Radius.circular(8.5), clockwise: true),
      p,
    );
    canvas.drawPath(
      Path()
        ..moveTo(9, 16)
        ..arcToPoint(const Offset(15, 16), radius: const Radius.circular(4), clockwise: true),
      p,
    );
    canvas.drawCircle(const Offset(12, 19.3), 1.3, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WifiPainter old) => old.color != color;
}

class _StripePainter extends CustomPainter {
  const _StripePainter({required this.light, required this.deep});
  final Color light;
  final Color deep;

  @override
  void paint(Canvas canvas, Size size) {
    final pLight = Paint()..color = light;
    final pDeep = Paint()..color = deep;
    for (double x = 0; x < size.width; x += 10) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 8, size.height), pLight);
      canvas.drawRect(Rect.fromLTWH(x + 8, 0, 2, size.height), pDeep);
    }
  }

  @override
  bool shouldRepaint(covariant _StripePainter old) => old.light != light || old.deep != deep;
}

class _BarcodePainter extends CustomPainter {
  const _BarcodePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    for (double x = 0; x < size.width; x += 7) {
      final w1 = math.min(1.6, size.width - x);
      if (w1 > 0) canvas.drawRect(Rect.fromLTWH(x, 0, w1, size.height), p);
      final x2 = x + 3.6;
      if (x2 < size.width) {
        final w2 = math.min(1.0, size.width - x2);
        canvas.drawRect(Rect.fromLTWH(x2, 0, w2, size.height), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarcodePainter old) => old.color != color;
}

// ── 首页“上局未结束”入口 ──

class _ResumeStrip extends StatelessWidget {
  const _ResumeStrip({required this.record});
  final MatchRecord record;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final players = record.players.map((p) => p.name).join(' · ');
    return SizedBox(
      height: 60,
      child: PosterCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: PosterDecoration.tag(color: Poster.yellow),
              child: const Center(
                child: PosterIcon(icon: Icons.history, size: 20, color: Poster.ink),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('上局未结束 · ${gameNameOf(record.gameId)}', style: PosterText.label),
                  const SizedBox(height: 2),
                  Text(
                    '${record.progressLabel}${players.isEmpty ? '' : ' · $players'}',
                    style: PosterText.caption.copyWith(letterSpacing: 0.1),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PosterMiniButton(
              label: '继续上局',
              icon: Icons.play_arrow_rounded,
              primary: true,
              onTap: () => store.resumeFromRecord(record),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 交互 ──

void _openRules(BuildContext context, String gameId) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => RulesPage(initialGame: gameId)));
}

/// 一级页底部导航：首页为常驻根路由（RootRouter），不替换根路由。
void _goTab(BuildContext context, PosterTab tab) {
  switch (tab) {
    case PosterTab.home:
      Navigator.of(context).popUntil((r) => r.isFirst);
      break;
    case PosterTab.rules:
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const RulesPage()),
        );
      } else {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const RulesPage()),
        );
      }
      break;
    case PosterTab.history:
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HistoryPage()),
        );
      } else {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const HistoryPage()),
        );
      }
      break;
    case PosterTab.settings:
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const SettingsPage()),
        );
      } else {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const SettingsPage()),
        );
      }
      break;
  }
}

void _createDialog(BuildContext context, AppStore store) {
  showDialog<void>(
    context: context,
    barrierColor: Poster.ink.withValues(alpha: 0.55),
    builder: (_) => _CreateGameDialog(store: store),
  );
}

/// 「选择游戏」弹窗：纸面板 + 票根式游戏选项（点遮罩/返回键/Dialog 默认关闭）。
class _CreateGameDialog extends StatelessWidget {
  const _CreateGameDialog({required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    void close() => Navigator.of(context).pop();
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(right: 6, bottom: 7),
            child: Container(
              decoration: PosterDecoration.panel(color: Poster.paper),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Poster.radiusPanel - Poster.border),
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: IgnorePointer(
                        child: ExcludeSemantics(
                          child: CustomPaint(painter: _PaperGrainPainter()),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                      decoration: PosterDecoration.tag(color: Poster.yellow),
                                      child: Text(
                                        'CREATE ROOM',
                                        style: PosterText.data.copyWith(fontSize: 10),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '选择游戏',
                                      style: PosterText.hero.copyWith(fontSize: 32, height: 1.0),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text('CHOOSE YOUR GAME', style: PosterText.cardEn),
                                  ],
                                ),
                              ),
                              PosterIconButton(
                                icon: Icons.close_rounded,
                                label: '关闭',
                                glossy: true,
                                onTap: close,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          PosterDashed(
                            color: Poster.ink.withValues(alpha: 0.65),
                            thickness: 2,
                            dash: 5,
                            gap: 4,
                          ),
                          const SizedBox(height: 12),
                          _DialogOption(
                            stubNo: 'NO.01',
                            stubCode: 'MA',
                            stripeLight: Poster.yellow,
                            stripeDeep: Poster.yellowDeep,
                            stubFg: Poster.ink,
                            stubIcon: const PosterIcon(
                              icon: Icons.directions_run_rounded,
                              size: 22,
                              color: Poster.ink,
                            ),
                            dotColor: Poster.blue,
                            title: '胡闹运动会',
                            en: 'MAGICAL ATHLETE',
                            players: '2–6 人',
                            onTap: () {
                              Navigator.of(context).pop();
                              store.hostRoom('magical_athlete');
                            },
                          ),
                          const SizedBox(height: 12),
                          _DialogOption(
                            stubNo: 'NO.02',
                            stubCode: 'SD',
                            stripeLight: Poster.blue,
                            stripeDeep: Poster.blueDeep,
                            stubFg: Poster.cream,
                            stubIcon: const PosterIcon(
                              icon: Icons.diamond_outlined,
                              size: 22,
                              color: Poster.cream,
                            ),
                            dotColor: Poster.red,
                            title: '璀璨宝石对决',
                            en: 'SPLENDOR DUEL',
                            players: '2 人',
                            onTap: () {
                              Navigator.of(context).pop();
                              store.hostRoom('splendor_duel');
                            },
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 180),
                                    child: Text(
                                      '点选游戏即可开房，等待同一 Wi-Fi 下的玩家加入。',
                                      style: PosterText.caption.copyWith(
                                        fontSize: 11.5,
                                        height: 1.45,
                                        fontWeight: FontWeight.w600,
                                        color: Poster.ink,
                                        letterSpacing: 0.1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              PosterMiniButton(
                                label: '取消',
                                icon: Icons.close_rounded,
                                onTap: close,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 弹窗游戏选项：左侧彩色票根（NO./代码/图标/条码），右侧游戏名 + 英文 + 人数 + 开房箭头。
class _DialogOption extends StatelessWidget {
  const _DialogOption({
    required this.stubNo,
    required this.stubCode,
    required this.stripeLight,
    required this.stripeDeep,
    required this.stubFg,
    required this.stubIcon,
    required this.dotColor,
    required this.title,
    required this.en,
    required this.players,
    required this.onTap,
  });

  final String stubNo;
  final String stubCode;
  final Color stripeLight;
  final Color stripeDeep;
  final Color stubFg;
  final Widget stubIcon;
  final Color dotColor;
  final String title;
  final String en;
  final String players;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const cardH = 96.0;
    const stubW = 64.0;
    return LayoutBuilder(
      builder: (context, c) {
        final cardW = c.maxWidth;
        return Semantics(
          button: true,
          label: '开房：$title，$players',
          child: _Pressable(
            onTap: onTap,
            child: SizedBox(
              height: cardH,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: const _TicketFramePainter(radius: 12, holeR: 4.2, paperColor: Poster.cream),
                    ),
                  ),
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(Poster.border),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: stubW,
                            child: ClipPath(
                              clipper: _TicketPaperClipper(radius: 12, holeR: 4.2, cardSize: Size(cardW, cardH)),
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    child: CustomPaint(painter: _StripePainter(light: stripeLight, deep: stripeDeep)),
                                  ),
                                  Positioned.fill(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 8),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(stubNo, style: PosterText.stubNo.copyWith(color: stubFg)),
                                          Text(stubCode, style: PosterText.stubCode.copyWith(color: stubFg)),
                                          stubIcon,
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          title,
                                          style: PosterText.cardTitle.copyWith(fontSize: 18),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          en,
                                          style: PosterText.cardEn.copyWith(fontSize: 11),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const Spacer(),
                                        PosterPill(text: players, dotColor: dotColor),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  PosterIconButton(
                                    icon: Icons.arrow_forward_rounded,
                                    label: '开房',
                                    background: Poster.ink,
                                    foreground: Poster.cream,
                                    iconSize: 20,
                                    size: 44,
                                    glossy: true,
                                    onTap: onTap,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Positioned(
                    left: Poster.border + 62,
                    top: Poster.border,
                    bottom: Poster.border,
                    width: 2,
                    child: PosterDashed(axis: Axis.vertical, color: Poster.ink, thickness: 2, dash: 4, gap: 4),
                  ),
                  const Positioned(left: Poster.border + 57, top: Poster.border - 7, child: _DialogNotch()),
                  const Positioned(left: Poster.border + 57, bottom: Poster.border - 7, child: _DialogNotch()),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 弹窗票根打孔缺口（纸底，与弹窗面板同色）。
class _DialogNotch extends StatelessWidget {
  const _DialogNotch();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: Poster.paper,
        shape: BoxShape.circle,
        border: Border.all(color: Poster.ink, width: 2),
      ),
    );
  }
}

/// 纸面板颗粒。
class _PaperGrainPainter extends CustomPainter {
  const _PaperGrainPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(23);
    final dark = Paint()..color = Poster.ink.withValues(alpha: 0.05);
    final light = Paint()..color = Poster.cream.withValues(alpha: 0.35);
    for (var i = 0; i < 260; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final r = 0.5 + rng.nextDouble() * 0.9;
      canvas.drawCircle(Offset(x, y), r, i.isEven ? dark : light);
    }
  }

  @override
  bool shouldRepaint(covariant _PaperGrainPainter oldDelegate) => false;
}
