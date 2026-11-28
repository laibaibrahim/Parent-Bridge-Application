import 'package:flutter/foundation.dart';

import '../models/announcement.dart';
import '../models/attendance_record.dart';
import '../models/chat_message.dart';
import '../models/conversation_thread.dart';
import '../models/performance_warning.dart';
import '../models/student.dart';
import '../models/subject_result.dart';
import '../models/user_profile.dart';
import '../models/user_role.dart';

class MockDataService {
  MockDataService._();

  static UserProfile parent = const UserProfile(
    id: 'parent-sarah-ahmed',
    name: 'Sarah Ahmed',
    email: 'sarah.ahmed@parentbridge.edu',
    role: UserRole.parent,
    title: 'Parent',
    phone: '+92 300 1234567',
    studentId: 'BSE-001',
    classId: '8-A',
  );

  static Student student = const Student(
    id: 'BSE-001',
    name: 'Ahmed Ali',
    grade: 8,
    section: 'A',
    rollNumber: '08',
    parentId: 'parent-sarah-ahmed',
    attendancePercentage: 92,
    averageScore: 85,
    gradeLabel: 'A',
  );

  static UserProfile teacher = const UserProfile(
    id: 'faculty-008',
    name: 'Mr. Ahmed Khan',
    email: 'ahmed.khan@parentbridge.edu',
    role: UserRole.teacher,
    title: 'Senior Teacher · Grade 8-A',
    phone: '+92 300 7654321',
    classId: '8-A',
    approvalStatus: 'approved',
  );

  static const teacherStudentCount = 30;

  static final List<UserProfile> userProfiles = [
    parent,
    teacher,
    const UserProfile(
      id: 'faculty-science-014',
      name: 'Ms. Sana Raza',
      email: 'sana.raza@parentbridge.edu',
      role: UserRole.teacher,
      title: 'Science Teacher · Grade 8-A',
      classId: '8-A',
      approvalStatus: 'approved',
    ),
    const UserProfile(
      id: 'parent-002',
      name: 'Aisha Khan',
      email: 'aisha.khan@parentbridge.edu',
      role: UserRole.parent,
      title: 'Parent',
      studentId: 'BSE-002',
      classId: '8-A',
    ),
  ];

  static const _studentNames = [
    'Aisha Khan',
    'Bilal Ahmed',
    'Fatima Noor',
    'Hassan Raza',
    'Zara Malik',
    'Hamza Ali',
    'Mariam Shah',
    'Usman Tariq',
    'Noor Hassan',
    'Ibrahim Qureshi',
    'Sana Iqbal',
    'Daniyal Saeed',
    'Hira Javed',
    'Omar Farooq',
    'Maha Aslam',
    'Saad Hussain',
    'Eman Khalid',
    'Zain Abbas',
    'Laiba Yousaf',
    'Taha Siddiqui',
    'Areeba Sheikh',
    'Rayan Bashir',
    'Alina Mahmood',
    'Kashif Nawaz',
    'Amina Rehman',
    'Fahad Zubair',
    'Maryam Akhtar',
    'Ali Hamid',
    'Sara Imran',
  ];

  static final List<Student> students = [
    student,
    ...List.generate(_studentNames.length, (index) {
      final number = index + 2;
      final attendance = switch (number) {
        3 => 68.0,
        7 => 72.0,
        _ => 88.0 + (number % 10),
      };
      final average = number == 9 ? 62.0 : 78.0 + (number % 17);
      return Student(
        id: 'BSE-${number.toString().padLeft(3, '0')}',
        name: _studentNames[index],
        grade: 8,
        section: 'A',
        rollNumber: number.toString().padLeft(2, '0'),
        parentId: 'parent-${number.toString().padLeft(3, '0')}',
        attendancePercentage: attendance,
        averageScore: average,
        gradeLabel: gradeForScore(average),
      );
    }),
  ];

  static final List<AttendanceRecord> attendanceRecords = [
    AttendanceRecord(
      studentId: student.id,
      date: DateTime(2026, 11, 23),
      isPresent: true,
    ),
    AttendanceRecord(
      studentId: student.id,
      date: DateTime(2026, 11, 22),
      isPresent: true,
    ),
    AttendanceRecord(
      studentId: student.id,
      date: DateTime(2026, 11, 21),
      isPresent: false,
      note: 'Reported sick',
    ),
    ..._buildTodayAttendance(),
  ];

