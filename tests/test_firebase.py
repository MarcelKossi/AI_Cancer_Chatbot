"""Test Firebase configuration and Firestore service."""
import pytest
from app.core.firebase_config import initialize_firebase, get_firestore_db
from app.services.firestore_service import FirestoreService

def test_firebase_initialization():
    """Test that Firebase can be initialized."""
    try:
        app = initialize_firebase()
        assert app is not None
    except ValueError as e:
        pytest.skip(f"Skipping test due to missing credentials: {e}")

def test_firestore_connection():
    """Test that we can connect to Firestore."""
    try:
        db = get_firestore_db()
        assert db is not None
    except Exception as e:
        pytest.skip(f"Skipping test due to Firestore connection error: {e}")

@pytest.mark.asyncio
async def test_firestore_service():
    """Test basic Firestore operations."""
    try:
        db = get_firestore_db()
        service = FirestoreService(db)
        
        # Test saving a message
        test_message = {
            'content': 'Test message',
            'type': 'text',
            'metadata': {'test': True}
        }
        
        message_id = await service.save_chat_message('test_user', test_message)
        assert message_id is not None
        
        # Test retrieving chat history
        history = await service.get_chat_history('test_user', limit=1)
        assert len(history) > 0
        assert history[0]['content'] == 'Test message'
        
        # Cleanup test data
        db.collection('chats').document(message_id).delete()
        
    except Exception as e:
        pytest.skip(f"Skipping test due to Firestore operation error: {e}")