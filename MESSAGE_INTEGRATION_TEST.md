# Message Integration Test Plan

## Overview
This document outlines how to test the message display functionality after the frontend-backend alignment fixes.

## Test Environment Setup

### Prerequisites
1. Backend server running on `http://localhost:8000` (or configured URL)
2. Firebase configured and initialized
3. User authenticated in Flutter app
4. Firestore database accessible

## Test Cases

### Test 1: User Message Display
**Objective:** Verify user messages appear in the chat screen

**Steps:**
1. Open the chat screen in the Flutter app
2. Type a message: "I have been experiencing headaches"
3. Send the message
4. Verify the message appears immediately in the chat UI
5. Check Firestore: Navigate to `chats/{userId}/messages` collection
6. Verify a document exists with:
   - `content`: "I have been experiencing headaches"
   - `isUser`: `true`
   - `timestamp`: Current timestamp

**Expected Result:** 
- Message appears in UI immediately
- Message saved to correct Firestore path
- `isUser` field is `true`

---

### Test 2: AI Response Display
**Objective:** Verify AI responses appear in the chat screen

**Steps:**
1. After sending a user message (Test 1)
2. Wait for backend to process (should be < 5 seconds)
3. Verify AI response appears in the chat UI
4. Check Firestore: Navigate to `chats/{userId}/messages` collection
5. Verify a second document exists with:
   - `content`: Contains AI response text (e.g., "Analysis complete...")
   - `isUser`: `false`
   - `timestamp`: Recent timestamp

**Expected Result:**
- AI response appears in UI automatically via stream
- AI message saved to same Firestore collection
- `isUser` field is `false`
- No duplicate messages

---

### Test 3: Message Persistence
**Objective:** Verify messages persist across app restarts

**Steps:**
1. Send a few messages in the chat
2. Close the app completely
3. Reopen the app
4. Navigate to chat screen
5. Verify all previous messages are displayed

**Expected Result:**
- All messages (user and AI) are displayed
- Messages appear in correct order (oldest first)
- No missing messages

---

### Test 4: Multiple Users
**Objective:** Verify messages are user-scoped correctly

**Steps:**
1. Login as User A
2. Send a message: "Test from User A"
3. Logout
4. Login as User B
5. Navigate to chat screen
6. Verify User A's message is NOT visible
7. Send a message: "Test from User B"
8. Verify only User B's messages are visible

**Expected Result:**
- Each user only sees their own messages
- Messages are correctly scoped to `chats/{userId}/messages`

---

### Test 5: Backend Failure Handling
**Objective:** Verify graceful handling when backend is unavailable

**Steps:**
1. Stop the backend server
2. Try to send a message in the app
3. Verify user message still appears (optimistic update)
4. Verify error message is shown for AI response failure
5. Restart backend
6. Send another message
7. Verify both user and AI messages appear

**Expected Result:**
- User message appears even if backend fails
- Error is shown for AI response
- Messages work normally when backend is restored

---

### Test 6: Message Ordering
**Objective:** Verify messages appear in chronological order

**Steps:**
1. Send multiple messages quickly:
   - "Message 1"
   - "Message 2"
   - "Message 3"
2. Wait for all AI responses
3. Verify messages appear in order (oldest to newest)

**Expected Result:**
- Messages displayed in chronological order
- User and AI messages interleaved correctly
- No out-of-order messages

---

### Test 7: Field Compatibility
**Objective:** Verify MessageModel handles both timestamp formats

**Steps:**
1. Manually create a Firestore document in `chats/{userId}/messages` with:
   - `content`: "Test message"
   - `isUser`: `true`
   - `createdAt`: Current timestamp (old format)
2. Open chat screen
3. Verify message appears correctly

**Expected Result:**
- Message with `createdAt` field is displayed
- No crashes or errors
- Timestamp is parsed correctly

---

## Firestore Structure Verification

### Expected Structure
```
chats/
  {userId}/
    messages/
      {messageId1}/
        content: "User message"
        isUser: true
        timestamp: Timestamp
        sessionId: "uuid"
      {messageId2}/
        content: "AI response"
        isUser: false
        timestamp: Timestamp
        sessionId: "uuid"
```

### Verification Query
In Firestore console or using Firebase Admin SDK:
```python
# Python example
db = firestore.client()
user_id = "test_user_id"
messages_ref = db.collection("chats").document(user_id).collection("messages")
messages = messages_ref.order_by("timestamp").stream()
for msg in messages:
    print(f"Message: {msg.get('content')}, isUser: {msg.get('isUser')}")
```

---

## Backend API Test

### Test Backend Endpoint Directly

```bash
# Get Firebase ID token (from Flutter app logs or Firebase console)
TOKEN="your-firebase-id-token"

# Send message
curl -X POST http://localhost:8000/chatbot/message \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "message": "I have been experiencing fatigue",
    "session_id": "test-session-123"
  }'
```

**Expected Response:**
```json
{
  "chat_id": "message-id-1",
  "ai_message_id": "message-id-2",
  "session_id": "test-session-123",
  "prediction_id": "prediction-id",
  "scoring": {...},
  "prediction": {
    "risk_score": 0.65,
    "risk_label": "Medium"
  },
  "message": "Analysis complete. Symptoms detected: fatigue. Risk level: Medium (score: 0.65). Please consult a healthcare professional for accurate diagnosis.",
  "next": "continue"
}
```

---

## Common Issues and Solutions

### Issue: Messages not appearing
**Check:**
1. Firestore rules allow read/write to `chats/{userId}/messages`
2. User is authenticated
3. Backend is running and accessible
4. Check browser/device console for errors

### Issue: Duplicate messages
**Check:**
1. Frontend is not saving AI messages (should only save user messages)
2. Backend is saving both user and AI messages
3. Stream is not triggering multiple times

### Issue: Wrong message order
**Check:**
1. `orderBy('timestamp', descending: false)` is used in query
2. Timestamps are set correctly (SERVER_TIMESTAMP or client timestamp)

### Issue: isUser field incorrect
**Check:**
1. Backend sets `isUser: true` for user messages
2. Backend sets `isUser: false` for AI messages
3. Frontend MessageModel defaults to `false` if missing (shouldn't happen)

---

## Success Criteria

✅ All test cases pass
✅ Messages appear in UI within 2 seconds
✅ No duplicate messages
✅ Messages persist across app restarts
✅ User-scoped messages work correctly
✅ No crashes or errors in console
✅ Backend saves to correct Firestore path
✅ Frontend reads from correct Firestore path

---

## Manual Testing Checklist

- [ ] Test 1: User Message Display
- [ ] Test 2: AI Response Display
- [ ] Test 3: Message Persistence
- [ ] Test 4: Multiple Users
- [ ] Test 5: Backend Failure Handling
- [ ] Test 6: Message Ordering
- [ ] Test 7: Field Compatibility
- [ ] Firestore Structure Verification
- [ ] Backend API Test

---

## Automated Testing (Future)

Consider adding:
1. Unit tests for MessageModel.fromDoc()
2. Unit tests for ChatService
3. Integration tests for backend message endpoint
4. E2E tests for complete message flow

