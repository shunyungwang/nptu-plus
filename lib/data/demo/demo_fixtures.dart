/// 測試模式共用的固定資料（完全在本機，與校務系統無關）。
library;

import '../../domain/entities/semester_table.dart';

/// 測試模式共用的學期清單。
const List<SemesterOption> kDemoSemesters = [
  SemesterOption('115-1', '115學年第1學期'),
  SemesterOption('114-2', '114學年第2學期'),
  SemesterOption('114-1', '114學年第1學期'),
];

/// 測試模式的公告資料。
const List<Map<String, String>> kDemoAnnouncements = [
  {
    'title': '114 學年度第 1 學期期中考教學意見調查開始填寫',
    'date': '2026/11/02',
    'unit': '教務處課務組',
    'link': '',
  },
  {
    'title': '【測試資料】圖書館期末延長開放時間公告',
    'date': '2026/11/18',
    'unit': '圖書館',
    'link': '',
  },
  {
    'title': '【測試資料】校園網路維護通知（12/06 上午）',
    'date': '2026/11/20',
    'unit': '電子計算機中心',
    'link': '',
  },
];
