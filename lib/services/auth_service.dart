import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/student.dart';
import '../models/user_profile.dart';
import '../models/user_role.dart';
import 'firestore_service.dart';
import 'mock_data_service.dart';

class AuthService {
  AuthService._();

  static bool _firebaseAvailable = false;
  static UserProfile? currentProfile;

  static String? get teacherClassId {
    final profile = currentProfile;
    if (profile == null) return MockDataService.teacher.classId;
    if (profile.role != UserRole.teacher) return null;
    final classIds = profile.teacherClassIds;
    return classIds.isEmpty ? null : classIds.first;
  }

  static String? get currentClassId {
    final profile = currentProfile;
    if (profile == null) return null;
    if (profile.role == UserRole.teacher) return teacherClassId;
    final classId = profile.classId?.trim().toUpperCase();
    if (classId != null && classId.isNotEmpty) return classId;
    return currentStudent?.classId.trim().toUpperCase();
  }

  static String get linkedStudentId {
    final profile = currentProfile;
    if (profile == null) return MockDataService.student.id;
    if (profile.role != UserRole.parent) return '';

    final studentId = profile.studentId?.trim().toUpperCase() ?? '';

    return RegExp(r'^[A-Z0-9][A-Z0-9_-]*$').hasMatch(studentId)
        ? studentId
        : '';
  }

  static Student? get currentStudent {
    if (currentProfile == null) return MockDataService.student;
    if (currentProfile?.role != UserRole.parent) return null;

    final studentId = linkedStudentId;
    if (studentId.isEmpty) return null;

    for (final student in MockDataService.students) {
      if (student.id.toUpperCase() == studentId) return student;
    }

    return null;
  }

  static String get missingStudentMessage {
    final studentId = currentProfile?.studentId?.trim().toUpperCase() ?? '';

    return 'No student record found for ID: '
        '${studentId.isEmpty ? '(not assigned)' : studentId}';
  }

  static void configure({required bool firebaseAvailable}) {
    _firebaseAvailable = firebaseAvailable;
  }

  static Future<UserProfile?> restoreSession() async {
    if (!_firebaseAvailable) return null;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    try {
      final profile = await FirestoreService.instance.getUser(user.uid);
      if (profile == null) return null;

      await FirestoreService.instance.ensureTeacherClassAssignment(profile);
      _rememberProfile(profile);
      await _loadLinkedStudent(profile);

      FirestoreService.instance.startListening(currentProfile ?? profile);

      return currentProfile ?? profile;
    } on FirebaseException catch (error) {
      debugPrint('Could not restore the signed-in profile: $error');
      return null;
    } on StateError catch (error) {
      debugPrint('Could not restore the signed-in profile: $error');
      await FirebaseAuth.instance.signOut();
      FirestoreService.instance.stopListening();
      currentProfile = null;
      return null;
    }
  }

  static Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    if (!_firebaseAvailable) return _signInDemo(email, password);

    final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final firebaseUser = credential.user;

    if (firebaseUser == null) {
      throw FirebaseAuthException(
        code: 'missing-user',
        message: 'Firebase Authentication returned no user.',
      );
    }

    final uid = firebaseUser.uid;

    UserProfile? profile;

    try {
      profile = await FirestoreService.instance.getUser(uid);
    } catch (_) {
      await FirebaseAuth.instance.signOut();
      rethrow;
    }

    if (profile == null) {
      await FirebaseAuth.instance.signOut();

      throw FirebaseAuthException(
        code: 'missing-role',
        message: 'This account has no ParentBridge role profile.',
      );
    }

    try {
      await FirestoreService.instance.ensureTeacherClassAssignment(profile);
    } catch (_) {
      await FirebaseAuth.instance.signOut();
      rethrow;
    }
    _rememberProfile(profile);
    try {
      await _loadLinkedStudent(profile);
    } catch (_) {
      await FirebaseAuth.instance.signOut();
      FirestoreService.instance.stopListening();
      currentProfile = null;
      rethrow;
    }

    FirestoreService.instance.startListening(currentProfile ?? profile);

