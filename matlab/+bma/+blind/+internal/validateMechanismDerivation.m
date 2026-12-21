function result = validateMechanismDerivation(d, stage)
%VALIDATEMECHANISMDERIVATION Validate the domain-neutral B3.5 reasoning dossier.
%   The gate checks completeness and internal consistency of the derivation
%   record (boundary, targets, scales, balances/constraints, >=2 mechanistic
%   candidates, predictions and red-team review). It cannot judge whether the
%   chosen physics is correct; B3.5 and the large self-checks must still do so.
if nargin < 2, stage='legacy'; end
result = struct('valid', false, 'errors', {{}}, 'stats', struct());
errors = {};
if ~isstruct(d)
    result.errors = {'derivation 必须是 JSON 对象。'};
    return
end

schema = strtrim(textOf(d, 'schema'));
if strcmp(stage,'foundations')
    if ~strcmp(schema,'bma.foundations.v1'), errors{end+1}='需要 bma.foundations.v1。'; end
elseif strcmp(stage,'physical')
    if ~strcmp(schema,'bma.physicalDerivation.v1'), errors{end+1}='需要 bma.physicalDerivation.v1。'; end
elseif ~isempty(schema) && ~strcmp(schema, 'bma.mechanismDerivation.v1')
    errors{end + 1} = 'schema 必须是 bma.mechanismDerivation.v1。';
end
e = needText(d, 'boundary', 30);
if ~isempty(e), errors{end + 1} = e; end

% ---- observable targets / phenomena --------------------------------------
targets = asStructList(getVal(d, 'targets', {}));
if numel(targets) < 2
    errors{end + 1} = 'targets 至少 2 条：列出摘要/参考文献要求模型解释或预测的观测、响应或比较。';
end
seen = {};
for k = 1:numel(targets)
    t = targets{k};
    pfx = sprintf('targets(%d)', k);
    if ~isstruct(t)
        errors{end + 1} = [pfx ' 必须是对象。']; %#ok<AGROW>
        continue
    end
    [e, seen] = needUniqueId(t, pfx, seen);
    errors = add(e, errors);
    errors = add(needText(t, 'statement', 12, [pfx '.statement']), errors);
    errors = add(needEnum(t, 'kind', {'qualitative','quantitative','dose_response','dynamics','comparison','other'}, pfx), errors);
    errors = add(needText(t, 'source', 2, [pfx '.source']), errors);
    errors = add(needText(t, 'why', 8, [pfx '.why']), errors);
end

% ---- time / space scales and reduction choices ---------------------------
scales = asStructList(getVal(d, 'scales', {}));
if numel(scales) < 2
    errors{end + 1} = 'scales 至少 2 条：比较过程速率与观测/空间尺度，并说明模型保留、消去或平均的理由。';
end
seen = {};
for k = 1:numel(scales)
    s = scales{k};
    pfx = sprintf('scales(%d)', k);
    if ~isstruct(s)
        errors{end + 1} = [pfx ' 必须是对象。']; %#ok<AGROW>
        continue
    end
    [e, seen] = needUniqueId(s, pfx, seen);
    errors = add(e, errors);
    errors = add(needText(s, 'process', 4, [pfx '.process']), errors);
    errors = add(needEnum(s, 'dimension', {'time','space','other'}, pfx), errors);
    errors = add(needText(s, 'magnitude', 1, [pfx '.magnitude']), errors);
    errors = add(needText(s, 'unit', 1, [pfx '.unit']), errors);
    errors = add(needEnum(s, 'choice', {'dynamic_state','quasi_steady_state','fast_equilibrium','average','lump','resolve_spatially','neglect','other'}, pfx), errors);
    errors = add(needText(s, 'consequence', 10, [pfx '.consequence']), errors);
    errors = add(needText(s, 'basis', 2, [pfx '.basis']), errors);
end

% ---- balances, conservation laws and constraints -------------------------
balances = asStructList(getVal(d, 'balances', {}));
if numel(balances) < 1
    errors{end + 1} = 'balances 至少 1 条：明确守恒律、收支平衡、热力学/电化学约束或其他硬约束。';
end
seen = {};
for k = 1:numel(balances)
    b = balances{k};
    pfx = sprintf('balances(%d)', k);
    if ~isstruct(b)
        errors{end + 1} = [pfx ' 必须是对象。']; %#ok<AGROW>
        continue
    end
    [e, seen] = needUniqueId(b, pfx, seen);
    errors = add(e, errors);
    errors = add(needText(b, 'quantity', 2, [pfx '.quantity']), errors);
    errors = add(needText(b, 'unit', 1, [pfx '.unit']), errors);
    errors = add(needEnum(b, 'kind', {'conservation','balance','equilibrium','thermodynamic','constraint'}, pfx), errors);
    errors = add(needText(b, 'statement', 12, [pfx '.statement']), errors);
    errors = add(needText(b, 'consequence', 10, [pfx '.consequence']), errors);
    errors = add(needText(b, 'basis', 2, [pfx '.basis']), errors);
