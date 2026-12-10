import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Turns exceptions into short messages that are safe to show users.
String friendlyError(Object error) {
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-email':
        return 'That email address is not valid.';
      case 'user-disabled':
        return 'This account has been suspended. Contact support for help.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account already exists for that email. Try signing in.';
      case 'weak-password':
        return 'Choose a stronger password (8+ characters, letters and numbers).';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a few minutes and try again.';
      case 'network-request-failed':
        return 'No internet connection. Check your connection and try again.';
      case 'requires-recent-login':
        return 'For security, please sign in again and retry.';
      default:
        return error.message ?? 'Something went wrong. Please try again.';
    }
  }
  if (error is FirebaseFunctionsException) {
    if (error.code == 'unavailable' || error.code == 'deadline-exceeded') {
      return 'The service is unavailable right now. Please try again.';
    }
    return error.message ?? 'Something went wrong. Please try again.';
  }
  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return "You don't have permission to do that.";
      case 'unavailable':
        return 'No internet connection. Check your connection and try again.';
      case 'not-found':
      case 'object-not-found':
        return 'That item no longer exists.';
      case 'unauthenticated':
      case 'unauthorized':
        return 'Please sign in and try again.';
      case 'quota-exceeded':
        return 'Upload limit reached. Please try again later.';
      case 'canceled':
        return 'Cancelled.';
      default:
        return error.message ?? 'Something went wrong. Please try again.';
    }
  }
  if (error is UserMessage) return error.message;
  return 'Something went wrong. Please try again.';
}

/// An error whose message is meant for the user as-is.
class UserMessage implements Exception {
  const UserMessage(this.message);
  final String message;

  @override
  String toString() => message;
}
