// runs inside the open page; chrome.py sends it along with every question
window.__page ??= {};
(P => {
  P.sq = s => (s || '').replace(/\s+/g, ' ').trim();
  P.deep = (sel, root = document) => [...root.querySelectorAll('*')].flatMap(e => {
    let inner = e.shadowRoot; if (e.tagName === 'IFRAME') try { inner = e.contentDocument } catch {}
    return [...(e.matches(sel) ? [e] : []), ...(inner ? P.deep(sel, inner) : [])]; });
  P.seen = e => e.getClientRects().length > 0 && e.checkVisibility({checkVisibilityCSS: true}) && e.getBoundingClientRect().right > 0;
  P.at = e => { e.scrollIntoView({block: 'center'}); const r = e.getBoundingClientRect(); let x = r.x + r.width / 2, y = r.y + r.height / 2;
    for (let w = e.ownerDocument.defaultView; w.frameElement; w = w.parent) { const f = w.frameElement.getBoundingClientRect(); x += f.x; y += f.y; } return [x, y]; };
  P.hit = e => { e.scrollIntoView({block: 'center'}); const r = e.getBoundingClientRect(), top = e.getRootNode().elementFromPoint(r.x + r.width / 2, r.y + r.height / 2); return !!top && (top === e || e.contains(top) && !top.closest('a')); };
  const own = l => { const c = l.cloneNode(true); c.querySelectorAll('select,textarea,input,button').forEach(x => x.remove()); return c.textContent; };
  const by = e => (e?.getAttribute('aria-labelledby') || '').split(' ').map(i => i && e.getRootNode().getElementById?.(i)?.innerText).filter(Boolean).join(' ');
  // a button that stands for a hidden <select>, or opens a list inside a form
  P.hidden = e => { for (let b = e.parentElement, n = 0; n < 3 && b; n++, b = b.parentElement) { const s = b.querySelectorAll('select'); if (s.length) return s.length === 1 && !P.seen(s[0]) ? s[0] : null; } return null; };
  P.drop = e => (e.tagName === 'BUTTON' || e.getAttribute('role') === 'button') && e.type !== 'submit' && !e.closest('nav,header,footer') && (!!P.hidden(e) && (e.hasAttribute('aria-expanded') || e.hasAttribute('aria-haspopup') || /select|dropdown|toggle/i.test(e.className) || e.hasAttribute('data-toggle') || e.hasAttribute('data-bs-toggle'))
    || e.hasAttribute('aria-expanded') && /select|combo/i.test(e.className + e.id));
  P.named = e => { const h = P.drop(e) && P.hidden(e), l = h && P.sq([...h.labels].map(own).join(' ')); if (l) return l;
    let up = e.parentElement; for (let n = 0; n < 4 && up && !P.sq(up.innerText); n++) up = up.parentElement;
    return P.sq([...(e.labels || [])].map(own).join(' ')) || P.sq(e.getAttribute('aria-label')) || P.sq(by(e)) || P.sq(e.placeholder) || P.sq(up?.innerText).slice(0, 120) || e.name || e.id || '?'; };
  // some lists are only called "Select One Required": find the question that stands above them
  P.label = e => { const l = P.named(e), own = P.sq(e.innerText);
    if (P.sq((own ? l.replace(own, '') : l).replace(/select one|please select|select|choose|selecciona\w*|ausw[aä]hlen|required|obligatori\w*|erforderlich|[*.:…?-]/gi, ''))) return l;
    let q = group(e); for (let n = 0, up = e.parentElement; !q && n < 6 && up; n++, up = up.parentElement) { const r = document.createRange(); r.setStart(up, 0); r.setEndBefore(e); q = P.sq(r.toString()).slice(-200); }
    return q ? q + (/required|\*/i.test(l) && !/\*\s*$/.test(q) ? ' *' : '') : 'QUESTION NOT FOUND, look at a screenshot before you answer'; };
  const group = e => { const g = e.closest('fieldset,[role=radiogroup],[role=group]'); return P.sq(g?.querySelector('legend')?.innerText) || P.sq(by(g)) || P.sq(g?.getAttribute('aria-label')); };
  P.on = e => e.checked ?? e.getAttribute('aria-checked') === 'true';
  P.near = (e, sel) => { let box = e.parentElement; for (let n = 0; n < 4 && box && box.querySelectorAll('input:not([type=hidden])').length < 2; n++, box = box.parentElement) {   // the choice often stands next to the box
      const c = [...box.querySelectorAll(sel)].find(P.seen); if (c) return c; } };
  P.cross = e => P.near(e, '[data-automation-id=DELETE_charm],[class*=clear-indicator i],[class*=clearindicator i],[class*=multi-value__remove i],[aria-label^=remove i],[aria-label^=clear i],[aria-label^=delete i]');
  P.value = e => { if (e.tagName === 'SELECT') return P.sq(e.selectedOptions[0]?.text); if (e.type === 'file') { if (e.files.length) return [...e.files].map(f => f.name).join(', ');
      for (let b = e.parentElement, n = 0; n < 6 && b && P.deep('input[type=file]', b).length < 2; n++, b = b.parentElement) { const m = P.sq(b.innerText).match(/[\w()-][\w ().-]*\.(pdf|docx?|odt|rtf|txt)\b/i); if (m) return m[0]; }
      return ''; }
    if (e.type === 'password') return e.value && '(filled in)'; if (e.isContentEditable) return P.sq(e.innerText);
    if (e.tagName !== 'INPUT' && e.tagName !== 'TEXTAREA') return P.sq(e.innerText);
    if (e.value) return P.sq(e.value);
    return P.sq(P.near(e, '[class*=single-value i],[class*=singlevalue i],[class*=multi-value i],[role=listbox] [role=option]')?.innerText); };
  P.kind = e => { const t = (e.type || '').toLowerCase(), r = e.getAttribute('role');
    if (e.tagName === 'SELECT') return 'select'; if (t === 'file') return 'file'; if (t === 'checkbox' || r === 'checkbox' || r === 'switch') return 'box'; if (t === 'radio' || r === 'radio') return 'radio';
    if (e.tagName === 'INPUT' && ['submit', 'button', 'image', 'reset'].includes(t)) return 'button';
    if (r === 'combobox' || e.getAttribute('aria-haspopup') === 'listbox' || ['list', 'both'].includes(e.getAttribute('aria-autocomplete'))) return 'list';
    if (P.drop(e)) return 'list'; if (e.matches('input,textarea') || e.isContentEditable) return 'text'; return e.tagName === 'A' ? 'link' : 'button'; };
  P.list = () => { const items = [];
    for (const e of P.deep('input:not([type=hidden]),select,textarea,button,a[href],[role=button],[role=link],[role=combobox],[role=checkbox],[role=switch],[role=radio],[contenteditable=true],[contenteditable=""]')) {
      const kind = P.kind(e); if (e.disabled || e.closest('[role=option],[inert]') || !P.seen(e) && !(kind === 'file' && P.seen(e.parentElement?.parentElement || e)) && !(['box', 'radio'].includes(kind) && e.labels?.[0] && P.seen(e.labels[0]))) continue;
      const press = kind === 'button' || kind === 'link', q = kind === 'radio' && group(e);
      const label = press ? P.sq(e.innerText || e.value || e.getAttribute('aria-label') || e.title || e.alt).slice(0, 80) : (q ? q + ' -> ' : '') + P.label(e).slice(0, 200);
      if (press && (!label || items.some(i => i.label === label && i.kind === 'button' && i.e.parentElement === e.parentElement))) continue;
      const form = e.form || e.closest('form'); items.push({e, kind, label, value: press ? '' : ['box', 'radio'].includes(kind) ? (P.on(e) ? 'yes' : 'no') : P.value(e).slice(0, 150), menu: !!e.closest('nav,header,footer'), secret: e.type === 'password',
        must: e.required || kind === 'list' && !!P.hidden(e)?.required || e.getAttribute('aria-required') === 'true' || /\*\s*$/.test(label), bad: e.getAttribute('aria-invalid') === 'true', options: kind === 'select' ? [...e.options].map(o => P.sq(o.text)) : [],
        form: form ? P.sq([...form.querySelectorAll('button,input[type=submit]')].filter(P.seen).at(-1)?.innerText).slice(0, 40) || 'no button' : ''});
    }
    const count = {}; for (const i of items) { const k = i.kind + i.label; i.key = k + (count[k] = (count[k] || 0) + 1); }
    return items; };
  P.scan = () => (P.items = P.list()).map(({e, ...i}) => i);
  P.get = n => { let i = P.items?.[n - 1]; if (!i) return null; if (!i.e.isConnected) { const now = P.list().find(x => x.key === i.key); if (!now) return null; i.e = now.e; } return i.e; };   // drawn again since
  P.plain = () => P.deep('li,label,a,[data-value]').filter(e => P.seen(e) && P.sq(e.innerText) && P.sq(e.innerText).length < 150);
  P.opts = () => { const o = P.roles(); if (o.length || !P.before) return o; const now = P.plain().filter(e => !P.before.has(e)); return now.filter(e => !now.some(x => x !== e && e.contains(x))); };   // no roles: whatever appeared after the click
  P.roles = () => P.deep('[role=option],[role=menuitem],[role=menuitemradio],[role=menuitemcheckbox]').filter(e => P.seen(e) && P.sq(e.innerText) && !P.old?.has(e) && !e.parentElement.closest('[role=option]'));
  P.state = () => [location.href, document.readyState, document.body?.innerText.length, P.deep('input,select,textarea,button').length].join('|');
  // while one command runs: no Submit by accident (Enter in a field, a button lying over it). The person's own clicks are never held back
  P.final = e => { const l = P.sq(e.innerText || e.value || e.getAttribute('aria-label')), f = e.form || e.closest('form'); return new RegExp(P.words[0], 'i').test(l) || !!f && !!f.querySelector('input[type=file],input[type=email]') && new RegExp(P.words[1], 'i').test(l); };
  // a small form that only asks for an email, a code or a password: signing up, a reset, confirming. Its button sends no application
  P.account = e => { const f = e && (e.form || e.closest('form')), all = (f ? [...f.querySelectorAll('input,textarea,select')] : P.deep('input,textarea,select')).filter(x => P.seen(x) && !['button', 'submit', 'image', 'reset'].includes(x.type));
    const typed = all.filter(x => !['checkbox', 'radio'].includes(x.type));
    return P.deep('input[type=file]', f || document).length === 0 && typed.length > 0 && typed.length <= 8 && typed.every(x => x.matches('input') && (x.type === 'password' || x.maxLength === 1 || /e-?mail|correo|correu|c[oó]d(e|igo)\b|\bcodi\b|\bpin\b|otp|passw|contrase|contrasen|kennwort|user ?name|usuari|benutzer/i.test([x.type, x.name, x.id, x.autocomplete, P.label(x)].join(' ')))); };
  P.guard = (words, field) => { P.words = words; P.field = field; P.stopped = ''; P.until = Date.now() + 60000;
    for (const w of [window, ...P.deep('iframe').map(f => { try { return f.contentDocument && f.contentWindow } catch {} }).filter(Boolean)]) { if (w.__guarded) continue; w.__guarded = true;
      const stop = (ev, l) => { ev.preventDefault(); ev.stopImmediatePropagation(); P.stopped = l || 'Submit'; };
      w.addEventListener('submit', ev => { if (Date.now() < P.until && P.field) stop(ev, P.sq(ev.submitter?.innerText)); }, true);
      w.addEventListener('click', ev => { const b = ev.composedPath().find(x => x.matches?.('button,input[type=submit],input[type=image],[role=button]'));
        if (b && b !== P.field && Date.now() < P.until && P.final(b)) stop(ev, P.sq(b.innerText || b.value)); }, true); } };
  P.info = () => ({title: document.title, url: location.href, text: P.sq(document.body?.innerText).slice(0, 1500),
    errors: [...new Set(P.deep('[role=alert],[aria-live=assertive]').filter(P.seen).map(e => P.sq(e.innerText)).filter(Boolean))].slice(0, 8),
    outside: P.deep('iframe').filter(f => { try { return P.seen(f) && f.getBoundingClientRect().height > 60 && !f.contentDocument } catch { return true } }).map(f => f.src).filter(Boolean)});
})(window.__page);
