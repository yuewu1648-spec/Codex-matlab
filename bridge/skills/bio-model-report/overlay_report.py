"""Offline original-figure overlays for a BioModel-MATLAB run (standard library)."""
from __future__ import annotations

import argparse
import base64
import csv
import hashlib
import io
import json
import math
import os
import re
import stat
import struct
import sys
import tempfile
from html import escape
from pathlib import Path

MANIFEST = "report_overlays.json"
SCHEMA = "bma.figureOverlays.v1"
STAGE = "bma-figure-comparison"
KINDS = {"curve": "计算", "conditional": "条件试算", "fit": "拟合",
         "points": "原图读点", "bound": "界限", "reference": "参照"}
PALETTE = ("#007863", "#5d42b0", "#bc4208", "#145694", "#a71d54", "#79551d")


class OverlayError(ValueError):
    pass


def need(valid, reason):
    if not valid:
        raise OverlayError(reason)


def string(value, field):
    need(isinstance(value, str) and value.strip(), f"缺少 {field}")
    return value.strip()


def number(x):
    need(not isinstance(x, bool), "坐标不能为布尔值")
    try:
        y = float(x)
    except (TypeError, ValueError, OverflowError) as err:
        raise OverlayError("坐标不是数值") from err
    need(math.isfinite(y), "坐标须为有限数值")
    return y


def local(root, relative):
    """Require an explicit run-relative path. Reject links, junctions and UNC."""
    raw = string(relative, "相对路径").replace("\\", "/")
    need(not any(ord(c) < 32 for c in raw) and ":" not in raw, "不支持外部路径")
    p = root
    for part in raw.split("/"):
        need(part not in ("", ".", "..") and part.rstrip(". ") == part, "路径超出当前运行或格式不正确")
        p = p / part
        try:
            s = p.lstat()
        except FileNotFoundError:
            continue
        need(not stat.S_ISLNK(s.st_mode) and not getattr(s, "st_file_attributes", 0) & 1024,
             "不允许链接或重解析点")
    need(p.resolve().is_relative_to(root.resolve()), "路径超出当前运行")
    return p


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def digest(blob):
    return hashlib.sha256(blob).hexdigest()


def context(workspace, run):
    base = Path(workspace).resolve(strict=True)
    raw = str(run).replace("\\", "/")
    if Path(raw).is_absolute():
        raw = Path(raw).relative_to(base).as_posix()
    need(re.fullmatch(r"\.bma/runs/[^/]+", raw), "请指定当前工作区 .bma/runs/<run_id>")
    root = local(base, raw)
    meta = read_json(local(root, "run.json"))
    need(meta.get("run_id") == root.name and
         Path(meta.get("work_dir", "")).resolve() == base, "运行标识或工作区不匹配")
    return root


def authorize(root):
    """Check protocol before opening any manifest, report, CSV or image."""
    blind = local(root, "blind")
    proto = local(root, "blind/protocol.json")
    if not proto.is_file():
        need(not blind.exists() or not any(blind.iterdir()), "盲建协议缺失，未读取叠加材料")
        return None
    info = read_json(proto)
    need(info.get("status") == "revealed" and info.get("guard", {}).get("sealed") is False,
         "本次盲建尚未解封，未读取叠加材料")
    doc = string(info.get("reveal", {}).get("doc_id"), "解封文献标识")
    need(not re.search(r"[/\\:]", doc) and doc not in (".", ".."), "文献标识不正确")
    return doc


