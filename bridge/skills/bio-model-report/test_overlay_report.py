"""Offline tests. Synthetic ordinary and blind directories live under a new temp directory."""
import json
import struct
import sys
import tempfile
import unittest
import zlib
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import overlay_report as overlay


def png(w, h):
    def block(k, data):
        return struct.pack(">I", len(data)) + k + data + struct.pack(">I", zlib.crc32(k + data))
    return (b"\x89PNG\r\n\x1a\n" + block(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
            + block(b"IDAT", zlib.compress((b"\0" + b"\xff" * 3*w)*h)) + block(b"IEND", b""))


class ReportTests(unittest.TestCase):
    def setUp(self):
        cwd = Path.cwd().resolve()
        tmp = tempfile.TemporaryDirectory(prefix="overlay-test-", dir=cwd)
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name)
        self.run = ".bma/runs/r-test"
        self.root = self.base / self.run
        self.report = self.root / "report"
        self.report.mkdir(parents=True)
        self.put("run.json", {"run_id":"r-test", "work_dir":str(self.base)})
        self.bg = "literature/paper/figures/F01.png"
        bg = self.root/self.bg
        bg.parent.mkdir(parents=True)
        bg.write_bytes(png(300,200))
        self.layer = {"label":"A < x", "kind":"curve", "units":["s","µM"],
                      "data":[[1,0],[10,0.5],[100,1]]}
        self.panel = {"title":"图 1", "source":"测试材料 p.1", "status":"qualitative",
                      "note":"单元测试", "image":self.bg, "size":[300,200],
                      "x":{"unit":"s","scale":"log","pixels":[25,275],"values":[1,100]},
                      "y":{"y":{"unit":"µM","pixels":[190,10],"values":[0,1]}},
                      "layers":[self.layer]}
        self.spec = {"schema":overlay.SCHEMA, "panels":[self.panel]}

    def put(self, name, doc):
        fn = self.root / name
        fn.parent.mkdir(parents=True, exist_ok=True)
        fn.write_text(json.dumps(doc),encoding="utf8")

    def build(self):
        self.put(overlay.MANIFEST,self.spec)
        out = overlay.build(self.base,self.run)
        return out,(self.report/"overlays.html").read_text(encoding="utf8")

    def test_absent_does_not_touch_report(self):
        self.assertEqual(overlay.build(self.base,self.run),{"status":"absent"})
        self.assertFalse(list(self.report.iterdir()))

    def test_source_immutable_and_no_duplication(self):
        original = '<html><head></head><body><nav class="toc"><ol></ol></nav><section id="figures"></section></body></html>'
        base = self.report/"report.html"
        base.write_text(original,encoding="utf8")
        self.panel["comparison"]=self.bg
        out,page = self.build()
        self.assertEqual(out["overlaid"],1)
        self.assertIn("25.000,190.000 150.000,100.000 275.000,10.000",page)
        self.assertIn("A &lt; x",page)
        self.assertNotIn("<script",page)
        self.assertEqual(page.count("data:image/png;base64,"),2)
        self.assertIn("#bmafig1l0:not(:checked) ~ svg .bmafig1l0",page)
        merged = self.report/"report_with_overlays.html"
        first = merged.read_bytes()
        self.build()
        self.assertEqual(merged.read_bytes(),first)
        self.assertEqual(base.read_text(encoding="utf8"),original)
        self.assertEqual(first.count(b'id="bma-figure-comparison"'),1)
        self.assertIn(b'href="#bma-figure-comparison"',first)

    def test_seal_blocks_before_config_or_assets(self):
        self.put(overlay.MANIFEST,self.spec)
        for status,flag in [("sealed",True),("stopped_with_limits",False),("revealed",True)]:
            self.put("blind/protocol.json",{"status":status,"guard":{"sealed":flag},"reveal":{"doc_id":"paper"}})
            seen=[]
            before=overlay.read_json
            def read(path):
                seen.append(path.name)
                return before(path)
            with patch.object(overlay,"read_json",side_effect=read),patch.object(overlay,"image_file") as image:
                with self.assertRaises(overlay.OverlayError):
                    overlay.build(self.base,self.run)
                self.assertNotIn(overlay.MANIFEST,seen)
                image.assert_not_called()
        self.assertFalse(list(self.report.iterdir()))

    def test_revealed_preserves_document_scope(self):
        self.put("blind/protocol.json",{"status":"revealed","guard":{"sealed":False},"reveal":{"doc_id":"paper"}})
        self.assertEqual(self.build()[0]["overlaid"],1)
        self.panel["image"]="literature/other/figures/F01.png"
        self.assertEqual(self.build()[0]["overlaid"],0)

    def test_csv_filter_secondary_axis_and_gaps(self):
        self.panel["y"]["rate"]={"scale":"log","unit":"%","values":[1,100],"pixels":[190,10]}
        (self.root/"data.csv").write_text('group,t,rate\n"a,b",1,1\n"a,b",10,10\n"a,b",10,NaN\n"a,b",10,11\n"a,b",100,100\nskip,1,100\n',encoding="utf-8-sig")
        self.panel["layers"].append({"label":"rate","kind":"fit","csv":"data.csv","x":"t","y":"rate",
                                     "axis":"rate","units":["s","%"],"where":{"group":"a,b"}})
        self.panel["layers"].append({"label":"obs","kind":"points","space":"pixel","data":[[35,65]],"visible":False})
        result,page=self.build()
        self.assertEqual(result["overlaid"],1)
        self.assertEqual(page.count("<polyline"),3)
        self.assertIn('cx="35.000" cy="65.000"',page)
        self.assertIn('150.000,96.275',page)
        self.assertIn('stroke-dasharray="9 5"',page)

    def test_nonpositive_and_bounds(self):
        self.layer["data"]=[[0,0],[1,1]]
        self.assertEqual(self.build()[0]["overlaid"],0)
        self.layer["data"]=[[1,0],[10,1],[1000,2]]
        out,page=self.build()
        self.assertEqual(out["overlaid"],1)
        self.assertIn("1 个数据点",page)
        self.assertIn('clip-path="url(#bmafig1clip)"',page)

    def test_invalid_panel_keeps_failure_explanation(self):
        self.spec["panels"].append({"title":"B","status":"not_reproduced","note":"无轨迹","source":"p.2",
                                    "reason":"无参数","unblock_precondition":"剂量"})
        self.panel["size"]=[400,300]
        out,page=self.build()
        self.assertEqual(out["overlaid"],0)
        self.assertNotIn("<svg",page)
        self.assertIn("尺寸已变",page)
        self.assertIn("无参数",page)
        self.assertIn("剂量",page)

    def test_axis_unit_scale_and_digest_checks(self):
        for key,bad in [("units",["min","µM"]),("kind","misc"),("color","url(fake)")]:
            self.panel["layers"]=[dict(self.layer,**{key:bad})]
            self.assertEqual(self.build()[0]["overlaid"],0)
        self.panel["layers"]=[self.layer]
        self.panel["x"]["values"]=[10,10]
        self.assertEqual(self.build()[0]["overlaid"],0)
        self.panel["x"]["values"]=[1,100]
        self.panel["image_sha256"]="wrong"
        self.assertEqual(self.build()[0]["overlaid"],0)

    def test_quantitative_requires_metric_and_simulated_series(self):
        self.panel["status"]="quantitative"
        self.assertEqual(self.build()[0]["overlaid"],0)
        self.panel["metric"]="MAE 0.1 µM (n=2)"
        self.assertEqual(self.build()[0]["overlaid"],1)
        self.layer["kind"]="bound"
        self.assertEqual(self.build()[0]["overlaid"],0)

    def test_input_and_output_boundaries(self):
        for p in ("../other.png","C:/dir/other.png","//dir/f.png","a/../f.png","https://test/f.png"):
            with self.assertRaises(overlay.OverlayError):
                overlay.local(self.root,p)
        other=self.report/"overlays.html"
        other.write_text("user content",encoding="utf8")
        with self.assertRaises(overlay.OverlayError):
            self.build()
        self.assertEqual(other.read_text(),"user content")
        self.put("run.json",{"run_id":"another-run","work_dir":str(self.base)})
        with self.assertRaises(overlay.OverlayError):
            self.build()

    def test_data_absent_and_reversed_axes(self):
        self.panel["x"]["pixels"]=[275,25]
        self.assertIn("275.000,190.000 150.000,100.000 25.000,10.000",self.build()[1])
        self.panel["layers"]=[{"kind":"curve","label":"absent","units":["s","µM"],"csv":"missing.csv","x":"x","y":"y"}]
        self.assertEqual(self.build()[0]["overlaid"],0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
