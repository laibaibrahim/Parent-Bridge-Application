# ParentBridge

ParentBridge is a Flutter parent/teacher school communication app backed by
Firebase Authentication and Cloud Firestore.

## Firebase setup

1. Configure Firebase for the Flutter platforms with FlutterFire, enable the
   Email/Password sign-in provider, and deploy the rules:

   ```sh
   firebase deploy --only firestore:rules
   ```

2. Before teacher signup, manually create trusted records in
   `faculty_verification`. Use the uppercase Faculty ID as the document ID, for
   example:

   ```text
   faculty_verification/TCH001
   {
     "facultyId": "TCH001",
     "name": "Ayesha Khan",
     "classIds": ["10-B"],
     "isActive": true
   }
   ```

   Teachers enter their Faculty ID and one assigned class during signup. The
   app verifies the active record, creates `users/{firebaseUid}` with the
   verified `facultyId` and full `classIds`, and marks the profile approved.
   The selected `classId` is retained as the primary class for existing
   features. Signup requires class IDs from `1-A` through `10-C`.
   The rules permit exact-document reads from `faculty_verification` so signup
   can verify a record before creating an account; listing and editing records
   remain admin-only.
3. Parent self-registration verifies the student ID and roll number against
   `students/{studentId}`. The user profile is then linked to that student's
   class. Admins may also provision parent profiles directly.
4. An administrator may set the Firebase custom claim `admin: true` using a
   trusted Admin SDK environment. Admin claims can seed empty collections with
   `seedInitialDataIfNeeded()` and manage teacher profiles.

`firebase.json` points the Firebase CLI at [`firestore.rules`](./firestore.rules).
The rules restrict student, attendance, result, announcement, and chat access
to the assigned class, the linked student, or the chat participants.

## Firestore data flow

After authentication, live listeners are started with the user's profile and
query only that user's class, linked student, and chats. Empty snapshots clear
stale in-memory data. Firestore's local cache supports offline reads and queued
writes; cloud failures are surfaced in the affected screens without replacing
real data with demo fixtures. Demo data remains available through the login
screen's demo-account helpers.

Attendance records use `studentId_YYYY-MM-DD` document IDs and can be updated
between Present, Absent, and Late. Result documents are upserted by student,
term, and subject. Chat messages are ordered by timestamp in each participant
chat's `messages` subcollection.

## Validation

```sh
flutter analyze
flutter test
```
