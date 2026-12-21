function s = derivationStatus(p, runDir)
%DERIVATIONSTATUS Return the current B3.5 mechanism-derivation gate status.
%   A dossier only counts when it was recorded through bma_blind_check
%   action:"derivation", the stored snapshot still matches the hashed JSON on
%   disk, and it re-validates against the BL-7 schema.
s = struct('exists', false, 'valid', false, 'revision', 0, ...
    'submitted_at', '', 'sha256', '', 'selected', '', 'selected_name', '', ...
    'model_class', '', 'path', '', 'markdown_path', '', 'error', '', ...
    'stats', struct());
if ~isstruct(p) || ~isfield(p, 'derivation') || ~isstruct(p.derivation) || ...
        ~isfield(p.derivation, 'data') || ~isstruct(p.derivation.data) || ...
        isempty(fieldnames(p.derivation.data))
    s.error = '尚未记录机制推导档案（action:"derivation"）。';
    return
end
dv = p.derivation;
s.exists = true;
s.revision = double(getField(dv, 'revision', 0));
s.submitted_at = char(string(getField(dv, 'submitted_at', '')));
s.sha256 = char(string(getField(dv, 'sha256', '')));
s.path = char(string(getField(dv, 'path', 'blind/derivation.json')));
s.markdown_path = char(string(getField(dv, 'markdown_path', 'blind/mechanism_derivation.md')));
try
    stage='legacy';
    if bma.blind.internal.rulesAtLeast(p,'0.22.0'),stage='physical';end
    v = bma.blind.internal.validateMechanismDerivation(dv.data,stage);
catch err
    s.error = ['推导档案无法验证：' err.message];
    return
end
if ~v.valid
    s.error = ['推导档案字段不合法：' strjoin(v.errors, '；')];
    return
end
s.stats = v.stats;
s.selected = char(string(getField(v.stats, 'selected', '')));
s.selected_name = char(string(getField(v.stats, 'selected_name', '')));
s.model_class = char(string(getField(v.stats, 'model_class', '')));
if ~isempty(runDir)
    f = fullfile(runDir, 'blind', 'derivation.json');
    if ~isfile(f)
        s.error = '推导档案 JSON 不存在于 blind/derivation.json；请重新提交 action:"derivation"。';
        return
    end
    actual = bma.util.sha256File(f);
    if ~isfield(dv,'digest_mode') && ~strcmp(stage,'physical') && ~strcmpi(s.sha256,actual)
        actual=bma.util.sha256File(f,true);
    end
    if isempty(s.sha256) || isempty(actual) || ~strcmpi(s.sha256, actual)
        s.error = 'blind/derivation.json 的 SHA-256 与已登记快照不一致；请重新提交 action:"derivation"。';
        return
    end
end
if bma.blind.internal.rulesAtLeast(p,'0.21.0') && ~isempty(runDir)
    try
        saved = bma.util.readJson(f);
        if ~isequaln(saved,jsondecode(jsonencode(dv.data))), error('BL-8 推导记录与已归档 JSON 不一致'); end
        s.stats.equations = bma.blind.internal.auditEquations(p,runDir,saved);
        if strcmp(stage,'physical')
            s.stats.steps=numel(saved.steps);
            s.stats.predictions=numel(saved.predictions);
        end
    catch err
        s.error=err.message;
        return
    end
end
s.valid = true;
end

function v = getField(s, f, d)
if isstruct(s) && isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end
