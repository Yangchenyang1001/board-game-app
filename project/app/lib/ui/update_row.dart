import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../theme/poster_theme.dart';
import '../update/app_update.dart';
import 'poster_ui.dart';

class UpdateRow extends StatefulWidget {
  const UpdateRow({super.key, required this.inRoom});
  final bool inRoom;

  @override
  State<UpdateRow> createState() => _UpdateRowState();
}

class _UpdateRowState extends State<UpdateRow>
    with AutomaticKeepAliveClientMixin {
  AppUpdate? _job;
  String? _message;
  double? _progress;
  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _job?.close();
    super.dispose();
  }

  void _report(String message, double? progress) {
    if (!mounted) return;
    setState(() {
      _message = message;
      _progress = progress;
    });
  }

  Future<void> _check() async {
    if (_job != null || widget.inRoom) return;
    final job = _job = AppUpdate();
    _report('正在检查新版本…', null);
    String status;
    try {
      final opened = await job.run(_report);
      status = opened ? '已打开安装程序。若取消，可点检查更新重新安装。' : '已是最新版本';
    } on UpdateError catch (e) {
      status = e.message;
    } on PlatformException catch (e) {
      status = switch (e.code) {
        'permission' => '需要允许摆局安装应用，请重试并按系统提示授权',
        'invalid' => '版本、签名或文件校验失败，已停止安装',
        _ => '无法打开安装程序，请检查系统设置',
      };
    } on FileSystemException {
      status = '无法保存安装包，请检查剩余空间';
    } on FormatException {
      status = '版本信息异常，请稍后重试';
    } catch (_) {
      status = '连接 GitHub 失败，请检查网络后重试';
    } finally {
      job.close();
      _job = null;
    }
    _report(status, null);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final busy = _job != null;
    final percent = ((_progress ?? 0) * 100).round();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
            child: Text('摆局 v${AppConfig.appVersion}',
                style: PosterText.body.copyWith(fontWeight: FontWeight.w900))),
        if (Platform.isAndroid)
          PosterMiniButton(
              label: busy ? (_progress == null ? '请稍候' : '$percent%') : '检查更新',
              icon: Icons.system_update_alt,
              primary: true,
              enabled: !busy && !widget.inRoom,
              onTap: _check),
      ]),
      if (Platform.isAndroid) ...[
        const SizedBox(height: 5),
        Semantics(
            liveRegion: true,
            child: Text(
                widget.inRoom ? '离开房间后可更新' : _message ?? '有新版时自动下载，确认安装后保留战绩。',
                style: PosterText.caption)),
        if (busy) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(
              value: _progress,
              color: Poster.ink,
              backgroundColor: Poster.yellow),
        ],
      ],
    ]);
  }
}
