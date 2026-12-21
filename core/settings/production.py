"""Production settings for the single-VPS deploy (Gunicorn behind Caddy)."""

from decouple import config

from .base import *  # noqa: F403

# Not read from the environment: DEBUG=True in production would expose
# tracebacks and settings, and would also pull django-debug-toolbar into
# INSTALLED_APPS, which is absent from the production image and kills the
# container at django.setup(). There is no legitimate reason to flip it here.
DEBUG = False

# Required: a missing value raises at startup instead of silently falling back
# to the permissive "*" from base.py.
ALLOWED_HOSTS = config(
    "ALLOWED_HOSTS", cast=lambda v: [s.strip() for s in v.split(",") if s.strip()]
)

# Behind the Caddy reverse proxy, Django only sees plain HTTP on the internal
# network. Without this header it treats every request as insecure, which makes
# request.is_secure() wrong and turns SECURE_SSL_REDIRECT into a redirect loop.
# Caddy sends X-Forwarded-Proto on reverse_proxy by default.
SECURE_PROXY_SSL_HEADER = ("HTTP_X_FORWARDED_PROTO", "https")

# Caddy already redirects HTTP to HTTPS at the edge, so Django does not need to.
SECURE_SSL_REDIRECT = config("SECURE_SSL_REDIRECT", default=False, cast=bool)

# Secure-by-default here, unlike base.py: the server's env file only needs to
# name these to loosen them, never to tighten them.
SESSION_COOKIE_SECURE = config("SESSION_COOKIE_SECURE", default=True, cast=bool)
CSRF_COOKIE_SECURE = config("CSRF_COOKIE_SECURE", default=True, cast=bool)
SECURE_HSTS_SECONDS = config("SECURE_HSTS_SECONDS", default=3600, cast=int)
