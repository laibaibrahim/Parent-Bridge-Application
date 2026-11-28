// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:parent_bridge/main.dart';
import 'package:parent_bridge/models/announcement.dart';
import 'package:parent_bridge/models/attendance_record.dart';
import 'package:parent_bridge/models/conversation_thread.dart';
import 'package:parent_bridge/models/student.dart';
import 'package:parent_bridge/models/user_profile.dart';
import 'package:parent_bridge/models/user_role.dart';
import 'package:parent_bridge/services/auth_service.dart';
import 'package:parent_bridge/services/firestore_service.dart';
import 'package:parent_bridge/services/mock_data_service.dart';
import 'package:parent_bridge/services/teacher_class_scope.dart';
import 'package:parent_bridge/views/auth/login_screen.dart';
import 'package:parent_bridge/views/auth/signup_screen.dart';
import 'package:parent_bridge/views/chat/chat_list_screen.dart';
import 'package:parent_bridge/views/parent/announcements_screen.dart';
import 'package:parent_bridge/views/parent/child_profile_screen.dart';
import 'package:parent_bridge/views/parent/notifications_screen.dart';
import 'package:parent_bridge/views/parent/parent_shell.dart';
import 'package:parent_bridge/views/teacher/manage_announcements_screen.dart';
import 'package:parent_bridge/views/teacher/qr_scanner_screen.dart';
import 'package:parent_bridge/views/teacher/teacher_profile_screen.dart';
import 'package:parent_bridge/views/teacher/teacher_shell.dart';

