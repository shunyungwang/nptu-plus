/// 測試模式的獎懲／預警資料。
library;

import '../../domain/entities/student_record.dart';
import '../contracts/record_api.dart';
import 'demo_fixtures.dart';

class DemoRecordApi implements RecordApi {
  @override
  Future<StudentRecordData> rewardPunish({String? semester}) async =>
      StudentRecordData(
        semesters: kDemoSemesters,
        selected: semester ?? kDemoSemesters.first.value,
        entries: const [
          StudentRecordEntry(
            time: '115-09-15',
            content: '記小功一次：擔任班級幹部認真負責（測試資料）。',
          ),
          StudentRecordEntry(time: '115-10-02', content: '記嘉獎二次：協助系上活動（測試資料）。'),
        ],
      );

  @override
  Future<StudentRecordData> learningAlert({String? semester}) async =>
      StudentRecordData(
        semesters: kDemoSemesters,
        selected: semester ?? kDemoSemesters.first.value,
        entries: const [
          StudentRecordEntry(
            time: '115-10-20',
            content: '微積分（一）第一次期中考成績未達預警標準（測試資料）。',
          ),
          StudentRecordEntry(
            time: '115-11-05',
            content: '程式設計缺席時數偏高，建議與授課教師聯繫（測試資料）。',
          ),
        ],
      );
}