end

if strcmp(stage,'foundations')
    result.errors=errors;
    result.valid=isempty(errors);
    return
end
% BL-9 derives the structure from the registered physical relations.
if strcmp(stage,'physical')
    candidates={};
    sel=[];
    errors = add(needEnum(d,'model_class',{'ode','dae','dde','pde','stochastic','discrete','agent_based','statistical','hybrid','other'},'derivation'),errors);
    if isfield(d,'candidates') || isfield(d,'selection')
        errors{end+1}='BL-9 不接受整套候选和预选模型。分歧须定位到具体前提。';
    end
else
% ---- candidate mechanisms (BL-7 / BL-8 only) ------------------------------
candidates = asStructList(getVal(d, 'candidates', {}));
if numel(candidates) < 2
    errors{end + 1} = 'candidates 至少 2 个真正不同的候选机制（不是仅改写同一公式）。';
end
seen = {};
candidateIds = {};
for k = 1:numel(candidates)
    m = candidates{k};
    pfx = sprintf('candidates(%d)', k);
    if ~isstruct(m)
        errors{end + 1} = [pfx ' 必须是对象。']; %#ok<AGROW>
        continue
    end
    id = strtrim(textOf(m, 'id'));
    if ~isempty(id)
        candidateIds{end + 1} = id; %#ok<AGROW>
    end
    [e, seen] = needUniqueId(m, pfx, seen);
    errors = add(e, errors);
    errors = add(needText(m, 'name', 4, [pfx '.name']), errors);
    errors = add(needEnum(m, 'model_class', {'ode','dae','dde','pde','stochastic','discrete','agent_based','statistical','hybrid','other'}, pfx), errors);

    vars = asStructList(getVal(m, 'variables', {}));
    if isempty(vars)
        errors{end + 1} = [pfx '.variables 至少 1 项：列出核心状态/潜变量/预测变量及保留理由。']; %#ok<AGROW>
    end
    for j = 1:numel(vars)
        x = vars{j};
        xp = sprintf('%s.variables(%d)', pfx, j);
        if ~isstruct(x)
            errors{end + 1} = [xp ' 必须是对象。']; %#ok<AGROW>
            continue
        end
        errors = add(needText(x, 'name', 1, [xp '.name']), errors);
        errors = add(needText(x, 'unit', 1, [xp '.unit']), errors);
        errors = add(needEnum(x, 'role', {'state','algebraic','latent','driver','predictor','output','other'}, xp), errors);
        errors = add(needText(x, 'why', 8, [xp '.why']), errors);
    end

    laws = asStructList(getVal(m, 'process_laws', {}));
    if isempty(laws)
        errors{end + 1} = [pfx '.process_laws 至少 1 项：每个通量/关系须给闭合形式或方向及依据。']; %#ok<AGROW>
    end
    for j = 1:numel(laws)
        l = laws{j};
        lp = sprintf('%s.process_laws(%d)', pfx, j);
        if ~isstruct(l)
            errors{end + 1} = [lp ' 必须是对象。']; %#ok<AGROW>
            continue
        end
        errors = add(needText(l, 'name', 2, [lp '.name']), errors);
        errors = add(needText(l, 'form', 4, [lp '.form']), errors);
        errors = add(needEnum(l, 'basis', {'conservation','balance','equilibrium','mass_action','saturation','cooperativity','thermodynamics','transport','electrophysiology','population','stochastic','statistical','phenomenological','other'}, lp), errors);
        errors = add(needText(l, 'rationale', 12, [lp '.rationale']), errors);
    end

    preds = asStructList(getVal(m, 'predictions', {}));
    if isempty(preds)
        errors{end + 1} = [pfx '.predictions 至少 1 项：给出可观察的证伪预测。']; %#ok<AGROW>
    end
    for j = 1:numel(preds)
        p = preds{j};
        pp = sprintf('%s.predictions(%d)', pfx, j);
        if ~isstruct(p)
            errors{end + 1} = [pp ' 必须是对象。']; %#ok<AGROW>
            continue
        end
        errors = add(needText(p, 'if_true', 8, [pp '.if_true']), errors);
        errors = add(needText(p, 'if_false', 8, [pp '.if_false']), errors);
        errors = add(needText(p, 'test', 6, [pp '.test']), errors);
    end

    assumptions = asStructList(getVal(m, 'assumptions', {}));
    if isempty(assumptions)
        errors{end + 1} = [pfx '.assumptions 至少 1 条。']; %#ok<AGROW>
    else
        for j = 1:numel(assumptions)
            if ~isText(assumptions{j}) || numel(strtrim(char(assumptions{j}))) < 4
                errors{end + 1} = sprintf('%s.assumptions(%d) 不能为空且至少 4 字符。', pfx, j); %#ok<AGROW>
            end
        end
    end
    errors = add(needText(m, 'risk', 8, [pfx '.risk']), errors);
end