void main() {
  testWidgets('notifications do not show seeded mock items', (tester) async {
    final previousProfile = AuthService.currentProfile;
    AuthService.currentProfile = MockDataService.parent;
    addTearDown(() => AuthService.currentProfile = previousProfile);

    await tester.pumpWidget(const MaterialApp(home: NotificationsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('You’re all caught up'), findsOneWidget);
    expect(
      find.text('Ahmed Ali’s Term 1 results are now available.'),
      findsNothing,
    );
  });

  testWidgets('login has no demo shortcuts or prefilled credentials', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    expect(find.text('OR TRY A DEMO'), findsNothing);
    expect(find.text('Continue as Sarah Ahmed'), findsNothing);
    expect(find.text('Continue as Mr. Ahmed'), findsNothing);

    final fields = tester.widgetList<TextFormField>(find.byType(TextFormField));
    expect(fields, hasLength(2));
    expect(fields.first.controller?.text, isEmpty);
    expect(fields.last.controller?.text, isEmpty);
  });

  test('faculty verification matches the authorized faculty ID', () {
    final validRecord = FacultyVerification.fromFirestore('TCH001', {
      'facultyId': 'TCH001',
      'name': 'Ayesha Khan',
      'classIds': ['1-A', '10-C'],
      'isActive': true,
    });
    final invalidRecord = FacultyVerification.fromFirestore('TCH002', {
      'facultyId': 'TCH003',
      'isActive': true,
    });

    expect(validRecord.isValid, isTrue);
    expect(validRecord.isActive, isTrue);
    expect(validRecord.classIds, ['1-A', '10-C']);
    expect(invalidRecord.isValid, isFalse);
  });

  test('demo teacher profiles are approved', () {
    expect(MockDataService.teacher.isTeacherApproved, isTrue);
    expect(
      MockDataService.userProfiles
          .where((profile) => profile.role == UserRole.teacher)
          .every((profile) => profile.isTeacherApproved),
      isTrue,
    );
  });

  test('teacher class scope remains a single normalized class', () {
    const profile = UserProfile(
      id: 'multi-class-teacher',
      name: 'Teacher',
      email: 'teacher@example.com',
      role: UserRole.teacher,
      title: 'Teacher',
      classId: '8-a',
      classIds: [' 10-b ', '10-B', ''],
    );
    const legacyProfile = UserProfile(
      id: 'legacy-teacher',
      name: 'Legacy Teacher',
      email: 'legacy@example.com',
      role: UserRole.teacher,
      title: 'Teacher',
      classId: '8-a',
    );

    expect(profile.teacherClassIds, ['8-A']);
    expect(legacyProfile.teacherClassIds, ['8-A']);
  });

  test('teacher class scope does not depend on approval status', () {
    final previousProfile = AuthService.currentProfile;
    addTearDown(() => AuthService.currentProfile = previousProfile);
    AuthService.currentProfile = const UserProfile(
      id: 'pending-teacher',
      name: 'Pending Teacher',
      email: 'pending@example.com',
      role: UserRole.teacher,
      title: 'Teacher · 10-B',
      classId: '10-B',
      approvalStatus: 'pending',
    );

    expect(AuthService.teacherClassId, '10-B');
  });

  testWidgets('teacher sign-up requires an assigned class', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SignupScreen()));
    await tester.tap(find.text('Teacher'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'New Teacher');
    await tester.enterText(fields.at(1), 'teacher@example.com');
    await tester.enterText(fields.at(2), 'password123');
    await tester.enterText(fields.at(3), 'TCH001');
    await tester.ensureVisible(find.text('Create Account'));
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    expect(find.text('This field is required'), findsOneWidget);
  });

  testWidgets('teacher sign-up accepts a custom assigned class', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SignupScreen()));
    await tester.tap(find.text('Teacher'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'New Teacher');
    await tester.enterText(fields.at(1), 'teacher@example.com');
    await tester.enterText(fields.at(2), 'password123');
    await tester.enterText(fields.at(3), 'TCH001');
    await tester.enterText(fields.at(4), '11-A');
    await tester.ensureVisible(find.text('Create Account'));
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    expect(
      find.text('Use letters, numbers, hyphens, or underscores'),
      findsNothing,
    );
  });

  testWidgets('teacher profile displays the Faculty ID instead of the UID', (
    tester,
  ) async {
    final previousProfile = AuthService.currentProfile;
    AuthService.currentProfile = const UserProfile(
      id: 'firebase-uid-123',
      name: 'Teacher',
      email: 'teacher@example.com',
      role: UserRole.teacher,
      title: 'Teacher · 10-B',
      classId: '10-B',
      classIds: ['10-B'],
      facultyId: 'TCH009',
      approvalStatus: 'approved',
    );
    addTearDown(() => AuthService.currentProfile = previousProfile);

    await tester.pumpWidget(
      MaterialApp(home: TeacherProfileScreen(onBackToDashboard: () {})),
    );

    expect(find.text('TCH009'), findsOneWidget);
    expect(find.text('firebase-uid-123'), findsNothing);
  });

  test('attendance status updates replace the deterministic student date', () {
    final student = Student(
      id: 'BSE-TEST-ATT',
      name: 'Attendance Test',
      grade: 10,
      section: 'B',
      rollNumber: '99',
      parentId: '',
      attendancePercentage: 0,
      averageScore: 0,
      gradeLabel: '—',
    );
    final date = DateTime(2026, 1, 2);
    MockDataService.students.add(student);
    addTearDown(() {
      MockDataService.students.removeWhere((item) => item.id == student.id);
      MockDataService.attendanceRecords.removeWhere(
        (record) => record.studentId == student.id,
      );
    });

    MockDataService.upsertAttendance(
      AttendanceRecord(
        studentId: student.id,
        classId: student.classId,
        date: date,
        status: AttendanceStatus.absent,
      ),
    );
    MockDataService.upsertAttendance(
      AttendanceRecord(
        studentId: student.id,
        classId: student.classId,
        date: date,
        status: AttendanceStatus.late,
      ),
    );

    final records = MockDataService.attendanceRecordsForStudent(student.id);
    expect(records, hasLength(1));
    expect(records.single.status, AttendanceStatus.late);
    expect(MockDataService.attendancePercentageForStudent(student.id), 100);
  });

  test('result saves update one result and reject marks above total', () {
    final student = Student(
      id: 'BSE-TEST-RES',
      name: 'Results Test',
      grade: 10,
      section: 'B',
      rollNumber: '98',
      parentId: '',
      attendancePercentage: 0,
      averageScore: 0,
      gradeLabel: '—',
    );
    MockDataService.students.add(student);
    addTearDown(() {
      MockDataService.students.removeWhere((item) => item.id == student.id);
      MockDataService.subjectResults.removeWhere(
        (result) => result.studentId == student.id,
      );
    });

    MockDataService.saveSubjectResult(
      studentId: student.id,
      subject: 'Mathematics',
      score: 40,
      maxScore: 50,
      term: 'Term 1',
      classId: student.classId,
    );
    final updated = MockDataService.saveSubjectResult(
      studentId: student.id,
      subject: 'Mathematics',
      score: 45,
      maxScore: 50,
      term: 'Term 1',
      classId: student.classId,
      assessmentName: 'Midterm',
    );

    expect(
      MockDataService.subjectResults.where(
        (result) =>
            result.studentId == student.id &&
            result.subject == 'Mathematics' &&
            result.term == 'Term 1',
      ),
      hasLength(1),
    );
    expect(updated.percentage, 90);
    expect(
      () => MockDataService.saveSubjectResult(
        studentId: student.id,
        subject: 'Mathematics',
        score: 51,
        maxScore: 50,
        term: 'Term 1',
      ),
      throwsRangeError,
    );
  });

  test('chat lists are scoped to the signed-in conversation owner', () {
    final parentThreads = MockDataService.conversationsFor(
      UserRole.parent,
      viewerId: MockDataService.parent.id,
    );
    final teacherThreads = MockDataService.conversationsFor(
      UserRole.teacher,
      viewerId: MockDataService.teacher.id,
    );

    expect(parentThreads, isNotEmpty);
    expect(
      parentThreads.every(
        (thread) => thread.ownerId == MockDataService.parent.id,
      ),
      isTrue,
    );
    expect(teacherThreads, isNotEmpty);
    expect(
      teacherThreads.every(
        (thread) => thread.ownerId == MockDataService.teacher.id,
      ),
      isTrue,
    );
  });

  test('teacher class attendance counts are scoped and de-duplicated', () {
    final student = Student(
      id: 'BSE-201',
      name: 'Test Student',
      grade: 10,
      section: 'B',
      rollNumber: '01',
      parentId: '',
      attendancePercentage: 100,
      averageScore: 0,
      gradeLabel: '—',
    );
    final today = DateTime.now();
    MockDataService.students.add(student);
    MockDataService.attendanceRecords.addAll([
      AttendanceRecord(studentId: student.id, date: today, isPresent: true),
      AttendanceRecord(studentId: student.id, date: today, isPresent: true),
    ]);
    addTearDown(() {
      MockDataService.students.removeWhere((item) => item.id == student.id);
      MockDataService.attendanceRecords.removeWhere(
        (record) => record.studentId == student.id,
      );
    });

    expect(MockDataService.studentsForClass('10-b').map((item) => item.id), [
      student.id,
    ]);
    expect(MockDataService.attendanceCountsForToday(classId: '10-B'), {
      'present': 1,
      'absent': 0,
    });
    expect(
      MockDataService.studentsForClass('8-A')
          .any((item) => item.id == student.id),
      isFalse,
    );
  });

  testWidgets('missing parent link never falls back to the demo student', (
    WidgetTester tester,
  ) async {
    final previousProfile = AuthService.currentProfile;
    AuthService.currentProfile = const UserProfile(
      id: 'parent-missing-link-test',
      name: 'Test Parent',
      email: 'test.parent@example.com',
      role: UserRole.parent,
      title: 'Parent',
      studentId: 'BSE-999',
    );
    addTearDown(() => AuthService.currentProfile = previousProfile);

    await tester.pumpWidget(const MaterialApp(home: ChildProfileScreen()));

    expect(AuthService.currentStudent, isNull);
    expect(
      find.text('No student record found for ID: BSE-999'),
      findsOneWidget,
    );
    expect(find.text('Ahmed Ali'), findsNothing);
  });

  testWidgets('child profile shows the linked class teacher', (
    WidgetTester tester,
  ) async {
    final previousProfile = AuthService.currentProfile;
    AuthService.currentProfile = MockDataService.parent;
    addTearDown(() => AuthService.currentProfile = previousProfile);

    await tester.pumpWidget(const MaterialApp(home: ChildProfileScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Mr. Ahmed Khan'), findsOneWidget);
  });

  testWidgets('splash transitions to login', (WidgetTester tester) async {
    await tester.pumpWidget(const ParentBridgeApp());
    expect(find.text('ParentBridge'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
    expect(find.text('Sign up'), findsOneWidget);
    expect(find.text('OR TRY A DEMO'), findsNothing);
  });

  testWidgets('parent dashboard opens the digital student ID', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_parentModuleApp());
    await tester.pumpAndSettle();

    expect(find.text('Good Morning, Sarah!'), findsOneWidget);
    await tester.tap(find.text('View Student ID'));
    await tester.pumpAndSettle();

    expect(find.text('Digital Student ID'), findsOneWidget);
    expect(find.text('BSE-001'), findsWidgets);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Good Morning, Sarah!'), findsOneWidget);
  });

  testWidgets('parent tabs retain navigation through attendance and results', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_parentModuleApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Attendance').last);
    await tester.pumpAndSettle();
    expect(find.text('Attendance safe zone'), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, -420));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Monthly Attendance'));
    await tester.pumpAndSettle();
    expect(find.text('Present'), findsWidgets);
    expect(find.text('Select month'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Attendance safe zone'), findsOneWidget);

    await tester.tap(find.text('Results').last);
    await tester.pumpAndSettle();
    expect(find.text('Subject-wise Results'), findsOneWidget);
    expect(find.text('85%'), findsOneWidget);

    await tester.tap(find.text('Chat').last);
    await tester.pumpAndSettle();
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Mr. Ahmed Khan'), findsOneWidget);
  });

  testWidgets(
    'announcements, notifications, warnings and profile are reachable',
    (WidgetTester tester) async {
      await tester.pumpWidget(_parentModuleApp());
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView).first, const Offset(0, -320));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Announcements').last);
      await tester.pumpAndSettle();
      expect(find.text('Search announcements'), findsOneWidget);
      await tester.tap(find.text('Exams'));
      await tester.pumpAndSettle();
      expect(find.text('Term 2 examinations'), findsOneWidget);

      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();
      expect(find.text('You’re all caught up'), findsOneWidget);
      await tester.tap(find.text('Unread'));
      await tester.pumpAndSettle();
      expect(find.text('You’re all caught up'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -650));
      await tester.pumpAndSettle();
      final warningTile =
          find.text('Early Warning & Support').evaluate().isNotEmpty
          ? find.text('Early Warning & Support')
          : find.text('Attendance needs attention');
      await tester.tap(warningTile);
      await tester.pumpAndSettle();
      expect(find.text('Academic & Attendance Trends'), findsOneWidget);
      await tester.drag(find.byType(ListView).last, const Offset(0, -450));
      await tester.pumpAndSettle();
      expect(find.text('Social Studies needs support'), findsOneWidget);

      await tester.tap(find.text('Profile').last);
      await tester.pumpAndSettle();
      expect(find.text('Account Settings'), findsOneWidget);
      await tester.drag(find.byType(ListView).last, const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log Out'));
      await tester.pumpAndSettle();
      expect(find.text('Login page'), findsOneWidget);
    },
  );

  testWidgets('teacher shell routes to roster, attendance and profile', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_teacherModuleApp());
    await tester.pumpAndSettle();

    expect(find.text('Good Morning, Mr. Ahmed Khan!'), findsOneWidget);
    await tester.tap(find.text('Students').last);
    await tester.pumpAndSettle();
    expect(find.text('Student List'), findsOneWidget);
    expect(find.text('Grade 8-A'), findsOneWidget);

    await tester.tap(find.text('Attendance').last);
    await tester.pumpAndSettle();
    expect(find.text('Attendance Records'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Good Morning, Mr. Ahmed Khan!'), findsOneWidget);

    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    expect(find.text('Active Faculty'), findsOneWidget);
    expect(
      find.text('8-A Homeroom  |  30 Students  |  4.9 Parent Rating'),
      findsOneWidget,
    );
  });

  testWidgets('simulate scan marks attendance and blocks a duplicate', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: QrScannerScreen(enableCamera: false)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Camera unavailable'), findsOneWidget);
    await tester.tap(find.text('Simulate QR Scan'));
    await tester.pump();
    expect(find.text('Attendance marked present for Ahmed Ali'), findsWidgets);
    await tester.pump(const Duration(milliseconds: 1300));

    await tester.pumpWidget(
      const MaterialApp(
        home: QrScannerScreen(
          enableCamera: false,
          initialStudentId: 'BSE-001',
          key: ValueKey('duplicate-scanner'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      MockDataService.markPresentToday('BSE-001'),
      AttendanceMarkResult.alreadyPresent,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simulate QR Scan'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Attendance already marked for today'), findsWidgets);
    expect(
      MockDataService.markPresentToday('BSE-999'),
      AttendanceMarkResult.studentNotFound,
    );
  });

  testWidgets('teacher can save marks and the grade is calculated', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_teacherModuleApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Students').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Results'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).last, '75');
    await tester.pump();
    expect(find.text('B'), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save Result'));
    await tester.tap(find.text('Save Result'));
    await tester.pumpAndSettle();
    expect(find.text('Student List'), findsOneWidget);
    expect(
      MockDataService.subjectResults.any(
        (result) =>
            result.studentId == 'BSE-001' &&
            result.subject == 'Mathematics' &&
            result.term == 'Term 1' &&
            result.score == 75 &&
            result.grade == 'B',
      ),
      isTrue,
    );
  });

  testWidgets('teacher can create and publish a class announcement', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: TeacherClassScope(
          selectedClassId: '8-A',
          assignedClassIds: ['8-A'],
          onClassChanged: (_) {},
          child: const ManageAnnouncementsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create Announcement'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Field trip reminder',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Bring the signed permission form.',
    );
    await tester.tap(find.text('Publish').last);
    await tester.pumpAndSettle();

    expect(find.text('Field trip reminder'), findsOneWidget);
    expect(find.text('Published'), findsWidgets);
  });

  testWidgets('parent announcements hide drafts and other classes', (
    WidgetTester tester,
  ) async {
    final previousProfile = AuthService.currentProfile;
    final previousAnnouncements = List<Announcement>.from(
      MockDataService.announcements,
    );
    addTearDown(() {
      AuthService.currentProfile = previousProfile;
      MockDataService.announcements
        ..clear()
        ..addAll(previousAnnouncements);
    });

    AuthService.currentProfile = MockDataService.parent;
    MockDataService.announcements
      ..clear()
      ..addAll([
        Announcement(
          id: 'class-published',
          title: 'Class published notice',
          body: 'Visible to this class.',
          publishedAt: DateTime(2026, 11, 26),
          audience: '8-A families',
          classId: '8-A',
        ),
        Announcement(
          id: 'class-draft',
          title: 'Class draft notice',
          body: 'Not visible to parents.',
          publishedAt: DateTime(2026, 11, 26),
          audience: '8-A families',
          isPublished: false,
          classId: '8-A',
        ),
        Announcement(
          id: 'other-class',
          title: 'Other class notice',
          body: 'Not linked to this student.',
          publishedAt: DateTime(2026, 11, 26),
          audience: '9-B families',
          classId: '9-B',
        ),
      ]);

    await tester.pumpWidget(const MaterialApp(home: AnnouncementsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Class published notice'), findsOneWidget);
    expect(find.text('Class draft notice'), findsNothing);
    expect(find.text('Other class notice'), findsNothing);
  });

  testWidgets(
    'parent and teacher share distinct chat flows and live previews',
    (WidgetTester tester) async {
      await tester.pumpWidget(_parentModuleApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chat').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mr. Ahmed Khan'));
      await tester.pumpAndSettle();

      expect(find.text('Ahmed Ali · Grade 8-A · ID: BSE-001'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField).last,
        'Thanks, we will review algebra tonight.',
      );
      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();
      expect(
        find.text('Thanks, we will review algebra tonight.'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(
        find.text('Thanks, we will review algebra tonight.'),
        findsOneWidget,
      );
      expect(find.text('Results'), findsOneWidget);

      await tester.pumpWidget(_teacherModuleApp());
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -900));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Messages / Chat'));
      await tester.pumpAndSettle();

      expect(find.text('Messages'), findsOneWidget);
      expect(find.text('Students'), findsOneWidget);
      expect(find.text('Sarah Ahmed'), findsOneWidget);
      await tester.tap(find.text('Sarah Ahmed'));
      await tester.pumpAndSettle();
      expect(find.text('Ahmed Ali · Grade 8-A · ID: BSE-001'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, 900));
      await tester.pumpAndSettle();
      expect(find.text('Good Morning, Mr. Ahmed Khan!'), findsOneWidget);
    },
  );

  testWidgets('new chat creates a local fallback conversation', (
    WidgetTester tester,
  ) async {
    const recipient = UserProfile(
      id: 'teacher-new-chat-test',
      name: 'Ms. New Teacher',
      email: 'new.teacher@parentbridge.edu',
      role: UserRole.teacher,
      title: 'Teacher',
      classId: '8-A',
    );
    MockDataService.userProfiles.add(recipient);
    addTearDown(() {
      MockDataService.userProfiles.removeWhere(
        (profile) => profile.id == recipient.id,
      );
      final chatId = MockDataService.chatConversations
          .where((thread) => thread.participantId == recipient.id)
          .map((thread) => thread.id)
          .toSet();
      MockDataService.chatConversations.removeWhere(
        (thread) => chatId.contains(thread.id),
      );
      MockDataService.chatMessages.removeWhere(
        (message) => chatId.contains(message.conversationId),
      );
    });

    await tester.pumpWidget(
      const MaterialApp(home: ChatListScreen(currentUserRole: UserRole.parent)),
    );
    await tester.tap(find.byTooltip('New conversation'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text(recipient.name));
    await tester.pumpAndSettle();

    expect(find.text(recipient.name), findsOneWidget);
    expect(
      MockDataService.chatConversations.any(
        (thread) => thread.participantId == recipient.id,
      ),
      isTrue,
    );
  });

  testWidgets('teacher chat lists linked and unlinked parent contacts', (
    WidgetTester tester,
  ) async {
    const unlinkedParent = UserProfile(
      id: 'parent-chat-unlinked-test',
      name: 'Unlinked Parent',
      email: 'unlinked.parent@test.example',
      role: UserRole.parent,
      title: 'Parent',
      studentId: 'BSE-MISSING',
      classId: ' 8-a ',
    );
    MockDataService.userProfiles.add(unlinkedParent);
    addTearDown(() {
      MockDataService.userProfiles.removeWhere(
        (profile) => profile.id == unlinkedParent.id,
      );
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: ChatListScreen(currentUserRole: UserRole.teacher),
      ),
    );
    await tester.tap(find.byTooltip('New conversation'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Linked to Ahmed Ali'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Unlinked Parent');
    await tester.pumpAndSettle();
    final unlinkedParentTile = find.descendant(
      of: find.byType(ListTile),
      matching: find.text('Unlinked Parent'),
    );
    expect(unlinkedParentTile, findsOneWidget);
    expect(
      find.text('Student record not found for ID: BSE-MISSING'),
      findsOneWidget,
    );
    expect(find.textContaining('Linked to Ahmed Ali'), findsNothing);
    await tester.tap(unlinkedParentTile);
    await tester.pumpAndSettle();
    expect(
      find.text('No student record found for ID: BSE-MISSING'),
      findsOneWidget,
    );
  });

  testWidgets('conversation search filters by the other person name', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ChatListScreen(currentUserRole: UserRole.teacher),
      ),
    );
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Unread'), findsOneWidget);
    expect(find.text('Teachers'), findsNothing);
    expect(find.text('Parents'), findsNothing);
    expect(find.text('Teacher'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'aisha khan');
    await tester.pumpAndSettle();

    expect(find.text('Aisha Khan'), findsOneWidget);
    expect(find.text('Sarah Ahmed'), findsNothing);
    expect(find.byTooltip('Clear search'), findsOneWidget);
    MockDataService.chatUpdates.value++;
    await tester.pumpAndSettle();
    expect(find.text('Aisha Khan'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('Sarah Ahmed'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'BSE-002');
    await tester.pumpAndSettle();
    expect(find.text('Aisha Khan'), findsNothing);
    expect(find.text('Sarah Ahmed'), findsNothing);
  });

  test('unread messages count for the receiver and clear when read', () async {
    const recipient = UserProfile(
      id: 'teacher-unread-test',
      name: 'Unread Test Teacher',
      email: 'unread.teacher@example.com',
      role: UserRole.teacher,
      title: 'Teacher',
      classId: '8-A',
    );
    final thread = ConversationThread(
      id: 'unread-count-test',
      participantId: recipient.id,
      participantName: recipient.name,
      participantRole: UserRole.teacher,
      roleLabel: 'Teacher',
      studentContext: 'Test Student · 8-A · ID: BSE-TEST',
      ownerId: 'parent-sarah-ahmed',
      classId: '8-A',
    );
    MockDataService.chatConversations.add(thread);
    addTearDown(() {
      MockDataService.chatConversations.removeWhere(
        (item) => item.id == thread.id,
      );
      MockDataService.chatMessages.removeWhere(
        (message) => message.conversationId == thread.id,
      );
    });

    final message = await MockDataService.sendChatMessage(
      conversationId: thread.id,
      senderRole: UserRole.parent,
      senderId: thread.ownerId,
      body: 'Unread test',
    );
    expect(
      MockDataService.unreadCountForConversation(
        conversationId: thread.id,
        viewerRole: UserRole.teacher,
        viewerId: recipient.id,
      ),
      1,
    );

    MockDataService.markConversationRead(
      conversationId: thread.id,
      viewerRole: UserRole.teacher,
      viewerId: recipient.id,
    );
    expect(
      MockDataService.unreadCountForConversation(
        conversationId: thread.id,
        viewerRole: UserRole.teacher,
        viewerId: recipient.id,
      ),
      0,
    );
    MockDataService.removeChatMessage(message.id);
  });

  testWidgets('teacher Chat tab retains five tabs without mobile overflows', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final width in [320.0, 360.0, 393.0]) {
      await tester.binding.setSurfaceSize(Size(width, 800));
      await tester.pumpWidget(_teacherModuleApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chat').last);
      await tester.pumpAndSettle();

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );
      expect(navigationBar.destinations, hasLength(5));
      expect(navigationBar.selectedIndex, 3);
      expect(find.text('Messages'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Sarah Ahmed'));
      await tester.pumpAndSettle();
      expect(navigationBar.selectedIndex, 3);
      expect(find.text('Ahmed Ali · Grade 8-A · ID: BSE-001'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });

  testWidgets('parent and teacher dashboards fit narrow phone widths', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final width in [320.0, 360.0, 393.0]) {
      await tester.binding.setSurfaceSize(Size(width, 800));
      await tester.pumpWidget(_parentModuleApp());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(_teacherModuleApp());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });
}

Widget _parentModuleApp() {
  return MaterialApp(
    home: const ParentShell(),
    routes: {'/login': (context) => const Scaffold(body: Text('Login page'))},
  );
}

Widget _teacherModuleApp() {
  return MaterialApp(
    home: const TeacherShell(),
    routes: {'/login': (context) => const Scaffold(body: Text('Login page'))},
  );
}
