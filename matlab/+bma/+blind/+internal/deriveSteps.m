function [rows,expressions]=deriveSteps(p,runDir,d,rows,spec)
%DERIVESTEPS Build expressions only from declared quantities and earlier steps.
% The numeric probes and code matching are shared with BL-8. No free-form code.
[s,f]=bma.blind.internal.foundations(p,runDir);
require(s.valid,s.error);
require(s.gaps==0,'还有未闭合关系，请先补证据或保留部分推导。');
require(strcmp(textField(d,'foundation_sha256'),s.sha256),'推导没有绑定当前前提快照。');
for k={'boundary','targets','scales','balances'}
    require(isequaln(d.(k{1}),f.(k{1})),'推导不能更改已登记的前提。');
end
symbols=list(f.symbols);
rules=list(f.principles);
steps=list(field(d,'steps',{}));
require(~isempty(steps),'缺少从基础定律出发的计算步骤。');
nodes=struct(); kinds=struct();
for k=1:numel(symbols)
    x=symbols{k};
    nodes.(x.id)=node(x.id,x.unit,{},false,false);
end
for k=1:numel(rules), kinds.(rules{k}.id)=rules{k}.kind; end
% pred denotes the value to substitute back into the uneliminated relation.
nodes.pred=node('pred','',{},false,true);
stepIds={};
for k=1:numel(steps)
    a=steps{k};
    id=textField(a,'id'); op=textField(a,'op'); textField(a,'why');
    require(isvarname(id) && ~isfield(nodes,id) && ~isfield(kinds,id),['无效或重复的步骤 ' id]);
    require(~any(isfield(a,{'expression','formula','premise','substitutions'})), ...
        [id ' 请使用先前量及单步运算，禁止回填公式。']);
    args=names(a,'args'); uses=names(a,'uses');
    require(~isempty(uses) && all(isfield(kinds,uses)),[id ' 必须指向已登记的前提。']);
    physical=any(cellfun(@(n)strcmp(kinds.(n),'law'),uses));
    deps={id}; pred=false;
    parts=cell(size(args)); units=parts;
    for j=1:numel(args)
        key=args{j};
        if isfield(nodes,key)
            b=nodes.(key);
            deps=union(deps,b.deps,'stable');
            physical=physical||b.physical;
            pred=pred||b.pred;
            parts{j}=b.expr; units{j}=b.unit;
            if ~isempty(b.deps), parts{j}=['(' b.expr ')']; end
        else
            require(~isempty(regexp(key,'^\d+(\.\d+)?$','once')) && isfinite(str2double(key)), ...
                [id ' 存在未知量、前向引用或整式 ' key]);
            parts{j}=key; units{j}='1';
        end
    end
    unit=textField(a,'unit');
    switch op
        case 'mass_action'
            require(~isempty(args) && any(cellfun(@(n)strcmp(kinds.(n),'law'),uses)), ...
                [id ' 基元速率必须关联定律。']);
            require(all(isfield(nodes,args)) && all(cellfun(@(n)isempty(nodes.(n).deps),args)), ...
                [id ' 基元速率只接受已登记的速率系数和各反应物。']);
            require(any(cellfun(@(x)strcmp(x.id,args{1}) && strcmp(x.role,'parameter'),symbols)), ...
                [id ' 首个因子必须是速率常数。']);
            expr=strjoin(parts,'*');
        case {'add','sub','mul','div','pow'}
            require(numel(parts)==2,[id ' 需要两个操作数。']);
            if ismember(op,{'add','sub'})
                require(all(cellfun(@(u)isempty(u)||strcmp(u,unit),units)),[id ' 加减之前必须将单位换算到同一基准。']);
            elseif strcmp(op,'pow')
                require(strcmp(units{2},'1'),[id ' 指数必须无量纲。']);
            end
            ops=struct('add','+','sub','-','mul','*','div','/','pow','^');
            expr=strjoin(parts,ops.(op));
        case {'exp','log','sqrt','min','max'}
            require(numel(parts)==1+ismember(op,{'min','max'}),[id ' 函数参数个数不符。']);
            if ismember(op,{'exp','log'})
                require(strcmp(units{1},'1') && strcmp(unit,'1'),[id ' 指数/对数需要无量纲量。']);
            elseif ismember(op,{'min','max'})
                require(all(strcmp(units,unit)),[id ' 比较量的单位不一致。']);
            end
            expr=[op '(' strjoin(parts,',') ')'];
        otherwise
            require(false,[id ' 未支持的运算 ' op]);
    end
    require(numel(expr)<=16000,[id ' 展开过长，请拆为独立代数量。']);
    nodes.(id)=node(expr,unit,deps,physical,pred);
    stepIds{end+1}=id; %#ok<AGROW>
