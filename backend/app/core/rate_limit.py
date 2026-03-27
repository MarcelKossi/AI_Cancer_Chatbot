"""Rate limiting utilities."""
from fastapi import Request, HTTPException
from collections import defaultdict
from datetime import datetime, timedelta
from typing import Dict, List


def _get_remote_address(request: Request) -> str:
    """Best-effort client address.

    Uses X-Forwarded-For when present (typical behind proxies), otherwise falls
    back to the direct client host.
    """
    forwarded_for = request.headers.get("x-forwarded-for")
    if forwarded_for:
        # Can be a list: client, proxy1, proxy2
        return forwarded_for.split(",")[0].strip()
    if request.client and request.client.host:
        return request.client.host
    return "unknown"

# Simple in-memory rate limiter
_rate_limit_store: Dict[str, List[datetime]] = defaultdict(list)


def check_rate_limit(request: Request, limit: str, key_func=None):
    """
    Check if request exceeds rate limit.
    
    Args:
        request: FastAPI request object
        limit: Rate limit string (e.g., "30/minute")
        key_func: Function to get rate limit key (defaults to IP address)
    
    Raises:
        HTTPException: If rate limit exceeded
    """
    if key_func is None:
        key = _get_remote_address(request)
    else:
        key = key_func(request)
    
    # Parse limit string (e.g., "30/minute")
    try:
        count, period = limit.split("/")
        count = int(count)
        period_str = period.lower()
        
        if period_str == "minute":
            window = timedelta(minutes=1)
        elif period_str == "hour":
            window = timedelta(hours=1)
        elif period_str == "day":
            window = timedelta(days=1)
        else:
            window = timedelta(minutes=1)  # Default to 1 minute
    except (ValueError, AttributeError):
        # Default to 30/minute if parsing fails
        count = 30
        window = timedelta(minutes=1)
    
    now = datetime.now()
    
    # Clean old entries
    if key in _rate_limit_store:
        _rate_limit_store[key] = [
            ts for ts in _rate_limit_store[key]
            if now - ts < window
        ]
    
    # Check limit
    if len(_rate_limit_store[key]) >= count:
        raise HTTPException(
            status_code=429,
            detail=f"Rate limit exceeded: {limit}. Please try again later."
        )
    
    # Record this request
    _rate_limit_store[key].append(now)

