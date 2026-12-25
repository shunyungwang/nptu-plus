/// 學生資料來源的共同介面。
///
/// 正式版由 [RwdStudentApi] 實作；測試模式由 DemoStudentApi 實作。
///
/// UI 只依賴這個介面，不直接接觸任何 HTTP 或 HTML。
library;

import '../../domain/entities/attendance_overview.dart';
import '../../domain/entities/course_selection.dart';
import '../../domain/entities/semester_table.dart';
import '../../domain/entities/student_profile.dart';

abstract interface class StudentDataApi {
  Future<List<Map<String, String>>> announcements();

  Future<List<Map<String, String>>> courses();

  /// 選課查詢：依學期與選課階段取得已選課程。
  Future<CourseSelectionData> courseSelection({String? semester, int? phase});

  Future<StudentProfile> profile();

  Future<SemesterTable> grades({String? semester});

  Future<AttendanceOverview> absenceOverview({String? semester});
}