def raster(raw):
    if raw.startswith(b"\x89PNG\r\n\x1a\n") and raw[12:16] == b"IHDR" and b"IEND" in raw[-16:]:
        return ("png", *struct.unpack(">II", raw[16:24]))
    if raw[:2] == b"\xff\xd8" and raw.rstrip().endswith(b"\xff\xd9"):
        stream = io.BytesIO(raw[2:])
        while stream.read(1) == b"\xff":
            mark = stream.read(1)
            while mark == b"\xff":
                mark = stream.read(1)
            if not mark or mark[0] in (0xda, 0xd9):
                break
            length = int.from_bytes(stream.read(2), "big")
            need(length >= 2, "JPEG 段长度不正确")
            if mark[0] in (0xc0, 0xc1, 0xc2, 0xc3, 0xc5, 0xc6, 0xc7, 0xc9, 0xca, 0xcb, 0xcd, 0xce, 0xcf):
                h, w = struct.unpack(">HH", stream.read(5)[1:])
                return "jpeg", w, h
            stream.seek(length - 2, 1)
    raise OverlayError("原图或复算图必须是完整的 PNG 或 JPEG")


def image_file(root, name):
    path = local(root, name)
    need(path.suffix.lower() in (".png", ".jpg", ".jpeg") and path.is_file(), "图像不可用")
    data = path.read_bytes()
    mime, w, h = raster(data)
    need(w > 0 and h > 0, "图像尺寸不正确")
    uri = f"data:image/{mime};base64," + base64.b64encode(data).decode("ascii")
    return uri, {"file": name, "sha256": digest(data), "size": [w, h]}


class Axis:
    def __init__(self, spec, limit):
        self.unit = string(spec.get("unit"), "轴单位（无量纲填 1）")
        self.scale = spec.get("scale", "linear")
        need(self.scale in ("linear", "log"), "只支持线性或对数刻度")
        self.transform = math.log if self.scale == "log" else float
        self.a, self.b = map(number, spec["pixels"])
        lo, hi = map(number, spec["values"])
        need(0 <= self.a <= limit and 0 <= self.b <= limit and self.a != self.b, "像素校准点越界或重合")
        need(lo != hi and (self.scale != "log" or min(lo, hi) > 0), "刻度重合或对数刻度非正")
        self.start = self.transform(lo)
        diff = self.transform(hi) - self.start
        need(math.isfinite(diff) and diff != 0, "坐标范围不可分辨")
        self.factor = (self.b - self.a) / diff

    def project(self, value):
        need(self.scale != "log" or value > 0, "对数轴出现非正数据，请分段或注明适用范围")
        return number(self.a + (self.transform(value) - self.start) * self.factor)


def rows(root, layer, card):
    """Only explicit CSV columns or inline pairs. No expression evaluation."""
    need(("csv" in layer) != ("data" in layer), "图层只能指定一种数据源")
    if "data" in layer:
        need(isinstance(layer["data"], list), "内嵌坐标应为数组")
        card["source"] = "inline"
        yield from layer["data"]
        return
    name = layer["csv"]
    path = local(root, name)
    need(path.suffix.lower() == ".csv" and path.is_file(), "找不到运行内的 CSV")
    raw = path.read_bytes()
    card.update(source=name, sha256=digest(raw))
    reader = csv.DictReader(io.StringIO(raw.decode("utf-8-sig"), newline=""))
    fields = reader.fieldnames or []
    x, y = string(layer.get("x"), "横坐标列"), string(layer.get("y"), "纵坐标列")
    where = layer.get("where", {})
    need(isinstance(where, dict) and len(set(fields)) == len(fields) and
         all(k in fields for k in (x, y, *where)), "CSV 列名缺失或重复")
    for row in reader:
        need(None not in row and None not in row.values(), "CSV 列数不一致")
        if all(row[k].strip() == str(v) for k, v in where.items()):
            yield row[x], row[y]


def gap(value):
    return value is None or (isinstance(value, str) and value.strip().lower() in ("", "nan", "na"))


