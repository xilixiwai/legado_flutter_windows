import 'package:flutter/material.dart';
import '../theme/moon_theme.dart';
import '../theme/optical_business.dart';
import 'package:flutter/services.dart';

class LogViewerPage extends StatefulWidget {
  const LogViewerPage({super.key});

  @override
  State<LogViewerPage> createState() => _LogViewerPageState();
}

class _LogViewerPageState extends State<LogViewerPage> {
  final List<String> _logs = [];
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadLogs();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _loadLogs() {
    // 从 LogBuffer 获取日志
    setState(() {
      _logs.clear();
      _logs.addAll(LogBuffer.logs);
    });

    // 滚动到底部
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('日志查看'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadLogs,
            tooltip: '刷新',
          ),
          IconButton(
            icon: const Icon(Icons.copy),
            onPressed: _copyLogs,
            tooltip: '复制全部',
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: _clearLogs,
            tooltip: '清空',
          ),
        ],
      ),
      body: _logs.isEmpty
          ? Center(
              child: Text(
                '暂无日志',
                style: TextStyle(
                  color: OpticalBusiness.muted(context, Colors.grey),
                ),
              ),
            )
          : ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(8),
              itemCount: _logs.length,
              itemBuilder: (context, index) {
                return _buildLogItem(_logs[index]);
              },
            ),
    );
  }

  Widget _buildLogItem(String log) {
    Color textColor = MoonThemeTokens.maybeOf(context)?.ink ?? Colors.black87;
    Color bgColor = Colors.transparent;
    if (log.contains('[ERROR]')) {
      textColor = Colors.red;
      bgColor = Colors.red[50]!;
    } else if (log.contains('[WARNING]')) {
      textColor = Colors.orange;
      bgColor = Colors.orange[50]!;
    } else if (log.contains('[INFO]')) {
      textColor = Colors.blue;
    } else if (log.contains('[DEBUG]')) {
      textColor = OpticalBusiness.muted(context, Colors.grey);
    }

    return GestureDetector(
      onLongPress: () => _copySingleLog(log),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        decoration: BoxDecoration(
          color: bgColor,
          border: Border(
            bottom: BorderSide(
              color: OpticalBusiness.edge(context, Colors.grey[200]!),
            ),
          ),
        ),
        child: SelectableText(
          log,
          style: TextStyle(
            fontSize: 11,
            fontFamily: 'monospace',
            color: textColor,
          ),
        ),
      ),
    );
  }

  void _copySingleLog(String log) {
    Clipboard.setData(ClipboardData(text: log));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('已复制单条日志'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _copyLogs() {
    final allLogs = _logs.join('\n');
    Clipboard.setData(ClipboardData(text: allLogs));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('日志已复制到剪贴板')),
    );
  }

  void _clearLogs() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空日志'),
        content: const Text('确定清空所有日志？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              LogBuffer.clear();
              _loadLogs();
            },
            child: const Text('清空'),
          ),
        ],
      ),
    );
  }
}

class LogBuffer {
  static final List<String> _logs = [];
  static const int _maxLogs = 1000;

  static List<String> get logs => List.unmodifiable(_logs);

  static void add(String log) {
    _logs.add(log);
    if (_logs.length > _maxLogs) {
      _logs.removeAt(0);
    }
  }

  static void clear() {
    _logs.clear();
  }
}