% ---- decision and falsification condition --------------------------------
sel = getVal(d, 'selection', []);
if ~isstruct(sel)
    errors{end + 1} = 'selection 必须是对象：给出 chosen、rationale 与 what_would_change。';
else
    chosen = strtrim(textOf(sel, 'chosen'));
    if isempty(chosen) || ~any(strcmp(candidateIds, chosen))
        errors{end + 1} = 'selection.chosen 必须是候选 id 之一。';
    end
    errors = add(needText(sel, 'rationale', 30, 'selection.rationale'), errors);
    errors = add(needText(sel, 'what_would_change', 15, 'selection.what_would_change'), errors);
end

end
% ---- red-team review -----------------------------------------------------
red = asStructList(getVal(d, 'red_team', {}));
if numel(red) < 3
    errors{end + 1} = 'red_team 至少 3 条：主动审查变量必要性、尺度、通量依据、模型族或可辨识性。';
end
seen = {};
targetsSeen = {};
structural = {'boundary','variable','scale','law','model_class'};
for k = 1:numel(red)
    r = red{k};
    pfx = sprintf('red_team(%d)', k);
    if ~isstruct(r)
        errors{end + 1} = [pfx ' 必须是对象。']; %#ok<AGROW>
        continue
    end
    [e, seen] = needUniqueId(r, pfx, seen);
    errors = add(e, errors);
    e1 = needEnum(r, 'target', {'boundary','variable','scale','law','model_class','parameter','identifiability'}, pfx);
    errors = add(e1, errors);
    if isempty(e1)
        targetsSeen{end + 1} = lower(strtrim(textOf(r, 'target'))); %#ok<AGROW>
    end
    errors = add(needText(r, 'challenge', 10, [pfx '.challenge']), errors);
    errors = add(needText(r, 'response', 10, [pfx '.response']), errors);
    outcome = lower(strtrim(textOf(r, 'outcome')));
    if ~any(strcmp(outcome, {'kept','revised','accepted_limitation','rejected_candidate'}))
        errors{end + 1} = [pfx '.outcome 必须是 kept/revised/accepted_limitation/rejected_candidate。']; %#ok<AGROW>
    elseif strcmp(outcome, 'revised')
        errors = add(needText(r, 'change', 8, [pfx '.change']), errors);
    end
end
if ~isempty(red)
    if isempty(intersect(targetsSeen, structural))
        errors{end + 1} = 'red_team 至少 1 条必须审查结构性问题（boundary/variable/scale/law/model_class），不能只列参数问题。';
    end
    if numel(unique(targetsSeen)) < 2
        errors{end + 1} = 'red_team 至少覆盖 2 类不同审查目标。';
    end
end

result.errors = errors;
result.valid = isempty(errors);
result.stats = struct('targets', numel(targets), 'scales', numel(scales), ...
    'balances', numel(balances), 'candidates', numel(candidates), ...
    'red_team', numel(red));
if strcmp(stage,'physical')
    result.stats.selected = 'derived';
    result.stats.model_class = textOf(d,'model_class');
elseif isstruct(sel)
    result.stats.selected = strtrim(textOf(sel, 'chosen'));
    for k = 1:numel(candidates)
        if isstruct(candidates{k}) && strcmp(strtrim(textOf(candidates{k}, 'id')), result.stats.selected)
            result.stats.selected_name = strtrim(textOf(candidates{k}, 'name'));
            result.stats.model_class = strtrim(textOf(candidates{k}, 'model_class'));
            break
        end
    end
end
end

% -------------------------------------------------------------------------
function errors = add(e, errors)
if ~isempty(e), errors{end + 1} = e; end
end

function [e, seen] = needUniqueId(item, pfx, seen)
id = strtrim(textOf(item, 'id'));
if isempty(id)
    e = [pfx '.id 不能为空。'];
elseif any(strcmp(seen, id))
    e = [pfx '.id 重复：' id '。'];
else
    seen{end + 1} = id;
    e = '';
end
end

function e = needText(item, field, minLen, pfx)
if nargin < 4, pfx = field; end
v = strtrim(textOf(item, field));
if numel(v) < minLen
    e = sprintf('%s 必须 ≥%d 字符。', pfx, minLen);
else
    e = '';
end
end

function e = needEnum(item, field, allowed, pfx)
v = lower(strtrim(textOf(item, field)));
if isempty(v) || ~any(strcmp(v, allowed))
    e = sprintf('%s.%s 必须是 %s 之一（实际 "%s"）。', pfx, field, strjoin(allowed, '/'), v);
else
    e = '';
end
end

function v = getVal(s, f, d)
if nargin < 3, d = []; end
if isstruct(s) && isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end

function s = textOf(s, f)
v = getVal(s, f, '');
if isText(v)
    s = char(string(v));
else
    s = '';
end
end

function tf = isText(v)
tf = ischar(v) || isstring(v);
end

function c = asStructList(v)
if isempty(v)
    c = {};
elseif iscell(v)
    c = v(:)';
elseif isstruct(v)
    c = num2cell(v(:)');
else
    c = {v};
end
end
