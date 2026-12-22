import curses, re, textwrap
from visidata import vd, VisiData, TableSheet

options.disp_splitwin_pct = 50   # table on top, cell preview below
options.disp_sidebar = False     # hide the help box (b brings it back)
_drawSidebar = VisiData.drawSidebar

def _preview(vd, scr, sheet):
    _drawSidebar(vd, scr, sheet)
    win = vd.win2
    if not win or vd.sheetstack(2) or not isinstance(sheet, TableSheet) or not sheet.nRows:
        return
    h, w = win.getmaxyx()
    value = sheet.cursorValue
    win.erase()
    win.addnstr(0, 0, f' {sheet.cursorCol.name} '.ljust(w - 1), w - 1, curses.A_REVERSE)
    ignore = lambda y, x, key: None  # clicks here must not move the table cursor
    vd.onMouse(win, 0, 0, w, h, BUTTON1_PRESSED=ignore, BUTTON1_RELEASED=ignore, BUTTON1_CLICKED=ignore)
    y = 1
    for text in ('' if value is None else str(value)).splitlines():
        text, pos = ' '.join(text.split()), 0
        urls = [(m.start(), m.start() + len(u), u) for m in re.finditer(r'https?://[^\s<>"]+', text)
                for u in [m[0].rstrip('.,;')]]
        for line in textwrap.wrap(text, w - 3, break_on_hyphens=False) or ['']:
            if y == h - 1:
                win.addnstr(y, 1, '... (Ctrl+O opens the full cell)', w - 2)
                return
            win.addstr(y, 1, line)
            pos = text.index(line, pos)
            for start, end, url in urls:  # a URL may continue on the next line
                a, b = max(start - pos, 0), min(end - pos, len(line))
                if a < b:
                    win.addstr(y, 1 + a, line[a:b], curses.A_UNDERLINE)
                    vd.onMouse(win, 1 + a, y, b - a, 1, BUTTON1_RELEASED=lambda y, x, key, url=url: vd.launchBrowser(url))
            pos += len(line)
            y += 1

VisiData.drawSidebar = _preview
