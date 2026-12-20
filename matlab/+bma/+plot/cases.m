function p = cases(results, names, mOrSpec, opts)
%CASES 多工况对比图：每个输出一个面板，每条工况一条曲线。
%   p = bma.plot.cases(results, names, m, opts)
%
% results  仿真结果 struct 数组 / cell（bma.model.simulate 的返回）
% names    工况名 cellstr（与 results 等长）
% opts     work_dir/out_dir/name/outputs
% 返回相对 work_dir 的 PNG 路径；使用 MATLAB 内置图形系统。
if nargin < 4 || isempty(opts)
    opts = struct();
end
if isstruct(results)
    results = num2cell(results);
end
if ischar(names) || isstring(names)
    names = cellstr(names);
end
if numel(names) ~= numel(results)
    names = arrayfun(@(k) sprintf('case %d', k), 1:numel(results), 'UniformOutput', false);
end
[m, spec] = bma.fit.resolveModel(mOrSpec);
o = bma.plot.internal.resolveOpts(opts, 'cases.png');
if isfield(opts, 'name') && ~isempty(opts.name)
    o = bma.plot.internal.resolveOpts(opts, char(opts.name));
end
outs = {};
try
    [~, ~, outs] = bma.plot.internal.extractSeries(m, results{1});
catch err
    error('bma:plot:casesInput', '无法从第一个工况提取输出序列：%s', err.message);
end
if isfield(opts, 'outputs') && ~isempty(opts.outputs)
    want = cellstr(string(opts.outputs));
    outs = outs(ismember(outs, want));
end
nO = numel(outs); nc = 1+(nO>=4); nr = ceil(nO/nc);
if nO < 1
    error('bma:plot:casesNoOutputs', '没有可对比的输出。');
end
fig = bma.plot.internal.newFigure(890+300*(nc-1), 260 * nr + 120);
cleaner = onCleanup(@() close(fig)); %#ok<NASGU>
tl = tiledlayout(fig, nr, nc, 'TileSpacing', 'loose', 'Padding', 'compact');
colors = [0 .46 .41;.19 .36 .7;.8 .31 .15;.56 .29 .57;.66 .44 .06;.17 .51 .68];
styles = {'-','--','-.',':'};
for j = 1:nO
    ax = nexttile(tl, j);
    hold(ax, 'on');
    for k = 1:numel(results)
        try
            [t, ser, ~] = bma.plot.internal.extractSeries(m, results{k});
            y = ser.(outs{j})(:);
            n = min(numel(t), numel(y));
            plot(ax, t(1:n), y(1:n), styles{1+mod(k-1,4)}, 'LineWidth', 1.8, ...
                'DisplayName', char(names{k}), ...
                'Color', colors(mod(k - 1, size(colors, 1)) + 1, :));
        catch
        end
    end
    hold(ax, 'off');
    bma.plot.internal.styleAxes(ax);
    label = outs{j};
    q = [];
    if isfield(spec,'outputs') && ~isempty(spec.outputs)
        q = find(strcmp({spec.outputs.id},label),1);
    end
    if ~isempty(q) && isfield(spec.outputs,'unit') && ~isempty(spec.outputs(q).unit)
        label = [label '   /   ' char(spec.outputs(q).unit)];
    end
    title(ax,label,'Interpreter','none','Color',[.09 .21 .31]);
    xl = '时间';
    if isfield(spec,'time') && isfield(spec.time,'unit'), xl = [xl ' (' char(spec.time.unit) ')']; end
    if j>nO-nc, xlabel(ax,xl,'Interpreter','none'); end
    if ~isempty(ax.Children)
        legend(ax,'Location','northoutside','NumColumns',min(3,numel(ax.Children)), ...
            'Box','off','Interpreter','none','FontSize',9);
    end
end
title(tl, '多工况对比', 'Interpreter', 'none');
p = bma.plot.internal.exportFig(fig, o);
end
