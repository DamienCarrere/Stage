class WallSyncResponseModel {
  final String status;
  final String sessionId;
  final int readyCount;
  final int expectedCount;
  final DateTime? timeoutAt;
  final DateTime? startAt;
  final DateTime? serverTime;
  final String? message;

  WallSyncResponseModel({
    required this.status,
    required this.sessionId,
    required this.readyCount,
    required this.expectedCount,
    this.timeoutAt,
    this.startAt,
    this.serverTime,
    this.message,
  });

  factory WallSyncResponseModel.fromJson(Map<String, dynamic> json) {
    return WallSyncResponseModel(
      status: json['status'] as String,
      sessionId: json['sessionId'] as String,
      readyCount: json['readyCount'] as int,
      expectedCount: json['expectedCount'] as int,
      timeoutAt: json['timeoutAt'] != null
          ? DateTime.parse(json['timeoutAt'] as String).toUtc()
          : null,
      startAt: json['startAt'] != null
          ? DateTime.parse(json['startAt'] as String).toUtc()
          : null,
      serverTime: json['serverTime'] != null
          ? DateTime.parse(json['serverTime'] as String).toUtc()
          : null,
      message: json['message'] as String?,
    );
  }

  bool get isWaiting => status == 'waiting';
  bool get isStarting => status == 'starting' || status == 'started';
  bool get isPlaying => status == 'playing';
  bool get isTimeout => status == 'timeout';
  bool get allDevicesReady => readyCount >= expectedCount;
}