def layer_html(root, spec, axis_x, axes, box, key, index):
    kind = spec["kind"]
    label = string(spec.get("label"), "曲线名称")
    need(kind in KINDS, "图层类型不受支持")
    name = spec.get("axis", "y")
    y = axes[name]
    color = spec.get("color", PALETTE[index % len(PALETTE)])
    need(re.fullmatch(r"#[0-9a-fA-F]{6}", color), "颜色请用 #RRGGBB")
    space = spec.get("space", "value")
    need(space == "value" or (space == "pixel" and kind == "points"), "只有原图读点可直接使用像素")
    if space == "value":
        need(spec.get("units") == [axis_x.unit, y.unit], "数据和坐标轴单位不一致，须先显式换算")
    card = {"label": label, "kind": kind, "axis": name, "space": space,
            "units": spec.get("units"), "x": spec.get("x"), "y": spec.get("y"), "where": spec.get("where")}
    pieces, current = [], []
    count = outside = 0
    for pair in rows(root, spec, card):
        if pair is None or (isinstance(pair, (list, tuple)) and any(gap(v) for v in pair)):
            if current:
                pieces.append(current)
                current = []
            continue
        need(isinstance(pair, (list, tuple)) and len(pair) == 2, "每个坐标应为一对数值")
        u, v = map(number, pair)
        if space == "value":
            u, v = axis_x.project(u), y.project(v)
        if not (box[0]-1e-6 <= u <= box[2]+1e-6 and box[1]-1e-6 <= v <= box[3]+1e-6):
            outside += 1
        count += 1
        current.append((u, v))
    if current:
        pieces.append(current)
    need(count and (kind == "points" or all(len(part) >= 2 for part in pieces)), "曲线为空或含孤立单点")
    need(outside < count, "图层没有点落在标定框内，请核对坐标和单位")
    need(not outside or kind != "points", "读点越出标定框，请检查原图坐标")
    dash = spec.get("dashed", kind in ("bound", "fit", "conditional", "reference"))
    visible = spec.get("visible", True)
    need(isinstance(dash, bool) and isinstance(visible, bool), "图层开关必须为布尔值")
    card.update(points=count, outside=outside, segments=len(pieces), visible=visible)
    mark = 'stroke-dasharray="9 5"' if dash else ""
    width = max(1.8, (box[2]-box[0]) / 290)
    if kind == "points":
        body = "".join(f'<circle cx="{u:.3f}" cy="{v:.3f}" r="{width*1.55:.2f}" fill="white"/>'
                       for part in pieces for u, v in part)
    else:
        body = "".join('<polyline fill="none" points="' +
                       " ".join(f"{u:.3f},{v:.3f}" for u, v in part) + f'" {mark}/>' for part in pieces)
    check = "checked" if visible else ""
    caption = escape(label + " · " + KINDS[kind])
    ctrl = (f'<input type="checkbox" class="bo-switch" id="{key}" {check}>'
            f'<label for="{key}" style="--bo-color:{color}">{caption}</label>')
    geometry = (f'<g class="{key}" stroke="{color}" stroke-width="{width:.2f}" stroke-linejoin="round">'
                f'<title>{caption}</title>{body}</g>')
    return ctrl, geometry, card

