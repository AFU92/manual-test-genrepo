# Pre-existing standalone Order repo with only create
from app.models.order import Order


class OrderRepository:
    def create(self, session, obj_in: Order) -> Order:  # placeholder signature
        pass