  static List<AttendanceRecord> _buildTodayAttendance() {
    final today = DateTime.now();
    return List.generate(students.length, (index) {
      final isPresent = index > 0 && index < 25;
      final isAbsent = index == 0 || (index >= 25 && index < 29);
      if (!isPresent && !isAbsent) return null;
      return AttendanceRecord(
        studentId: students[index].id,
        date: DateTime(today.year, today.month, today.day),
        isPresent: isPresent,
        note: isPresent ? null : 'Not present at morning roll call',
      );
    }).whereType<AttendanceRecord>().toList();
  }

  static List<SubjectResult> subjectResults = [
    SubjectResult(
      studentId: 'BSE-001',
      subject: 'Mathematics',
      score: 94,
      maxScore: 100,
      grade: 'A',
      term: 'Term 1',
    ),
    SubjectResult(
      studentId: 'BSE-001',
      subject: 'Science',
      score: 92,
      maxScore: 100,
      grade: 'A',
      term: 'Term 1',
    ),
    SubjectResult(
      studentId: 'BSE-001',
      subject: 'English',
      score: 90,
      maxScore: 100,
      grade: 'A',
      term: 'Term 1',
    ),
    SubjectResult(
      studentId: 'BSE-001',
      subject: 'Urdu',
      score: 88,
      maxScore: 100,
      grade: 'A',
      term: 'Term 1',
    ),
    SubjectResult(
      studentId: 'BSE-001',
      subject: 'Islamiyat',
      score: 86,
      maxScore: 100,
      grade: 'A',
      term: 'Term 1',
    ),
    SubjectResult(
      studentId: 'BSE-001',
      subject: 'Social Studies',
      score: 60,
      maxScore: 100,
      grade: 'D',
      term: 'Term 1',
    ),
    SubjectResult(
      studentId: 'BSE-001',
      subject: 'Mathematics',
      score: 96,
      maxScore: 100,
      grade: 'A+',
      term: 'Term 2',
    ),
    SubjectResult(
      studentId: 'BSE-001',
      subject: 'Science',
      score: 94,
      maxScore: 100,
      grade: 'A',
      term: 'Term 2',
    ),
    SubjectResult(
      studentId: 'BSE-001',
      subject: 'English',
      score: 92,
      maxScore: 100,
      grade: 'A',
      term: 'Term 2',
    ),
    SubjectResult(
      studentId: 'BSE-001',
      subject: 'Urdu',
      score: 90,
      maxScore: 100,
      grade: 'A',
      term: 'Term 2',
    ),
    SubjectResult(
      studentId: 'BSE-001',
      subject: 'Islamiyat',
      score: 89,
      maxScore: 100,
      grade: 'A',
      term: 'Term 2',
    ),
    SubjectResult(
      studentId: 'BSE-001',
      subject: 'Social Studies',
      score: 85,
      maxScore: 100,
      grade: 'A',
      term: 'Term 2',
    ),
  ];

  static final List<Announcement> announcements = [
    Announcement(
      id: 'announcement-001',
      title: 'Parent-teacher meeting',
      body: 'Meet the Grade 8 teaching team this Friday at 10:00 AM.',
      publishedAt: DateTime(2026, 11, 24),
      audience: 'Grade 8 families',
      category: 'Events',
      author: 'School Office',
      classId: '8-A',
    ),
    Announcement(
      id: 'announcement-002',
      title: 'Science fair registration',
      body: 'Student project registrations close on November 30.',
      publishedAt: DateTime(2026, 11, 21),
      audience: 'All students',
      category: 'Events',
      author: 'Science Department',
    ),
    Announcement(
      id: 'announcement-003',
      title: 'Term 2 examinations',
      body: 'The Term 2 examination timetable is now available.',
      publishedAt: DateTime(2026, 11, 20),
      audience: 'Grade 8 families',
      category: 'Exams',
      author: 'Academic Office',
      classId: '8-A',
    ),
    Announcement(
      id: 'announcement-004',
      title: 'Winter break',
      body: 'The school will be closed for winter break from December 20.',
      publishedAt: DateTime(2026, 11, 18),
      audience: 'All families',
      category: 'Holidays',
      author: 'School Office',
    ),
  ];

