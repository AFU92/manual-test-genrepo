# Pre-existing standalone User repo with only create
from app.models.user import User


class UserRepository:
    def create(self, session, obj_in: User) -> User:  # placeholder signature
        pass

