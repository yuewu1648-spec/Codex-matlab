function file = writeMechanismDerivation(runDir, d, revision)
%WRITEMECHANISMDERIVATION Render the B3.5 reasoning dossier as Markdown.
%   file = bma.blind.internal.writeMechanismDerivation(runDir, d, revision)
file = fullfile(runDir, 'blind', 'mechanism_derivation.md');
if nargin < 3 || isempty(revision), revision = 1; end
L = {};
L{end + 1} = '# 机制推导档案（B3.5 / BL-7）';
L{end + 1} = '';
L{end + 1} = sprintf('- 修订：%d；schema：`%s`', double(revision), char(string(getStr(d, 'schema', 'bma.mechanismDerivation.v1'))));
L{end + 1} = '- 用途：写模型规格前的通用机制推理记录。它只约束推理是否被明示，不等同于模型正确或已验证。';
L{end + 1} = '';
L{end + 1} = '## 1. 系统边界';
L{end + 1} = '';
L{end + 1} = char(string(getStr(d, 'boundary', '')));
L{end + 1} = '';
L{end + 1} = '## 2. 必须解释的观测或现象';
L{end + 1} = '';
L{end + 1} = '| id | 类型 | 观测/现象 | 来源 | 对建模的作用 |';
L{end + 1} = '|---|---|---|---|---|';
items = asStructList(getField(d, 'targets', {}));
for k = 1:numel(items)
    x = items{k};
    L{end + 1} = sprintf('| %s | %s | %s | %s | %s |', tc(getStr(x, 'id', '')), ...
        tc(getStr(x, 'kind', '')), tc(getStr(x, 'statement', '')), ...
        tc(getStr(x, 'source', '')), tc(getStr(x, 'why', ''))); %#ok<AGROW>
end
L{end + 1} = '';
L{end + 1} = '## 3. 尺度比较与模型降阶选择';
L{end + 1} = '';
L{end + 1} = '| id | 过程 | 维度 | 量级 | 单位 | 处理方式 | 对模型结构的后果 | 依据 |';
L{end + 1} = '|---|---|---|---|---|---|---|---|';
items = asStructList(getField(d, 'scales', {}));
for k = 1:numel(items)
    x = items{k};
    L{end + 1} = sprintf('| %s | %s | %s | %s | %s | %s | %s | %s |', tc(getStr(x, 'id', '')), ...
        tc(getStr(x, 'process', '')), tc(getStr(x, 'dimension', '')), ...
        tc(getStr(x, 'magnitude', '')), tc(getStr(x, 'unit', '')), ...
        tc(getStr(x, 'choice', '')), tc(getStr(x, 'consequence', '')), ...
        tc(getStr(x, 'basis', ''))); %#ok<AGROW>
end
L{end + 1} = '';
L{end + 1} = '## 4. 守恒、收支平衡与约束';
L{end + 1} = '';
L{end + 1} = '| id | 量 | 单位 | 类型 | 关系/约束 | 建模后果 | 依据 |';
L{end + 1} = '|---|---|---|---|---|---|---|';
items = asStructList(getField(d, 'balances', {}));
for k = 1:numel(items)
    x = items{k};
    L{end + 1} = sprintf('| %s | %s | %s | %s | %s | %s | %s |', tc(getStr(x, 'id', '')), ...
        tc(getStr(x, 'quantity', '')), tc(getStr(x, 'unit', '')), tc(getStr(x, 'kind', '')), ...
        tc(getStr(x, 'statement', '')), tc(getStr(x, 'consequence', '')), ...
        tc(getStr(x, 'basis', ''))); %#ok<AGROW>
end
L{end + 1} = '';
L{end + 1} = '## 5. 候选机制';
L{end + 1} = '';
items = asStructList(getField(d, 'candidates', {}));
for k = 1:numel(items)
    m = items{k};
    L{end + 1} = sprintf('### %s — %s', char(string(getStr(m, 'id', '?'))), char(string(getStr(m, 'name', ''))));
    L{end + 1} = '';
    L{end + 1} = sprintf('- 模型族：`%s`', char(string(getStr(m, 'model_class', ''))));
    L{end + 1} = sprintf('- 主要风险：%s', char(string(getStr(m, 'risk', ''))));
    L{end + 1} = '';
    L{end + 1} = '**变量及其保留理由**';
    L{end + 1} = '';
    L{end + 1} = '| 变量 | 单位 | 角色 | 为什么需要/为什么是此角色 |';
    L{end + 1} = '|---|---|---|---|';
    xs = asStructList(getField(m, 'variables', {}));
    for j = 1:numel(xs)
        x = xs{j};
        L{end + 1} = sprintf('| %s | %s | %s | %s |', tc(getStr(x, 'name', '')), ...
            tc(getStr(x, 'unit', '')), tc(getStr(x, 'role', '')), tc(getStr(x, 'why', ''))); %#ok<AGROW>
    end
    L{end + 1} = '';
    L{end + 1} = '**过程规律/闭合关系及依据**';
    L{end + 1} = '';
    xs = asStructList(getField(m, 'process_laws', {}));
    for j = 1:numel(xs)
        x = xs{j};
        L{end + 1} = sprintf('- **%s**：`%s`；依据 `%s`。%s', char(string(getStr(x, 'name', ''))), ...
            char(string(getStr(x, 'form', ''))), char(string(getStr(x, 'basis', ''))), ...
            char(string(getStr(x, 'rationale', '')))); %#ok<AGROW>
    end
    L{end + 1} = '';
    L{end + 1} = '**可证伪预测**';
    L{end + 1} = '';
    xs = asStructList(getField(m, 'predictions', {}));
    for j = 1:numel(xs)
        x = xs{j};
        L{end + 1} = sprintf('- 若机制成立：%s 若不成立：%s 判别实验/观测：%s', ...
            char(string(getStr(x, 'if_true', ''))), char(string(getStr(x, 'if_false', ''))), ...
            char(string(getStr(x, 'test', '')))); %#ok<AGROW>
    end
    L{end + 1} = '';
    L{end + 1} = '**本候选的显式假设**';
    L{end + 1} = '';
    xs = asCellstr(getField(m, 'assumptions', {}));
    for j = 1:numel(xs)
        L{end + 1} = ['- ' xs{j}]; %#ok<AGROW>
    end
    L{end + 1} = '';
