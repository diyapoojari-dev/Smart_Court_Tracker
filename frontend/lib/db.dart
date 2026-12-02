import 'package:flutter/material.dart';
import 'screens.dart';
import 'api_service.dart';

// ---------- tables ----------

class AppUser {
  final String email, password, name, role, phone; // role: 'user' or 'lawyer'
  final int? id;
  const AppUser(this.email, this.password, this.name, this.role, this.phone, {this.id});
}

class CaseRecord {
  final String no, title, type, court, judge, filedOn, clientEmail, lawyerEmail;
  String status, nextHearing;
  final int? id, clientId, courtId;
  CaseRecord({
    required this.no,
    required this.title,
    required this.type,
    required this.court,
    required this.judge,
    required this.filedOn,
    required this.clientEmail,
    required this.lawyerEmail,
    required this.status,
    required this.nextHearing,
    this.id, this.clientId, this.courtId,
  });
}

class Hearing {
  final String caseNo, time, hall, purpose;
  String date;
  final int? id, caseId;
  String status;
  Hearing(this.caseNo, this.date, this.time, this.hall, this.purpose,
      {this.id, this.caseId, this.status = 'scheduled'});
}

class TimelineEvent {
  final String caseNo, date, title, note;
  const TimelineEvent(this.caseNo, this.date, this.title, this.note);
}

class UpdateNote {
  final String caseNo, message, time;
  final int? id;
  final bool isRead;
  const UpdateNote(this.caseNo, this.message, this.time, {this.id, this.isRead = false});
}

// ---------- dummy data ----------

final appUsers = <AppUser>[
  AppUser('user@demo.com', 'user123', 'Ravi Kumar', 'user', '98450 00001'),
  AppUser('priya@demo.com', 'priya123', 'Priya Shah', 'user', '98450 00002'),
  AppUser('lawyer@demo.com', 'lawyer123', 'Adv. Meera Nair', 'lawyer', '98450 00003'),
  AppUser('advocate@demo.com', 'advocate123', 'Adv. Arjun Rao', 'lawyer', '98450 00004'),
];

final caseRecords = <CaseRecord>[
  CaseRecord(
      no: 'Case 142/2026',
      title: 'Sharma v. State',
      type: 'Criminal',
      court: 'District Court',
      judge: 'Hon. Judge A. Rao',
      filedOn: '14 Jul 2026',
      clientEmail: 'user@demo.com',
      lawyerEmail: 'lawyer@demo.com',
      status: 'Hearing soon',
      nextHearing: '29 Oct 2026'),
  CaseRecord(
      no: 'Case 88/2025',
      title: 'Rao v. Rao',
      type: 'Civil',
      court: 'Family Court',
      judge: 'Hon. Judge S. Iyer',
      filedOn: '12 Mar 2025',
      clientEmail: 'user@demo.com',
      lawyerEmail: 'lawyer@demo.com',
      status: 'Pending',
      nextHearing: '05 Nov 2026'),
  CaseRecord(
      no: 'Case 31/2024',
      title: 'Mehta v. Bank',
      type: 'Civil',
      court: 'Civil Court',
      judge: 'Hon. Judge K. Menon',
      filedOn: '02 Feb 2024',
      clientEmail: 'priya@demo.com',
      lawyerEmail: 'lawyer@demo.com',
      status: 'Disposed',
      nextHearing: '-'),
  CaseRecord(
      no: 'Case 57/2026',
      title: 'Nair v. Builder',
      type: 'Civil',
      court: 'Consumer Court',
      judge: 'Hon. Judge P. Das',
      filedOn: '09 Aug 2026',
      clientEmail: 'priya@demo.com',
      lawyerEmail: 'lawyer@demo.com',
      status: 'Pending',
      nextHearing: '19 Nov 2026'),
  CaseRecord(
      no: 'Case 64/2026',
      title: 'Kumar v. Metro Services',
      type: 'Consumer',
      court: 'District Consumer Commission',
      judge: 'Not assigned',
      filedOn: '18 Sep 2026',
      clientEmail: 'user@demo.com',
      lawyerEmail: 'advocate@demo.com',
      status: 'Pending',
      nextHearing: '03 Dec 2026'),
  CaseRecord(
      no: 'Case 77/2025',
      title: 'Shah v. Green Homes',
      type: 'Civil',
      court: 'Civil Court',
      judge: 'Hon. Judge M. Kulkarni',
      filedOn: '11 Dec 2025',
      clientEmail: 'priya@demo.com',
      lawyerEmail: 'advocate@demo.com',
      status: 'Hearing soon',
      nextHearing: '12 Nov 2026'),
  CaseRecord(
      no: 'Case 19/2026',
      title: 'Kumar v. City Services',
      type: 'Civil',
      court: 'Small Causes Court',
      judge: 'Hon. Judge R. Bhat',
      filedOn: '06 May 2026',
      clientEmail: 'user@demo.com',
      lawyerEmail: 'lawyer@demo.com',
      status: 'Pending',
      nextHearing: '10 Dec 2026'),
  CaseRecord(
      no: 'Case 102/2026',
      title: 'Shah v. Retail Hub',
      type: 'Consumer',
      court: 'Consumer Court',
      judge: 'Not assigned',
      filedOn: '01 Oct 2026',
      clientEmail: 'priya@demo.com',
      lawyerEmail: 'lawyer@demo.com',
      status: 'Pending',
      nextHearing: '26 Nov 2026'),
];

