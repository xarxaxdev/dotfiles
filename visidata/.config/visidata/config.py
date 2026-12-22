import curses, textwrap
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
    text = '' if value is None else str(value)
    lines = [l for p in text.splitlines() for l in textwrap.wrap(p, w - 3) or ['']]
    if len(lines) > h - 1:
        lines = lines[:h - 2] + ['... (Ctrl+O opens the full cell)']
    win.erase()
    win.addnstr(0, 0, f' {sheet.cursorCol.name} '.ljust(w - 1), w - 1, curses.A_REVERSE)
    for y, line in enumerate(lines, 1):
        win.addstr(y, 1, line)

VisiData.drawSidebar = _preview
