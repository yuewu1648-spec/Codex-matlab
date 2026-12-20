function [text, warnings] = pdfTextFallback(pdfPath, maxPages)
%PDFTEXTFALLBACK Extract PDF text with PyMuPDF when MATLAB cannot (BL-5).
%   [text, warnings] = bma.io.internal.pdfTextFallback(pdfPath)
%
%   Used by readSourceText after extractFileText errors or returns empty text.
%   This only extracts text; figure extraction remains a separate path.
if nargin < 2
    maxPages = 0;
end
warnings = {};
pdfPath = char(pdfPath);
if ~isfile(pdfPath)
    error('bma:io:pdfTextFallback', 'PDF 文件不存在：%s', pdfPath);
end
exe = bma.io.internal.pdfPython();
if isempty(exe)
    error('bma:io:pdfTextFallback', ...
        '找不到可导入 PyMuPDF 的 Python；无法回退解析损坏/无文本层 PDF。');
end
script = fullfile(fileparts(mfilename('fullpath')), '..', 'private', ...
    'pdf_text_pymupdf.py');
if ~isfile(script)
    error('bma:io:pdfTextFallback', '缺少 PyMuPDF 文本抽取脚本：%s', script);
end
tmpDir = tempname;
bma.util.ensureDir(tmpDir);
cleaner = onCleanup(@() rmdir(tmpDir, 's')); %#ok<NASGU>
outFile = fullfile(tmpDir, 'text.txt');
cmd = sprintf('"%s" "%s" --pdf "%s" --out "%s" --max-pages %d', ...
    exe, script, pdfPath, outFile, round(maxPages));
[status, msg] = system(cmd);
if status ~= 0 || ~isfile(outFile)
    error('bma:io:pdfTextFallback', ...
        'PyMuPDF 文本抽取失败（exit=%d）：%s', status, strtrim(msg));
end
text = bma.util.readText(outFile);
text = regexprep(text, '\r\n?', char(10));
if isempty(strtrim(text))
    error('bma:io:pdfTextFallback', ...
        'PyMuPDF 也未能抽取到文本（可能是纯图像扫描件）；请提供摘要文本或 OCR。');
end
warnings{end + 1} = 'MATLAB 文本解析失败/为空，已用 PyMuPDF 回退抽取 PDF 文本。';
end