  static final List<PerformanceWarning> performanceWarnings = [
    PerformanceWarning(
      id: 'warning-001',
      studentId: 'BSE-001',
      subject: 'Social Studies',
      message:
          'The latest score is below the 70% academic follow-up threshold.',
      createdAt: DateTime(2026, 11, 20),
      severity: 'low',
    ),
  ];

  static final List<ChatMessage> chatMessages = [
    ChatMessage(
      id: 'message-001',
      conversationId: 'thread-sarah-ahmed',
      senderId: 'parent-sarah-ahmed',
      recipientId: 'faculty-008',
      body: 'Could you please share the topics for next week’s quiz?',
      sentAt: DateTime(2026, 11, 23, 16, 20),
    ),
    ChatMessage(
      id: 'message-002',
      conversationId: 'thread-sarah-ahmed',
      senderId: 'faculty-008',
      recipientId: 'parent-sarah-ahmed',
      body: 'Of course. I’ll share the revision sheet tomorrow.',
      sentAt: DateTime(2026, 11, 23, 16, 45),
      isRead: true,
    ),
    ChatMessage(
      id: 'message-003',
      conversationId: 'thread-sarah-science',
      senderId: 'faculty-science-014',
      recipientId: 'parent-sarah-ahmed',
      body: 'Ahmed has been making great progress in our science lessons.',
      sentAt: DateTime(2026, 11, 24, 11, 15),
    ),
    ChatMessage(
      id: 'message-004',
      conversationId: 'thread-aisha-parent',
      senderId: 'parent-002',
      recipientId: 'faculty-008',
      body: 'Bilal will bring his project materials tomorrow.',
      sentAt: DateTime(2026, 11, 24, 9, 10),
    ),
    ChatMessage(
      id: 'message-005',
      conversationId: 'thread-aisha-parent',
      senderId: 'faculty-008',
      recipientId: 'parent-002',
      body: 'Thank you for the update, Aisha.',
      sentAt: DateTime(2026, 11, 24, 9, 25),
      isRead: true,
    ),
  ];

  static final List<ConversationThread> chatConversations = [
    ConversationThread(
      id: 'thread-sarah-ahmed',
      participantId: 'faculty-008',
      participantName: 'Mr. Ahmed Khan',
      participantRole: UserRole.teacher,
      roleLabel: 'Class Teacher',
      studentContext: 'Ahmed Ali · Grade 8-A · ID: BSE-001',
      ownerId: parent.id,
      classId: '8-A',
    ),
    ConversationThread(
      id: 'thread-sarah-science',
      participantId: 'faculty-science-014',
      participantName: 'Ms. Sana Raza',
      participantRole: UserRole.teacher,
      roleLabel: 'Science Teacher',
      studentContext: 'Ahmed Ali · Grade 8-A · ID: BSE-001',
      ownerId: parent.id,
      classId: '8-A',
    ),
    ConversationThread(
      id: 'thread-sarah-ahmed',
      participantId: 'parent-sarah-ahmed',
      participantName: 'Sarah Ahmed',
      participantRole: UserRole.parent,
      roleLabel: 'Parent',
      studentContext: 'Ahmed Ali · Grade 8-A · ID: BSE-001',
      ownerId: teacher.id,
      classId: '8-A',
    ),
    ConversationThread(
      id: 'thread-aisha-parent',
      participantId: 'parent-002',
      participantName: 'Aisha Khan',
      participantRole: UserRole.parent,
      roleLabel: 'Parent',
      studentContext: 'Bilal Ahmed · Grade 8-A · ID: BSE-002',
      ownerId: teacher.id,
      classId: '8-A',
    ),
  ];

  static final ValueNotifier<int> chatUpdates = ValueNotifier<int>(0);
  static final ValueNotifier<int> dataUpdates = ValueNotifier<int>(0);
  static bool _demoDataCaptured = false;
  static Student? _demoStudent;
  static List<UserProfile> _demoUserProfiles = [];
  static List<Student> _demoStudents = [];
  static List<AttendanceRecord> _demoAttendanceRecords = [];
  static List<SubjectResult> _demoSubjectResults = [];
  static List<Announcement> _demoAnnouncements = [];
  static List<ChatMessage> _demoChatMessages = [];
  static List<ConversationThread> _demoChatConversations = [];

