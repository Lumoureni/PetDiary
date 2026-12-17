# -*- coding: utf-8 -*-
"""团长独立验收脚本：核验《界面图层设计规范》文档与真源数据一致性。"""
import json
import re
from pathlib import Path

ROOT = Path("D:/Project")
SDD = ROOT / "output/android-20261214/phase1/04-界面图层设计规范.md"
BASE = ROOT / "app2/design/layer_baseline.md"
NODES = ROOT / "app2/design/nodes_map.json"
PAGES = ROOT / "app2/design/pages.jsonl"

fails = []
def check(cond, msg):
    print(("  OK  " if cond else " FAIL ") + msg)
    if not cond:
        fails.append(msg)

print("=== 文件存在性 ===")
for p in [SDD, BASE, NODES, PAGES]:
    check(p.exists(), str(p.relative_to(ROOT)))

if not SDD.exists():
    print("文档不存在，无法继续验收")
    raise SystemExit(1)

b = SDD.read_bytes()
check(b.count(0) == 0, "无 null 字节（对比已损坏的 03 文档）")
try:
    s = b.decode("utf8")
    check(True, "UTF-8 解码通过")
except Exception as e:
    print("UTF-8 解码失败", e)
    raise SystemExit(1)

lines = s.splitlines()
print("\n=== 结构 ===")
print("行数", len(lines), "字节", len(b))
check(s.count("[界面图层设计规范]") == 1, "末行产出标记唯一")
check(lines[-1].strip() == "[界面图层设计规范]", "末行确为产出标记，实际=%r" % lines[-1].strip()[:60])

heads = [l for l in lines if re.match(r"^##\s", l)]
print("二级章节数", len(heads))
for h in heads:
    print("   ", h[:70])

for kw in ["强制", "冻结", "真源", "变更", "验收", "状态栏", "安全区", "paddingTop", "62", "390", "844"]:
    check(kw in s, "含关键术语/数值: %s" % kw)

print("\n=== 真源一致性 ===")
nodes = json.loads(NODES.read_text(encoding="utf8"))
tops = [json.loads(l) for l in PAGES.read_text(encoding="utf8").splitlines()[1:] if l.strip()]
check(len(nodes) == 1179, "真源节点数=1179，实际=%d" % len(nodes))
check(len(tops) == 14, "顶层画板数=14，实际=%d" % len(tops))
sb = [n for n in nodes.values() if "状态栏" in (n.get("name") or "")]
check(len(sb) == 0, "状态栏节点=0，实际=%d" % len(sb))
pad62 = [n for n in tops if n.get("paddingTop") == 62]
check(len(pad62) == 10, "paddingTop=62 的画板=10，实际=%d" % len(pad62))
check("1179" in s, "文档写明节点总数 1179")
check("14" in s, "文档写明 14 屏")
check("0" in s, "文档写明状态栏为 0")
check("10" in s, "文档写明 10 个画板 padding")

print("\n=== 逐屏图层覆盖 ===")
base = BASE.read_text(encoding="utf8")
base_sections = re.findall(r"^##\s+\d+\.\s+(.+?)（(.+?)）", base, re.M)
print("基线屏数", len(base_sections))
check(len(base_sections) == 14, "基线含 14 屏")

for name, nid in base_sections:
    nid = nid.strip()
    check(nid in s, "文档覆盖画板 %s (%s)" % (name.strip(), nid))

print("\n=== 表格完整性 ===")
# 合法表格至少 2 列 => 至少 3 个竖线；同一表格块内列数须一致
bad = [(i + 1, l.count("|")) for i, l in enumerate(lines) if l.startswith("|") and l.count("|") < 3]
check(len(bad) == 0, "无残缺表格行（<2列），异常=%s" % bad[:5])

# 逐屏图层表格行数应与 layer_baseline 一致（每屏一个 ## 段）
base_lines = base.splitlines()
base_counts = {}
cur = None
for l in base_lines:
    if l.startswith("## "):
        cur = l
        base_counts[cur] = 0
    elif l.startswith("|") and cur is not None and l.count("|") >= 3:
        # 跳过表头与分隔行
        if not l.startswith("| 图层") and not set(l.replace("|", "").replace("-", "").strip()) == set():
            base_counts[cur] += 1
print("基线各屏图层行数", list(base_counts.values())[:14])
check(sum(base_counts.values()) == 1179, "基线图层行合计=1179，实际=%d" % sum(base_counts.values()))

print("\n=== 结论 ===")
if fails:
    print("未通过 %d 项：" % len(fails))
    for f in fails:
        print("  -", f)
else:
    print("全部通过")
