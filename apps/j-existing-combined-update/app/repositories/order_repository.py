# Pre-existing order repo (no personalized methods yet)
from app.models.order import Order
from .base_repository import BaseRepository


class OrderRepository(BaseRepository[Order]):
    pass