final hearings = <Hearing>[
  Hearing('Case 142/2026', '29 Oct 2026', '10:30 AM', 'Hall 4', 'Arguments'),
  Hearing('Case 88/2025', '05 Nov 2026', '11:15 AM', 'Hall 2', 'Evidence'),
  Hearing('Case 57/2026', '19 Nov 2026', '02:00 PM', 'Hall 1', 'First hearing'),
  Hearing('Case 64/2026', '03 Dec 2026', '11:30 AM', 'Hall 3', 'Case management'),
  Hearing('Case 77/2025', '12 Nov 2026', '12:15 PM', 'Hall 2', 'Arguments'),
  Hearing('Case 19/2026', '10 Dec 2026', '10:00 AM', 'Hall 5', 'Evidence'),
  Hearing('Case 102/2026', '26 Nov 2026', '03:00 PM', 'Hall 1', 'Notice'),
];

const timelineEvents = [
  TimelineEvent('Case 142/2026', '14 Jul 2026', 'Case filed', 'Registered at District Court'),
  TimelineEvent('Case 142/2026', '02 Sep 2026', 'Arguments heard', 'Adjourned'),
  TimelineEvent('Case 142/2026', '29 Oct 2026', 'Next hearing', 'Upcoming'),
  TimelineEvent('Case 88/2025', '12 Mar 2025', 'Case filed', 'Registered at Family Court'),
  TimelineEvent('Case 88/2025', '20 Jun 2025', 'First hearing', 'Notice issued'),
  TimelineEvent('Case 88/2025', '05 Nov 2026', 'Next hearing', 'Upcoming'),
  TimelineEvent('Case 31/2024', '02 Feb 2024', 'Case filed', 'Registered at Civil Court'),
  TimelineEvent('Case 31/2024', '18 Aug 2026', 'Judgment delivered', 'Case disposed'),
  TimelineEvent('Case 57/2026', '09 Aug 2026', 'Case filed', 'Registered at Consumer Court'),
  TimelineEvent('Case 57/2026', '19 Nov 2026', 'First hearing', 'Upcoming'),
];

final notifications = ValueNotifier<List<UpdateNote>>([
  const UpdateNote('Case 142/2026', 'Reminder: hearing scheduled for 29 Oct 2026 at 10:30 AM', 'Today'),
  const UpdateNote('Case 88/2025', 'Reminder scheduled for the next hearing on 05 Nov 2026', 'Today'),
  const UpdateNote('Case 57/2026', 'Upcoming hearing: 19 Nov 2026 at 02:00 PM', 'Today'),
]);

DateTime? parseCourtDate(String value) {
  final parts = value.trim().split(RegExp(r'\s+'));
  if (parts.length != 3) return null;
  const months = {'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4, 'May': 5, 'Jun': 6,
    'Jul': 7, 'Aug': 8, 'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12};
  final month = months[parts[1]];
  final day = int.tryParse(parts[0]);
  final year = int.tryParse(parts[2]);
  if (month == null || day == null || year == null) return null;
  return DateTime(year, month, day);
}

/// Generates demo reminders from the current case/hearing records.
/// A production app should schedule OS notifications and sync with an official court data source.
void refreshHearingReminders() {
  final now = DateTime.now();
  for (final hearing in hearings) {
    final date = parseCourtDate(hearing.date);
    if (date == null) continue;
    final days = date.difference(DateTime(now.year, now.month, now.day)).inDays;
    if (days >= 0 && days <= 1) {
      final message = days == 0
          ? 'Hearing reminder: ${hearing.caseNo} is scheduled for today at ${hearing.time}.'
          : 'Hearing reminder: ${hearing.caseNo} is scheduled for tomorrow at ${hearing.time}.';
      final exists = notifications.value.any((n) => n.caseNo == hearing.caseNo && n.message == message);
      if (!exists) {
        notifications.value = [UpdateNote(hearing.caseNo, message, 'Just now'), ...notifications.value];
      }
    }
  }
}

/// Demo action to show the workflow when a court postpones a hearing.
/// This does not claim to contact or read a real court system.
void simulateCourtPostponement(String caseNo) {
  Hearing? hearing;
  for (final item in hearings) {
    if (item.caseNo == caseNo) {
      hearing = item;
      break;
    }
  }
  if (hearing == null) return;
  final oldDate = hearing.date;
  final parsed = parseCourtDate(oldDate);
  final nextDate = (parsed ?? DateTime.now()).add(const Duration(days: 7));
  final updated = fmtCourtDate(nextDate);
  hearing.date = updated;
  final record = findCase(caseNo);
  if (record != null) {
    record.nextHearing = updated;
    record.status = 'Hearing soon';
  }
  notifications.value = [
    UpdateNote(caseNo, 'Court update (demo): hearing moved from $oldDate to $updated. Reminder refreshed for client and lawyer.', 'Just now'),
    ...notifications.value,
  ];
  if (currentUser != null) loadCasesFor(currentUser!);
}

String fmtCourtDate(DateTime d) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]} ${d.year}';
}

