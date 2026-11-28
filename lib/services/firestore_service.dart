import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/announcement.dart';
import '../models/app_notification.dart';
import '../models/attendance_record.dart';
import '../models/chat_message.dart';
import '../models/conversation_thread.dart';
import '../models/student.dart';
import '../models/subject_result.dart';
import '../models/user_profile.dart';
import '../models/user_role.dart';
import 'mock_data_service.dart';

enum FirestoreCollectionStatus { loading, ready, error }

class FacultyVerification {
  const FacultyVerification({
    required this.facultyId,
    required this.classIds,
    required this.isActive,
    required this.isValid,
  });

  factory FacultyVerification.fromFirestore(
    String documentId,
    Map<String, dynamic> data,
  ) {
    final normalizedDocumentId = documentId.trim().toUpperCase();
    final facultyId = data['facultyId'] is String
        ? (data['facultyId'] as String).trim().toUpperCase()
        : '';
    final rawClassIds = data['classIds'];
    final classIds = rawClassIds is List
        ? rawClassIds
              .whereType<String>()
              .map((classId) => classId.trim().toUpperCase())
              .toSet()
              .toList()
        : const <String>[];

    return FacultyVerification(
      facultyId: facultyId,
      classIds: classIds,
      isActive: data['isActive'] == true,
      isValid: facultyId == normalizedDocumentId,
    );
  }

  final String facultyId;
  final List<String> classIds;
  final bool isActive;
  final bool isValid;
}

class FirestoreService {
  FirestoreService._();

  static final FirestoreService instance = FirestoreService._();
  static final ValueNotifier<int> dataRevision = ValueNotifier<int>(0);

  FirebaseFirestore? _firestore;
  UserProfile? _listeningProfile;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
  _messageSubscriptions = {};
  final Map<String, Map<String, QueryDocumentSnapshot<Map<String, dynamic>>>>
  _chatQueryDocuments = {};
  final Set<String> _chatQuerySources = {};
  final Set<String> _readyChatQuerySources = {};
  final Map<String, FirestoreCollectionStatus> _collectionStatuses = {};

  bool get isAvailable => _firestore != null;
  FirestoreCollectionStatus statusFor(String collection) =>
      _collectionStatuses[collection] ?? FirestoreCollectionStatus.ready;

  FirebaseFirestore get _db {
    final firestore = _firestore;
    if (firestore == null) {
      throw StateError('Firebase has not been initialized.');
    }
    return firestore;
  }

  void configure() {
    _firestore = FirebaseFirestore.instance;
  }

  void startListening(UserProfile profile) {
    if (!isAvailable) return;
    final previousUid = _listeningProfile?.id;
    stopListening();
    if (previousUid != profile.id) {
      MockDataService.prepareForFirebaseUser();
    }
    _listeningProfile = profile;
    final assignedClassIds = profile.role == UserRole.teacher
        ? profile.teacherClassIds
              .map((id) => id.trim().toUpperCase())
              .where((id) => id.isNotEmpty)
              .toSet()
              .toList()
        : <String>[];
    final profileClassId = profile.classId?.trim().toUpperCase();
    final classId = profileClassId != null && profileClassId.isNotEmpty
        ? profileClassId
        : assignedClassIds.isEmpty
        ? null
        : assignedClassIds.first;
    final studentId = profile.studentId?.trim().toUpperCase();

    final usersQuery =
        profile.role == UserRole.parent || classId == null || classId.isEmpty
        ? _db
              .collection('users')
              .where(FieldPath.documentId, isEqualTo: profile.id)
        : _db.collection('users').where('classId', isEqualTo: classId);
    _listen('users', usersQuery, _cacheUsers);

    if (classId == null ||
        classId.isEmpty ||
        (profile.role == UserRole.parent &&
            (studentId == null || studentId.isEmpty))) {
      for (final collection in [
        'students',
        'attendance_records',
        'results',
        'announcements',
        'chats',
      ]) {
        _setCollectionStatus(collection, FirestoreCollectionStatus.ready);
      }
      return;
    }

    final studentsQuery = profile.role == UserRole.teacher
        ? _db
              .collection('students')
              .where('classId', whereIn: _classIdQueryValues(classId))
        : studentId == null || studentId.isEmpty
        ? _db
              .collection('students')
              .where(FieldPath.documentId, isEqualTo: '__no_linked_student__')
        : _db.collection('students').where('id', isEqualTo: studentId);
    _listen('students', studentsQuery, _cacheStudents);

    final attendanceQuery = profile.role == UserRole.teacher
        ? _db
              .collection('attendance_records')
              .where('classId', isEqualTo: classId)
        : _db
              .collection('attendance_records')
              .where('studentId', isEqualTo: studentId);
    _listen('attendance_records', attendanceQuery, _cacheAttendance);

    final resultsQuery = profile.role == UserRole.teacher
        ? _db.collection('results').where('classId', isEqualTo: classId)
        : _db.collection('results').where('studentId', isEqualTo: studentId);
    _listen('results', resultsQuery, _cacheResults);

    final announcementClassIds =
        profile.role == UserRole.teacher && assignedClassIds.isNotEmpty
        ? assignedClassIds
        : [classId];
    final announcements = _db.collection('announcements');
    var announcementsQuery =
        profile.role == UserRole.teacher && announcementClassIds.length > 1
        ? announcements.where('classId', whereIn: announcementClassIds)
        : announcements.where(
            'classId',
            isEqualTo: announcementClassIds.single,
          );
    if (profile.role == UserRole.parent) {
      announcementsQuery = announcementsQuery.where(
        'isPublished',
        isEqualTo: true,
      );
    }
    _listen('announcements', announcementsQuery, _cacheAnnouncements);

    final chats = _db.collection('chats');
    if (profile.role == UserRole.teacher) {
      _listenChatQuery(
        'teacher_id',
        chats.where('teacherId', isEqualTo: profile.id),
      );
      _listenChatQuery(
        'teacher_participant',
        chats.where('participants', arrayContains: profile.id),
      );
    } else {
      _listenChatQuery(
        'parent_id',
        chats.where('parentId', isEqualTo: profile.id),
      );
      _listenChatQuery(
        'parent_participant',
        chats.where('participants', arrayContains: profile.id),
      );
    }
    unawaited(seedInitialDataIfNeeded());
  }

  Stream<List<AppNotification>> watchNotifications(UserProfile profile) {
    if (!isAvailable) return Stream.value(<AppNotification>[]);

    final Query<Map<String, dynamic>> query;
    if (profile.role == UserRole.parent) {
      final studentId = profile.studentId?.trim().toUpperCase() ?? '';
      if (studentId.isEmpty) return Stream.value(<AppNotification>[]);
      query = _db
          .collection('notifications')
          .where('studentId', isEqualTo: studentId);
    } else {
      final profileClassId = profile.classId?.trim().toUpperCase() ?? '';
      final classId = profileClassId.isNotEmpty
          ? profileClassId
          : profile.teacherClassIds.isEmpty
          ? ''
          : profile.teacherClassIds.first;
      if (classId.isEmpty) return Stream.value(<AppNotification>[]);
      query = _db
          .collection('notifications')
          .where('classId', isEqualTo: classId);
    }

    return query.snapshots().map((snapshot) {
      final notifications =
          snapshot.docs
              .map(
                (document) =>
                    _notificationFromData(document.id, document.data()),
              )
              .toList()
            ..sort(
              (first, second) => second.createdAt.compareTo(first.createdAt),
            );
      return notifications;
    });
  }

  Future<void> markNotificationsRead({
    required UserProfile profile,
    required Iterable<String> notificationIds,
  }) async {
    if (!isAvailable) return;
    if (profile.role != UserRole.parent) {
      throw StateError('Only the notification recipient can mark it as read.');
    }

    final ids = notificationIds.toSet().toList();
    for (var start = 0; start < ids.length; start += 450) {
      final end = start + 450 < ids.length ? start + 450 : ids.length;
      final batch = _db.batch();
      for (final id in ids.sublist(start, end)) {
        batch.update(_db.collection('notifications').doc(id), {'isRead': true});
      }
      await batch.commit();
    }
  }

