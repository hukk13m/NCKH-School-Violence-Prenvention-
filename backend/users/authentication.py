"""Xác thực API bằng token có hạn dùng (header: Authorization: Token <key>)."""
from datetime import timedelta

from django.conf import settings
from django.utils import timezone
from rest_framework.authentication import TokenAuthentication
from rest_framework.authtoken.models import Token
from rest_framework.exceptions import AuthenticationFailed


def token_expired(token: Token) -> bool:
    return token.created < timezone.now() - timedelta(hours=settings.AUTH_TOKEN_TTL_HOURS)


def issue_token(user) -> Token:
    """Cấp token mới khi đăng nhập (token cũ của người này bị thu hồi)."""
    Token.objects.filter(user=user).delete()
    return Token.objects.create(user=user)


class ExpiringTokenAuthentication(TokenAuthentication):
    def authenticate_credentials(self, key):
        user, token = super().authenticate_credentials(key)
        if token_expired(token):
            token.delete()
            raise AuthenticationFailed("Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại.")
        if getattr(user, "status", "active") != "active":
            raise AuthenticationFailed("Tài khoản đã bị khóa.")
        return user, token