  static void prepareForFirebaseUser() {
    _captureDemoData();
    userProfiles.clear();
    students.clear();
    attendanceRecords.clear();
    subjectResults.clear();
    announcements.clear();
    chatMessages.clear();
    chatConversations.clear();
    student = _demoStudent!;
    chatUpdates.value++;
    notifyDataUpdated();
  }

  static void restoreDemoData() {
    if (!_demoDataCaptured) return;
    userProfiles
      ..clear()
      ..addAll(_demoUserProfiles);
    students
      ..clear()
      ..addAll(_demoStudents);
    attendanceRecords
      ..clear()
      ..addAll(_demoAttendanceRecords);
    subjectResults
      ..clear()
      ..addAll(_demoSubjectResults);
    announcements
      ..clear()
      ..addAll(_demoAnnouncements);
    chatMessages
      ..clear()
      ..addAll(_demoChatMessages);
    chatConversations
      ..clear()
      ..addAll(_demoChatConversations);
    student = _demoStudent!;
    chatUpdates.value++;
    notifyDataUpdated();
  }

  static void _captureDemoData() {
    if (_demoDataCaptured) return;
    _demoStudent = student;
    _demoUserProfiles = List<UserProfile>.from(userProfiles);
    _demoStudents = List<Student>.from(students);
    _demoAttendanceRecords = List<AttendanceRecord>.from(attendanceRecords);
    _demoSubjectResults = List<SubjectResult>.from(subjectResults);
    _demoAnnouncements = List<Announcement>.from(announcements);
    _demoChatMessages = List<ChatMessage>.from(chatMessages);
    _demoChatConversations = List<ConversationThread>.from(chatConversations);
    _demoDataCaptured = true;
  }

  static void notifyDataUpdated() {
    dataUpdates.value++;
  }

  static List<ConversationThread> conversationsFor(
    UserRole viewerRole, {
    String? viewerId,
  }) {
    return chatConversations
        .where(
          (thread) =>
              thread.participantRole != viewerRole &&
              (viewerId == null || thread.ownerId == viewerId),
        )
        .toList()
      ..sort((first, second) {
        final firstTime = latestMessageForConversation(first.id)?.sentAt;
        final secondTime = latestMessageForConversation(second.id)?.sentAt;
        return (secondTime ?? DateTime(1970)).compareTo(
          firstTime ?? DateTime(1970),
        );
      });
  }

  static ConversationThread conversationFor({
    required String conversationId,
    required UserRole viewerRole,
    String? viewerId,
  }) {
    return conversationsFor(viewerRole, viewerId: viewerId).firstWhere(
      (thread) => thread.id == conversationId,
      orElse: () => throw ArgumentError.value(
        conversationId,
        'conversationId',
        'Conversation not found for this account',
      ),
    );
  }

  static List<ChatMessage> messagesForConversation(String conversationId) {
    return chatMessages
        .where((message) => message.conversationId == conversationId)
        .toList()
      ..sort((first, second) => first.sentAt.compareTo(second.sentAt));
  }

  static ChatMessage? latestMessageForConversation(String conversationId) {
    final messages = messagesForConversation(conversationId);
    return messages.isEmpty ? null : messages.last;
  }

  static int unreadCountForConversation({
    required String conversationId,
    required UserRole viewerRole,
    String? viewerId,
  }) {
    final actualViewerId =
        viewerId ?? (viewerRole == UserRole.parent ? parent.id : teacher.id);
    return messagesForConversation(conversationId)
        .where(
          (message) => message.recipientId == actualViewerId && !message.isRead,
        )
        .length;
  }

  static void markConversationRead({
    required String conversationId,
    required UserRole viewerRole,
    String? viewerId,
  }) {
    final actualViewerId =
        viewerId ?? (viewerRole == UserRole.parent ? parent.id : teacher.id);
    var changed = false;
    for (var index = 0; index < chatMessages.length; index++) {
      final message = chatMessages[index];
      if (message.conversationId == conversationId &&
          message.recipientId == actualViewerId &&
          !message.isRead) {
        chatMessages[index] = message.copyWith(isRead: true);
        changed = true;
      }
    }
    if (changed) chatUpdates.value++;
  }

