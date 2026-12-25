const int kMaxChatMessageLength = 1000;
const int kMaxChatImageBytes = 5 * 1024 * 1024;

/// How long after sending a message can be taken back. firestore.rules allows
/// a little longer, for phones whose clock is off.
const Duration kUnsendWindow = Duration(hours: 1);
const String kUnsentMessageLabel = 'ยกเลิกข้อความแล้ว';

const int kMeetupMaxDaysAhead = 30;
const int kPlaceLabelMaxLength = 100;
const int kMeetupNoteMaxLength = 200;
