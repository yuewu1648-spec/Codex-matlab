function p = timeseries(mOrSpec, res, opts)
%TIMESERIES 绘制模型仿真输出时间序列。
%   p = bma.plot.timeseries(m, res, opts)
%
% m 为 build 结果（或 spec），res 为 bma.model.simulate 或
% bma.fit.simulatePredictions 的返回。opts.outputs 可筛选输出；
% opts.out_dir / opts.name / opts.work_dir 控制产物位置。
% 返回相对 work_dir 的 PNG 路径（opts.relative=false 时返回绝对路径）。

if nargin < 3 || isempty(opts)
    opts = struct();
end
[m, spec] = bma.fit.resolveModel(mOrSpec);
o = bma.plot.internal.resolveOpts(opts, 'timeseries.png');
[t, series, ids] = bma.plot.internal.extractSeries(m, res);
if isempty(ids)
    error('bma:plot:noOutputs', '模型没有可绘制的 output。');
end
if isfield(opts, 'outputs') && ~isempty(opts.outputs)
    want = toCellstr(opts.outputs);
    ids = ids(ismember(ids, want));
end
if isempty(ids)
    error('bma:plot:noSelectedOutputs', '所选 outputs 没有可绘制序列。');
end
nO = numel(ids);
nCol = 1 + (nO >= 4);
nRow = ceil(nO/nCol);

fig = bma.plot.internal.newFigure(820+320*(nCol-1), 224*nRow+110);
cleaner = onCleanup(@() close(fig)); %#ok<NASGU>
tl = tiledlayout(fig, nRow, nCol, 'TileSpacing', 'loose', 'Padding', 'compact');
for j = 1:nO
    id = ids{j};
    ax = nexttile(tl, j);
    plot(ax, t, series.(id), 'LineWidth', 1.95, 'Color', lineColor(j));
    bma.plot.internal.styleAxes(ax);
    if numel(t)>1 && all(isfinite(t)) && min(t)<max(t)
        xlim(ax,[min(t) max(t)]);
    end
    values = series.(id); values = values(isfinite(values));
    if ~isempty(values) && min(values)<max(values)
        pad = .065*(max(values)-min(values));
        ylim(ax,[min(values)-pad max(values)+pad]);
    end
    label = outputTitle(spec,id);
    if ~strcmp(label,id), label = [label '  (' id ')']; end
    label = [label shortAxisLabel(spec,id)];
    title(ax,wrapLabel(label,32),'Interpreter','none','Color',[.09 .21 .31]);
    if j > nO-nCol, xlabel(ax,timeAxisLabel(spec),'Interpreter','none'); end
end
titleStr = '模型输出时间序列';
if isfield(spec, 'title') && ~isempty(spec.title)
    titleStr = char(spec.title);
end
try
    title(tl,wrapLabel(titleStr,48),'Interpreter','none','FontSize',15,'Color',[.08 .22 .32]);
catch
    sgtitle(fig, titleStr, 'Interpreter', 'none');
end
p = bma.plot.internal.exportFig(fig, o);
end

% ======================================================================
function c = lineColor(j)
palette = [0 .46 .41;.19 .36 .7;.8 .31 .15;.56 .29 .57;.66 .44 .06;.17 .51 .68];
c = palette(mod(j - 1, size(palette, 1)) + 1, :);
end

function s = shortAxisLabel(spec, id)
s = '';
if isfield(spec, 'outputs') && ~isempty(spec.outputs)
    q = find(strcmp({spec.outputs.id}, id), 1);
    if ~isempty(q) && isfield(spec.outputs(q), 'unit') && ~isempty(spec.outputs(q).unit)
        s = sprintf('   /   %s', char(spec.outputs(q).unit));
    end
end
end

function s = outputTitle(spec, id)
s = id;
if isfield(spec, 'outputs') && ~isempty(spec.outputs)
    q = find(strcmp({spec.outputs.id}, id), 1);
    if ~isempty(q) && isfield(spec.outputs(q), 'name') && ~isempty(spec.outputs(q).name)
        s = char(spec.outputs(q).name);
    end
end
end

function s = wrapLabel(s, width)
s = char(s);
if numel(s) <= width
    return
end
parts = {};
while numel(s) > width
    cut = width;
    parts{end+1} = strtrim(s(1:cut)); %#ok<AGROW>
    s = strtrim(s(cut+1:end));
end
parts{end+1} = s;
s = strjoin(parts, newline);
end

function s = timeAxisLabel(spec)
s = 'time';
if isfield(spec, 'time') && isstruct(spec.time) && isfield(spec.time, 'unit') ...
        && ~isempty(spec.time.unit)
    s = sprintf('时间 (%s)', char(spec.time.unit));
end
end

function c = toCellstr(x)
if iscell(x)
    c = cellfun(@(s) char(s), x(:).', 'UniformOutput', false);
elseif isstring(x)
    c = cellstr(x(:).');
elseif ischar(x)
    c = {x};
else
    c = {};
end
end
