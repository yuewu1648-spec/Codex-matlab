function exe = pdfPython(explicit)
%PDFPYTHON Select an interpreter with PyMuPDF for every PDF rendering path.
if nargin == 0, explicit = ''; end
root = bma.util.projectRoot();
candidates = {char(explicit), getenv('BMA_PYTHON'), ...
    fullfile(root, '.venv', 'Scripts', 'python.exe'), ...
    fullfile(root, '.venv', 'bin', 'python')};
try
    pe = pyenv;
    if ~isempty(pe.Executable) && pe.Status ~= "NotLoaded"
        candidates{end+1} = char(pe.Executable);
    end
catch
end
candidates = [candidates, {'python', 'python3'}];
exe = '';
for k = 1:numel(candidates)
    candidate = candidates{k};
    if isempty(candidate) || (~isfile(candidate) && ~ismember(string(candidate), ["python", "python3"]))
        continue
    end
    [status, ~] = system(sprintf('"%s" -B -c "import pymupdf"', candidate));
    if status == 0
        exe = candidate;
        return
    end
end
end
