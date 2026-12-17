/// 全部可调参数（spec §5；architecture §6 规范：数值不散落）。
/// 口径说明：spec v1.0 覆盖 data-model v0.3.1 的默认值差异——
/// WS 基准端口 47651（data-model §2.1 写 47800）、房间名 ≤20 字符（data-model 写 24）、
/// 错误码/消息类型以 spec §5 M2 表为准。
library;

class AppConfig {
  // 协议
  static const int protocolVersion = 1;
  static const int snapshotSchemaVersion = 1;

  // 发现（M1）
  static const int beaconPort = 47650;
  static const Duration beaconInterval = Duration(seconds: 2);
  static const Duration discoveryStale = Duration(seconds: 6); // 3 个信标周期
  static const int beaconMaxBytes = 512;

  // 传输（M2）
  static const int wsBasePort = 47651;
  static const int wsPortRetries = 5;
  static const Duration heartbeatInterval = Duration(seconds: 5);
  static const Duration heartbeatTimeout = Duration(seconds: 5);

  // 会话（M3）
  static const int snapshotKeep = 2;
  static const int snapshotFailWarnThreshold = 3;

  // 引擎（M4/M6）
  static const int abilityChainLimit = 64;
  static const int dieSides = 6;

  // 文案约束（M2/M3）
  static const int nicknameMaxChars = 12;
  static const int roomNameMaxChars = 20;

  // 游戏人数
  static const int maMinPlayers = 2;
  static const int maMaxPlayers = 6;
  static const int sdPlayers = 2;

  // 历史档案 / 恢复
  static const int historyMaxCompleted = 50;
  static const int resumeWaitSeconds = 60;
  static const Duration resumeProbeTimeout = Duration(seconds: 3);
  static const int debugApiPort = 47777;
  static const int debugApiPortRetries = 5;

  // App 信息
  static const String appWorkName = '局域网桌游派对'; // TBD-6 正式名发布前定
  static const String appVersion = '0.1.0';
}
