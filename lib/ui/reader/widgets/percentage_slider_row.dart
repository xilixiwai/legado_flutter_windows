import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 百分比滑杆与整数输入框的组合控件。
///
/// 输入框允许精确输入整数百分比；合法输入会立即回调，失焦或提交时会
/// 自动限制到 [min] 与 [max] 的范围内。
class PercentageSliderRow extends StatefulWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final Key? inputKey;

  const PercentageSliderRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.inputKey,
  });

  @override
  State<PercentageSliderRow> createState() => _PercentageSliderRowState();
}

class _PercentageSliderRowState extends State<PercentageSliderRow> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  int get _minPercent => (widget.min * 100).round();
  int get _maxPercent => (widget.max * 100).round();
  int get _valuePercent =>
      (widget.value * 100).round().clamp(_minPercent, _maxPercent);

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _valuePercent.toString());
    _focusNode = FocusNode()..addListener(_handleFocusChanged);
  }

  @override
  void didUpdateWidget(covariant PercentageSliderRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value ||
        oldWidget.min != widget.min ||
        oldWidget.max != widget.max) {
      _syncController(_valuePercent);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChanged);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handleFocusChanged() {
    if (!_focusNode.hasFocus) {
      _commitInput();
    }
  }

  void _syncController(int percent) {
    final text = percent.toString();
    if (_controller.text == text) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _emitPercent(int percent) {
    final normalized = percent.clamp(_minPercent, _maxPercent);
    final value = normalized / 100;
    if ((value - widget.value).abs() > 0.0001) {
      widget.onChanged(value);
    }
  }

  void _handleInputChanged(String text) {
    final percent = int.tryParse(text);
    if (percent == null || percent < _minPercent || percent > _maxPercent) {
      return;
    }
    _emitPercent(percent);
  }

  void _commitInput() {
    final parsed = int.tryParse(_controller.text);
    final percent = (parsed ?? _valuePercent).clamp(_minPercent, _maxPercent);
    _syncController(percent);
    _emitPercent(percent);
  }

  void _handleSliderChanged(double value) {
    final percent = (value * 100).round().clamp(_minPercent, _maxPercent);
    _syncController(percent);
    _emitPercent(percent);
  }

  @override
  Widget build(BuildContext context) {
    final percent = _valuePercent;
    final divisions = (_maxPercent - _minPercent).clamp(1, 100);
    return Row(
      children: [
        SizedBox(
          width: 76,
          child: Text(widget.label, style: const TextStyle(fontSize: 13)),
        ),
        Expanded(
          child: Slider(
            value: percent / 100,
            min: widget.min,
            max: widget.max,
            divisions: divisions,
            label: '$percent%',
            onChanged: _handleSliderChanged,
          ),
        ),
        SizedBox(
          width: 64,
          child: TextField(
            key: widget.inputKey,
            controller: _controller,
            focusNode: _focusNode,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            style: const TextStyle(fontSize: 12),
            decoration: const InputDecoration(
              isDense: true,
              suffixText: '%',
              contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              border: OutlineInputBorder(),
            ),
            onChanged: _handleInputChanged,
            onSubmitted: (_) {
              _commitInput();
              _focusNode.unfocus();
            },
          ),
        ),
      ],
    );
  }
}
