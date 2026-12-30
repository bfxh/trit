#!/usr/bin/env python3
"""原生 OOXML（XLSX/DOCX/PPTX）物化与确定性检查，供 work_bench 复用。

只用标准库 zipfile + ElementTree：XLSX 继续由 openpyxl 负责，DOCX/PPTX
生成最小合法 OOXML 包含文本、标题层级与项目符号；检查器只验证结构/文本，
不把“能读文本”冒充像素级版式保真。
"""
from __future__ import annotations

import re
import zipfile
from pathlib import Path
from typing import Any
from xml.etree import ElementTree as ET
from xml.sax.saxutils import escape

W = "http://schemas.openxmlformats.org/wordprocessingml/2006/main"
A = "http://schemas.openxmlformats.org/drawingml/2006/main"
P = "http://schemas.openxmlformats.org/presentationml/2006/main"
R = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
PKG = "http://schemas.openxmlformats.org/package/2006/relationships"
CT = "http://schemas.openxmlformats.org/package/2006/content-types"


def _q(ns: str, tag: str) -> str:
    return f"{{{ns}}}{tag}"


def _write_zip(path: Path, parts: dict[str, str]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as zf:
        for name in sorted(parts):
            info = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            zf.writestr(info, parts[name].encode("utf-8"))


def write_xlsx(path: Path, spec: dict[str, Any]) -> None:
    try:
        from openpyxl import Workbook
    except ImportError as exc:  # pragma: no cover - depends on host
        raise RuntimeError("openpyxl is required for native XLSX tasks") from exc
    path.parent.mkdir(parents=True, exist_ok=True)
    wb = Workbook()
    wb.remove(wb.active)
    sheets = spec.get("sheets")
    if isinstance(sheets, dict):
        sheets = [{"name": name, "rows": rows} for name, rows in sheets.items()]
    if not sheets:
        raise ValueError("xlsx spec needs sheets")
    for sheet in sheets:
        ws = wb.create_sheet(str(sheet.get("name") or "Sheet1"))
        for row in sheet.get("rows", []):
            ws.append(row)
    wb.save(path)


# ---------------------------------------------------------------------------
# DOCX
# ---------------------------------------------------------------------------

def _docx_paragraph_xml(text: str, heading: int = 0) -> str:
    ppr = ""
    if heading:
        ppr = f'<w:pPr><w:pStyle w:val="Heading{max(1, min(heading, 3))}"/></w:pPr>'
    return (
        f"<w:p>{ppr}<w:r><w:t xml:space=\"preserve\">{escape(str(text))}</w:t>"
        "</w:r></w:p>"
    )


def write_docx(path: Path, spec: dict[str, Any]) -> None:
    paragraphs = spec.get("paragraphs")
    if not isinstance(paragraphs, list) or not paragraphs:
        raise ValueError("docx spec needs paragraphs")
    body: list[str] = []
    for item in paragraphs:
        if isinstance(item, str):
            body.append(_docx_paragraph_xml(item))
        elif isinstance(item, dict):
            raw_heading = item.get("heading", 0)
            heading = int(raw_heading) if isinstance(raw_heading, int) and not isinstance(raw_heading, bool) else (1 if raw_heading else 0)
            body.append(_docx_paragraph_xml(str(item.get("text", "")), heading))
        else:
            raise ValueError(f"unsupported docx paragraph: {type(item).__name__}")
    document = (
        f'<w:document xmlns:w="{W}"><w:body>'
        + "".join(body)
        + '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/></w:sectPr>'
        "</w:body></w:document>"
    )
    styles = (
        f'<w:styles xmlns:w="{W}">'
        + "".join(
            f'<w:style w:type="paragraph" w:styleId="Heading{level}">'
            f'<w:name w:val="heading {level}"/>'
            f'<w:pPr><w:outlineLvl w:val="{level - 1}"/></w:pPr></w:style>'
            for level in (1, 2, 3)
        )
        + "</w:styles>"
    )
    content_types = (
        f'<Types xmlns="{CT}">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/word/document.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        '<Override PartName="/word/styles.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
        "</Types>"
    )
    root_rels = (
        f'<Relationships xmlns="{PKG}">'
        '<Relationship Id="rId1" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
        'Target="word/document.xml"/></Relationships>'
    )
    _write_zip(path, {
        "[Content_Types].xml": content_types,
        "_rels/.rels": root_rels,
        "word/document.xml": document,
        "word/styles.xml": styles,
    })


def _docx_parse(artifact: Path) -> list[tuple[int, str]]:
    with zipfile.ZipFile(artifact) as zf:
        raw = zf.read("word/document.xml")
    root = ET.fromstring(raw)
    out: list[tuple[int, str]] = []
    for p in root.iter(_q(W, "p")):
        text = "".join(t.text or "" for t in p.iter(_q(W, "t"))).strip()
        if not text:
            continue
        level = 0
        style = p.find(f"{_q(W, 'pPr')}/{_q(W, 'pStyle')}")
        if style is not None:
            val = str(style.attrib.get(_q(W, "val"), ""))
            match = re.match(r"(?i)^heading\s*([1-9])$", val)
            if match:
                level = int(match.group(1))
            elif val.lower() == "title":
                level = 1
        if not level:
            outline = p.find(f"{_q(W, 'pPr')}/{_q(W, 'outlineLvl')}")
            if outline is not None:
                try:
                    level = int(outline.attrib.get(_q(W, "val"), "0")) + 1
                except ValueError:
                    level = 0
        out.append((level, text))
    return out


# ---------------------------------------------------------------------------
# PPTX
# ---------------------------------------------------------------------------

def _pptx_slide_xml(slide: dict[str, Any]) -> str:
    title = str(slide.get("title", ""))
    bullets = slide.get("bullets") or []
    if not isinstance(bullets, list):
        raise ValueError("pptx slide bullets must be a list")
    title_shape = (
        '<p:sp><p:nvSpPr><p:cNvPr id="2" name="Title 1"/>'
        '<p:cNvSpPr><a:spLocks noGrp="1"/></p:cNvSpPr>'
        '<p:nvPr><p:ph type="title"/></p:nvPr></p:nvSpPr>'
        '<p:spPr><a:xfrm><a:off x="838200" y="365125"/>'
        '<a:ext cx="10515600" cy="1325563"/></a:xfrm></p:spPr>'
        '<p:txBody><a:bodyPr/><a:lstStyle/><a:p><a:r><a:rPr lang="zh-CN" sz="3200"/>'
        f"<a:t>{escape(title)}</a:t></a:r></a:p></p:txBody></p:sp>"
    )
    body_paras = "".join(
        '<a:p><a:pPr><a:buChar char="•"/></a:pPr>'
        f"<a:r><a:rPr lang=\"zh-CN\" sz=\"1800\"/><a:t>{escape(str(bullet))}</a:t></a:r></a:p>"
        for bullet in bullets
    )
    body_shape = (
        '<p:sp><p:nvSpPr><p:cNvPr id="3" name="Content Placeholder 2"/>'
        '<p:cNvSpPr><a:spLocks noGrp="1"/></p:cNvSpPr>'
        '<p:nvPr><p:ph idx="1"/></p:nvPr></p:nvSpPr>'
        '<p:spPr><a:xfrm><a:off x="838200" y="1825625"/>'
        '<a:ext cx="10515600" cy="4351338"/></a:xfrm></p:spPr>'
        f'<p:txBody><a:bodyPr/><a:lstStyle/>{body_paras}</p:txBody></p:sp>'
    )
    return (
        f'<p:sld xmlns:a="{A}" xmlns:r="{R}" xmlns:p="{P}"><p:cSld><p:spTree>'
        '<p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>'
        '<p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/>'
        '<a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>'
        + title_shape + body_shape
        + "</p:spTree></p:cSld></p:sld>"
    )


def _empty_sp_tree() -> str:
    return (
        '<p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/>'
        "<p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>"
        '<p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/>'
        '<a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr></p:spTree>'
    )


def write_pptx(path: Path, spec: dict[str, Any]) -> None:
    slides = spec.get("slides")
    if not isinstance(slides, list) or not slides:
        raise ValueError("pptx spec needs slides")
    parts: dict[str, str] = {}
    overrides = [
        '<Override PartName="/ppt/presentation.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>',
        '<Override PartName="/ppt/slideMasters/slideMaster1.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml"/>',
        '<Override PartName="/ppt/slideLayouts/slideLayout1.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml"/>',
        '<Override PartName="/ppt/theme/theme1.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/>',
    ]
    pres_rels = [
        '<Relationship Id="rId1" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" '
        'Target="slideMasters/slideMaster1.xml"/>'
    ]
    slide_ids: list[str] = []
    for index, slide in enumerate(slides, 1):
        if not isinstance(slide, dict):
            raise ValueError("pptx slide must be an object")
        slide_ids.append(f'<p:sldId id="{255 + index}" r:id="rId{index + 1}"/>')
        pres_rels.append(
            f'<Relationship Id="rId{index + 1}" '
            'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" '
            f'Target="slides/slide{index}.xml"/>'
        )
        parts[f"ppt/slides/slide{index}.xml"] = _pptx_slide_xml(slide)
        parts[f"ppt/slides/_rels/slide{index}.xml.rels"] = (
            f'<Relationships xmlns="{PKG}"><Relationship Id="rId1" '
            'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" '
            'Target="../slideLayouts/slideLayout1.xml"/></Relationships>'
        )
        overrides.append(
            f'<Override PartName="/ppt/slides/slide{index}.xml" '
            'ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>'
        )
    parts["[Content_Types].xml"] = (
        f'<Types xmlns="{CT}">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        + "".join(overrides) + "</Types>"
    )
    parts["_rels/.rels"] = (
        f'<Relationships xmlns="{PKG}"><Relationship Id="rId1" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
        'Target="ppt/presentation.xml"/></Relationships>'
    )
    parts["ppt/presentation.xml"] = (
        f'<p:presentation xmlns:a="{A}" xmlns:r="{R}" xmlns:p="{P}">'
        '<p:sldMasterIdLst><p:sldMasterId id="2147483648" r:id="rId1"/></p:sldMasterIdLst>'
        f"<p:sldIdLst>{''.join(slide_ids)}</p:sldIdLst>"
        '<p:sldSz cx="12192000" cy="6858000"/><p:notesSz cx="6858000" cy="9144000"/>'
        "</p:presentation>"
    )
    parts["ppt/_rels/presentation.xml.rels"] = (
        f'<Relationships xmlns="{PKG}">' + "".join(pres_rels) + "</Relationships>"
    )
    parts["ppt/slideLayouts/slideLayout1.xml"] = (
        f'<p:sldLayout xmlns:a="{A}" xmlns:r="{R}" xmlns:p="{P}" type="titleAndContent" preserve="1">'
        f'<p:cSld name="Title and Content">{_empty_sp_tree()}</p:cSld>'
        '<p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sldLayout>'
    )
    parts["ppt/slideLayouts/_rels/slideLayout1.xml.rels"] = (
        f'<Relationships xmlns="{PKG}"><Relationship Id="rId1" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" '
        'Target="../slideMasters/slideMaster1.xml"/></Relationships>'
    )
    parts["ppt/slideMasters/slideMaster1.xml"] = (
        f'<p:sldMaster xmlns:a="{A}" xmlns:r="{R}" xmlns:p="{P}">'
        f'<p:cSld name="Office Theme">{_empty_sp_tree()}</p:cSld>'
        '<p:clrMap bg1="lt1" tx1="dk1" bg2="lt2" tx2="dk2" accent1="accent1" '
        'accent2="accent2" accent3="accent3" accent4="accent4" accent5="accent5" '
        'accent6="accent6" hlink="hlink" folHlink="folHlink"/>'
        '<p:sldLayoutIdLst><p:sldLayoutId id="2147483649" r:id="rId1"/></p:sldLayoutIdLst>'
        "</p:sldMaster>"
    )
    parts["ppt/slideMasters/_rels/slideMaster1.xml.rels"] = (
        f'<Relationships xmlns="{PKG}">'
        '<Relationship Id="rId1" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" '
        'Target="../slideLayouts/slideLayout1.xml"/>'
        '<Relationship Id="rId2" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme" '
        'Target="../theme/theme1.xml"/></Relationships>'
    )
    parts["ppt/theme/theme1.xml"] = (
        f'<a:theme xmlns:a="{A}" name="Office Theme"><a:themeElements>'
        '<a:clrScheme name="Office">'
        '<a:dk1><a:sysClr val="windowText" lastClr="000000"/></a:dk1>'
        '<a:lt1><a:sysClr val="window" lastClr="FFFFFF"/></a:lt1>'
        '<a:dk2><a:srgbClr val="44546A"/></a:dk2><a:lt2><a:srgbClr val="E7E6E6"/></a:lt2>'
        '<a:accent1><a:srgbClr val="4472C4"/></a:accent1>'
        '<a:accent2><a:srgbClr val="ED7D31"/></a:accent2>'
        '<a:accent3><a:srgbClr val="A5A5A5"/></a:accent3>'
        '<a:accent4><a:srgbClr val="FFC000"/></a:accent4>'
        '<a:accent5><a:srgbClr val="5B9BD5"/></a:accent5>'
        '<a:accent6><a:srgbClr val="70AD47"/></a:accent6>'
        '<a:hlink><a:srgbClr val="0563C1"/></a:hlink>'
        '<a:folHlink><a:srgbClr val="954F72"/></a:folHlink></a:clrScheme>'
        '<a:fontScheme name="Office"><a:majorFont><a:latin typeface="Calibri"/>'
        '<a:ea typeface=""/><a:cs typeface=""/></a:majorFont>'
        '<a:minorFont><a:latin typeface="Calibri"/><a:ea typeface=""/>'
        '<a:cs typeface=""/></a:minorFont></a:fontScheme>'
        '<a:fmtScheme name="Office"><a:fillStyleLst><a:solidFill><a:srgbClr val="FFFFFF"/>'
        '</a:solidFill></a:fillStyleLst><a:lnStyleLst><a:ln w="9525"/></a:lnStyleLst>'
        '<a:effectStyleLst><a:effectStyle><a:effectLst/></a:effectStyle></a:effectStyleLst>'
        '<a:bgFillStyleLst><a:solidFill><a:srgbClr val="FFFFFF"/></a:solidFill>'
        "</a:bgFillStyleLst></a:fmtScheme></a:themeElements></a:theme>"
    )
    _write_zip(path, parts)


def _pptx_parse(artifact: Path) -> list[dict[str, Any]]:
    with zipfile.ZipFile(artifact) as zf:
        presentation = ET.fromstring(zf.read("ppt/presentation.xml"))
        rels_root = ET.fromstring(zf.read("ppt/_rels/presentation.xml.rels"))
        rels = {
            rel.attrib.get("Id"): rel.attrib.get("Target")
            for rel in rels_root.iter(_q(PKG, "Relationship"))
        }
        slides: list[dict[str, Any]] = []
        for sld_id in presentation.iter(_q(P, "sldId")):
            rid = sld_id.attrib.get(_q(R, "id"))
            target = rels.get(rid)
            if not target:
                raise ValueError(f"slide relationship missing: {rid}")
            slide_name = "ppt/" + target.lstrip("/")
            if not slide_name.startswith("ppt/"):
                slide_name = "ppt/" + slide_name
            root = ET.fromstring(zf.read(slide_name))
            title_parts: list[str] = []
            body_parts: list[str] = []
            bullets = 0
            for shape in root.iter(_q(P, "sp")):
                ph = shape.find(f"{_q(P, 'nvSpPr')}/{_q(P, 'nvPr')}/{_q(P, 'ph')}")
                ph_type = ph.attrib.get("type", "body") if ph is not None else "body"
                is_title = ph_type in ("title", "ctrTitle")
                for para in shape.iter(_q(A, "p")):
                    text = "".join(t.text or "" for t in para.iter(_q(A, "t"))).strip()
                    ppr = para.find(_q(A, "pPr"))
                    has_bullet = ppr is not None and (
                        ppr.find(_q(A, "buChar")) is not None
                        or ppr.find(_q(A, "buAutoNum")) is not None
                    )
                    if is_title:
                        if text:
                            title_parts.append(text)
                    else:
                        if text:
                            body_parts.append(text)
                        if text and has_bullet:
                            bullets += 1
            slides.append({
                "title": " ".join(title_parts),
                "text": "\n".join(title_parts + body_parts),
                "bullets": bullets,
            })
        return slides


def check_ooxml(kind: str, artifact: Path, check: dict[str, Any]) -> tuple[bool, str]:
    values = check.get("values") or []
    try:
        if kind.startswith("docx_"):
            paragraphs = _docx_parse(artifact)
            text = "\n".join(text for _, text in paragraphs)
            if kind == "docx_headings":
                headings = [text for level, text in paragraphs if level > 0]
                missing = [v for v in values if v not in headings]
                return (not missing), ("headings ok" if not missing else "missing headings: " + ", ".join(missing))
            if kind == "docx_text_contains":
                missing = [v for v in values if v not in text]
                return (not missing), ("text ok" if not missing else "missing phrases: " + ", ".join(missing))
            if kind == "docx_min_chars":
                count = len(re.findall(r"\S", text))
                want = int(check.get("value", 0))
                return count >= want, f"non-space chars={count} need>={want}"
        if kind.startswith("pptx_"):
            slides = _pptx_parse(artifact)
            if kind == "pptx_slide_count":
                count = len(slides)
                if "equals" in check:
                    return count == int(check["equals"]), f"slides={count} need={check['equals']}"
                lo = int(check.get("min", 0))
                hi = int(check["max"]) if "max" in check else 10**9
                return lo <= count <= hi, f"slides={count} need[{lo},{hi}]"
            if kind == "pptx_slide_bullets_min":
                need = int(check.get("min", 1))
                bad = [i + 1 for i, slide in enumerate(slides) if slide["bullets"] < need]
                return (not bad), ("bullets ok" if not bad else f"slides with too few bullets: {bad}")
            if kind == "pptx_text_contains":
                text = "\n".join(slide["text"] for slide in slides)
                missing = [v for v in values if v not in text]
                return (not missing), ("text ok" if not missing else "missing phrases: " + ", ".join(missing))
        return False, f"unknown OOXML check: {kind}"
    except Exception as exc:
        return False, f"{kind} raised {type(exc).__name__}: {exc}"