import os, tempfile
from parcels.labels import LabelNotFound, read_label

top = tempfile.mkdtemp()
folder = os.path.join(top, "labels")
def put(path, text):
    path = os.path.join(top, path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f: f.write(text)
put("labels/P1.pdf", b"one"); put("labels/2026/P2.pdf", b"two"); put("labels/a..b.pdf", b"dots"); put("labels/notes.txt", b"ours")
put("labels-old/P9.pdf", b"old"); put("secret.pdf", b"secret")
for f in (folder, folder + os.sep):
    assert read_label(f, "P1.pdf") == b"one"
    assert read_label(f, "2026/P2.pdf") == b"two"
    assert read_label(f, "a..b.pdf") == b"dots", "two dots in a name are fine"
bad = ["nope.pdf", "../secret.pdf", "2026/../../secret.pdf", os.path.join(top, "secret.pdf"), "../labels-old/P9.pdf", "", ".", "2026", "P1.pdf\0", "\0", "notes.txt", "x" * 5000 + ".pdf"]
if os.name != "nt":
    os.symlink(os.path.join(top, "secret.pdf"), os.path.join(folder, "link.pdf")); bad.append("link.pdf")
    os.symlink(top, os.path.join(folder, "up")); bad.append("up/secret.pdf")
for name in bad:
    try: got = read_label(folder, name)
    except LabelNotFound: continue
    raise AssertionError("%r gave %r" % (name[:60], got))
os.chdir(top)
assert read_label("labels", "P1.pdf") == b"one", "the folder may be a relative one"
