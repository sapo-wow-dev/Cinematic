"""Stop hook: a Windows notification every time a session's turn ends.

A turn ending means the session is Ready (it needs the user: a test to run,
an answer, a question). Shows "<session title> is ready" and the first line of
the reply, even while the app is focused. Never fails the turn.
"""
import json
import subprocess
import sys
from xml.sax.saxutils import escape

# The Claude desktop app's own id: the popup shows as Claude, and clicking it opens the app.
APP_ID = "Claude_pzs8sxrjxfjjc!Claude"


def read_transcript(path):
    title, last = None, None
    try:
        with open(path, encoding="utf-8") as f:
            for line in f:
                try:
                    d = json.loads(line)
                except ValueError:
                    continue
                t = d.get("type")
                if t == "custom-title" and d.get("customTitle"):
                    title = d["customTitle"]
                elif t == "assistant":
                    for part in (d.get("message") or {}).get("content") or []:
                        if isinstance(part, dict) and part.get("type") == "text" and part.get("text", "").strip():
                            last = part["text"]
    except OSError:
        pass
    return title, last


def first_line(text):
    for line in (text or "").splitlines():
        line = line.strip().lstrip("#>*- ").replace("**", "").replace("`", "")
        if line:
            return line[:180]
    return "Your turn."


def toast_script(title, body):
    # scenario reminder + a button: stays on screen until clicked, so it's there after being away
    xml = ("<toast scenario='reminder'><visual><binding template='ToastGeneric'>"
           "<text>{}</text><text>{}</text></binding></visual>"
           "<actions><action content='OK' arguments='ok' activationType='system'/></actions>"
           "</toast>").format(escape(title), escape(body))
    return (
        "[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] > $null;"
        "[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] > $null;"
        "$x = New-Object Windows.Data.Xml.Dom.XmlDocument;"
        "$x.LoadXml('{}');"
        "[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('{}').Show("
        "[Windows.UI.Notifications.ToastNotification]::new($x))"
    ).format(xml.replace("'", "''"), APP_ID)


def main():
    try:
        data = json.load(sys.stdin)
    except ValueError:
        data = {}
    title, last = read_transcript(data.get("transcript_path") or "")
    last = data.get("last_assistant_message") or last
    head = "Cinematic: {} is ready".format(title or "a session")
    cmd = toast_script(head, first_line(last))
    if "--print" in sys.argv:
        print(head, "|", first_line(last))
    flags = 0x08000000 | 0x00000008  # CREATE_NO_WINDOW | DETACHED_PROCESS
    subprocess.Popen(["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", cmd],
                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                     creationflags=flags, close_fds=True)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception:  # a notification must never break a turn
        sys.exit(0)