  void stopListening() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    _chatQueryDocuments.clear();
    _chatQuerySources.clear();
    _readyChatQuerySources.clear();
    for (final subscription in _messageSubscriptions.values) {
      unawaited(subscription.cancel());
    }
    _messageSubscriptions.clear();
    _collectionStatuses.clear();
    _listeningProfile = null;
  }

  Future<void> retry() async {
    final profile = _listeningProfile;
    if (profile != null) startListening(profile);
  }

  List<String> _classIdQueryValues(String classId) {
    final normalized = classId.trim().toUpperCase();
    final lowercase = normalized.toLowerCase();
    return {
      normalized,
      lowercase,
      ' $normalized',
      '$normalized ',
      ' $normalized ',
      ' $lowercase',
      '$lowercase ',
      ' $lowercase ',
    }.toList();
  }

  void _listenChatQuery(String source, Query<Map<String, dynamic>> query) {
    _chatQuerySources.add(source);
    _setCollectionStatus('chats', FirestoreCollectionStatus.loading);
    _subscriptions.add(
      query.snapshots().listen(
        (snapshot) {
          _setCollectionStatus('chats', FirestoreCollectionStatus.ready);
          _readyChatQuerySources.add(source);
          _chatQueryDocuments[source] = {
            for (final document in snapshot.docs) document.id: document,
          };
          if (_readyChatQuerySources.containsAll(_chatQuerySources)) {
            _cacheChats();
          }
        },
        onError: (Object error) {
          _setCollectionStatus('chats', FirestoreCollectionStatus.error);
          _readyChatQuerySources.add(source);
          _logStreamError('chats', error);
          if (_readyChatQuerySources.containsAll(_chatQuerySources)) {
            _cacheChats();
          }
        },
      ),
    );
  }

  void _listen(
    String collection,
    Query<Map<String, dynamic>> query,
    void Function(QuerySnapshot<Map<String, dynamic>>) onData,
  ) {
    _setCollectionStatus(collection, FirestoreCollectionStatus.loading);
    _subscriptions.add(
      query.snapshots().listen(
        (snapshot) {
          _setCollectionStatus(collection, FirestoreCollectionStatus.ready);
          onData(snapshot);
        },
        onError: (Object error) {
          _setCollectionStatus(collection, FirestoreCollectionStatus.error);
          _logStreamError(collection, error);
        },
      ),
    );
  }

  void _setCollectionStatus(
    String collection,
    FirestoreCollectionStatus status,
  ) {
    if (_collectionStatuses[collection] == status) return;
    _collectionStatuses[collection] = status;
    _notifyDataChanged();
  }

  Future<void> seedInitialDataIfNeeded() async {
    if (!isAvailable) return;
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdTokenResult();
    if (token?.claims?['admin'] != true) return;

    await _seedCollectionIfEmpty('users', {
      for (final profile in MockDataService.userProfiles)
        profile.id: _userToData(profile),
    });
    await _seedCollectionIfEmpty('students', {
      for (final student in MockDataService.students)
        student.id: _studentToData(student),
    });
    await _seedCollectionIfEmpty('attendance_records', {
      for (final record in MockDataService.attendanceRecords)
        _attendanceDocumentId(record): _attendanceToData(record),
    });
    await _seedCollectionIfEmpty('results', {
      for (final result in MockDataService.subjectResults)
        _resultDocumentId(result): _resultToData(result),
    });
    await _seedCollectionIfEmpty('announcements', {
      for (final announcement in MockDataService.announcements)
        announcement.id: _announcementToData(announcement),
    });
    await _seedChatsIfNeeded();
  }

  Future<UserProfile?> getUser(String uid) async {
    if (!isAvailable) return null;
    final snapshot = await _db.collection('users').doc(uid).get();
    if (!snapshot.exists) return null;
    return _userFromData(uid, snapshot.data() ?? <String, dynamic>{});
  }

  Future<FacultyVerification?> getFacultyVerification(String facultyId) async {
    if (!isAvailable) {
      throw StateError(
        'Firebase is not configured; Faculty ID verification is unavailable.',
      );
    }
    final normalizedFacultyId = facultyId.trim().toUpperCase();
    try {
      final snapshot = await _db
          .collection('faculty_verification')
          .doc(normalizedFacultyId)
          .get();
      if (!snapshot.exists) return null;
      return FacultyVerification.fromFirestore(
        snapshot.id,
        snapshot.data() ?? <String, dynamic>{},
      );
    } on FirebaseException catch (error) {
      debugPrint('Could not verify Faculty ID: $error');
      rethrow;
    }
  }

  Future<Student?> getStudentById(String studentId) async {
    final normalizedId = studentId.trim().toUpperCase();
    if (normalizedId.isEmpty) return null;
    if (!isAvailable) return _cachedStudentById(normalizedId);
    try {
      final collection = _db.collection('students');
      final snapshot = await collection.doc(normalizedId).get();
      if (snapshot.exists) {
        return _studentFromData(
          snapshot.id,
          snapshot.data() ?? <String, dynamic>{},
        );
      }
      return null;
    } on FirebaseException catch (error) {
      debugPrint('Could not validate linked student ID: $error');
      rethrow;
    }
  }

  Future<Student?> getLinkedStudentForParent({
    required String uid,
    required String studentId,
  }) async {
    final normalizedStudentId = studentId.trim().toUpperCase();
    if (normalizedStudentId.isEmpty) return null;
    if (!isAvailable) return _cachedStudentById(normalizedStudentId);

    final userReference = _db.collection('users').doc(uid);
    final studentReference = _db
        .collection('students')
        .doc(normalizedStudentId);
    return _db.runTransaction<Student?>((transaction) async {
      final userSnapshot = await transaction.get(userReference);
      final studentSnapshot = await transaction.get(studentReference);
      if (!userSnapshot.exists || !studentSnapshot.exists) return null;

      final userData = userSnapshot.data() ?? <String, dynamic>{};
      if (userData['role'] != 'parent' ||
          userData['studentId'] != normalizedStudentId) {
        throw StateError('This student is not linked to this parent account.');
      }

      final studentData = studentSnapshot.data() ?? <String, dynamic>{};
      final parentId = studentData['parentId'];
      if (parentId is String && parentId.isNotEmpty && parentId != uid) {
        throw StateError('This student is already linked to another parent.');
      }

      final student = _studentFromData(studentSnapshot.id, studentData);
      final rawClassId = studentData['classId'];
      final classId = rawClassId is String && rawClassId.trim().isNotEmpty
          ? rawClassId.trim().toUpperCase()
          : student.classId.trim().toUpperCase();
      if (parentId != uid) {
        transaction.update(studentReference, {'parentId': uid});
      }
      if (userData['classId'] != classId) {
        transaction.update(userReference, {'classId': classId});
      }
      return student;
    });
  }

  Future<void> ensureTeacherClassAssignment(UserProfile profile) async {
    if (!isAvailable || profile.role != UserRole.teacher) return;
    final classId = profile.classId?.trim().toUpperCase();
    if (classId == null || classId.isEmpty) return;

    final userReference = _db.collection('users').doc(profile.id);
    final assignmentReference = _db
        .collection('teacher_class_assignments')
        .doc(classId);
    await _db.runTransaction<void>((transaction) async {
      final userSnapshot = await transaction.get(userReference);
      final assignmentSnapshot = await transaction.get(assignmentReference);
      if (!userSnapshot.exists ||
          userSnapshot.data()?['role'] != UserRole.teacher.name ||
          (userSnapshot.data()?['classId'] as String?)?.trim().toUpperCase() !=
              classId) {
        throw StateError('The teacher profile class assignment has changed.');
      }

      if (assignmentSnapshot.exists) {
        if (assignmentSnapshot.data()?['teacherId'] != profile.id) {
          throw StateError('Class $classId already has a teacher assigned.');
        }
        return;
      }

      transaction.set(assignmentReference, {
        'classId': classId,
        'teacherId': profile.id,
        if (profile.facultyId != null) 'facultyId': profile.facultyId,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Student? _cachedStudentById(String studentId) {
    for (final student in MockDataService.students) {
      if (student.id.toUpperCase() == studentId) return student;
    }
    return null;
  }

  Future<Student?> createUserWithClaims({
    required String uid,
    required String name,
    required String email,
    required UserRole role,
    String? studentId,
    String? classId,
    String? rollNumber,
    String? facultyId,
  }) async {
    if (!isAvailable) {
      throw StateError(
        'Firebase is not configured; account data was not saved.',
      );
    }
    final normalizedClassId = classId?.trim().toUpperCase();
    final normalizedFacultyId = facultyId?.trim().toUpperCase();
    final normalizedStudentId = studentId?.trim().toUpperCase();
    final normalizedRollNumber = rollNumber?.trim().toUpperCase();
    final userReference = _db.collection('users').doc(uid);
    final facultyReference = normalizedFacultyId == null
        ? null
        : _db.collection('faculty_verification').doc(normalizedFacultyId);
    final classAssignmentReference = normalizedClassId == null
        ? null
        : _db.collection('teacher_class_assignments').doc(normalizedClassId);
    final studentReference = normalizedStudentId == null
        ? null
        : _db.collection('students').doc(normalizedStudentId);

    if (role == UserRole.teacher &&
        (normalizedClassId == null ||
            !RegExp(r'^[A-Z0-9][A-Z0-9_-]*$').hasMatch(normalizedClassId) ||
            normalizedFacultyId == null ||
            !RegExp(r'^TCH\d{3,}$').hasMatch(normalizedFacultyId))) {
      throw StateError('A valid Faculty ID and class ID are required.');
    }
    if (role == UserRole.parent &&
        (normalizedStudentId == null ||
            normalizedStudentId.isEmpty ||
            normalizedRollNumber == null ||
            normalizedRollNumber.isEmpty)) {
      throw StateError('Enter the linked student ID and roll number.');
    }

    final linkedStudent = await _db.runTransaction<Student?>((
      transaction,
    ) async {
      final existingUser = await transaction.get(userReference);
      if (existingUser.exists) {
        throw StateError('An account profile already exists for this user.');
      }

      DocumentSnapshot<Map<String, dynamic>>? facultySnapshot;
      DocumentSnapshot<Map<String, dynamic>>? classAssignmentSnapshot;
      DocumentSnapshot<Map<String, dynamic>>? studentSnapshot;
      if (role == UserRole.teacher) {
        facultySnapshot = await transaction.get(facultyReference!);
        classAssignmentSnapshot = await transaction.get(
          classAssignmentReference!,
        );
      } else {
        studentSnapshot = await transaction.get(studentReference!);
      }

      FacultyVerification? verification;
      if (role == UserRole.teacher) {
        if (facultySnapshot == null || !facultySnapshot.exists) {
          throw StateError(
            'Faculty ID $normalizedFacultyId was not found. Check it or contact your school.',
          );
        }
        verification = FacultyVerification.fromFirestore(
          facultySnapshot.id,
          facultySnapshot.data() ?? <String, dynamic>{},
        );
        if (!verification.isActive || !verification.isValid) {
          throw StateError(
            'Faculty ID $normalizedFacultyId is not active or is not authorized. Contact your school.',
          );
        }
        final claimedBy = facultySnapshot.data()?['claimedBy'];
        if (claimedBy is String && claimedBy.isNotEmpty) {
          throw StateError(
            'Faculty ID $normalizedFacultyId is already in use.',
          );
        }
        if (classAssignmentSnapshot?.exists == true) {
          throw StateError(
            'Class $normalizedClassId already has a teacher assigned.',
          );
        }
      } else {
        if (studentSnapshot == null || !studentSnapshot.exists) {
          throw StateError(
            'No student record found for ID: $normalizedStudentId',
          );
        }
        final studentData = studentSnapshot.data() ?? <String, dynamic>{};
        final expectedRoll = studentData['rollNumber'];
        if (expectedRoll is! String ||
            expectedRoll.trim().toUpperCase() != normalizedRollNumber) {
          throw StateError('The student ID and roll number do not match.');
        }
        final parentId = studentData['parentId'];
        if (parentId is String && parentId.isNotEmpty) {
          throw StateError(
            'This student is already linked to a parent account.',
          );
        }
        final student = _studentFromData(studentSnapshot.id, studentData);
        transaction.update(studentReference!, {'parentId': uid});
        transaction.set(userReference, {
          'name': name.trim(),
          'email': email.trim(),
          'role': role.name,
          'title': 'Parent',
          'studentId': normalizedStudentId,
          'rollNumber': normalizedRollNumber,
          'classId': student.classId.trim().toUpperCase(),
          'createdAt': FieldValue.serverTimestamp(),
        });
        return student;
      }

      transaction.update(facultyReference!, {
        'claimedBy': uid,
        'claimedAt': FieldValue.serverTimestamp(),
      });
      transaction.set(classAssignmentReference!, {
        'classId': normalizedClassId,
        'teacherId': uid,
        'facultyId': normalizedFacultyId,
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.set(userReference, {
        'name': name.trim(),
        'email': email.trim(),
        'role': role.name,
        'title': 'Teacher · $normalizedClassId',
        'classId': normalizedClassId,
        'classIds': [normalizedClassId],
        'facultyId': normalizedFacultyId,
        'approvalStatus': 'approved',
        'createdAt': FieldValue.serverTimestamp(),
      });
      return null;
    });

    return linkedStudent;
  }

  Future<void> finishParentLink({required String uid}) async {
    if (!isAvailable) return;
    await _db.collection('users').doc(uid).update({
      'rollNumber': FieldValue.delete(),
    });
  }

  Future<void> rollbackAccountClaims({
    required String uid,
    String? facultyId,
    String? classId,
    String? studentId,
  }) async {
    if (!isAvailable) return;
    final userReference = _db.collection('users').doc(uid);
    final facultyReference = facultyId == null
        ? null
        : _db.collection('faculty_verification').doc(facultyId);
    final classAssignmentReference = classId == null
        ? null
        : _db.collection('teacher_class_assignments').doc(classId);
    final studentReference = studentId == null
        ? null
        : _db.collection('students').doc(studentId);

    await _db.runTransaction<void>((transaction) async {
      final user = await transaction.get(userReference);
      final faculty = facultyReference == null
          ? null
          : await transaction.get(facultyReference);
      final assignment = classAssignmentReference == null
          ? null
          : await transaction.get(classAssignmentReference);
      final student = studentReference == null
          ? null
          : await transaction.get(studentReference);

      if (user.exists) transaction.delete(userReference);
      if (faculty?.data()?['claimedBy'] == uid) {
        transaction.update(facultyReference!, {
          'claimedBy': FieldValue.delete(),
          'claimedAt': FieldValue.delete(),
        });
      }
      if (assignment?.data()?['teacherId'] == uid) {
        transaction.delete(classAssignmentReference!);
      }
      if (student?.data()?['parentId'] == uid) {
        transaction.update(studentReference!, {'parentId': ''});
      }
    });
  }

  Future<String> suggestUniqueStudentId({String? classId}) async {
    final normalizedClassId = classId?.trim().toUpperCase();
    final students = await getStudents(classId: normalizedClassId);
    final usedIds = students.map((student) => student.id.toUpperCase()).toSet();
    var candidate = 1;
    final prefix = normalizedClassId == null
        ? 'BSE'
        : 'BSE-${normalizedClassId.replaceAll('-', '')}';
    while (usedIds.contains(
      '$prefix-${candidate.toString().padLeft(3, '0')}',
    )) {
      candidate++;
    }
    return '$prefix-${candidate.toString().padLeft(3, '0')}';
  }

  Future<Student> createStudent({
    required String name,
    required String rollNumber,
    required String classId,
    String? studentId,
  }) async {
    final normalizedName = name.trim();
    final normalizedRollNumber = rollNumber.trim().toUpperCase();
    final normalizedClassId = classId.trim().toUpperCase();
    final requestedId = studentId?.trim().toUpperCase();
    if (normalizedName.isEmpty) throw StateError('Enter the student name.');
    if (normalizedRollNumber.isEmpty) {
      throw StateError('Enter the student roll number.');
    }
    if (!RegExp(r'^\d{1,2}-[A-Z]$').hasMatch(normalizedClassId)) {
      throw StateError('Enter a valid class ID, such as 10-B.');
    }
    final id = requestedId == null || requestedId.isEmpty
        ? await suggestUniqueStudentId(classId: normalizedClassId)
        : requestedId;
    if (!RegExp(r'^[A-Z0-9][A-Z0-9_-]*$').hasMatch(id)) {
      throw StateError('Use letters, numbers, hyphens, or underscores for ID.');
    }
    if (MockDataService.students.any(
      (student) => student.id.toUpperCase() == id,
    )) {
      throw StateError('A student with ID $id already exists.');
    }
    if (MockDataService.students.any(
      (student) =>
          student.classId == normalizedClassId &&
          student.rollNumber.toLowerCase() ==
              normalizedRollNumber.toLowerCase(),
    )) {
      throw StateError(
        'Roll number $normalizedRollNumber already exists in $normalizedClassId.',
      );
    }
    final classParts = normalizedClassId.split('-');
    final student = Student(
      id: id,
      name: normalizedName,
      grade: int.parse(classParts.first),
      section: classParts.last,
      rollNumber: normalizedRollNumber,
      parentId: '',
      attendancePercentage: 0,
      averageScore: 0,
      gradeLabel: '—',
    );

    if (isAvailable) {
      try {
        await _requireTeacherForClass(normalizedClassId);
        final studentsInClass = await _db
            .collection('students')
            .where('classId', isEqualTo: normalizedClassId)
            .get();
        final duplicateRoll = studentsInClass.docs.any(
          (document) =>
              _string(document.data(), 'rollNumber', '').toLowerCase() ==
              normalizedRollNumber.toLowerCase(),
        );
        if (duplicateRoll) {
          throw StateError(
            'Roll number $normalizedRollNumber already exists in $normalizedClassId.',
          );
        }
        final reference = _db.collection('students').doc(id);
        await _db.runTransaction<void>((transaction) async {
          final existing = await transaction.get(reference);
          if (existing.exists) {
            throw StateError('A student with ID $id already exists.');
          }
          transaction.set(reference, _studentToData(student));
        });
      } on StateError {
        rethrow;
      } on FirebaseException catch (error) {
        debugPrint('Could not save student to Firestore: $error');
        rethrow;
      }
    }
    MockDataService.students
      ..removeWhere((existing) => existing.id == student.id)
      ..add(student);
    _notifyDataChanged();
    return student;
  }

  Stream<List<UserProfile>> watchUsers({required String classId}) {
    if (!isAvailable) {
      return Stream.value(
        MockDataService.userProfiles
            .where((profile) => profile.classId == classId.toUpperCase())
            .toList(),
      );
    }
    return _db
        .collection('users')
        .where('classId', isEqualTo: classId.toUpperCase())
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => _userFromData(doc.id, doc.data()))
              .whereType<UserProfile>()
              .toList(),
        );
  }

  Stream<UserProfile?> watchClassTeacher({required String classId}) {
    final normalizedClassId = classId.trim().toUpperCase();
    if (normalizedClassId.isEmpty) return Stream.value(null);
    if (!isAvailable) {
      for (final profile in MockDataService.userProfiles) {
        if (profile.role == UserRole.teacher &&
            profile.classId?.trim().toUpperCase() == normalizedClassId) {
          return Stream.value(profile);
        }
      }
      return Stream.value(null);
    }

    return _db
        .collection('users')
        .where('role', isEqualTo: UserRole.teacher.name)
        .where('classId', isEqualTo: normalizedClassId)
        .limit(1)
        .snapshots()
        .map((snapshot) {
          if (snapshot.docs.isEmpty) return null;
          final document = snapshot.docs.first;
          return _userFromData(document.id, document.data());
        });
  }

  Future<List<UserProfile>> getChatContacts({
    required String classId,
    required UserRole role,
  }) async {
    final normalizedClassId = classId.trim().toUpperCase();
    if (normalizedClassId.isEmpty) return const [];
    if (!isAvailable) {
      return MockDataService.userProfiles.where((profile) {
        final profileClassId = profile.classId?.trim().toUpperCase();
        return profile.role == role && profileClassId == normalizedClassId;
      }).toList();
    }

    final users = _db.collection('users');
    try {
      final snapshot = await users
          .where('classId', whereIn: _classIdQueryValues(normalizedClassId))
          .where('role', isEqualTo: role.name)
          .get();
      return snapshot.docs
          .map((document) => _userFromData(document.id, document.data()))
          .whereType<UserProfile>()
          .toList();
    } on FirebaseException catch (error) {
      debugPrint('Could not load chat contacts from Firestore: $error');
      rethrow;
    }
  }

  Stream<List<Student>> watchStudents({required String classId}) {
    if (!isAvailable) {
      return Stream.value(
        MockDataService.students
            .where((student) => student.classId == classId.toUpperCase())
            .toList(),
      );
    }
    return _db
        .collection('students')
        .where('classId', isEqualTo: classId.toUpperCase())
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => _studentFromData(doc.id, doc.data()))
              .toList(),
        );
  }

  Future<List<Student>> getStudents({String? classId}) async {
    if (classId == null || classId.trim().isEmpty) {
      throw ArgumentError.value(
        classId,
        'classId',
        'A class scope is required.',
      );
    }
    if (!isAvailable) {
      return MockDataService.students
          .where((student) => student.classId == classId.toUpperCase())
          .toList();
    }
    try {
      final query = _db
          .collection('students')
          .where('classId', isEqualTo: classId.toUpperCase());
      final snapshot = await query.get();
      return snapshot.docs
          .map((doc) => _studentFromData(doc.id, doc.data()))
          .toList();
    } on FirebaseException catch (error) {
      debugPrint('Could not load students from Firestore: $error');
      rethrow;
    }
  }

  Stream<List<AttendanceRecord>> watchAttendanceRecords({
    String? classId,
    String? studentId,
  }) {
    if ((classId == null || classId.trim().isEmpty) &&
        (studentId == null || studentId.trim().isEmpty)) {
      throw ArgumentError('Provide a classId or studentId scope.');
    }
    if (!isAvailable) {
      return Stream.value(
        MockDataService.attendanceRecords.where((record) {
          return classId != null
              ? (record.classId ??
                        _cachedStudentById(record.studentId)?.classId) ==
                    classId.toUpperCase()
              : record.studentId == studentId!.toUpperCase();
        }).toList(),
      );
    }
    final query = classId != null
        ? _db
              .collection('attendance_records')
              .where('classId', isEqualTo: classId.toUpperCase())
        : _db
              .collection('attendance_records')
              .where('studentId', isEqualTo: studentId?.toUpperCase());
    return query.snapshots().map(
      (snapshot) => snapshot.docs
          .map((doc) => _attendanceFromData(doc.id, doc.data()))
          .toList(),
    );
  }

  Future<List<AttendanceRecord>> getAttendanceRecords({
    String? classId,
    String? studentId,
  }) async {
    if ((classId == null || classId.trim().isEmpty) &&
        (studentId == null || studentId.trim().isEmpty)) {
      throw ArgumentError('Provide a classId or studentId scope.');
    }
    if (!isAvailable) {
      return MockDataService.attendanceRecords.where((record) {
        return classId != null
            ? (record.classId ??
                      _cachedStudentById(record.studentId)?.classId) ==
                  classId.toUpperCase()
            : record.studentId == studentId!.toUpperCase();
      }).toList();
    }
    try {
      final query = classId != null
          ? _db
                .collection('attendance_records')
                .where('classId', isEqualTo: classId.toUpperCase())
          : _db
                .collection('attendance_records')
                .where('studentId', isEqualTo: studentId?.toUpperCase());
      final snapshot = await query.get();
      return snapshot.docs
          .map((doc) => _attendanceFromData(doc.id, doc.data()))
          .toList();
    } on FirebaseException catch (error) {
      debugPrint('Could not load attendance from Firestore: $error');
      rethrow;
    }
  }

  Stream<List<SubjectResult>> watchResults({
    String? classId,
    String? studentId,
  }) {
    if ((classId == null || classId.trim().isEmpty) &&
        (studentId == null || studentId.trim().isEmpty)) {
      throw ArgumentError('Provide a classId or studentId scope.');
    }
    if (!isAvailable) {
      return Stream.value(
        MockDataService.subjectResults.where((result) {
          return classId != null
              ? (result.classId ??
                        _cachedStudentById(result.studentId)?.classId) ==
                    classId.toUpperCase()
              : result.studentId == studentId!.toUpperCase();
        }).toList(),
      );
    }
    final query = classId != null
        ? _db
              .collection('results')
              .where('classId', isEqualTo: classId.toUpperCase())
        : _db
              .collection('results')
              .where('studentId', isEqualTo: studentId?.toUpperCase());
    return query.snapshots().map(
      (snapshot) => snapshot.docs
          .map((doc) => _resultFromData(doc.id, doc.data()))
          .toList(),
    );
  }

  Future<List<SubjectResult>> getResults({
    String? classId,
    String? studentId,
  }) async {
    if ((classId == null || classId.trim().isEmpty) &&
        (studentId == null || studentId.trim().isEmpty)) {
      throw ArgumentError('Provide a classId or studentId scope.');
    }
    if (!isAvailable) {
      return MockDataService.subjectResults.where((result) {
        return classId != null
            ? (result.classId ??
                      _cachedStudentById(result.studentId)?.classId) ==
                  classId.toUpperCase()
            : result.studentId == studentId!.toUpperCase();
      }).toList();
    }
    try {
      final query = classId != null
          ? _db
                .collection('results')
                .where('classId', isEqualTo: classId.toUpperCase())
          : _db
                .collection('results')
                .where('studentId', isEqualTo: studentId?.toUpperCase());
      final snapshot = await query.get();
      return snapshot.docs
          .map((doc) => _resultFromData(doc.id, doc.data()))
          .toList();
    } on FirebaseException catch (error) {
      debugPrint('Could not load results from Firestore: $error');
      rethrow;
    }
  }

  Stream<List<Announcement>> watchAnnouncements({
    required String classId,
    bool includeDrafts = false,
  }) {
    if (!isAvailable) {
      return Stream.value(
        MockDataService.announcements.where((announcement) {
          return announcement.classId == classId.toUpperCase() &&
              (includeDrafts || announcement.isPublished);
        }).toList(),
      );
    }
    var query = _db
        .collection('announcements')
        .where('classId', isEqualTo: classId.toUpperCase());
    if (!includeDrafts) {
      query = query.where('isPublished', isEqualTo: true);
    }
    return query.snapshots().map(
      (snapshot) => snapshot.docs
          .map((doc) => _announcementFromData(doc.id, doc.data()))
          .toList(),
    );
  }

  Future<List<Announcement>> getAnnouncements({
    required String classId,
    bool includeDrafts = false,
  }) async {
    if (!isAvailable) {
      return MockDataService.announcements.where((announcement) {
        return announcement.classId == classId.toUpperCase() &&
            (includeDrafts || announcement.isPublished);
      }).toList();
    }
    try {
      var query = _db
          .collection('announcements')
          .where('classId', isEqualTo: classId.toUpperCase());
      if (!includeDrafts) {
        query = query.where('isPublished', isEqualTo: true);
      }
      final snapshot = await query.get();
      return snapshot.docs
          .map((doc) => _announcementFromData(doc.id, doc.data()))
          .toList();
    } on FirebaseException catch (error) {
      debugPrint('Could not load announcements from Firestore: $error');
      rethrow;
    }
  }

  Stream<List<ConversationThread>> watchChats(
    UserRole viewerRole, {
    required String viewerId,
    required String classId,
    String? studentId,
  }) {
    final normalizedClassId = classId.trim().toUpperCase();
    if (!isAvailable) {
      return Stream.value(
        MockDataService.conversationsFor(viewerRole, viewerId: viewerId)
            .where(
              (thread) =>
                  thread.classId?.trim().toUpperCase() == normalizedClassId &&
                  _threadMatchesStudent(thread, studentId),
            )
            .toList(),
      );
    }
    return _watchChatQueryUnion(_chatQueriesFor(viewerRole, viewerId: viewerId))
        .map(
          (documents) => _threadsForViewer(
            documents,
            viewerRole: viewerRole,
            viewerId: viewerId,
            classId: normalizedClassId,
            studentId: studentId,
          ),
        );
  }

  Future<List<ConversationThread>> getChats(
    UserRole viewerRole, {
    required String viewerId,
    required String classId,
    String? studentId,
  }) async {
    final normalizedClassId = classId.trim().toUpperCase();
    if (!isAvailable) {
      return MockDataService.conversationsFor(viewerRole, viewerId: viewerId)
          .where(
            (thread) =>
                thread.classId?.trim().toUpperCase() == normalizedClassId &&
                _threadMatchesStudent(thread, studentId),
          )
          .toList();
    }
    try {
      final snapshots = await Future.wait(
        _chatQueriesFor(
          viewerRole,
          viewerId: viewerId,
        ).map((query) => query.get()),
      );
      final documents = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
      for (final snapshot in snapshots) {
        for (final document in snapshot.docs) {
          documents[document.id] = document;
        }
      }
      return _threadsForViewer(
        documents.values,
        viewerRole: viewerRole,
        viewerId: viewerId,
        classId: normalizedClassId,
        studentId: studentId,
      );
    } on FirebaseException catch (error) {
      debugPrint('Could not load chats from Firestore: $error');
      rethrow;
    }
  }

  List<Query<Map<String, dynamic>>> _chatQueriesFor(
    UserRole viewerRole, {
    required String viewerId,
  }) {
    final chats = _db.collection('chats');
    final participantField = viewerRole == UserRole.parent
        ? 'parentId'
        : 'teacherId';
    return [
      chats.where(participantField, isEqualTo: viewerId),
      chats.where('participants', arrayContains: viewerId),
    ];
  }

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
  _watchChatQueryUnion(List<Query<Map<String, dynamic>>> queries) {
    late final StreamController<
      List<QueryDocumentSnapshot<Map<String, dynamic>>>
    >
    controller;
    final snapshots =
        <int, Map<String, QueryDocumentSnapshot<Map<String, dynamic>>>>{};
    final ready = <int>{};
    final subscriptions =
        <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
    controller =
        StreamController<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
          onListen: () {
            for (var index = 0; index < queries.length; index++) {
              final source = index;
              subscriptions.add(
                queries[index].snapshots().listen(
                  (snapshot) {
                    snapshots[source] = {
                      for (final document in snapshot.docs)
                        document.id: document,
                    };
                    ready.add(source);
                    if (ready.length == queries.length) {
                      final documents =
                          <
                            String,
                            QueryDocumentSnapshot<Map<String, dynamic>>
                          >{};
                      for (final sourceDocuments in snapshots.values) {
                        documents.addAll(sourceDocuments);
                      }
                      controller.add(documents.values.toList());
                    }
                  },
                  onError: (Object error, StackTrace stackTrace) {
                    ready.add(source);
                    controller.addError(error, stackTrace);
                    if (ready.length == queries.length) {
                      final documents =
                          <
                            String,
                            QueryDocumentSnapshot<Map<String, dynamic>>
                          >{};
                      for (final sourceDocuments in snapshots.values) {
                        documents.addAll(sourceDocuments);
                      }
                      controller.add(documents.values.toList());
                    }
                  },
                ),
              );
            }
          },
          onCancel: () async {
            await Future.wait(
              subscriptions.map((subscription) => subscription.cancel()),
            );
          },
        );
    return controller.stream;
  }

  Future<void> hideConversationForCurrentUser({
    required String chatId,
    required String userId,
  }) async {
    if (isAvailable) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null || uid != userId) {
        throw StateError('Please sign in with the correct account.');
      }

      final reference = _db.collection('chats').doc(chatId);
      final snapshot = await reference.get();
      if (!snapshot.exists) {
        throw StateError('Conversation not found.');
      }

      final data = snapshot.data() ?? <String, dynamic>{};
      if (!_chatParticipantIds(data).contains(uid)) {
        throw StateError('You are not a participant in this conversation.');
      }

      await reference.update({
        'hiddenFor': FieldValue.arrayUnion([uid]),
      });
    }

    MockDataService.chatConversations.removeWhere(
      (thread) => thread.id == chatId && thread.ownerId == userId,
    );
    MockDataService.chatUpdates.value++;
    _notifyDataChanged();
  }

  List<ConversationThread> _threadsForViewer(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> documents, {
    required UserRole viewerRole,
    required String viewerId,
    required String classId,
    String? studentId,
  }) {
    return documents
        .where((document) {
          final hiddenFor = document.data()['hiddenFor'];
          return hiddenFor is! Iterable || !hiddenFor.contains(viewerId);
        })
        .expand((document) => _threadsFromData(document.id, document.data()))
        .where(
          (thread) =>
              thread.participantRole != viewerRole &&
              thread.ownerId == viewerId &&
              thread.classId?.trim().toUpperCase() == classId &&
              _threadMatchesStudent(thread, studentId),
        )
        .toList();
  }

  bool _threadMatchesStudent(ConversationThread thread, String? studentId) {
    if (studentId == null || studentId.trim().isEmpty) return true;
    return thread.studentContext.toUpperCase().endsWith(
      'ID: ${studentId.trim().toUpperCase()}',
    );
  }

  Stream<List<ChatMessage>> watchMessages(String chatId) {
    if (!isAvailable) {
      return Stream.value(MockDataService.messagesForConversation(chatId));
    }
    return _db
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .snapshots()
        .map((snapshot) {
          final messages =
              snapshot.docs
                  .map((doc) => _messageFromData(chatId, doc.id, doc.data()))
                  .toList()
                ..sort(
                  (first, second) => first.sentAt.compareTo(second.sentAt),
                );
          return messages;
        });
  }

  Future<List<ChatMessage>> getMessages(String chatId) async {
    if (!isAvailable) {
      return MockDataService.messagesForConversation(chatId);
    }
    try {
      final snapshot = await _db
          .collection('chats')
          .doc(chatId)
          .collection('messages')
          .get();
      final messages =
          snapshot.docs
              .map((doc) => _messageFromData(chatId, doc.id, doc.data()))
              .toList()
            ..sort((first, second) => first.sentAt.compareTo(second.sentAt));
      return messages;
    } on FirebaseException catch (error) {
      debugPrint('Could not load chat messages from Firestore: $error');
      rethrow;
    }
  }

  Future<AttendanceMarkResult> markPresentToday(
    String studentId, {
    String? classId,
  }) async {
    final normalizedId = studentId.trim().toUpperCase();
    final student = _cachedStudentById(normalizedId);
    if (student == null ||
        (classId != null && student.classId != classId.trim().toUpperCase())) {
      return AttendanceMarkResult.studentNotFound;
    }
    final now = DateTime.now();
    final localExisting = MockDataService.attendanceForStudent(
      normalizedId,
      date: now,
    );
    if (localExisting?.status == AttendanceStatus.present) {
      return AttendanceMarkResult.alreadyPresent;
    }
    final date = DateTime(now.year, now.month, now.day);
    final record = AttendanceRecord(
      studentId: normalizedId,
      classId: student.classId,
      date: date,
      status: AttendanceStatus.present,
      timestamp: now,
      markedBy: isAvailable ? FirebaseAuth.instance.currentUser?.uid : null,
      note: 'Marked present by QR scan',
    );
    if (isAvailable) {
      await _requireTeacherForClass(student.classId);
      final reference = _db
          .collection('attendance_records')
          .doc(_attendanceDocumentId(record));
      await _saveAttendanceWithNotification(
        reference: reference,
        record: record,
        student: student,
      );
      MockDataService.upsertAttendance(record);
      return localExisting == null
          ? AttendanceMarkResult.marked
          : AttendanceMarkResult.updated;
    }
    await saveAttendanceRecord(record);
    return localExisting == null
        ? AttendanceMarkResult.marked
        : AttendanceMarkResult.updated;
  }

  Future<void> saveAttendanceRecord(AttendanceRecord record) async {
    final studentId = record.studentId.trim().toUpperCase();
    final student = _cachedStudentById(studentId);
    final normalizedClassId = (record.classId ?? student?.classId ?? '')
        .trim()
        .toUpperCase();
    if (student == null || student.classId != normalizedClassId) {
      throw StateError('The student does not belong to this class.');
    }
    if (isAvailable) {
      await _requireTeacherForClass(normalizedClassId);
      final normalized = AttendanceRecord(
        studentId: studentId,
        classId: normalizedClassId,
        date: DateTime(record.date.year, record.date.month, record.date.day),
        status: record.status,
        timestamp: DateTime.now(),
        markedBy: FirebaseAuth.instance.currentUser?.uid,
        note: record.note,
      );
      final reference = _db
          .collection('attendance_records')
          .doc(_attendanceDocumentId(normalized));
      try {
        await _saveAttendanceWithNotification(
          reference: reference,
          record: normalized,
          student: student,
        );
      } on FirebaseException catch (error) {
        debugPrint('Could not save attendance to Firestore: $error');
        rethrow;
      }
      MockDataService.upsertAttendance(normalized);
      return;
    }
    MockDataService.upsertAttendance(record);
  }

  Future<void> _saveAttendanceWithNotification({
    required DocumentReference<Map<String, dynamic>> reference,
    required AttendanceRecord record,
    required Student student,
  }) async {
    final batch = _db.batch();
    batch.set(reference, _attendanceToData(record));
    batch.set(
      _db.collection('notifications').doc(),
      _notificationData(
        type: 'attendance',
        title: 'Attendance updated',
        message:
            '${student.name} was marked ${record.status.name} on '
            '${record.date.day}/${record.date.month}/${record.date.year}.',
        studentId: student.id,
        classId: student.classId,
        status: record.status.name,
        isImportant: record.status == AttendanceStatus.absent,
      ),
    );
    await batch.commit();
  }

  Future<void> saveResult(SubjectResult result) async {
    if (result.score < 0 ||
        result.maxScore <= 0 ||
        result.score > result.maxScore) {
      throw StateError('Marks must be between zero and total marks.');
    }
    if (!isAvailable) {
      MockDataService.upsertSubjectResult(result);
      return;
    }
    final classId = result.classId?.trim().toUpperCase();
    if (classId == null || classId.isEmpty) {
      throw StateError('The result must include a class ID.');
    }
    await _requireTeacherForClass(classId);
    try {
      final batch = _db.batch();
      batch.set(
        _db.collection('results').doc(_resultDocumentId(result)),
        _resultToData(result),
      );
      batch.set(
        _db.collection('notifications').doc(),
        _notificationData(
          type: 'result',
          title: 'New ${result.term} result',
          message:
              '${result.subject}: ${result.score.toStringAsFixed(0)} '
              'of ${result.maxScore.toStringAsFixed(0)} marks '
              '(Grade ${result.grade}).',
          studentId: result.studentId.trim().toUpperCase(),
          classId: classId,
        ),
      );
      await batch.commit();
      MockDataService.upsertSubjectResult(result);
    } on FirebaseException catch (error) {
      debugPrint('Could not save result to Firestore: $error');
      rethrow;
    }
  }

  Future<void> saveAnnouncement(Announcement announcement) async {
    if (!isAvailable) return;
    final classId = announcement.classId?.trim().toUpperCase();
    if (classId == null || classId.isEmpty) {
      throw StateError('Announcements must target an assigned class.');
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || announcement.teacherId != uid) {
      throw StateError(
        'Only the assigned teacher can publish this announcement.',
      );
    }
    await _requireTeacherForAnnouncementClass(classId);
    final students = announcement.isPublished
        ? await _db
              .collection('students')
              .where('classId', whereIn: _classIdQueryValues(classId))
              .get()
        : null;
    if (students != null && students.size > 499) {
      throw StateError(
        'This class has too many students to publish notifications atomically.',
      );
    }

    final batch = _db.batch();
    try {
      batch.set(
        _db.collection('announcements').doc(announcement.id),
        _announcementToData(announcement),
      );
      if (students != null) {
        for (final student in students.docs) {
          batch.set(
            _db.collection('notifications').doc(),
            _notificationData(
              type: 'announcement',
              title: announcement.title,
              message: announcement.body,
              studentId: student.id,
              classId: classId,
            ),
          );
        }
      }
      await batch.commit();
    } on FirebaseException catch (error) {
      debugPrint('Could not save announcement to Firestore: $error');
      rethrow;
    }
  }

  Future<void> saveMessage(ChatMessage message) async {
    if (!isAvailable || message.conversationId == null) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || message.senderId != uid) {
      throw StateError('Chat messages must be sent by the signed-in user.');
    }
    try {
      final chat = await _db
          .collection('chats')
          .doc(message.conversationId)
          .get();
      final chatData = chat.data();
      final data = chatData ?? <String, dynamic>{};
      if (!chat.exists || !_chatParticipantIds(data).contains(uid)) {
        throw StateError('This conversation is not available to your account.');
      }
      final expectedRecipient = _chatParticipantIds(
        data,
      ).firstWhere((participantId) => participantId != uid, orElse: () => '');
      if (message.recipientId != expectedRecipient) {
        throw StateError(
          'The message recipient is not part of this conversation.',
        );
      }
      await _db
          .collection('chats')
          .doc(message.conversationId)
          .collection('messages')
          .doc(message.id)
          .set(_messageToData(message));
    } on FirebaseException catch (error) {
      debugPrint('Could not save chat message to Firestore: $error');
      rethrow;
    }
  }

  Future<void> deleteChatMessage({
    required String chatId,
    required String messageId,
    required String userId,
  }) async {
    final uid = isAvailable ? FirebaseAuth.instance.currentUser?.uid : userId;
    if (uid == null || uid != userId) {
      throw StateError('Please sign in with the correct account.');
    }

    if (isAvailable) {
      final chatReference = _db.collection('chats').doc(chatId);
      final chatSnapshot = await chatReference.get();
      final chatData = chatSnapshot.data() ?? <String, dynamic>{};
      if (!chatSnapshot.exists ||
          !_chatParticipantIds(chatData).contains(uid)) {
        throw StateError('This conversation is not available to your account.');
      }

      final messageReference = chatReference
          .collection('messages')
          .doc(messageId);
      final messageSnapshot = await messageReference.get();
      final messageData = messageSnapshot.data();
      if (!messageSnapshot.exists || messageData == null) {
        throw StateError('Message not found.');
      }
      if (_string(messageData, 'senderId', '') != uid) {
        throw StateError('You can only delete your own messages.');
      }
      if (messageData['isDeleted'] == true) return;

      await messageReference.update({
        'isDeleted': true,
        'deletedAt': FieldValue.serverTimestamp(),
        'deletedBy': uid,
        'body': '',
        'message': '',
      });
    }

    final index = MockDataService.chatMessages.indexWhere(
      (message) =>
          message.id == messageId &&
          message.conversationId == chatId &&
          message.senderId == uid,
    );
    if (index == -1) {
      if (!isAvailable) throw StateError('Message not found or not yours.');
    } else {
      MockDataService.chatMessages[index] = MockDataService.chatMessages[index]
          .copyWith(isDeleted: true);
    }
    MockDataService.chatUpdates.value++;
    _notifyDataChanged();
  }

  Future<void> markMessagesRead({
    required String chatId,
    required String recipientId,
  }) async {
    if (!isAvailable) return;
    try {
      final messages = await _db
          .collection('chats')
          .doc(chatId)
          .collection('messages')
          .where('recipientId', isEqualTo: recipientId)
          .get();
      final batch = _db.batch();
      var unreadCount = 0;
      for (final message in messages.docs) {
        if (message.data()['isRead'] != true) {
          batch.update(message.reference, {'isRead': true});
          unreadCount++;
        }
      }
      if (unreadCount > 0) await batch.commit();
    } on FirebaseException catch (error) {
      debugPrint('Could not mark chat messages as read: $error');
      rethrow;
    }
  }

  Future<void> createChat({
    required String id,
    required String parentId,
    required String parentName,
    required String teacherId,
    required String teacherName,
    required String studentId,
    required String studentName,
    required String className,
    required String classId,
  }) async {
    if (isAvailable) {
      await _validateChatParticipants(
        parentId: parentId,
        teacherId: teacherId,
        studentId: studentId,
        classId: classId,
      );
    }
    final chatData = {
      'parentId': parentId,
      'parentName': parentName,
      'teacherId': teacherId,
      'teacherName': teacherName,
      'participants': [parentId, teacherId],
      'studentId': studentId,
      'studentName': studentName,
      'className': className,
      'classId': classId.trim().toUpperCase(),
      'teacherRoleLabel': 'Teacher',
      'hiddenFor': <String>[],
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (!isAvailable) {
      _cacheNewChat(id, chatData);
      return;
    }

    try {
      final reference = _db.collection('chats').doc(id);
      final storedData = await _db.runTransaction<Map<String, dynamic>>((
        transaction,
      ) async {
        final existing = await transaction.get(reference);
        if (existing.exists) {
          final existingData = existing.data() ?? <String, dynamic>{};
          if (existingData['parentId'] != parentId ||
              existingData['teacherId'] != teacherId ||
              existingData['studentId'] != studentId) {
            throw StateError(
              'This conversation ID is already used by another participant pair.',
            );
          }
          return existingData;
        }
        transaction.set(reference, chatData);
        return chatData;
      });
      _cacheNewChat(id, storedData);
    } on FirebaseException catch (error) {
      debugPrint('Could not create chat in Firestore: $error');
      rethrow;
    }
  }

  Future<void> _validateChatParticipants({
    required String parentId,
    required String teacherId,
    required String studentId,
    required String classId,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || (uid != parentId && uid != teacherId)) {
      throw StateError('Only a conversation participant can create this chat.');
    }
    final normalizedStudentId = studentId.trim().toUpperCase();
    final normalizedClassId = classId.trim().toUpperCase();
    final student = await getStudentById(normalizedStudentId);
    if (student == null ||
        student.classId.trim().toUpperCase() != normalizedClassId) {
      throw StateError('The student does not belong to this class.');
    }
    final parent = await getUser(parentId);
    final teacher = await getUser(teacherId);
    if (parent?.role != UserRole.parent ||
        parent?.studentId?.trim().toUpperCase() != normalizedStudentId ||
        parent?.classId?.trim().toUpperCase() != normalizedClassId ||
        teacher?.role != UserRole.teacher ||
        teacher?.classId?.trim().toUpperCase() != normalizedClassId) {
      throw StateError('Chat participants are not linked to this class.');
    }
  }

  void _cacheNewChat(String id, Map<String, dynamic> data) {
    final threads = _threadsFromData(id, data);
    MockDataService.chatConversations
      ..removeWhere((thread) => thread.id == id)
      ..addAll(threads);
    MockDataService.chatUpdates.value++;
  }

  Future<void> _seedCollectionIfEmpty(
    String collectionName,
    Map<String, Map<String, dynamic>> documents,
  ) async {
    final collection = _db.collection(collectionName);
    try {
      final existing = await collection.limit(1).get();
      if (existing.docs.isNotEmpty || documents.isEmpty) return;
      final batch = _db.batch();
      for (final entry in documents.entries) {
        batch.set(collection.doc(entry.key), entry.value);
      }
      await batch.commit();
    } on FirebaseException catch (error) {
      debugPrint('Could not seed $collectionName: $error');
    }
  }

  Future<void> _seedChatsIfNeeded() async {
    final chats = _db.collection('chats');
    try {
      final existing = await chats.limit(1).get();
      if (existing.docs.isNotEmpty) return;
      final batch = _db.batch();
      final chatData = _seedChatData();
      for (final entry in chatData.entries) {
        batch.set(chats.doc(entry.key), entry.value);
      }
      for (final message in MockDataService.chatMessages) {
        final chatId = message.conversationId;
        if (chatId == null) continue;
        batch.set(
          chats.doc(chatId).collection('messages').doc(message.id),
          _messageToData(message),
        );
      }
      await batch.commit();
    } on FirebaseException catch (error) {
      debugPrint('Could not seed chats: $error');
    }
  }

  void _cacheUsers(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final profiles = snapshot.docs
        .map((doc) => _userFromData(doc.id, doc.data()))
        .whereType<UserProfile>()
        .toList();
    MockDataService.userProfiles
      ..clear()
      ..addAll(profiles);
    if (_chatQueryDocuments.isNotEmpty &&
        _readyChatQuerySources.containsAll(_chatQuerySources)) {
      _cacheChats();
    } else {
      _notifyDataChanged();
    }
  }

  void _cacheStudents(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final students = snapshot.docs
        .map((doc) => _studentFromData(doc.id, doc.data()))
        .toList();
    MockDataService.students
      ..clear()
      ..addAll(students);
    final demoStudent = _cachedStudentById(MockDataService.student.id);
    if (demoStudent != null) {
      MockDataService.student = demoStudent;
    }
    MockDataService.refreshStudentMetrics();
    if (_chatQueryDocuments.isNotEmpty &&
        _readyChatQuerySources.containsAll(_chatQuerySources)) {
      _cacheChats();
    } else {
      _notifyDataChanged();
    }
  }

  void _cacheAttendance(QuerySnapshot<Map<String, dynamic>> snapshot) {
    MockDataService.attendanceRecords
      ..clear()
      ..addAll(
        snapshot.docs.map((doc) => _attendanceFromData(doc.id, doc.data())),
      );
    MockDataService.refreshStudentMetrics();
    _notifyDataChanged();
  }

  void _cacheResults(QuerySnapshot<Map<String, dynamic>> snapshot) {
    MockDataService.subjectResults
      ..clear()
      ..addAll(snapshot.docs.map((doc) => _resultFromData(doc.id, doc.data())));
    MockDataService.refreshStudentMetrics();
    _notifyDataChanged();
  }

  void _cacheAnnouncements(QuerySnapshot<Map<String, dynamic>> snapshot) {
    MockDataService.announcements
      ..clear()
      ..addAll(
        snapshot.docs.map((doc) => _announcementFromData(doc.id, doc.data())),
      );
    _notifyDataChanged();
  }

  void _cacheChats() {
    final documents = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    for (final sourceDocuments in _chatQueryDocuments.values) {
      documents.addAll(sourceDocuments);
    }
    final viewer = _listeningProfile;
    MockDataService.chatConversations
      ..clear()
      ..addAll(
        documents.values
            .where((doc) {
              final hiddenFor = doc.data()['hiddenFor'];
              return viewer == null ||
                  hiddenFor is! Iterable ||
                  !hiddenFor.contains(viewer.id);
            })
            .expand((doc) => _threadsFromData(doc.id, doc.data()))
            .where(
              (thread) =>
                  viewer == null ||
                  (thread.participantRole != viewer.role &&
                      thread.ownerId == viewer.id),
            ),
      );
    final activeChatIds = documents.keys.toSet();
    for (final entry in _messageSubscriptions.entries.toList()) {
      if (!activeChatIds.contains(entry.key)) {
        unawaited(entry.value.cancel());
        _messageSubscriptions.remove(entry.key);
        _setCollectionStatus(
          'chat_messages_${entry.key}',
          FirestoreCollectionStatus.ready,
        );
      }
    }
    for (final chatId in activeChatIds) {
      _messageSubscriptions.putIfAbsent(chatId, () {
        _setCollectionStatus(
          'chat_messages_$chatId',
          FirestoreCollectionStatus.loading,
        );
        return _db
            .collection('chats')
            .doc(chatId)
            .collection('messages')
            .snapshots()
            .listen(
              (messages) => _cacheMessages(chatId, messages),
              onError: (Object error) {
                _setCollectionStatus(
                  'chat_messages_$chatId',
                  FirestoreCollectionStatus.error,
                );
                _logStreamError('chats/$chatId/messages', error);
              },
            );
      });
    }
    MockDataService.chatUpdates.value++;
    _notifyDataChanged();
  }

  void _cacheMessages(
    String chatId,
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    _setCollectionStatus(
      'chat_messages_$chatId',
      FirestoreCollectionStatus.ready,
    );
    MockDataService.chatMessages.removeWhere(
      (message) => message.conversationId == chatId,
    );
    MockDataService.chatMessages.addAll(
      snapshot.docs.map((doc) => _messageFromData(chatId, doc.id, doc.data())),
    );
    MockDataService.chatUpdates.value++;
    _notifyDataChanged();
  }

  void _notifyDataChanged() {
    dataRevision.value++;
    MockDataService.notifyDataUpdated();
  }

  void _logStreamError(String collectionName, Object error) {
    debugPrint('Firestore stream error for $collectionName: $error');
  }

  Future<void> _requireTeacherForClass(String classId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in before saving class data.');
    final token = await user.getIdTokenResult();
    if (token.claims?['admin'] == true) return;
    final profile = await getUser(user.uid);
    if (profile == null ||
        profile.role != UserRole.teacher ||
        profile.classId?.toUpperCase() != classId.toUpperCase()) {
      throw StateError('Only the assigned teacher can update this class.');
    }
  }

  Future<void> _requireTeacherForAnnouncementClass(String classId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in before saving announcements.');
    final token = await user.getIdTokenResult();
    if (token.claims?['admin'] == true) return;

    final profile = await getUser(user.uid);
    final normalizedClassId = classId.trim().toUpperCase();
    if (profile == null ||
        profile.role != UserRole.teacher ||
        profile.classId?.trim().toUpperCase() != normalizedClassId) {
      throw StateError(
        'Only the teacher assigned to this class can publish announcements.',
      );
    }
  }

  UserProfile? _userFromData(String id, Map<String, dynamic> data) {
    final role = _readRole(data['role']);
    if (role == null) return null;
    final rawClassIds = data['classIds'];
    final classIds = rawClassIds is Iterable
        ? rawClassIds
              .whereType<String>()
              .map((classId) => classId.trim().toUpperCase())
              .where((classId) => classId.isNotEmpty)
              .toSet()
              .toList()
        : const <String>[];
    return UserProfile(
      id: id,
      name: _string(data, 'name', 'ParentBridge user'),
      email: _string(data, 'email', ''),
      role: role,
      title: _string(
        data,
        'title',
        role == UserRole.parent ? 'Parent' : 'Teacher',
      ),
      phone: data['phone'] is String ? data['phone'] as String : null,
      studentId: data['studentId'] is String
          ? data['studentId'] as String
          : null,
      classId: data['classId'] is String
          ? (data['classId'] as String).trim().toUpperCase()
          : null,
      facultyId: data['facultyId'] is String
          ? (data['facultyId'] as String).trim()
          : null,
      classIds: classIds,
      approvalStatus: _string(data, 'approvalStatus', 'approved'),
    );
  }

  Student _studentFromData(String id, Map<String, dynamic> data) {
    final classParts = _classParts(data['classId']);
    return Student(
      id: id,
      name: _string(data, 'name', 'Student'),
      grade: classParts?.$1 ?? _int(data, 'grade', 0),
      section: classParts?.$2 ?? _string(data, 'section', ''),
      rollNumber: _string(data, 'rollNumber', '00'),
      parentId: _string(data, 'parentId', ''),
      attendancePercentage: _double(data, 'attendancePercentage', 0),
      averageScore: _double(data, 'averageScore', 0),
      gradeLabel: _string(data, 'gradeLabel', '—'),
    );
  }

  AttendanceRecord _attendanceFromData(String id, Map<String, dynamic> data) {
    final rawStatus = data['status'];
    final status = AttendanceStatus.values.where(
      (candidate) => candidate.name == rawStatus,
    );
    return AttendanceRecord(
      studentId: _string(data, 'studentId', id.split('_').first),
      date: _dateTime(data['date']),
      status: status.isEmpty
          ? (data['isPresent'] == true
                ? AttendanceStatus.present
                : AttendanceStatus.absent)
          : status.first,
      isPresent: data['isPresent'] == true,
      classId: data['classId'] is String
          ? (data['classId'] as String).toUpperCase()
          : null,
      timestamp: data['timestamp'] == null
          ? null
          : _dateTime(data['timestamp']),
      markedBy: data['markedBy'] is String ? data['markedBy'] as String : null,
      note: data['note'] is String ? data['note'] as String : null,
    );
  }

  AppNotification _notificationFromData(String id, Map<String, dynamic> data) {
    final type = _string(data, 'type', 'update');
    final category = switch (type) {
      'attendance' => 'Attendance',
      'result' => 'Exam Results',
      'announcement' => 'Announcements',
      _ => 'Updates',
    };
    return AppNotification(
      id: id,
      title: _string(data, 'title', 'School update'),
      message: _string(data, 'message', ''),
      createdAt: _dateTime(data['createdAt']),
      category: category,
      isRead: data['isRead'] == true,
      isImportant: data['isImportant'] == true,
    );
  }

  SubjectResult _resultFromData(String id, Map<String, dynamic> data) {
    final score = _double(data, 'marks', _double(data, 'score', 0));
    final maxScore = _double(
      data,
      'totalMarks',
      _double(data, 'maxScore', 100),
    );
    return SubjectResult(
      studentId: _string(data, 'studentId', ''),
      subject: _string(data, 'subject', 'Unknown'),
      score: score,
      maxScore: maxScore,
      grade: _string(data, 'grade', MockDataService.gradeForScore(score)),
      term: _string(data, 'term', 'Term 1'),
      classId: data['classId'] is String
          ? (data['classId'] as String).toUpperCase()
          : null,
      assessmentName: _string(
        data,
        'assessmentName',
        _string(data, 'term', 'Term 1'),
      ),
      timestamp: data['timestamp'] == null
          ? null
          : _dateTime(data['timestamp']),
    );
  }

  Announcement _announcementFromData(String id, Map<String, dynamic> data) {
    return Announcement(
      id: id,
      title: _string(data, 'title', ''),
      body: _string(data, 'description', _string(data, 'body', '')),
      publishedAt: _dateTime(data['timestamp'] ?? data['publishedAt']),
      audience: _string(data, 'audience', 'All families'),
      category: _string(data, 'category', 'Events'),
      author: data['author'] is String ? data['author'] as String : null,
      isPublished: data['isPublished'] != false,
      classId: data['classId'] is String
          ? (data['classId'] as String).trim().toUpperCase()
          : null,
      teacherId: data['teacherId'] is String
          ? data['teacherId'] as String
          : null,
    );
  }

  ChatMessage _messageFromData(
    String chatId,
    String id,
    Map<String, dynamic> data,
  ) {
    return ChatMessage(
      id: id,
      conversationId: chatId,
      senderId: _string(data, 'senderId', ''),
      recipientId: _string(
        data,
        'receiverId',
        _string(data, 'recipientId', ''),
      ),
      body: _string(data, 'message', _string(data, 'body', '')),
      sentAt: _dateTime(data['timestamp'] ?? data['sentAt']),
      isRead: data['isRead'] == true,
      isDeleted: data['isDeleted'] == true,
    );
  }

  List<ConversationThread> _threadsFromData(
    String id,
    Map<String, dynamic> data,
  ) {
    final participantIds = _chatParticipantIds(data);
    var parentId = _string(data, 'parentId', '').trim();
    var teacherId = _string(data, 'teacherId', '').trim();
    for (final participantId in participantIds) {
      final profile = _userProfileById(participantId);
      if (profile?.role == UserRole.parent && parentId.isEmpty) {
        parentId = participantId;
      } else if (profile?.role == UserRole.teacher && teacherId.isEmpty) {
        teacherId = participantId;
      }
    }
    final currentProfile = _listeningProfile;
    if (currentProfile != null && participantIds.contains(currentProfile.id)) {
      if (currentProfile.role == UserRole.parent && parentId.isEmpty) {
        parentId = currentProfile.id;
      } else if (currentProfile.role == UserRole.teacher && teacherId.isEmpty) {
        teacherId = currentProfile.id;
      }
    }
    if (parentId.isEmpty && teacherId.isNotEmpty) {
      parentId = participantIds.firstWhere(
        (participantId) => participantId != teacherId,
        orElse: () => '',
      );
    }
    if (teacherId.isEmpty && parentId.isNotEmpty) {
      teacherId = participantIds.firstWhere(
        (participantId) => participantId != parentId,
        orElse: () => '',
      );
    }
    if (parentId.isEmpty || teacherId.isEmpty) return const [];

    final parentProfile = _userProfileById(parentId);
    final teacherProfile = _userProfileById(teacherId);
    final studentId = _string(
      data,
      'studentId',
      parentProfile?.studentId ?? '',
    ).trim().toUpperCase();
    final student = _cachedStudentById(studentId);
    final studentName = _nonEmptyString(
      data['studentName'],
      student?.name ?? 'Student',
    );
    final classId = _nonEmptyString(
      data['classId'],
      student?.classId ?? currentProfile?.classId ?? '',
    ).trim().toUpperCase();
    final className = _nonEmptyString(
      data['className'],
      student?.className ?? classId,
    );
    final parentName = _chatParticipantName(
      data,
      parentId,
      'parentName',
      parentProfile?.name ?? 'Parent',
    );
    final teacherName = _chatParticipantName(
      data,
      teacherId,
      'teacherName',
      teacherProfile?.name ?? 'Teacher',
    );
    final context = '$studentName · $className · ID: $studentId';
    return [
      ConversationThread(
        id: id,
        participantId: teacherId,
        participantName: teacherName,
        participantRole: UserRole.teacher,
        roleLabel: _nonEmptyString(
          data['teacherRoleLabel'],
          teacherProfile?.title ?? 'Teacher',
        ),
        studentContext: context,
        ownerId: parentId,
        classId: classId,
      ),
      ConversationThread(
        id: id,
        participantId: parentId,
        participantName: parentName,
        participantRole: UserRole.parent,
        roleLabel: 'Parent',
        studentContext: context,
        ownerId: teacherId,
        classId: classId,
      ),
    ];
  }

  List<String> _chatParticipantIds(Map<String, dynamic> data) {
    final ids = <String>{};
    for (final key in ['parentId', 'teacherId']) {
      final value = data[key];
      if (value is String && value.trim().isNotEmpty) ids.add(value.trim());
    }
    final participants = data['participants'];
    if (participants is Iterable) {
      for (final participant in participants) {
        if (participant is String && participant.trim().isNotEmpty) {
          ids.add(participant.trim());
        } else if (participant is Map) {
          final participantId =
              participant['uid'] ?? participant['userId'] ?? participant['id'];
          if (participantId is String && participantId.trim().isNotEmpty) {
            ids.add(participantId.trim());
          }
        }
      }
    }
    return ids.toList();
  }

  UserProfile? _userProfileById(String id) {
    if (_listeningProfile?.id == id) return _listeningProfile;
    for (final profile in MockDataService.userProfiles) {
      if (profile.id == id) return profile;
    }
    return null;
  }

  String _chatParticipantName(
    Map<String, dynamic> data,
    String userId,
    String nameField,
    String fallback,
  ) {
    final directName = data[nameField];
    if (directName is String && directName.trim().isNotEmpty) {
      return directName.trim();
    }
    final participantNames = data['participantNames'];
    if (participantNames is Map && participantNames[userId] is String) {
      final name = (participantNames[userId] as String).trim();
      if (name.isNotEmpty) return name;
    }
    final participants = data['participants'];
    if (participants is Iterable) {
      for (final participant in participants) {
        if (participant is! Map) continue;
        final participantId =
            participant['uid'] ?? participant['userId'] ?? participant['id'];
        final name = participant['name'];
        if (participantId == userId &&
            name is String &&
            name.trim().isNotEmpty) {
          return name.trim();
        }
      }
    }
    return fallback;
  }

  String _nonEmptyString(Object? value, String fallback) {
    return value is String && value.trim().isNotEmpty ? value.trim() : fallback;
  }

  Map<String, dynamic> _userToData(UserProfile profile) {
    return {
      'name': profile.name,
      'email': profile.email,
      'role': profile.role.name,
      'title': profile.title,
      if (profile.role == UserRole.teacher)
        'approvalStatus': profile.approvalStatus,
      if (profile.role == UserRole.teacher && profile.facultyId != null)
        'facultyId': profile.facultyId,
      if (profile.role == UserRole.teacher && profile.classIds.isNotEmpty)
        'classIds': profile.teacherClassIds,
      if (profile.role == UserRole.parent && profile.studentId != null)
        'studentId': profile.studentId,
      if (profile.classId != null) 'classId': profile.classId,
    };
  }

  Map<String, dynamic> _studentToData(Student student) {
    return {
      'id': student.id,
      'name': student.name,
      'classId': student.classId,
      'grade': student.grade,
      'section': student.section,
      'rollNumber': student.rollNumber,
      'parentId': student.parentId,
      'attendancePercentage': student.attendancePercentage,
      'averageScore': student.averageScore,
      'gradeLabel': student.gradeLabel,
    };
  }

  Map<String, dynamic> _attendanceToData(AttendanceRecord record) {
    final dateKey =
        '${record.date.year.toString().padLeft(4, '0')}-'
        '${record.date.month.toString().padLeft(2, '0')}-'
        '${record.date.day.toString().padLeft(2, '0')}';
    return {
      'studentId': record.studentId,
      'classId':
          record.classId ?? _cachedStudentById(record.studentId)?.classId,
      'date': DateTime(record.date.year, record.date.month, record.date.day),
      'dateKey': dateKey,
      'status': record.status.name,
      'isPresent': record.isPresent,
      'timestamp': FieldValue.serverTimestamp(),
      'markedBy': ?record.markedBy,
      'note': ?record.note,
    };
  }

  Map<String, dynamic> _notificationData({
    required String type,
    required String title,
    required String message,
    required String studentId,
    required String classId,
    String? status,
    bool isImportant = false,
  }) {
    return {
      'type': type,
      'title': title,
      'message': message,
      'studentId': studentId.trim().toUpperCase(),
      'classId': classId.trim().toUpperCase(),
      'status': ?status,
      'isRead': false,
      'isImportant': isImportant,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> _resultToData(SubjectResult result) {
    return {
      'studentId': result.studentId,
      'classId':
          result.classId ?? _cachedStudentById(result.studentId)?.classId,
      'subject': result.subject,
      'marks': result.marks,
      'totalMarks': result.totalMarks,
      'score': result.score,
      'maxScore': result.maxScore,
      'grade': result.grade,
      'term': result.term,
      'assessmentName': result.effectiveAssessmentName,
      'timestamp': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> _announcementToData(Announcement announcement) {
    return {
      'title': announcement.title,
      'body': announcement.body,
      'description': announcement.description,
      'publishedAt': announcement.publishedAt,
      'timestamp': announcement.publishedAt,
      'audience': announcement.audience,
      'category': announcement.category,
      'author': announcement.author,
      'teacherId': announcement.teacherId,
      'isPublished': announcement.isPublished,
      if (announcement.classId != null)
        'classId': announcement.classId!.trim().toUpperCase(),
    };
  }

  Map<String, dynamic> _messageToData(ChatMessage message) {
    return {
      'conversationId': message.conversationId,
      'senderId': message.senderId,
      'recipientId': message.recipientId,
      'receiverId': message.receiverId,
      'body': message.body,
      'message': message.message,
      'sentAt': message.sentAt,
      'timestamp': message.timestamp,
      'isRead': message.isRead,
      'isDeleted': message.isDeleted,
    };
  }

  Map<String, Map<String, dynamic>> _seedChatData() {
    return {
      'thread-sarah-ahmed': {
        'parentId': MockDataService.parent.id,
        'parentName': MockDataService.parent.name,
        'teacherId': MockDataService.teacher.id,
        'teacherName': MockDataService.teacher.name,
        'studentId': 'BSE-001',
        'studentName': 'Ahmed Ali',
        'className': 'Grade 8-A',
        'classId': '8-A',
        'teacherRoleLabel': 'Class Teacher',
      },
      'thread-sarah-science': {
        'parentId': MockDataService.parent.id,
        'parentName': MockDataService.parent.name,
        'teacherId': 'faculty-science-014',
        'teacherName': 'Ms. Sana Raza',
        'studentId': 'BSE-001',
        'studentName': 'Ahmed Ali',
        'className': 'Grade 8-A',
        'classId': '8-A',
        'teacherRoleLabel': 'Science Teacher',
      },
      'thread-aisha-parent': {
        'parentId': 'parent-002',
        'parentName': 'Aisha Khan',
        'teacherId': MockDataService.teacher.id,
        'teacherName': MockDataService.teacher.name,
        'studentId': 'BSE-002',
        'studentName': 'Bilal Ahmed',
        'className': 'Grade 8-A',
        'classId': '8-A',
        'teacherRoleLabel': 'Class Teacher',
      },
    };
  }

  String _attendanceDocumentId(AttendanceRecord record) {
    final date = record.date;
    final dateKey =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    return '${record.studentId}_$dateKey';
  }

  String _resultDocumentId(SubjectResult result) {
    final normalized = '${result.studentId}_${result.term}_${result.subject}'
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return normalized;
  }

  String _string(Map<String, dynamic> data, String key, String fallback) {
    final value = data[key];
    return value is String ? value : fallback;
  }

  int _int(Map<String, dynamic> data, String key, int fallback) {
    final value = data[key];
    return value is num ? value.toInt() : fallback;
  }

  double _double(Map<String, dynamic> data, String key, double fallback) {
    final value = data[key];
    return value is num ? value.toDouble() : fallback;
  }

  DateTime _dateTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  (int, String)? _classParts(Object? value) {
    if (value is! String) return null;
    final match = RegExp(
      r'^(\d{1,2})-([A-Z])$',
      caseSensitive: false,
    ).firstMatch(value.trim());
    if (match == null) return null;
    return (int.parse(match.group(1)!), match.group(2)!.toUpperCase());
  }

  UserRole? _readRole(Object? role) {
    if (role == UserRole.parent.name) return UserRole.parent;
    if (role == UserRole.teacher.name) return UserRole.teacher;
    return null;
  }
}
