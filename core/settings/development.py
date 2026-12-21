"""Local development settings.

Everything that exists only on a developer's machine lives here: the debug
toolbar and whitenoise are both in the `dev` dependency group, so importing
them is safe only in this module.
"""

from decouple import config

from .base import *  # noqa: F403
from .base import AUTOMATED_TESTS_RUNNING, MIDDLEWARE

DEBUG = config("DEBUG", default=True, cast=bool)


ENABLE_DEBUG_TOOLBAR = config(
    "ENABLE_DEBUG_TOOLBAR", default=DEBUG and not AUTOMATED_TESTS_RUNNING, cast=bool
)
if ENABLE_DEBUG_TOOLBAR:
    import socket

    INSTALLED_APPS += ["debug_toolbar"]  # noqa: F405
    MIDDLEWARE = ["debug_toolbar.middleware.DebugToolbarMiddleware", *MIDDLEWARE]
    _, _, ips = socket.gethostbyname_ex(socket.gethostname())
    INTERNAL_IPS = [ip[: ip.rfind(".")] + ".1" for ip in ips] + ["127.0.0.1"]
    # https://django-debug-toolbar.readthedocs.io/en/latest/configuration.html#update-on-fetch
    DEBUG_TOOLBAR_CONFIG = {"UPDATE_ON_FETCH": True}


ENABLE_WHITENOISE = config("ENABLE_WHITENOISE", default=False, cast=bool)
if ENABLE_WHITENOISE:
    # Serves static files when DEBUG is off, for testing Gunicorn locally.
    # Production does not use this: Caddy serves /static and /media.
    sec_midw_idx = MIDDLEWARE.index("django.middleware.security.SecurityMiddleware")
    MIDDLEWARE.insert(sec_midw_idx + 1, "whitenoise.middleware.WhiteNoiseMiddleware")
