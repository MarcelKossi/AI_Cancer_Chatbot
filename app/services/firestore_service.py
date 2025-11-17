"""Firebase service for handling Firestore operations."""
from typing import Dict, List, Any, Optional
from firebase_admin import firestore
from datetime import datetime

class FirestoreService:
    def __init__(self, db: firestore.Client):
        self.db = db
        
    async def save_chat_message(self, user_id: str, message: Dict[str, Any]) -> str:
        """Save a chat message to Firestore.
        
        Args:
            user_id: The ID of the user sending the message
            message: The message content and metadata
            
        Returns:
            str: The ID of the created document
        """
        chat_ref = self.db.collection('chats').document()
        message_data = {
            'userId': user_id,
            'content': message.get('content'),
            'type': message.get('type', 'text'),
            'timestamp': firestore.SERVER_TIMESTAMP,
            'metadata': message.get('metadata', {})
        }
        chat_ref.set(message_data)
        return chat_ref.id
        
    async def get_chat_history(
        self, 
        user_id: str, 
        limit: int = 50,
        start_after: Optional[datetime] = None
    ) -> List[Dict[str, Any]]:
        """Get chat history for a user.
        
        Args:
            user_id: The ID of the user
            limit: Maximum number of messages to return
            start_after: Timestamp to start fetching after
            
        Returns:
            List of chat messages
        """
        query = self.db.collection('chats')\
            .where('userId', '==', user_id)\
            .order_by('timestamp', direction=firestore.Query.DESCENDING)\
            .limit(limit)
            
        if start_after:
            query = query.start_after({'timestamp': start_after})
            
        docs = query.stream()
        return [doc.to_dict() for doc in docs]
        
    async def save_prediction(
        self, 
        user_id: str,
        symptoms: List[str],
        prediction: Dict[str, Any],
        chat_id: Optional[str] = None
    ) -> str:
        """Save a prediction result to Firestore.
        
        Args:
            user_id: The ID of the user
            symptoms: List of identified symptoms
            prediction: The prediction results
            chat_id: Optional reference to related chat
            
        Returns:
            str: The ID of the created document
        """
        pred_ref = self.db.collection('predictions').document()
        pred_data = {
            'userId': user_id,
            'symptoms': symptoms,
            'prediction': prediction,
            'timestamp': firestore.SERVER_TIMESTAMP,
            'chatId': chat_id
        }
        pred_ref.set(pred_data)
        return pred_ref.id
        
    async def get_user_predictions(
        self,
        user_id: str,
        limit: int = 10
    ) -> List[Dict[str, Any]]:
        """Get prediction history for a user.
        
        Args:
            user_id: The ID of the user
            limit: Maximum number of predictions to return
            
        Returns:
            List of prediction records
        """
        docs = self.db.collection('predictions')\
            .where('userId', '==', user_id)\
            .order_by('timestamp', direction=firestore.Query.DESCENDING)\
            .limit(limit)\
            .stream()
        return [doc.to_dict() for doc in docs]