CSS = """
#bma-figure-comparison{color:#183448;font-family:'Microsoft YaHei','PingFang SC',sans-serif;line-height:1.65;overflow-wrap:anywhere}
#bma-figure-comparison *{box-sizing:border-box}
#bma-figure-comparison .bo-head{background:#10364a;color:#fff;padding:24px;border-radius:12px}
#bma-figure-comparison h2{font-size:1.48rem;color:inherit;margin:0;border:none;padding:0}
#bma-figure-comparison .bo-head p{color:#e2efef;margin:8px 0}
#bma-figure-comparison .bo-links{display:flex;gap:8px;flex-wrap:wrap;margin-top:14px}
#bma-figure-comparison .bo-links a{background:#e2f5ef;color:#154e4d;padding:4px 11px;border-radius:5px;text-decoration:none}
#bma-figure-comparison article{margin:18px 0;padding:18px;border:1px solid #cadcdc;border-radius:12px;background:#fff;scroll-margin:36px}
#bma-figure-comparison h3{font-size:1.18rem;color:#163549;line-height:1.4;margin:6px 0}
#bma-figure-comparison .bo-info{font-size:13px;color:#435e70}
#bma-figure-comparison .bo-warning{padding:9px 14px;background:#fff2e5;border-left:3px solid #b86023;color:#763a14}
#bma-figure-comparison .bo-pair{margin-top:10px;display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:16px}
#bma-figure-comparison .bo-only,#bma-figure-comparison .bo-wide:checked ~ .bo-pair{grid-template-columns:minmax(0,1fr)}
#bma-figure-comparison .bo-switch{position:absolute;opacity:0;width:1px;height:1px}
#bma-figure-comparison label{display:inline-block;font-size:13px;padding:4px 9px;border:1px solid #bacad3;border-radius:6px;background:#fff;color:#425a67;cursor:pointer;margin:2px 5px 4px 0}
#bma-figure-comparison label:before{content:'□';margin-right:6px}
#bma-figure-comparison input:checked+label{background:#f1f9f7;border-color:var(--bo-color,#196863);color:var(--bo-color,#155650);font-weight:600}
#bma-figure-comparison input:checked+label:before{content:'✓'}
#bma-figure-comparison input:focus-visible+label{outline:2px solid #367fae;outline-offset:1px}
#bma-figure-comparison svg,#bma-figure-comparison img{display:block;width:100%;height:auto;max-width:1250px;margin:10px auto}
#bma-figure-comparison .bo-hide:not(:checked) ~ svg .bo-lines{display:none}
@media(max-width:1060px){#bma-figure-comparison .bo-pair{grid-template-columns:minmax(0,1fr)}}
@media print{#bma-figure-comparison .bo-links,#bma-figure-comparison input:not(:checked)+label{display:none}#bma-figure-comparison article{break-inside:avoid}}
"""
STATUS = {"quantitative": "定量对照", "qualitative": "定性对照", "not_reproduced": "未复现"}