end
L{end + 1} = '## 6. 机制选择与何时推翻';
L{end + 1} = '';
sel = getField(d, 'selection', struct());
L{end + 1} = sprintf('- **保留候选**：`%s`', char(string(getStr(sel, 'chosen', ''))));
L{end + 1} = sprintf('- **理由**：%s', char(string(getStr(sel, 'rationale', ''))));
L{end + 1} = sprintf('- **何种新证据/检验会改变选择**：%s', char(string(getStr(sel, 'what_would_change', ''))));
L{end + 1} = '';
L{end + 1} = '## 7. 红队审查';
L{end + 1} = '';
L{end + 1} = '| id | 审查对象 | 质疑 | 回应 | 结果 | 相应修改 |';
L{end + 1} = '|---|---|---|---|---|---|';
items = asStructList(getField(d, 'red_team', {}));
for k = 1:numel(items)
    x = items{k};
    L{end + 1} = sprintf('| %s | %s | %s | %s | %s | %s |', tc(getStr(x, 'id', '')), ...
        tc(getStr(x, 'target', '')), tc(getStr(x, 'challenge', '')), ...
        tc(getStr(x, 'response', '')), tc(getStr(x, 'outcome', '')), ...
        tc(getStr(x, 'change', '—'))); %#ok<AGROW>
end
L{end + 1} = '';
if isfield(d,'equation_derivations')
    L{end+1}='## 8. 逐式推导与可检验条件';
    L{end+1}='代入和指定数值点只检查内部一致性。证据能否支持该规律仍需审阅。';
    rows=asStructList(d.equation_derivations);
    for j=1:numel(rows)
        q=rows{j};
        L{end+1}=sprintf('### %s / %s',tc(q.model),tc(q.target));
        L{end+1}=sprintf('- %s · %s · %s',tc(q.basis),tc(q.source),tc(q.anchor));
        L{end+1}=['- 原始关系 ' tc(q.premise)];
        L{end+1}=['- 代入 ' tc(jsonencode(q.substitutions))];
        if isfield(q,'residual') && ~isempty(q.residual)
            L{end+1}=['- 原关系回代 ' tc(q.residual) ' = 0'];
        end
        if isfield(q,'stoichiometry') && ~isempty(q.stoichiometry)
            L{end+1}=['- 对储库的贡献 ' tc(jsonencode(q.stoichiometry))];
        end
        L{end+1}=['- 推导依据 ' tc(q.reason)];
        L{end+1}=['- 适用边界 ' tc(q.domain)];
        L{end+1}=['- 反证条件 ' tc(q.falsifier)];
        L{end+1}=['- 检验点 ' tc(jsonencode(q.tests))];
        L{end+1}='';
    end
end
L{end + 1} = '> 说明：本档案来自盲建期可读的摘要与参考文献；尚未读取的主文献正文、图表和勘误未参与推导。';
file = char(file);
bma.util.writeTextAtomic(file, strjoin(L, char(10)));
end

function s = tc(v)
s = regexprep(char(string(v)), '\s+', ' ');
s = strrep(s, '|', '\|');
if numel(s) > 500, s = [s(1:497) '...']; end
end

function c = asCellstr(v)
if isempty(v)
    c = {};
elseif iscell(v)
    c = cellfun(@char, v(:)', 'UniformOutput', false);
elseif ischar(v)
    c = {char(v)};
else
    c = {char(string(v))};
end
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

function v = getField(s, f, d)
if isstruct(s) && isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end

function v = getStr(s, f, d)
if isstruct(s) && isfield(s, f) && ~isempty(s.(f)) && (ischar(s.(f)) || isstring(s.(f)))
    v = char(string(s.(f)));
else
    v = d;
end
end
