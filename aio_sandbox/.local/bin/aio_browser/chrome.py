"""Remote control of the sandbox's browser."""
import base64, json, os, socket, struct, sys, time
from urllib.parse import urlsplit
from urllib.request import Request, urlopen

LAST = "/tmp/page_tab"   # the tab that page opened or chose last
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "in_page.js")) as f:
    JS = f.read()


class Chrome:
    """Chrome's own remote control, over a plain WebSocket."""
    def __init__(self):
        url = os.getenv("PAGE_CDP")
        if not url:
            head = {"X-AIO-API-Key": os.getenv("SANDBOX_API_KEY", "")}
            url = json.load(urlopen(Request("http://127.0.0.1:8080/v1/browser/info", headers=head), timeout=10))["data"]["cdp_url"]
        u = urlsplit(url)
        self.s = socket.create_connection((u.hostname, u.port or 80), timeout=30)
        self.s.sendall((f"GET {u.path}{'?' + u.query if u.query else ''} HTTP/1.1\r\nHost: {u.netloc}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
                        f"Sec-WebSocket-Key: {base64.b64encode(os.urandom(16)).decode()}\r\nSec-WebSocket-Version: 13\r\n\r\n").encode())
        self.f = self.s.makefile("rb")
        status = self.f.readline()
        while self.f.readline().strip():
            pass
        if b" 101 " not in status:
            sys.exit(f"Chrome refused the connection: {status.decode().strip()}")
        self.n, self.session = 0, None
        self.attach()

    def receive(self):
        data = b""
        while True:
            a, b = self.f.read(2)
            size = b & 127
            if size > 125:
                size = struct.unpack(">H" if size == 126 else ">Q", self.f.read(2 if size == 126 else 8))[0]
            part = self.f.read(size)
            if a & 15 in (0, 1, 2):
                data += part
                if a & 128:
                    return json.loads(data)
            elif a & 15 == 8:
                sys.exit("Chrome closed the connection")

    def send(self, method, **params):
        self.n += 1
        data = json.dumps({"id": self.n, "method": method, "params": params} | ({"sessionId": self.session} if self.session else {})).encode()
        size, mask = len(data), os.urandom(4)
        head = bytes([129, 128 | size]) if size < 126 else bytes([129, 254]) + struct.pack(">H", size) if size < 65536 else bytes([129, 255]) + struct.pack(">Q", size)
        key = (mask * (size // 4 + 1))[:size]
        self.s.sendall(head + mask + (int.from_bytes(data, "big") ^ int.from_bytes(key, "big")).to_bytes(size, "big"))
        return self.n

    def __call__(self, method, **params):
        n = self.send(method, **params)
        while True:
            r = self.receive()
            if r.get("method") == "Page.javascriptDialogOpening":   # "Are you sure?" is never answered with yes here
                print("the page asked:", r["params"]["message"][:200], "(answered no)")
                self.send("Page.handleJavaScriptDialog", accept=False)
            if r.get("id") == n:
                if "error" in r:
                    raise RuntimeError(r["error"]["message"])
                return r["result"]

    def attach(self):
        """Use the tab that is visible."""
        self.session = None
        last = open(LAST).read() if os.path.exists(LAST) else ""
        for t in sorted(self.tabs(), key=lambda t: t["targetId"] != last):
            self.session = None
            self.session = self("Target.attachToTarget", targetId=t["targetId"], flatten=True)["sessionId"]
            self("Page.enable")
            if self("Runtime.evaluate", expression="document.visibilityState", returnByValue=True)["result"].get("value") == "visible":
                return

    def tabs(self):
        self.session = None
        return [t for t in self("Target.getTargets")["targetInfos"] if t["type"] == "page" and not t["url"].startswith("devtools")]

    def show(self, target):
        self.session = None
        self("Target.activateTarget", targetId=target)
        with open(LAST, "w") as f:
            f.write(target)
        time.sleep(0.3)
        self.attach()

    def js(self, code, value=True):
        r = self("Runtime.evaluate", expression=JS + "(P => " + code + ")(window.__page)", returnByValue=value)
        if "exceptionDetails" in r:
            raise RuntimeError(r["exceptionDetails"].get("exception", {}).get("description", "error")[:200])
        return r["result"].get("value") if value else r["result"].get("objectId")

    def click(self, element):
        at = self.js(f"(e => e && P.at(e))({element})")
        if not at:
            return False
        for kind in ("mouseMoved", "mousePressed", "mouseReleased"):
            self("Input.dispatchMouseEvent", type=kind, x=at[0], y=at[1], button="none" if kind == "mouseMoved" else "left", clickCount=int(kind != "mouseMoved"))
        return True

    def key(self, name):
        code = {"Enter": 13, "Tab": 9}[name]
        for kind in ("keyDown", "keyUp"):
            self("Input.dispatchKeyEvent", type=kind, key=name, code=name, windowsVirtualKeyCode=code, **({"text": "\r"} if name == "Enter" and kind == "keyDown" else {}))

    def settle(self, most=8):
        """Wait until the page stops changing."""
        time.sleep(0.4)
        last, end = None, time.time() + most
        while time.time() < end:
            try:
                now = self.js("P.state()")
            except RuntimeError:   # between two pages
                now = None
            if now and now == last and "|complete|" in now:
                break
            last = now
            time.sleep(0.4)
        self.attach()
