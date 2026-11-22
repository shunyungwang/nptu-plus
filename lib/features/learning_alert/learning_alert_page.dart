/// 學習預警（`/stu/learn-alert`）。
library;

import 'package:flutter/material.dart';

import '../records/record_list_page.dart';
import '../student_data_providers.dart';

class LearningAlertPage extends StatelessWidget {
  const LearningAlertPage({super.key});

  @override
  Widget build(BuildContext context) {
    return RecordListPage(
      title: '學習預警',
      emptyTitle: '此學期沒有學習預警紀錄',
      provider: (semester) => learningAlertProvider(semester),
    );
  }
}