    return currentProfile ?? profile;
  }

  static Future<UserProfile> createAccount({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? studentId,
    String? rollNumber,
    String? classId,
    String? facultyId,
  }) async {
    if (!_firebaseAvailable) {
      throw FirebaseAuthException(
        code: 'firebase-unavailable',
        message: 'Firebase is not configured. Use a demo account until Firebase setup is complete.',
      );
    }

    final normalizedName = name.trim();
    final normalizedEmail = email.trim().toLowerCase();
    final normalizedStudentId = studentId?.trim().toUpperCase();
    final normalizedRollNumber = rollNumber?.trim().toUpperCase();
    final normalizedClassId = classId?.trim().toUpperCase();
    final normalizedFacultyId = facultyId?.trim().toUpperCase();
    Student? linkedStudent;

    if (normalizedName.isEmpty) {
      throw StateError('Enter your full name.');
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedEmail)) {
      throw StateError('Enter a valid email address.');
    }

    if (password.length < 6) {
      throw StateError('Use a password with at least 6 characters.');
    }

    if (role == UserRole.parent) {
      if (normalizedStudentId == null || normalizedStudentId.isEmpty) {
        throw StateError('Enter the linked student ID.');
      }

      if (normalizedRollNumber == null || normalizedRollNumber.isEmpty) {
        throw StateError('Enter the linked student roll number.');
      }
    } else {
      if (normalizedFacultyId == null ||
          !RegExp(r'^TCH\d{3,}$').hasMatch(normalizedFacultyId)) {
        throw StateError('Enter a valid Faculty ID, such as TCH001.');
      }

      if (normalizedClassId == null ||
          !RegExp(r'^[A-Z0-9][A-Z0-9_-]*$').hasMatch(normalizedClassId)) {
        throw StateError(
          'Enter a class ID using letters, numbers, hyphens, or underscores.',
        );
      }
    }

    final credential = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(
          email: normalizedEmail,
          password: password,
        );

    final firebaseUser = credential.user;

    if (firebaseUser == null) {
      throw FirebaseAuthException(
        code: 'missing-user',
        message: 'Firebase Authentication returned no user.',
      );
    }

    final uid = firebaseUser.uid;

    try {
      linkedStudent = await FirestoreService.instance.createUserWithClaims(
        uid: uid,
        name: normalizedName,
        email: normalizedEmail,
        role: role,
        studentId: normalizedStudentId,
        rollNumber: normalizedRollNumber,
        classId: role == UserRole.teacher ? normalizedClassId : null,
        facultyId: role == UserRole.teacher ? normalizedFacultyId : null,
      );

      if (role == UserRole.parent) {
        await FirestoreService.instance.finishParentLink(uid: uid);
      }
    } catch (error, stackTrace) {
      Object? cleanupError;
      try {
        await FirestoreService.instance.rollbackAccountClaims(
          uid: uid,
          facultyId: normalizedFacultyId,
          classId: normalizedClassId,
          studentId: normalizedStudentId,
        );
      } catch (error) {
        cleanupError = error;
        debugPrint('Could not roll back account claims: $error');
      }

      try {
        await firebaseUser.delete();
      } catch (error) {
        cleanupError ??= error;
        debugPrint('Could not remove incomplete Firebase account: $error');
      }

      try {
        await FirebaseAuth.instance.signOut();
      } catch (error) {
        cleanupError ??= error;
        debugPrint('Could not sign out after failed signup: $error');
      }

      if (cleanupError != null) {
        throw StateError(
          'Sign-up failed and automatic cleanup was incomplete. '
          'Please contact support. Cleanup error: $cleanupError',
        );
      }
      Error.throwWithStackTrace(error, stackTrace);
    }

    final profile = UserProfile(
      id: uid,
      name: normalizedName,
      email: normalizedEmail,
      role: role,
      title: role == UserRole.parent
          ? 'Parent'
          : 'Teacher · $normalizedClassId',
      studentId: normalizedStudentId,
      classId: role == UserRole.parent
          ? linkedStudent!.classId
          : normalizedClassId,
      facultyId: role == UserRole.teacher ? normalizedFacultyId : null,
      classIds: role == UserRole.teacher ? [normalizedClassId!] : const [],
      approvalStatus: 'approved',
    );

    // Keep Teacher logged in after successful signup.
    if (role == UserRole.teacher) {
      _rememberProfile(profile);

      FirestoreService.instance.startListening(currentProfile ?? profile);

      return profile;
    }

    // Keep the linked student available to parent screens.
    _rememberProfile(profile);

    await _loadLinkedStudent(profile, knownStudent: linkedStudent);

    FirestoreService.instance.startListening(currentProfile ?? profile);

    return currentProfile ?? profile;
  }

  static Future<void> _loadLinkedStudent(
    UserProfile profile, {
    Student? knownStudent,
  }) async {
    if (profile.role != UserRole.parent) return;

    final studentId = profile.studentId?.trim().toUpperCase();

    if (studentId == null || studentId.isEmpty) return;

    final student =
        knownStudent ??
        await FirestoreService.instance.getLinkedStudentForParent(
          uid: profile.id,
          studentId: studentId,
        );

    if (student == null) return;

    MockDataService.students.removeWhere((item) => item.id == student.id);

    MockDataService.students.add(student);

    if (student.id == MockDataService.student.id) {
      MockDataService.student = student;
    }

    if (profile.classId?.trim().toUpperCase() !=
        student.classId.trim().toUpperCase()) {
      final linkedProfile = profile.copyWith(classId: student.classId);

      currentProfile = linkedProfile;

      final index = MockDataService.userProfiles.indexWhere(
        (item) => item.id == profile.id,
      );

      if (index >= 0) {
        MockDataService.userProfiles[index] = linkedProfile;
      }
    }

    MockDataService.notifyDataUpdated();
  }

  static void _rememberProfile(UserProfile profile) {
    currentProfile = profile;

    final existingIndex = MockDataService.userProfiles.indexWhere(
      (item) => item.id == profile.id,
    );

    if (existingIndex == -1) {
      MockDataService.userProfiles.add(profile);
    } else {
      MockDataService.userProfiles[existingIndex] = profile;
    }
  }

  static void useDemoAccount(UserRole role) {
    FirestoreService.instance.stopListening();

    MockDataService.restoreDemoData();

    currentProfile = role == UserRole.parent
        ? MockDataService.parent
        : MockDataService.teacher;
  }

  static Future<void> signOut() async {
    FirestoreService.instance.stopListening();

    MockDataService.restoreDemoData();

    if (_firebaseAvailable) {
      await FirebaseAuth.instance.signOut();
    }

    currentProfile = null;
  }

  static UserProfile _signInDemo(String email, String password) {
    final normalizedEmail = email.trim().toLowerCase();

    if (normalizedEmail == MockDataService.parent.email.toLowerCase() &&
        password == 'Parent@123') {
      useDemoAccount(UserRole.parent);
      return MockDataService.parent;
    }

    if (normalizedEmail == MockDataService.teacher.email.toLowerCase() &&
        password == 'Teacher@123') {
      useDemoAccount(UserRole.teacher);
      return MockDataService.teacher;
    }

    throw FirebaseAuthException(
      code: 'firebase-unavailable',
      message: 'Firebase is not configured. Sign in with a demo account while offline.',
    );
  }
}