  static Future<ChatMessage> sendChatMessage({
    required String conversationId,
    required UserRole senderRole,
    required String body,
    String? senderId,
  }) async {
    final messageBody = body.trim();
    if (messageBody.isEmpty) {
      throw ArgumentError.value(body, 'body', 'Message cannot be empty');
    }
    final actualSenderId =
        senderId ?? (senderRole == UserRole.parent ? parent.id : teacher.id);
    final thread = conversationFor(
      conversationId: conversationId,
      viewerRole: senderRole,
      viewerId: actualSenderId,
    );
    final message = ChatMessage(
      id: 'message-${DateTime.now().microsecondsSinceEpoch}',
      conversationId: conversationId,
      senderId: actualSenderId,
      recipientId: thread.participantId,
      body: messageBody,
      sentAt: DateTime.now(),
    );
    await Future<void>.delayed(Duration.zero);
    chatMessages.add(message);
    chatUpdates.value++;
    return message;
  }

  static void removeChatMessage(String messageId) {
    final oldLength = chatMessages.length;
    chatMessages.removeWhere((message) => message.id == messageId);
    if (chatMessages.length != oldLength) chatUpdates.value++;
  }

  static String gradeForScore(double score) {
    if (score >= 90) return 'A+';
    if (score >= 80) return 'A';
    if (score >= 70) return 'B';
    if (score >= 60) return 'C';
    return 'F';
  }

  static AttendanceRecord? attendanceForStudent(
    String studentId, {
    DateTime? date,
  }) {
    final targetDate = date ?? DateTime.now();
    final normalizedId = studentId.trim().toUpperCase();
    for (final record in attendanceRecords.reversed) {
      if (record.studentId.trim().toUpperCase() == normalizedId &&
          _isSameDate(record.date, targetDate)) {
        return record;
      }
    }
    return null;
  }

  static double attendancePercentageForStudent(String studentId) {
    final records = attendanceRecordsForStudent(studentId);
    if (records.isEmpty) return 0;
    final presentCount = records
        .where((record) => record.status != AttendanceStatus.absent)
        .length;
    return presentCount * 100 / records.length;
  }

  static void upsertAttendance(AttendanceRecord record) {
    attendanceRecords.removeWhere(
      (existing) =>
          existing.studentId.toUpperCase() == record.studentId.toUpperCase() &&
          _isSameDate(existing.date, record.date),
    );
    attendanceRecords.add(record);
    refreshStudentMetrics();
    notifyDataUpdated();
  }

  static List<AttendanceRecord> attendanceRecordsForStudent(String studentId) {
    final normalizedId = studentId.trim().toUpperCase();
    final recordsByDate = <String, AttendanceRecord>{};
    for (final record in attendanceRecords.reversed) {
      if (record.studentId.trim().toUpperCase() != normalizedId) continue;
      final dateKey =
          '${record.date.year}-${record.date.month}-${record.date.day}';
      recordsByDate.putIfAbsent(dateKey, () => record);
    }
    return recordsByDate.values.toList()
      ..sort((first, second) => first.date.compareTo(second.date));
  }

  static AttendanceMarkResult markPresentToday(String studentId) {
    final normalizedId = studentId.trim().toUpperCase();
    if (!students.any((item) => item.id.toUpperCase() == normalizedId)) {
      return AttendanceMarkResult.studentNotFound;
    }
    final now = DateTime.now();
    final existing = attendanceForStudent(normalizedId, date: now);
    if (existing?.status == AttendanceStatus.present) {
      return AttendanceMarkResult.alreadyPresent;
    }
    upsertAttendance(
      AttendanceRecord(
        studentId: normalizedId,
        classId: students
            .firstWhere((item) => item.id.toUpperCase() == normalizedId)
            .classId,
        date: DateTime(now.year, now.month, now.day),
        status: AttendanceStatus.present,
        timestamp: now,
        note: 'Marked present by QR scan',
      ),
    );
    return existing == null
        ? AttendanceMarkResult.marked
        : AttendanceMarkResult.updated;
  }

  static SubjectResult saveSubjectResult({
    required String studentId,
    required String subject,
    required double score,
    required double maxScore,
    required String term,
    String? assessmentName,
    String? classId,
  }) {
    if (!students.any((item) => item.id == studentId)) {
      throw ArgumentError.value(studentId, 'studentId', 'Unknown student');
    }
    if (score < 0 || maxScore <= 0 || score > maxScore) {
      throw RangeError('Marks must be between zero and total marks.');
    }
    final result = SubjectResult(
      studentId: studentId,
      subject: subject,
      score: score,
      maxScore: maxScore,
      grade: gradeForScore(score * 100 / maxScore),
      term: term,
      classId: classId,
      assessmentName: assessmentName,
      timestamp: DateTime.now(),
    );
    upsertSubjectResult(result);
    return result;
  }

