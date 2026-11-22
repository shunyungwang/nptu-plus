/// RWD JSON 欄位共用解析工具。
library;

/// 將任意 JSON 值轉為去除空白的字串；null 與字面 "null" 皆視為空字串。
String jsonText(dynamic value) {
  if (value == null) return '';
  final text = value.toString().trim();
  return text == 'null' ? '' : text;
}
