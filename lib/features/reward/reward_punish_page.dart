/// 個人獎懲（`/stu/reward-punish`）。
library;

import 'package:flutter/material.dart';

import '../../app/student_data_providers.dart';
import '../records/record_list_page.dart';

class RewardPunishPage extends StatelessWidget {
  const RewardPunishPage({super.key});

  @override
  Widget build(BuildContext context) {
    return RecordListPage(
      title: '個人獎懲',
      emptyTitle: '此學期沒有獎懲紀錄',
      provider: (semester) => rewardPunishProvider(semester),
    );
  }
}