  static void upsertSubjectResult(SubjectResult result) {
    final existingIndex = subjectResults.indexWhere(
      (item) =>
          item.studentId == result.studentId &&
          item.subject == result.subject &&
          item.term == result.term,
    );
    if (existingIndex == -1) {
      subjectResults.add(result);
    } else {
      subjectResults[existingIndex] = result;
    }
    refreshStudentMetrics();
    notifyDataUpdated();
  }

  static void refreshStudentMetrics() {
    for (var index = 0; index < students.length; index++) {
      final current = students[index];
      final attendance = attendanceRecordsForStudent(current.id);
      final results = subjectResults
          .where((result) => result.studentId == current.id)
          .toList();
      final average = results.isEmpty
          ? 0.0
          : results
                    .map((result) => result.percentage)
                    .reduce((first, second) => first + second) /
                results.length;
      students[index] = current.copyWith(
        attendancePercentage: attendance.isEmpty
            ? 0
            : attendance
                      .where(
                        (record) => record.status != AttendanceStatus.absent,
                      )
                      .length *
                  100 /
                  attendance.length,
        averageScore: average,
        gradeLabel: gradeForScore(average),
      );
    }
    for (final linked in students) {
      if (linked.id == student.id) {
        student = linked;
        break;
      }
    }
  }

  static Announcement addAnnouncement({
    required String title,
    required String body,
    required String category,
    required bool isPublished,
    String? author,
    required String classId,
    String? teacherId,
  }) {
    final now = DateTime.now();
    final announcement = Announcement(
      id: 'announcement-${DateTime.now().microsecondsSinceEpoch}',
      title: title,
      body: body,
      publishedAt: now,
      audience: '$classId families',
      category: category,
      author: author ?? teacher.name,
      isPublished: isPublished,
      classId: classId,
      teacherId: teacherId ?? teacher.id,
    );
    announcements.insert(0, announcement);
    notifyDataUpdated();
    return announcement;
  }

  static int get teacherEarlyWarningCount {
    return teacherEarlyWarningCountForClass(teacher.classId);
  }

  static List<Student> studentsForClass(String? classId) {
    final normalizedClassId = classId?.trim().toUpperCase();
    if (normalizedClassId == null || normalizedClassId.isEmpty) return [];
    final studentsById = <String, Student>{};
    for (final student in students) {
      if (student.classId == normalizedClassId) {
        studentsById.putIfAbsent(student.id.toUpperCase(), () => student);
      }
    }
    return studentsById.values.toList();
  }

  static int teacherEarlyWarningCountForClass(String? classId) {
    final classStudentIds = studentsForClass(classId)
        .map((student) => student.id)
        .toSet();
    final warningIds = <String>{
      for (final item in studentsForClass(classId))
        if (item.attendancePercentage < 75) item.id,
      for (final result in subjectResults)
        if (classStudentIds.contains(result.studentId.toUpperCase()) &&
            result.percentage < 70)
          result.studentId,
    };
    return warningIds.length;
  }

  static int warningCountForStudent(String studentId) {
    final normalizedId = studentId.trim().toUpperCase();
    Student? student;
    for (final item in students) {
      if (item.id.toUpperCase() == normalizedId) {
        student = item;
        break;
      }
    }
    if (student == null) return 0;
    final warnings = <String>{};
    if (student.attendancePercentage < 75) warnings.add('attendance');
    for (final result in subjectResults) {
      if (result.studentId.toUpperCase() == normalizedId &&
          result.percentage < 70) {
        warnings.add('${result.term}:${result.subject}');
      }
    }
    return warnings.length;
  }

  static Map<String, int> attendanceCountsForToday({required String? classId}) {
    final counts = {'present': 0, 'absent': 0};
    for (final student in studentsForClass(classId)) {
      final record = attendanceForStudent(student.id);
      if (record == null) continue;
      if (record.status == AttendanceStatus.absent) {
        counts['absent'] = counts['absent']! + 1;
      } else {
        counts['present'] = counts['present']! + 1;
      }
    }
    return counts;
  }

  static bool _isSameDate(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;
}

enum AttendanceMarkResult { marked, updated, alreadyPresent, studentNotFound }
