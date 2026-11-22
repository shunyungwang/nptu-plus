/// 校務系統欄位的繁體中文名稱。
///
/// 校方頁面只有部分欄位附有中文標籤，其餘只剩程式變數名（例如 `ddlSYSE`、
/// `txtBEGIN_DT`）。名稱依序取自：
/// 1. 本表強制指定（頁面標籤有誤或同名欄位需要區分時）
/// 2. 頁面上的中文標籤
/// 3. 本表一般對照
/// 4. 把變數名拆成英文單字後逐字翻成中文
library;

import '../../core/utils/period_format.dart';

/// 一律以本表為準的欄位（頁面上抓到的標籤不可靠或會重複）。
const Map<String, String> kForcedFieldLabels = {
  'cname': '學號姓名',
  'spouse_cname': '配偶姓名',
  'student_id': '學號',
  'std_cname': '姓名',
  'std_ename': '英文姓名',
  'std_ent_syear': '入學學年與學程',
  'live_addr1': '住宿第一年地址',
  'live_addr2': '住宿第二年地址',
  'live_addr3': '住宿第三年地址',
  'live_addr4': '住宿第四年地址',
  'interest1_o': '休閒興趣1（其他）',
  'interest2_o': '休閒興趣2（其他）',
  'interest3_o': '休閒興趣3（其他）',
  'skill1_o': '特殊專長1（其他）',
  'skill2_o': '特殊專長2（其他）',
  'skill3_o': '特殊專長3（其他）',
  'live_cost_o': '主要生活費用來源（其他）',
  'religion_o': '宗教（其他）',
  'graplantxt': '畢業後計劃（說明）',
  'relation_id1': '學生關係人1 姓名',
  'relation_id2': '學生關係人2 姓名',
  'accountid': '入款帳戶（銀行代碼）',
  'accountno': '入款帳戶（帳號）',
  'now_zip': '通訊地址 郵遞區號',
  'now_addr': '通訊地址',
  'reg_zip': '戶籍地址 郵遞區號',
  'reg_addr': '戶籍地址',
  'urgent_zip': '緊急聯絡地址 郵遞區號',
  'urgent_addr': '緊急聯絡地址',
  'now_tel': '通訊電話',
  'reg_tel': '戶籍電話',
  'urgent_tel': '緊急聯絡人電話',
  'urgent_man': '緊急聯絡人',
  'mobile_tel': '行動電話',
  'birth_dt': '出生日期',
  'idno': '身分證字號',
  'passport_no': '護照號碼',
  'residence_no': '居留證號碼',
  'unify_no': '統一證號',
  'vrf_dt': '入學日期',
  'vrf_no': '入學編號',
  'lifeexp12': '生活經驗（一、二年級）',
  'lifeexp34': '生活經驗（三、四年級）',
  'supply': '提供單位',
};

