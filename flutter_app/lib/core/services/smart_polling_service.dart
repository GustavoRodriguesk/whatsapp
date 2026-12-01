import 'dart:async';

/// Servico de polling inteligente com intervalo adaptativo e backoff em caso de falha.
class SmartPollingService {
  SmartPollingService({
    required this.baseInterval,
    this.maxBackoffInterval = const Duration(seconds: 15),
    required this.onPoll,
  });

  final Duration baseInterval;
  final Duration maxBackoffInterval;
  final Future<void> Function() onPoll;

  Timer? _timer;
  bool _running = false;
  bool _inFlight = false;
  int _consecutiveErrors = 0;

  bool get isRunning => _running;

  void start({bool immediate = true}) {
    if (_running) return;
    _running = true;
    _consecutiveErrors = 0;

    if (immediate) {
      _executePoll();
    } else {
      _scheduleNext(baseInterval);
    }
  }

  void stop() {
    _running = false;
    _timer?.cancel();
    _timer = null;
  }

  /// Antecipa uma verificacao (ex.: logo apos o usuario enviar uma mensagem).
  void nudge({Duration delay = const Duration(milliseconds: 700)}) {
    if (!_running) return;
    _timer?.cancel();
    _timer = Timer(delay, _executePoll);
  }

  void _scheduleNext(Duration delay) {
    if (!_running) return;
    _timer?.cancel();
    _timer = Timer(delay, _executePoll);
  }

  Future<void> _executePoll() async {
    if (!_running) return;
    if (_inFlight) {
      _scheduleNext(baseInterval);
      return;
    }

    _inFlight = true;
    try {
      await onPoll();
      _consecutiveErrors = 0;
      _scheduleNext(baseInterval);
    } catch (_) {
      _consecutiveErrors++;
      final multiplier = _consecutiveErrors.clamp(1, 5);
      final nextMs = (baseInterval.inMilliseconds * multiplier)
          .clamp(baseInterval.inMilliseconds, maxBackoffInterval.inMilliseconds);
      _scheduleNext(Duration(milliseconds: nextMs));
    } finally {
      _inFlight = false;
    }
  }

  void dispose() {
    stop();
  }
}
