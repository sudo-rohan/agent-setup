"""Labels are PDF files in a folder, in folders by year since 2026."""
import os


class LabelNotFound(Exception):
    pass


def read_label(folder, name):
    """name comes from outside, so nothing above the folder may be reached with it, not even by a link."""
    root = os.path.realpath(folder)
    try:
        path = os.path.realpath(os.path.join(root, name))
        if not name.endswith(".pdf") or os.path.commonpath([root, path]) != root:
            raise LabelNotFound(name)
        with open(path, "rb") as f:
            return f.read()
    except (OSError, ValueError):
        raise LabelNotFound(name) from None
