def handler(event, _context):
    text = event.get("text")
    if not isinstance(text, str) or len(text) > 10_000:
        raise ValueError("text must be a string of at most 10,000 characters")
    return {"count": len(text.split())}