def panel(root, spec, n, doc):
    title = string(spec.get("title"), "图号及标题")
    citation = string(spec.get("source"), "原图出处和页码")
    desc = string(spec.get("note"), "条件和限制")
    state = spec.get("status")
    need(state in STATUS, "缺少有效的复现状态")
    ident = "bmafig" + str(n)
    info = {"id": ident, "title": title, "source": citation, "status": state, "note": desc}
    warnings, css = [], []
    metric = spec.get("metric", "")
    if state == "quantitative":
        metric = string(metric, "定量指标、单位及点数")
        info["metric"] = metric
    header = (f'<article id="{ident}"><div class="bo-info">{escape(citation)} · {STATUS[state]}</div>'
              f'<h3>{escape(title)}</h3><p>{escape(desc)}</p>')
    if state == "not_reproduced":
        reason = string(spec.get("reason"), "未复现原因")
        missing = string(spec.get("unblock_precondition"), "补充条件")
        info.update(reason=reason, unblock_precondition=missing)
        return header + f'<p class="bo-warning">{escape(reason)}。需补充{escape(missing)}。</p></article>', css, info, warnings
    if metric:
        header += f'<p><b>{escape(metric)}</b></p>'
    source = string(spec.get("image"), "原图文件")
    if doc:
        need(source.startswith(f"literature/{doc}/figures/"), "盲建对照须使用协议登记的解封图")
    uri, info["image"] = image_file(root, source)
    w, h = info["image"]["size"]
    need(spec["size"] == [w, h], "原图尺寸已变，请重新标定")
    if spec.get("image_sha256"):
        need(spec["image_sha256"] == info["image"]["sha256"], "底图摘要已变，请重新标定")
    x = Axis(spec["x"], w)
    y = {name: Axis(v, h) for name, v in spec["y"].items()}
    need(bool(y), "缺少纵轴")
    v = next(iter(y.values()))
    box = list(map(number, spec.get("box", [min(x.a, x.b), min(v.a, v.b), max(x.a, x.b), max(v.a, v.b)])))
    l, t, r, b = box
    need(0 <= l < r <= w and 0 <= t < b <= h, "绘图区越界")
    info.update(x=spec["x"], y=spec["y"], box=box, layers=[])
    ctrls, parts = [], []
    for j, item in enumerate(spec["layers"]):
        key = f"{ident}l{j}"
        control, body, data = layer_html(root, item, x, y, box, key, j)
        ctrls.append(control)
        parts.append(body)
        info["layers"].append(data)
        if data["outside"]:
            warnings.append(f'{data["label"]} 有 {data["outside"]} 个数据点在原图边界外，叠加时裁切，原数据不变')
        css.append(f"#{key}:not(:checked) ~ svg .{key}" + "{display:none}")
    need(parts, "未登记可显示的图层")
    if state == "quantitative":
        need(any(k["kind"] in ("curve", "fit", "conditional") for k in info["layers"]),
             "仅有原图、读点或界限，不能标为定量复现")
    switches = (f'<input type="checkbox" class="bo-switch bo-hide" id="{ident}show" checked>'
                f'<label for="{ident}show">显示叠加</label>' + "".join(ctrls))
    original = (f'<svg role="img" aria-label="{escape(title)}" viewBox="0 0 {w} {h}" xmlns="http://www.w3.org/2000/svg">'
                f'<image href="{uri}" width="{w}" height="{h}"/>'
                f'<defs><clipPath id="{ident}clip"><rect x="{l}" y="{t}" width="{r-l}" height="{b-t}"/></clipPath></defs>'
                f'<g class="bo-lines" clip-path="url(#{ident}clip)">{"".join(parts)}</g></svg>')
    model, enlarge, layout = "", "", " bo-only"
    if spec.get("comparison"):
        pic, info["comparison"] = image_file(root, spec["comparison"])
        model = f'<div><div class="bo-info">独立绘图</div><img loading="lazy" alt="{escape(title)}的独立绘图" src="{pic}"></div>'
        enlarge = (f'<input class="bo-switch bo-wide" id="{ident}wide" type="checkbox">'
                   f'<label for="{ident}wide">单栏放大</label>')
        layout = ""
    extra = "".join(f'<p class="bo-info">{escape(line)}</p>' for line in warnings)
    return (header + enlarge + f'<div class="bo-pair{layout}"><div>{switches}{original}</div>{model}</div>'
            + extra + "</article>", css, info, warnings)


def publish(folder, outputs):
    """Stage files locally. Never replace the base report or its model card."""
    staged = []
    try:
        for filename, content in outputs.items():
            out = local(folder, filename)
            if out.exists():
                with out.open("rb") as head:
                    need(b"bma.figureOverlays.v1" in head.read(300), f"保留已有的非组件文件 {filename}")
            with tempfile.NamedTemporaryFile("w", dir=folder, encoding="utf-8", delete=False, newline="\n") as tmp:
                staged.append((Path(tmp.name), out))
                tmp.write(content)
        for tmp, out in staged:
            os.replace(tmp, out)
    finally:
        for tmp, _ in staged:
            tmp.unlink(missing_ok=True)


