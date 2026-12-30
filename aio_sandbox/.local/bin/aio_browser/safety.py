"""What may be pressed, and what only the person may allow."""
import json, re

ALLOW = "/workspace/.send"   # while this file exists, page click may also press Submit
FINAL = re.compile(r"submit|\bsend|\bpay|\bbuy|purchase|place order|withdraw|envia|tramet|paga|compra|absenden|senden|bezahl|kauf|zur[uü]ckzieh", re.I)
LAST_STEP = re.compile(r"\bapply|finish|aplica|inscri|sol·?licit|postul|bewerben", re.I)   # final too, when the form asks for an email or a file
DELETE = re.compile(r"delete|remove|elimina|l[oö]sch|entfern", re.I)   # fine for a file or a block of a form, not for these:
WHOLE = re.compile(r"account|application|profile|candidat|konto|bewerbung|cuenta|solicitud|compte|perfil|all\b", re.I)
COOKIES = re.compile(r"(declin|reject|refus|deny|rebutj|rechaz|ablehn).{0,40}(cookie|all|optional|necess|tot|tod|alle|essen)|only.{0,12}(necess|essen|requir)"
                     r"|(necess|essen)\w* (cookies )?only|(nom[eé]s|s[oó]lo|nur).{0,15}(neces|imprescind|notwend|essen|erforder)|^\W*(decline|reject|refuse|ablehnen|rechazar|rebutjar)\W*$", re.I)
OTHERS = re.compile(r"\b(google|apple|linkedin|facebook|microsoft|github|indeed|xing)\b", re.I)   # logins of other companies


def guarded(c, n, do):
    """Do something on the page, but never press Submit by accident."""
    c.js(f"P.guard({json.dumps([FINAL.pattern, LAST_STEP.pattern])}, (e => e && !['button', 'link'].includes(P.kind(e)) ? e : null)(P.get({n})))")
    try:
        return do()
    finally:
        try:
            held = c.js("(P.until = 0, P.stopped || '')")
        except RuntimeError:   # between two pages
            held = ""
        if held:
            print(f"held back: this would have pressed {held!r}. Nothing was sent.")
