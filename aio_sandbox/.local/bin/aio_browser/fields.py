"""Fill in one field of any kind."""
import json, os, re, time

from jev import match


def choose(c, n, want, label, typed):
    """Pick from a list that opens; some only search after Enter."""
    opts = lambda: c.js("P.opts().map(e => P.sq(e.innerText))")
    def shut():   # some lists stay open
        if c.js(f"(e => !!e && P.drop(e) && P.opts().length > 0)(P.get({n}))"):
            c.click(f"P.get({n})")
            time.sleep(0.3)
    c.js("{ P.before = null; P.old = new Set(); P.old = new Set(P.roles()); P.before = new Set(P.plain()); }")
    c.click(f"P.get({n})")
    time.sleep(0.5)
    now = lambda: c.js(f"(e => e ? P.value(e) : '')(P.get({n}))")
    before, found = now(), opts()
    pick = match(want, found, label) if want.casefold() in [o.casefold() for o in found] else None
    if pick is None and (typed or c.js("!!document.activeElement?.matches('input')")):
        c.js("document.activeElement?.select?.()")
        c("Input.insertText", text=want)
        time.sleep(0.8)
        found = opts()
        if not found or want.casefold() not in [o.casefold() for o in found]:
            c.key("Enter")
            c.settle(4)
            found = opts() or found
            own = now()
            if own and own != before and own.casefold() != want.casefold() and not [o for o in opts() if o != own]:
                return "the site chose this by itself. If it is wrong, try another spelling, or what the instructions say for names that are not in the list"
    if pick is None and not typed:
        time.sleep(0.5)
        found = opts() or found
    pick = match(want, found, label) if pick is None else pick
    if pick is None:
        c.key("Tab")
        shut()
        return "no sure match, the list has: " + ("; ".join(found[:30]) or "nothing")
    text = found[pick]
    c.click(f"P.opts().find(e => P.sq(e.innerText) === {json.dumps(text)})")
    time.sleep(0.5)
    shut()
    return ""


def fill(c, n, want):
    item = c.js(f"(i => i && ({{kind: P.kind(P.get({n})), label: i.label, typed: i.e.matches('input'), date: i.e.type === 'date', options: i.options, on: P.on(i.e), key: i.key}}))(P.items?.[{n} - 1])")
    if not item:
        return f"{n}: there is no such number, run page again"
    kind, label, problem = item["kind"], item["label"], ""
    if kind == "file":
        if not os.path.isfile(want):
            return f"{n}: there is no file {want}"
        c("DOM.setFileInputFiles", files=[os.path.abspath(want)], objectId=c.js(f"P.get({n})", value=False))
        c.settle()
        name = os.path.basename(want)
        there = c.js(f"[document.body.innerText, ...P.deep('input[type=file]').flatMap(e => [...e.files].map(f => f.name))].join(' ').includes({json.dumps(name)})")
        return f"{n} {label[:60]}: " + (f"{name} is uploaded" if there else "the page does not show the file, look at it")
    elif kind in ("box", "radio"):
        yes = kind == "radio" or want.casefold() not in ("no", "false", "off", "0")
        if item["on"] != yes:
            if c.js(f"P.hit(P.get({n}))"):   # else something lies over it, maybe a link in its text: no mouse then
                c.click(f"P.get({n})")
            time.sleep(0.3)
            if c.js(f"P.on(P.get({n}))") != yes:
                c.js(f"P.get({n}).click()")
        now = c.js(f"P.on(P.get({n}))")
        return f"{n} {label[:60]}: {'yes' if now else 'no'}" + ("" if now == yes else "   <- DID NOT WORK")
    elif kind == "select":
        o = match(want, item["options"], label)
        if o is None:
            problem = "no sure match, the list has: " + "; ".join(item["options"][:30])
        else:
            c.js(f"(e => {{ e.selectedIndex = {o}; for (const t of ['input', 'change']) e.dispatchEvent(new Event(t, {{bubbles: true}})); }})(P.get({n}))")
    elif kind == "list":
        problem = choose(c, n, want, label, item["typed"])
    elif kind == "text" and item["date"]:   # a date box of the browser takes only 1995-03-08
        d = re.fullmatch(r"(\d{1,2})[./-](\d{1,2})[./-](\d{4})", want)
        c.js(f"(e => {{ Object.getOwnPropertyDescriptor(e.ownerDocument.defaultView.HTMLInputElement.prototype, 'value').set.call(e, {json.dumps(f'{d[3]}-{d[2]:0>2}-{d[1]:0>2}' if d else want)}); for (const t of ['input', 'change', 'blur']) e.dispatchEvent(new Event(t, {{bubbles: true}})); }})(P.get({n}))")
        if want and not c.js(f"P.get({n}).value"):
            problem = "write the date like 1995-03-08"
        want = ""
    elif kind == "text":
        c.click(f"P.get({n})")
        c.js(f"(e => {{ e.focus(); e.select ? e.select() : getSelection().selectAllChildren(e); }})(P.get({n}))")
        c("Input.insertText", text=want) if want else c.js("document.execCommand('delete')")
        c.key("Tab")
        time.sleep(0.2)
        if not want and c.js(f"!!P.value(P.get({n}))"):   # a choice next to the box, with a cross to clear it
            c.click(f"P.cross(P.get({n}))")
            time.sleep(0.5)
    else:
        return f"{n} {label[:60]} is a {kind}: use page click {n}"
    value = c.js(f"(e => e ? P.value(e) : '')(P.get({n}))")
    if kind == "text" and want and not c.js(f"(e => e && (e.value ?? e.innerText))(P.get({n}))"):   # it threw the text away: a search box after all
        problem = choose(c, n, want, label, True)
        value = c.js(f"(e => e ? P.value(e) : '')(P.get({n}))")
    return f"{n} {label[:60]}: {value or '(empty)'}" + (f"   <- {problem}" if problem else "")
