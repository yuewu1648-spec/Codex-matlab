function styleAxes(ax)
%STYLEAXES Apply the shared MATLAB axes style used by all report figures.
%   bma.plot.internal.styleAxes(ax)
%   Keeps the built-in MATLAB look (grid, box, tick direction) consistent
%   across timeseries/fit/phase/profile/sensitivity panels.
if nargin < 1 || isempty(ax)
    ax = gca();
end
% Use a quiet frame and horizontal guides without changing any data limits.
set(ax,'Box','off','LineWidth',0.75,'TickDir','out','TickLength',[.006 .006], ...
    'GridColor',[.38 .49 .58],'GridAlpha',.19,'FontSize',10, ...
    'XColor',[.28 .36 .45],'YColor',[.28 .36 .45], ...
    'TitleFontWeight','bold','TitleFontSizeMultiplier',1.13);
if isequal(ax.View,[0 90])
    ax.XGrid = 'off'; ax.YGrid = 'on';
else
    grid(ax,'on');
end
end
