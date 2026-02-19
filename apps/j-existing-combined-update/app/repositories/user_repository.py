# Pre-existing user repo (before adding new personalized methods)
from app.models.user import User
from .base_repository import BaseRepository


class UserRepository(BaseRepository[User]):
    def calculate_age(self):
        pass

