/// 终端输出行的类型与数据结构（终端页与终端视图组件共用）。
enum TermLineType { command, output, error, system }

class TermLine {
  TermLine(this.text, this.type);
  final String text;
  final TermLineType type;
}
