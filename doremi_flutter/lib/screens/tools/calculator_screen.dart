import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_ui.dart';

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  String _expr = '';
  String _result = '0';
  final List<String> _history = [];

  void _onTap(String key) {
    setState(() {
      if (key == 'C') {
        _expr = '';
        _result = '0';
      } else if (key == '⌫') {
        if (_expr.isNotEmpty) {
          _expr = _expr.substring(0, _expr.length - 1);
        }
      } else if (key == '=') {
        _evaluate();
      } else if (key == '√') {
        final v = double.tryParse(_expr.isEmpty ? _result : _expr);
        if (v != null && v >= 0) {
          _result = _fmt(math.sqrt(v));
          _history.insert(0, '√($v) = $_result');
          _expr = _result;
        }
      } else if (key == 'x²') {
        final v = double.tryParse(_expr.isEmpty ? _result : _expr);
        if (v != null) {
          _result = _fmt(v * v);
          _history.insert(0, '($v)² = $_result');
          _expr = _result;
        }
      } else {
        _expr += key;
      }
    });
  }

  void _evaluate() {
    if (_expr.isEmpty) return;
    try {
      final sanitized = _expr.replaceAll('×', '*').replaceAll('÷', '/');
      final val = _evalSimple(sanitized);
      _result = _fmt(val);
      _history.insert(0, '$_expr = $_result');
      if (_history.length > 20) _history.removeLast();
    } catch (_) {
      _result = 'Error';
    }
  }

  String _fmt(double v) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  double _evalSimple(String s) {
    final tokens = <String>[];
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final c = s[i];
      if ('+-*/%'.contains(c) && buf.isNotEmpty) {
        tokens.add(buf.toString());
        buf.clear();
        tokens.add(c);
      } else {
        buf.write(c);
      }
    }
    if (buf.isNotEmpty) tokens.add(buf.toString());
    if (tokens.isEmpty) return 0;

    // Pass 1: *, /, %
    final pass1 = <String>[tokens[0]];
    for (int i = 1; i + 1 < tokens.length; i += 2) {
      final op = tokens[i];
      final rhs = double.parse(tokens[i + 1]);
      if (op == '*' || op == '/' || op == '%') {
        final lhs = double.parse(pass1.removeLast());
        final res = op == '*'
            ? lhs * rhs
            : op == '/'
                ? lhs / rhs
                : lhs % rhs;
        pass1.add(res.toString());
      } else {
        pass1.add(op);
        pass1.add(tokens[i + 1]);
      }
    }

    // Pass 2: +, -
    double acc = double.parse(pass1[0]);
    for (int i = 1; i + 1 < pass1.length; i += 2) {
      final op = pass1[i];
      final rhs = double.parse(pass1[i + 1]);
      if (op == '+') acc += rhs;
      if (op == '-') acc -= rhs;
    }
    return acc;
  }

  @override
  Widget build(BuildContext context) {
    const keys = [
      ['C', '⌫', '%', '÷'],
      ['7', '8', '9', '×'],
      ['4', '5', '6', '-'],
      ['1', '2', '3', '+'],
      ['√', '0', '.', '='],
      ['x²', '00', '(', ')'],
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Calculator Master'),
        actions: [
          IconButton(
            tooltip: 'Copy Result',
            icon: const Icon(Icons.copy, size: 20),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _result));
              AppUi.showSnack(context, 'Copied $_result');
            },
          ),
          if (_history.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.history),
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  backgroundColor: AppColors.surface,
                  builder: (ctx) => Column(
                    children: [
                      ListTile(
                        title: const Text('History',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        trailing: TextButton(
                          onPressed: () {
                            setState(() => _history.clear());
                            Navigator.pop(ctx);
                          },
                          child: const Text('Clear'),
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          children: _history
                              .map((h) => ListTile(
                                    title: Text(h),
                                    onTap: () {
                                      final eq = h.split('=').last.trim();
                                      setState(() => _expr = eq);
                                      Navigator.pop(ctx);
                                    },
                                  ))
                              .toList(),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 2,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              alignment: Alignment.bottomRight,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _expr.isEmpty ? '0' : _expr,
                    style: const TextStyle(fontSize: 24, color: Colors.white70),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _result,
                    style: const TextStyle(
                      fontSize: 44,
                      fontWeight: FontWeight.bold,
                      color: AppColors.gwenCyan,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: keys.take(5).map((row) {
                  return Expanded(
                    child: Row(
                      children: row.map((k) {
                        final isOp = '÷×-+=%C⌫√'.contains(k);
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(5),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: k == '='
                                    ? AppColors.gwenPink
                                    : isOp
                                        ? AppColors.surface
                                        : const Color(0xFF1F2235),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                minimumSize: const Size.fromHeight(56),
                              ),
                              onPressed: () => _onTap(k),
                              child: Text(
                                k,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