end
consumed={}; expressions=cell(size(rows));
for k=1:numel(rows)
    q=rows{k};
    require(~any(isfield(q,{'candidate','premise','substitutions','residual','expression'})), ...
        'BL-9 只接受步骤引用，不能另填最终公式、候选或残差。');
    id=textField(q,'step'); target=textField(q,'target');
    require(isfield(nodes,id),[target ' 未找到推导步骤 ' id]);
    x=nodes.(id);
    require(~x.pred,[target ' 右端引用了待求量 pred。']);
    if startsWith(target,'rate:') || (startsWith(target,'var:') && ~ismember(q.basis,{'definition','boundary','measurement'}))
        require(~isempty(x.deps) && x.physical,[target ' 必须追溯到基础定律。']);
    end
    if startsWith(target,'var:')
        key=target(5:end);
        require(isfield(nodes,key) && strcmp(x.unit,nodes.(key).unit) && ...
            any(cellfun(@(z)strcmp(z.id,key) && strcmp(z.role,'algebraic'),symbols)), ...
            [target ' 代数量或单位未与前提对应。']);
    end
    if startsWith(target,'rate:')
        require(isfield(q,'stoichiometry') && isstruct(q.stoichiometry),'缺少计量系数。');
        states=fieldnames(q.stoichiometry);
        for j=1:numel(states)
            require(any(cellfun(@(z)strcmp(z.id,states{j}) && strcmp(z.role,'state'),symbols)), ...
                [target ' 未登记收支状态 ' states{j}]);
        end
        if strcmp(q.basis,'mass_action')
            require(strcmp(steps{find(strcmp(stepIds,id),1)}.op,'mass_action'),[target ' 不能将复合律标成基元质量作用。']);
        end
    end
    expressions{k}=x.expr;
    consumed=union(consumed,x.deps);
    if isfield(q,'residual_step')
        rid=textField(q,'residual_step');
        require(isfield(nodes,rid) && nodes.(rid).pred && nodes.(rid).physical && ...
            ~ismember(id,nodes.(rid).deps),[target ' 必须用未消元原关系回代，不能引用已求出的步骤。']);
        rows{k}.residual=nodes.(rid).expr;
        consumed=union(consumed,nodes.(rid).deps);
    end
end
unused=setdiff(stepIds,consumed);
require(isempty(unused),['未参与方程或原式回代的步骤 ' strjoin(unused,', ')]);
checkPredictions(d,rows);
if ~isempty(spec)
    require(strcmpi(field(spec,'kind','ode'),d.model_class),'模型类别与推导不符。');
    groups=[list(field(spec,'variables',{})),list(field(spec,'parameters',{}))];
    for k=1:numel(groups)
        g=groups{k};
        require(isfield(nodes,g.id) && isempty(nodes.(g.id).deps) && ~strcmp(g.id,'pred') && ...
            strcmp(field(g,'unit',''),nodes.(g.id).unit),[g.id ' 变量或参数未登记或单位不符。']);
    end
    outputs=list(field(spec,'outputs',{}));
    for k=1:numel(outputs)
        g=outputs{k};
        matched=find(cellfun(@(q)strcmp(q.model,spec.name) && strcmp(q.target,['output:' g.id]),rows));
        require(isscalar(matched) && strcmp(field(g,'unit',''),nodes.(rows{matched}.step).unit), ...
            [g.id ' 观测单位与推导不符或未唯一登记。']);
    end
end
end

function checkPredictions(d,rows)
% Compare two independently specified, subsequently replayed BL-8 test points.
preds=list(field(d,'predictions',{}));
require(~isempty(preds),'至少给出一项可计算的预测。');
for k=1:numel(preds)
    y=preds{k};
    model=textField(y,'model'); target=textField(y,'target');
    textField(y,'why'); textField(y,'falsifier');
    idx=find(cellfun(@(q)strcmp(q.model,model) && strcmp(q.target,target),rows));
    require(isscalar(idx) && ~startsWith(target,'output:'),'预测须对应唯一的速率或代数关系。');
    pts=list(rows{idx}.tests);
    ids=[y.before y.after];
    require(isnumeric(ids) && numel(ids)==2 && all(ids==fix(ids) & ids>=1 & ids<=numel(pts)) && ...
        ids(1)~=ids(2),'预测必须使用两个不同的检验点。');
    a=pts{ids(1)}; b=pts{ids(2)}; key=textField(y,'input');
    require(isfield(a.inputs,key) && isfield(b.inputs,key) && a.inputs.(key)~=b.inputs.(key) && ...
        isequaln(rmfield(a.inputs,key),rmfield(b.inputs,key)),'预测只能改变所声明的输入。');
    x=a.expected; z=b.expected;
    require(isnumeric(x) && isscalar(x) && isnumeric(z) && isscalar(z),'预测值必须是数值标量。');
    switch textField(y,'relation')
        case 'increase', ok=z>x;
        case 'decrease', ok=z<x;
        case 'equal', ok=z==x;
        case 'ratio'
            require(x~=0 && isfield(y,'factor') && isnumeric(y.factor) && isscalar(y.factor) && isfinite(y.factor), ...
                '倍数预测需要非零基准值和有限倍数。');
            ok=abs(z/x-y.factor)<=1e-10+1e-7*abs(y.factor);
        otherwise, ok=false;
    end
    require(ok,[target ' 预先声明的预测与检验点矛盾。']);
end
end

function n=node(expr,unit,deps,physical,pred)
n=struct('expr',expr,'unit',unit,'deps',{deps},'physical',physical,'pred',pred);
end
function out=names(a,key)
out=field(a,key,{});
if ischar(out),out={out};end
require(iscellstr(out) && ~isempty(out),[key ' 须为非空字符串数组。']);
out=out(:)';
end
function s=textField(a,name)
s=field(a,name,'');
require(ischar(s) && ~isempty(strtrim(s)),['缺少 ' name]);
end
function c=list(x)
c=bma.blind.internal.asStructList(x);
end
function x=field(a,key,default)
x=default; if isstruct(a) && isfield(a,key),x=a.(key);end
end
function require(ok,msg)
if ~ok,error('bma:blind:derivation_invalid','BL-9 %s',msg);end
end
