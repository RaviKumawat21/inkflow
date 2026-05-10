import 'dart:ui';

/// Palm rejection and input filtering system.
///
/// Handles stylus vs touch discrimination, palm rejection during
/// stylus drawing, and minimum distance filtering.
class InputFilter {
  bool _stylusActive = false;
  int? _activePointerId;
  final double palmRadiusThreshold;
  final double minPointDistance;
  Offset? _lastAcceptedPosition;
  bool stylusOnlyMode;

  InputFilter({
    this.palmRadiusThreshold = 20.0,
    this.minPointDistance = 1.0,
    this.stylusOnlyMode = true,
  });

  InputFilterResult filterPointerDown({
    required PointerDeviceKind pointerKind,
    required int pointerId,
    required Offset position,
    double radiusMajor = 0.0,
  }) {
    if (pointerKind == PointerDeviceKind.stylus ||
        pointerKind == PointerDeviceKind.invertedStylus) {
      _stylusActive = true;
      _activePointerId = pointerId;
      _lastAcceptedPosition = position;
      return InputFilterResult.accepted(InputDevice.stylus);
    }

    if (_stylusActive) {
      return InputFilterResult.rejected(InputRejectReason.stylusActive);
    }

    if (stylusOnlyMode) {
      return InputFilterResult.rejectedForNavigation(InputRejectReason.stylusOnlyMode);
    }

    if (radiusMajor > palmRadiusThreshold) {
      return InputFilterResult.rejected(InputRejectReason.palmDetected);
    }

    _activePointerId = pointerId;
    _lastAcceptedPosition = position;
    return InputFilterResult.accepted(InputDevice.touch);
  }

  InputFilterResult filterPointerMove({
    required int pointerId,
    required Offset position,
    double radiusMajor = 0.0,
  }) {
    if (pointerId != _activePointerId) {
      return InputFilterResult.rejected(InputRejectReason.wrongPointer);
    }

    if (_lastAcceptedPosition != null) {
      final distance = (position - _lastAcceptedPosition!).distance;
      if (distance < minPointDistance) {
        return InputFilterResult.rejected(InputRejectReason.tooClose);
      }
    }

    _lastAcceptedPosition = position;
    return InputFilterResult.accepted(
      _stylusActive ? InputDevice.stylus : InputDevice.touch,
    );
  }

  void handlePointerUp(int pointerId) {
    if (pointerId == _activePointerId) {
      _stylusActive = false;
      _activePointerId = null;
      _lastAcceptedPosition = null;
    }
  }

  void reset() {
    _stylusActive = false;
    _activePointerId = null;
    _lastAcceptedPosition = null;
  }

  bool get isStylusActive => _stylusActive;
}

enum InputDevice { stylus, touch, mouse }

enum InputRejectReason {
  stylusActive,
  stylusOnlyMode,
  palmDetected,
  tooClose,
  wrongPointer,
}

class InputFilterResult {
  final bool accepted;
  final bool useForNavigation;
  final InputDevice? device;
  final InputRejectReason? rejectReason;

  const InputFilterResult._({
    required this.accepted,
    this.useForNavigation = false,
    this.device,
    this.rejectReason,
  });

  factory InputFilterResult.accepted(InputDevice device) {
    return InputFilterResult._(accepted: true, device: device);
  }

  factory InputFilterResult.rejected(InputRejectReason reason) {
    return InputFilterResult._(accepted: false, rejectReason: reason);
  }

  factory InputFilterResult.rejectedForNavigation(InputRejectReason reason) {
    return InputFilterResult._(accepted: false, useForNavigation: true, rejectReason: reason);
  }
}
