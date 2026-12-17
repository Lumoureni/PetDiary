# -*- coding: utf-8 -*-
"""从最新 nodes_map.json 生成逐屏图层树基线（markdown），作为软件设计文档的冻结数据来源。"""
import json
from pathlib import Path

ROOT = Path(__file__).parent
nodes = json.loads((ROOT / "nodes_map.json").read_text(encoding="utf8"))
tops = [json.loads(l) for l in (ROOT / "pages.jsonl").read_text(encoding="utf8").splitlines()[1:] if l.strip()]


def hexof(rgba):
    r = round((rgba.get("r", 0) or 0) * 255)
    g = round((rgba.get("g", 0) or 0) * 255)
    b = round((rgba.get("b", 0) or 0) * 255)
    a = rgba.get("a", 1)
    s = "#%02X%02X%02X" % (r, g, b)
    if a is not None and a < 0.999:
        s += " @%d%%" % round(a * 100)
    return s


def fill_desc(fills):
    if not fills:
        return ""
    out = []
    for f in fills:
        t = f.get("type")
        if t == "SOLID":
            out.append(hexof(f.get("color", {})))
        elif t and "GRADIENT" in t:
            stops = f.get("gradientStops", [])
            cols = [hexof(s.get("color", {})) for s in stops]
            out.append("渐变[%s]" % "→".join(cols))
        else:
            out.append(t)
    return " ".join(out)


def dim(n):
    w, h = n.get("width", ""), n.get("height", "")
    def fmt(v):
        if isinstance(v, (int, float)):
            return str(int(v)) if float(v).is_integer() else str(round(v, 2))
        return str(v) if v != "" else "?"
    return "%s×%s" % (fmt(w), fmt(h))


def pos(n):
    x, y = n.get("x", ""), n.get("y", "")
    def fmt(v):
        if isinstance(v, (int, float)):
            return str(int(v)) if float(v).is_integer() else str(round(v, 2))
        return "auto" if v in ("", "auto") else str(v)
    return "(%s,%s)" % (fmt(x), fmt(y))


TYPE_CN = {
    "FRAME": "容器", "TEXT": "文本", "ELLIPSE": "椭圆", "VECTOR": "矢量",
    "RECTANGLE": "矩形", "GROUP": "组", "INSTANCE": "实例",
}


def rows(n, depth=0, out=None):
    if out is None:
        out = []
    name = n.get("name") or "-"
    t = TYPE_CN.get(n.get("type"), n.get("type", "?"))
    layout = n.get("layout") or "-"
    corner = n.get("cornerRadius", 0)
    fills = fill_desc(n.get("fills"))
    char = n.get("characters")
    fs = n.get("fontSize")
    fn = n.get("fontName") or {}
    font = (fn.get("family", "") + " " + fn.get("style", "")).strip()
    extra = []
    if char is not None:
        extra.append('文="%s"' % str(char).replace("|", "\\|").replace("\n", "\\n"))
    if fs:
        extra.append("%spx" % fs)
    if font:
        extra.append(font)
    line = "| %s%s | %s | %s | `%s` | %s | %s | %s | %s |" % (
        "&nbsp;&nbsp;" * depth, name, n.get("id", ""), t, layout,
        dim(n), pos(n), ("R%s" % corner) if corner else "-",
        fills + (" " + " ".join(extra) if extra else ""),
    )
    out.append(line)
    for c in n.get("children", []) or []:
        rows(c, depth + 1, out)
    return out


lines = [
    "# 界面图层基线（14 屏）",
    "",
    "> 数据来源：Ardot 画布 `756074024978215`，导出时间 2026-12-15，节点总数 %d。" % len(nodes),
    "> 说明：`容器`=FRAME，`文本`=TEXT；`R` 表示圆角；坐标为相对父容器，`auto` 表示由自动布局计算。",
    "",
]
for idx, t in enumerate(tops, 1):
    lines.append("## %02d. %s（%s）" % (idx, t.get("name"), t.get("id")))
    lines.append("")
    lines.append("| 图层 | ID | 类型 | 布局 | 尺寸 | 坐标 | 圆角 | 填充/文字 |")
    lines.append("|---|---|---|---|---|---|---|---|")
    lines.extend(rows(t))
    lines.append("")

out = ROOT / "layer_baseline.md"
out.write_text("\n".join(lines), encoding="utf8")
print("written", out, "lines", len(lines), "nodes", len(nodes))