def build(workspace, run):
    root = context(workspace, run)
    cfgfile = local(root, MANIFEST)
    if not cfgfile.exists():
        return {"status": "absent"}
    doc = authorize(root)
    config = read_json(cfgfile)
    need(config.get("schema") == SCHEMA, "不支持的叠加清单版本")
    need(isinstance(config.get("panels"), list) and config["panels"], "清单缺少 panels")
    title = string(config.get("title", "原图与模型曲线"), "标题")
    stage = "授权解封后对照" if doc else "文献图对照"
    cards, blocks, links, warnings, styles = [], [], [], [], [CSS]
    for idx, spec in enumerate(config["panels"], 1):
        try:
            body, css, item, notes = panel(root, spec, idx, doc)
        except (ValueError, IndexError, KeyError, AttributeError, TypeError, OSError, csv.Error, struct.error) as err:
            label = str(spec.get("title", f"图 {idx}")) if isinstance(spec, dict) else f"图 {idx}"
            why = str(err) if isinstance(err, OverlayError) else "清单字段、坐标或文件不可用"
            advice = "核对原图、刻度、数据列、单位与适用范围"
            item = {"title": label, "id": f"bmafig{idx}", "status": "not_reproduced",
                    "reason": why, "unblock_precondition": advice}
            body = (f'<article id="bmafig{idx}"><h3>{escape(label)}</h3>'
                    f'<p class="bo-warning">未生成叠加。{escape(why)}。请{advice}。</p></article>')
            notes, css = [why], []
        warnings.extend(f"{item['title']} · {a}" for a in notes)
        links.append(f'<a href="#{item["id"]}">{idx:02d}</a>')
        cards.append(item)
        blocks.append(body)
        styles.extend(css)
    info = escape(str(config.get("note", "")))
    css = "<style>" + "\n".join(styles) + "</style>"
    section = (f'<section id="{STAGE}"><div class="bo-head"><h2>{escape(title)}</h2>'
               f'<p>{stage}　/　{info}</p><p>点击图层名称逐条切换，取消“显示叠加”查看原图。'
               '界限、条件曲线和拟合曲线各自标明，读点对照不能单独证明独立验证。</p>'
               f'<div class="bo-links">{"".join(links)}</div></div>{"".join(blocks)}</section>')
    tag = "<!-- bma.figureOverlays.v1 -->"
    page = ('<!doctype html>' + tag + '<html lang="zh-CN"><head><meta charset="utf-8">'
            '<meta name="viewport" content="width=device-width, initial-scale=1">'
            f'<title>{escape(title)}</title><style>body{{background:#f3f6f7;margin:24px auto;max-width:1500px;padding:0 3%}}</style>'
            + css + '</head><body>' + section + '</body></html>')
    folder = local(root, "report")
    base = local(folder, "report.html")
    record = {"schema": SCHEMA, "stage": stage, "manifest_sha256": digest(cfgfile.read_bytes()),
              "panels": cards, "warnings": warnings}
    outputs = {"overlays.html": page}
    if base.is_file():
        raw = base.read_bytes()
        original = raw.decode("utf-8-sig")
        need("</head>" in original and "</body>" in original and f'id="{STAGE}"' not in original,
             "基础报告格式不符或已经叠加，未改动原件")
        record["base_sha256"] = digest(raw)
        merged = original.replace("<head>", "<head>" + tag, 1).replace("</head>", css + "</head>", 1)
        if tag not in merged[:300]:
            merged = tag + merged
        place = next((p for p in ('<section id="figures">', '<section id="refs">', "<footer>", "</body>") if p in merged), None)
        merged = merged.replace(place, section + "\n" + place, 1)
        toc_item = f'<li><a href="#{STAGE}">{escape(title)} · {stage}</a></li>'
        merged = re.sub(r'(<nav class="toc">.*?<ol>)', lambda m: m[1] + toc_item, merged, count=1, flags=re.S)
        outputs["report_with_overlays.html"] = merged
    record["files"] = {name: digest(text.encode("utf-8")) for name, text in outputs.items()}
    outputs["overlay_card.json"] = json.dumps(record, ensure_ascii=False, indent=2, allow_nan=False) + "\n"
    need(authorize(root) == doc, "解封状态变化，已停止发布")
    folder.mkdir(exist_ok=True)
    publish(folder, outputs)
    return {"status": "rendered", "panels": len(cards), "overlaid": sum("layers" in c for c in cards),
            "files": [f"report/{name}" for name in outputs], "warnings": warnings}


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--run", required=True, help=".bma/runs/<run_id>")
    args = cli.parse_args()
    try:
        result = build(Path.cwd(), args.run)
        print(json.dumps(result, ensure_ascii=False))
    except (ValueError, OSError, TypeError, AttributeError, KeyError) as exc:
        print(f"原图叠加未执行。{exc}", file=sys.stderr)
        sys.exit(2)