/// 一般對照（全部小寫，不含 `模組代碼:` 與 `ddl/txt` 前綴）。
const Map<String, String> kFieldLabels = {
  // 學年期與班級
  'syse': '學年期',
  'syear': '學年',
  'seme': '學期',
  'sch_sys_m': '學制',
  'depart_m': '部別',
  'dept': '系所',
  'dept_id': '系所',
  'cls_id': '班級',
  'cls_id1': '班級（起）',
  'cls_id2': '班級（迄）',
  'divs_id': '學程',
  'grade': '年級',
  'std': '學生',
  'std_id': '學生',
  'emp_id': '任課教師',
  'emp_cname': '任課教師',
  'ss_emp_cname': '任課教師',
  'subj_cname': '科目名稱',
  'common_id': '通識／共同選修課程',
  'week_id': '星期',
  'room_id': '教室',
  'type_id': '教室類別',
  'place_id': '場地',
  'category_id': '場地類別',
  'os_id': '作業系統',
  'os_cname': '作業系統',
  'soft_id': '軟體',
  'soft_cname': '軟體',
  'phase_m': '選課階段',
  'study_m': '修讀類別',
  'yn': '初審',
  'review_yn': '複審',
  'check_yn': '審核完成',
  'thesis_m': '論文公開方式',
  'condition': '查詢條件',
  'eng_taught_yn': '全英語授課',
  'function_type': '查詢方式',
  'time_period': '時段',
  'map_type': '核心能力類別',
  'qgp_id': '社團',
  'item_id': '項目名稱',
  'exp': '申請經歷',
  'qualification': '申請資格',
  'rdutp_id': '申請減免種類',
  'fee_now_m': '費用類別',
  'approved_status1': '審查狀態',
  'status_m': '處理狀態',
  'contract_std': '實習契約學生',
  'intern_syear': '開始實習學年',
  'intern_seme': '開始實習學期',
  // 請假與日期
  'absence': '假別',
  'excese_dt': '請假日期',
  'reason': '請假原因',
  'begin_dt': '開始日期',
  'end_dt': '結束日期',
  'sel_dt': '日期',
  'apply_dt': '申請日期',
  'insert_dt': '初填日期',
  'update_dt': '最後修改日期',
  'meeting_dt': '開會日期',
  'user_cname': '最後修改人員',
  'break_stm': '休息開始時間',
  'break_etm': '休息結束時間',
  'job_notes': '工作內容',
  'explain_notes': '說明',
  // 個人基本資料
  'email': '電子郵件',
  'mobile': '手機',
  'sex_m': '性別',
  'nationality_m': '國籍',
  'stdtp_m': '學生身分',
  'now_m': '目前學籍狀態',
  'aborigine_m': '原住民族別',
  'clan_m': '族別',
  'marry_m': '婚姻狀況',
  'religion_m': '宗教',
  'economy_m': '經濟狀況',
  'live_cost_m': '主要生活費用來源',
  'live_m1': '住宿第一年',
  'live_m2': '住宿第二年',
  'live_m3': '住宿第三年',
  'live_m4': '住宿第四年',
  'graplan_m': '畢業後計劃',
  'interest1_m': '休閒興趣1',
  'interest2_m': '休閒興趣2',
  'interest3_m': '休閒興趣3',
  'skill1_m': '特殊專長1',
  'skill2_m': '特殊專長2',
  'skill3_m': '特殊專長3',
  'hard_subj1': '一年級最感困難學科',
  'hard_subj2': '二年級最感困難學科',
  'hard_subj3': '三年級最感困難學科',
  'hard_subj4': '四年級最感困難學科',
  'like_subj1': '一年級最喜歡學科',
  'like_subj2': '二年級最喜歡學科',
  'like_subj3': '三年級最喜歡學科',
  'like_subj4': '四年級最喜歡學科',
  'autobiography': '自傳',
  'lifeplan': '生涯規劃',
  'studyplan': '讀書計畫',
  // 家庭
  'father': '父親姓名',
  'mother': '母親姓名',
  'fatherbirth': '父親出生年',
  'motherbirth': '母親出生年',
  'fatheralive': '父親存歿',
  'motheralive': '母親存歿',
  'fathercode': '父親稱謂',
  'mothercode': '母親稱謂',
  'fathernationality': '父親國籍',
  'mothernationality': '母親國籍',
  'fatherworking': '父親服務機關',
  'motherworking': '母親服務機關',
  'fatherworktel': '父親公司電話',
  'motherworktel': '母親公司電話',
  'job_type_f': '父親職業類別',
  'job_type_m': '母親職業類別',
  'kin_cname_f': '父親稱謂',
  'kin_cname_m': '母親稱謂',
  'maincarepeople': '主要照顧者',
  'sibling': '手足人數',
  'total_income': '家庭年收入（萬）',
  'edu_wish': '期望最高學歷',
  'relation_type1': '學生關係人1 關係',
  'relation_type2': '學生關係人2 關係',
  'relationship': '關係',
  'spouse_cname1': '配偶姓名',
  'guardname': '監護人姓名',
  'guardrel': '監護人關係',
  'guardtel': '監護人電話',
  'guardmobile': '監護人手機',
  'guardaddess': '監護人地址',
  'guardoccupation': '監護人職業',
  // 住宿與租賃
  'live_type': '居住類型',
  'move_yn': '是否搬離',
  'city': '縣市',
  'town': '鄉鎮市區',
  'lessor': '出租人姓名或公司全稱',
  'lessorid': '出租人身分證號或統一編號',
  'lessoradd': '租賃地址',
  'lessor_yn': '出租人是否為房屋所有權人',
  'host_owner_yn': '房東是否為建築物所有人',
  'host_tel': '房東電話',
  'money': '每月租金',
  'plain': '租賃坪數',
  'room': '宿舍房號',
  'notes_ml': '備註',
  'notice_ml': '說明事項',
  // 車輛
  'vehicle_type': '車種',
  'vehicle_no': '車牌號碼',
  'pass_no': '通行證號碼',
  'lock_no': '車鎖號碼',
  'vl_campus': '違規校區',
  'vl_cause': '違規事由',
  'vl_location': '違規地點',
  // 其他
  'scholarship_name': '獎學金名稱',
  'scholarship_notice': '獎學金說明',
  'apply_note': '申請說明',
  'apply_dt1': '申請日期',
  'fix_no': '案件單號',
  'temperature': '體溫',
  'treatment': '就醫說明',
  'other_desc': '其他說明',
  'vote': '投票選項',
  'pagesize': '每頁筆數',
  'paging': '分頁',
  'panelsize': '面板大小',
  'nownodata': '目前無資料',
  'del': '刪除',
  // 健康調查勾選
  'fever_yn': '發燒',
  'cough_yn': '咳嗽',
  'dyspnea_yn': '呼吸困難',
  'tachypnea_yn': '呼吸急促',
  'allotriosmai_yn': '嗅覺、味覺異常',
  'headache_yn': '頭痛',
  'muscleache_yn': '肌肉痠痛',
  'diarrhea_yn': '腹瀉',
  'vomit_yn': '嘔吐',
  'stomachache_yn': '腹痛',
  'symptoms_yn': '無症狀',
  'treatment_yn': '有就醫',
  'other_yn': '其他',
};