// ---------- session ----------

AppUser? currentUser;

Future<AppUser> authenticateWithApi({
  required String email,
  required String password,
  required String role,
  required bool signUp,
  String name = '',
  String invitationCode = '',
}) async {
  final profile = signUp
      ? await ApiService.instance.register(name: name, email: email, password: password, role: role, invitationCode: invitationCode)
      : await ApiService.instance.login(email: email, password: password, role: role);
  return AppUser(
    profile['email'] as String,
    '',
    profile['name'] as String,
    profile['role'] == 'client' ? 'user' : profile['role'] as String,
    (profile['phone'] as String?) ?? '',
    id: profile['id'] as int?,
  );
}

// ---------- queries ----------

List<CaseRecord> casesFor(AppUser u) => caseRecords
    .where((c) => u.role == 'lawyer' ? c.lawyerEmail == u.email : c.clientEmail == u.email)
    .toList();

CaseRecord? findCase(String no) {
  for (final c in caseRecords) {
    if (c.no == no) return c;
  }
  return null;
}

List<Hearing> hearingsFor(AppUser u) {
  final mine = casesFor(u).map((c) => c.no).toSet();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return hearings.where((h) {
    final record = findCase(h.caseNo);
    final date = parseCourtDate(h.date);
    return mine.contains(h.caseNo) &&
        h.status == 'scheduled' &&
        record?.status != 'Disposed' &&
        date != null && !date.isBefore(today);
  }).toList();
}

List<TimelineEvent> timelineFor(String caseNo) =>
    timelineEvents.where((e) => e.caseNo == caseNo).toList();

Future<void> loadCasesFor(AppUser u) async {
  final remoteCases = await ApiService.instance.getCases();
  final mappedCases = <CaseRecord>[];
  for (final item in remoteCases) {
    final number = item['case_number']?.toString() ?? 'Case ${item['id']}';
    final statusValue = item['status']?.toString() ?? 'pending';
    final displayStatus = statusValue == 'active' ? 'Hearing soon' :
        statusValue == 'disposed' || statusValue == 'closed' ? 'Disposed' : 'Pending';
    mappedCases.add(CaseRecord(
      no: number,
      title: item['title']?.toString() ?? 'Case',
      type: item['category']?.toString() ?? 'General',
      court: 'Court #${item['court_id']}',
      judge: 'Not available from API yet',
      filedOn: item['filing_date']?.toString() ?? '',
      clientEmail: u.role == 'user' ? u.email : '',
      lawyerEmail: u.role == 'lawyer' ? u.email : '',
      status: displayStatus,
      nextHearing: '-',
      id: item['id'] as int?, clientId: item['client_id'] as int?, courtId: item['court_id'] as int?,
    ));
  }
  caseRecords
    ..clear()
    ..addAll(mappedCases);

  final remoteHearings = await ApiService.instance.getHearings();
  final caseById = {for (final item in remoteCases) item['id']: item['case_number']?.toString()};
  hearings
    ..clear()
    ..addAll(remoteHearings.map((item) {
      final caseNo = caseById[item['case_id']] ?? 'Case ${item['case_id']}';
      final rawDate = item['hearing_date']?.toString() ?? '';
      final date = DateTime.tryParse(rawDate);
      final displayDate = date == null ? rawDate : fmtCourtDate(date);
      final rawTime = item['hearing_time']?.toString() ?? '';
      return Hearing(caseNo, displayDate, rawTime, item['courtroom']?.toString() ?? '', item['purpose']?.toString() ?? 'Hearing', id: item['id'] as int?, caseId: item['case_id'] as int?,
          status: item['status']?.toString() ?? 'scheduled');
    }));
  for (final hearing in hearings) {
    final record = findCase(hearing.caseNo);
    if (record != null && record.status != 'Disposed' && hearing.status == 'scheduled' && (record.nextHearing == '-' || (parseCourtDate(hearing.date)?.isBefore(parseCourtDate(record.nextHearing) ?? DateTime(2100)) ?? false))) {
      record.nextHearing = hearing.date;
    }
  }
  casesNotifier.value = mappedCases.map((c) => CaseInfo(c.no, c.title, c.status)).toList();
}

// ---------- changes (used by the automatic updates stage) ----------

void updateHearingDate(String caseNo, String newDate) {
  for (final c in caseRecords) {
    if (c.no == caseNo) c.nextHearing = newDate;
  }
  for (final h in hearings) {
    if (h.caseNo == caseNo) h.date = newDate;
  }
  notifications.value = [
    UpdateNote(caseNo, 'Next hearing date changed to $newDate', 'just now'),
    ...notifications.value,
  ];
}