# 文献原图叠加与报告编排

## 适用范围

已有合法可读的原图、可靠刻度和同量纲的可比较数据时，报告默认安排可开关的原图叠加。先选能检验结论的关键面板，将其余结果放附录。原始复现矩阵、来源、单位、假设和失败原因照常保留。用户只要文字或指定其他呈现方式时遵循用户要求。

盲建封印期间不接触主文献图、标定文件、来自主文献的读点或旧叠加页。完成冻结不会自动解封。用户明确授权且 Agent 记录已解封后，再创建主文献叠加清单。组件只读取所选 run 的已登记主文献图目录。普通任务没有盲建协议时只接受本次运行内的文件。若为封印期允许的参考文献，仍可依原有流程并排展示，禁止用这些路径替代被封印的正文。

## 从图到报告

1. 在原图的原始像素尺寸下校准绘图区。原点在左上方，横向向右，纵向向下。每根轴至少取两个刻度作为锚点。用另一个可辨认刻度核对方向、线性或对数关系。双轴各自标定。剪裁、旋转、缩放后必须重新标定。登记出处、页码、图号、图像尺寸，建议记录 SHA-256。
2. 从实际计算输出取横纵数据与单位，明确工作条件。先处理时间零点和单位，披露转换。不得通过拉伸、平移、重新归一或对图拟合来伪造吻合。若先校准后外推，分别建立拟合层与预测层。界限、图像读点和条件试算必须分层。选择 1–3 条默认可见曲线，其他可按需开启。
3. 在当前运行根目录准备 `report_overlays.json`，所有文件相对于此目录。图像须为 PNG/JPEG，数据来自 UTF-8 CSV 或内嵌数值对。组件不扫描其他运行，也不请求网络。下方清单是格式示意，数值与文件名均为虚构，不得当成研究依据。
4. 先运行常规 `bma_report_build`。已有 HTML 时，叠加章节加入报告副本，并产生离线单页。如果只做一次补充对照，可在既有 run 上直接执行组件，保留前一次完整报告。在工具已回传本次叠加产物时只需核验。工具没有自动回传时，用安装根目录 bridge/skills/bio-model-report 中的脚本完成下述编排。
5. 检查 `report/overlay_card.json` 的状态、图层、数据列、单位、来源散列、样本数、裁切和警告。逐张查看线宽、读点、遮挡、坐标方向和开关。报告保留可独立查看的计算图，尤其是有裁切、相图或多量纲时。提示边界外的点与缺失值。只交付本次成功生成并核对的文件。

## 最小示意

```json
{
  "schema": "bma.figureOverlays.v1",
  "title": "原图与计算曲线",
  "note": "同一实验条件，未用图中读点拟合。",
  "panels": [{
    "title": "图 2A　响应随时间的变化",
    "source": "示意来源 · 第 12 页，图 2A",
    "note": "实线为模型结果，圆点为人工读点。",
    "status": "qualitative",
    "image": "literature/doc/figures/example.png",
    "size": [1000,650],
    "comparison": "figures/reproduction/example.png",
    "box": [90,30,930,590],
    "x": {"pixels":[90,930],"values":[0,60],"unit":"s"},
    "y": {
      "y": {"pixels":[590,30],"values":[0,5],"unit":"mM"},
      "fraction": {"pixels":[590,30],"values":[0.1,100],"scale":"log","unit":"%"}
    },
    "layers": [
      {"kind":"curve","label":"模型 A","csv":"data/prediction.csv","x":"time","y":"value","units":["s","mM"]},
      {"kind":"conditional","label":"替代条件","axis":"fraction","data":[[0,1],[30,10],[60,15]],"units":["s","%"],"visible":false},
      {"kind":"points","label":"测量","space":"pixel","data":[[90,520],[510,310],[930,250]]}
    ]
  }, {
    "title":"图 2B",
    "source":"示意来源 · 第 12 页",
    "status":"not_reproduced",
    "note":"该条件未作模拟。",
    "reason":"原文未给输入序列",
    "unblock_precondition":"经核验的时间和输入值"
  }]
}
```

## 字段约定

- `image` 是对应原图，`size` 为宽高，`image_sha256` 可选。盲建解封后原图取 `literature/<协议 reveal.doc_id>/figures/`。可选 `comparison` 为独立计算图。文件和脚本不能使用其他工作区、URL、绝对路径、链接或父目录。
- `box` 为左、上、右、下，以原图像素计。若省略，使用横轴和第一纵轴标定端点围成的框。锚点不在边界或有多个面板时必须填写。横轴 `x` 和各纵轴都用 `pixels` 逐一对应 `values`。可用 `linear` 或 `log`，支持反向轴。纵轴引用名默认为 `y`。对数刻度和数据必须为正。多子图用多条 panel 记录。
- `layers` 支持 `curve`、`fit`、`conditional`、`bound`、`points`、`reference`。每层独立勾选。可用 `color` 指定六位十六进制色，`visible` 指定初始可见性，`dashed` 控制虚线。默认拟合、条件、界限和参照为虚线。
- 数值坐标的 `units` 必须与横轴及本层纵轴一致。无量纲可用 `"1"`。仅原图读点可用 `space:"pixel"`。曲线按原始顺序连接，闭环不按横轴重排。内嵌数组的 null 或 CSV 的空单元、NA、NaN 表示断线。禁止对断点两侧插值连线。CSV 通过 `x`、`y` 指定列名，可用 `"where":{"group":"A"}` 按列文本精确筛选。
- 状态为 `quantitative`、`qualitative`、`not_reproduced`。定量对照要求 `metric` 写明来自本次核验的误差类型、单位、读点数和条件，另给可追溯的误差表。组件只呈现已核验指标，不计算新拟合或验证结论。失败项必须写 `reason` 和 `unblock_precondition`。资料不全时不要杜撰锚点。标定无效、单位不明或源文件异常时该面板保留为失败说明，其余面板仍生成。

## 文件与命令

在研究工作区根目录用 Agent 随附的 Python 执行，按实际安装根目录和 run_id 调整。独立工作区的 BMA 工具调用继续使用 project="当前工作区"，不传 work_dir。

```powershell
& 'E:\GPT\.venv\Scripts\python.exe' -I -B -X utf8 'E:\GPT\bridge\skills\bio-model-report\overlay_report.py' --run '.bma/runs/<run_id>'
```

- `report/report_with_overlays.html` 在基础 HTML 的目录中加入原图对照入口。未生成基础报告时无此文件。
- `report/overlays.html` 独立离线展示页。样式、栅格原图、SVG 和可选计算图都内嵌，无需联网。
- `report/overlay_card.json` 记录清单摘要、实际校准参数、图层来源、散列和警告。原始 HTML、Markdown、模型卡、封印与数值文件保持不动。
- 没有清单时不操作。阻断、清单无效或无清单时，不得分发磁盘上遗留的旧输出。重新编排以原始报告为输入，只替换组件自身产物。测试入口为安装根目录下的 `bridge/skills/bio-model-report/test_overlay_report.py`，使用合成示例，不读取任何模型案例。