/// 英文單字 → 中文，用來翻譯沒收錄的變數名。
const Map<String, String> _tokens = {
  'begin': '開始',
  'end': '結束',
  'dt': '日期',
  'date': '日期',
  'tel': '電話',
  'addr': '地址',
  'add': '地址',
  'zip': '郵遞區號',
  'no': '號碼',
  'id': '代碼',
  'cname': '名稱',
  'ename': '英文名稱',
  'name': '名稱',
  'notes': '備註',
  'note': '備註',
  'desc': '說明',
  'yn': '是否',
  'm': '',
  'o': '其他',
  'ml': '內容',
  'syear': '學年',
  'seme': '學期',
  'std': '學生',
  'emp': '教師',
  'dept': '系所',
  'cls': '班級',
  'mobile': '手機',
  'email': '電子郵件',
  'grade': '年級',
  'place': '場地',
  'type': '類型',
  'status': '狀態',
  'cost': '費用',
  'income': '收入',
  'subj': '科目',
  'stm': '開始時間',
  'etm': '結束時間',
  'time': '時間',
  'phone': '電話',
  'job': '工作',
  'live': '住宿',
  'work': '工作',
  'home': '住家',
  'reason': '原因',
  'memo': '備註',
  'remark': '備註',
  'count': '數量',
  'amount': '金額',
  'money': '金額',
  'score': '成績',
  'credit': '學分',
  'room': '房號',
  'sex': '性別',
  'birth': '出生',
  'user': '使用者',
  'apply': '申請',
  'approved': '核准',
  'review': '審核',
  'check': '檢查',
  'other': '其他',
  'main': '主要',
  'contact': '聯絡',
  'urgent': '緊急',
  'now': '目前',
  'reg': '戶籍',
};

final RegExp _cjk = RegExp(r'[\u4e00-\u9fff]');
final RegExp _prefix = RegExp(
  r'^(ddl|txt|chk|cb|rbl|rdo|lbl|ibt|btn|cmd|bt)(?=[A-Za-z_0-9])',
);

/// 取欄位名稱最後一段並去掉前綴，回傳小寫鍵值（`A0809Q:ddlSYSE` → `syse`）。
String fieldKey(String name) {
  final last = name.split(RegExp(r'[:$]')).last;
  return last.replaceFirst(_prefix, '').toLowerCase();
}

/// 清掉頁面標籤中的星號、冒號與多餘空白。
String cleanLabel(String raw) => raw
    .replaceAll(RegExp(r'[\u00a0\s]+'), ' ')
    .replaceAll(RegExp(r'^[*＊\s]+'), '')
    .replaceAll(RegExp(r'[:：*＊\s]+$'), '')
    .trim();

/// 頁面標籤可不可信：必須含中文、不過長，也不是別欄位的殘留文字。
bool isUsableLabel(String label, {bool inGrid = false}) {
  if (label.isEmpty || !_cjk.hasMatch(label)) return false;
  if (label.length > 24) return false;
  if (!inGrid && label.startsWith('選取')) return false;
  return true;
}

/// 沒有字典也沒有頁面標籤時，把 `BEGIN_DT` 這類名稱拆字翻成中文。
String translateTokens(String key) {
  final parts = key
      .split(RegExp(r'[_\s]+'))
      .expand(
        (part) => RegExp(r'[a-z]+|\d+').allMatches(part).map((m) => m[0]!),
      )
      .toList();
  final buffer = StringBuffer();
  for (final part in parts) {
    buffer.write(
      _tokens[part] ?? (RegExp(r'^\d+$').hasMatch(part) ? part : ''),
    );
  }
  final text = buffer.toString();
  return text.isEmpty ? '欄位' : text;
}

/// 最終顯示名稱。[pageLabel] 是從頁面上讀到的標籤（可能為空或為英文）。
String resolveFieldLabel(
  String name,
  String pageLabel, {
  bool inGrid = false,
  bool isChoice = false,
}) {
  final key = fieldKey(name);
  // 勾選框／單選鈕的名稱就是選項文字本身（例如「節次 M」「01.大學博覽會」）。
  if (isChoice) {
    final choice = cleanLabel(pageLabel);
    if (RegExp(r'^([A-Za-z]|\d{1,2})$').hasMatch(choice)) {
      return formatPeriodRange(choice);
    }
    if (choice.isNotEmpty) return choice;
  }
  final forced = kForcedFieldLabels[key];
  if (forced != null && forced.isNotEmpty) return forced;

  final cleaned = cleanLabel(pageLabel);
  if (isUsableLabel(cleaned, inGrid: inGrid)) return cleaned;

  return kFieldLabels[key] ?? translateTokens(key);
}
