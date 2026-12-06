import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Service bunyi notifikasi KDS
/// File audio: assets/sounds/order_chime.mp3 (order baru masuk)
///             assets/sounds/ready_chime.mp3 (order siap disaji)
class ChimeService {
  static final AudioPlayer _orderPlayer = AudioPlayer();
  static final AudioPlayer _readyPlayer = AudioPlayer();

  /// Bunyi order baru masuk (2x beep)
  static Future<void> playOrderChime() async {
    try {
      await _orderPlayer.stop();
      await _orderPlayer.play(AssetSource('sounds/order_chime.mp3'));
    } catch (e) {
      debugPrint('CHIME ERROR: $e');
    }
  }

  /// Bunyi order siap disaji
  static Future<void> playReadyChime() async {
    try {
      await _readyPlayer.stop();
      await _readyPlayer.play(AssetSource('sounds/ready_chime.mp3'));
    } catch (e) {
      debugPrint('CHIME ERROR: $e');
    }
  }
}
