function count=auditEquations(p,runDir,d,spec)
%AUDITEQUATIONS BL-8. Replay substitutions, verify evidence and compare to code.
% This is a necessary consistency check. It cannot judge scientific entailment.
if nargin<4, spec=[]; end
candidates=list(d.candidates);
for c=1:numel(candidates)
    if strcmp(candidates{c}.id,d.selection.chosen)
        laws=list(candidates{c}.process_laws);
        for l=1:numel(laws)
            need(~strcmpi(laws{l}.basis,'phenomenological'),...
                ['主候选含经验闭合 ' laws{l}.name '。缺乏机制依据时保留为未决项或探索性对照。']);
        end
    end
end
rows=list(field(d,'equation_derivations',{}));
need(~isempty(rows),'缺少 equation_derivations。经验式只能作为探索性对照。');
keys={}; bound={}; refUsed=false;
for j=1:numel(rows)
    q=rows{j};
    tag=txt(q,'target'); model=txt(q,'model');
    need(~isempty(regexp(tag,'^(rate|var|output):[a-zA-Z]\w*$','once')),['错误的推导对象 ' tag]);
    key=[model '/' tag];
    need(~ismember(key,keys),['重复登记 ' key]); keys{end+1}=key; %#ok<AGROW>
    basis=txt(q,'basis');
    need(ismember(basis,{'balance','equilibrium','mass_action','transport','thermodynamics',...
        'geometry','reduction','definition','measurement','boundary'}),[key ' 需要明确的物理或观测依据']);
    for name={'reason','domain','falsifier'}
        need(numel(txt(q,name{1}))>=8,[key ' 应说明 ' name{1}]);
    end
    need(strcmp(txt(q,'candidate'),d.selection.chosen),[key ' 与选中的候选不一致']);
    isRef=evidence(p,runDir,q);
    if ~startsWith(tag,'output:'), refUsed=refUsed||isRef; end
    if startsWith(tag,'rate:')
        need(isfield(q,'stoichiometry') && isstruct(q.stoichiometry) && ~isempty(fieldnames(q.stoichiometry)),...
            [key ' 缺少有符号的收支系数']);
        need(~ismember(basis,{'measurement','definition'}),[key ' 动力学通量不能仅由定义给出']);
    end
    expr=expand(q);
    if ismember(basis,{'definition','boundary'})
        need(atom(expr),[key ' 定义和已知边界限于直接变量或常量']);
    end
    if ~atom(expr)
        need(~isempty(fieldnames(q.substitutions)),[key ' 非平凡关系必须展示中间量代入']);
    end
    probes(q,expr);
    if ~isempty(spec) && strcmp(model,spec.name)
        bound{end+1}=tag; %#ok<AGROW>
        checkSpec(spec,tag,expr,q);
    end
end
refs=list(p.references);
if any(cellfun(@(x)isequal(field(x,'verified',false),true) && ~isequal(field(x,'no_modeling_content',false),true),refs))
    need(refUsed,'有核实的参考文献却未关联任何过程或代数量。请核实可用的证据和适用域。');
end
if ~isempty(spec)
    required={};
    for family={'reactions','variables','outputs'}
        group=list(field(spec,family{1},{}));
        for n=1:numel(group)
            x=group{n};
            switch family{1}
                case 'reactions', prefix='rate:';
                case 'variables'
                    if ~(strcmpi(field(x,'kind',''),'algebraic') || isequal(field(x,'algebraic',false),true)), continue; end
                    prefix='var:';
                otherwise, prefix='output:';
            end
            required{end+1}=[prefix x.id]; %#ok<AGROW>
        end
    end
    missing=setdiff(required,bound);
    need(~isempty(required) && isempty(missing),[spec.name ' 缺少实际模型的推导 ' strjoin(missing,', ')]);
end
count=numel(rows);
end

function isRef=evidence(p,runDir,q)
src=txt(q,'source'); anchor=txt(q,'anchor');
need(numel(anchor)>=6,'证据片段过短');
isRef=~strcmp(src,'abstract');
if ~isRef
    original=p.primary.abstract.text;
else
    parts=regexp(src,'^([A-Za-z][A-Za-z0-9_-]*)#([1-9][0-9]*)$','tokens','once');
    need(~isempty(parts),'引用格式须为 abstract 或 R1#1 等已核验笔记编号');
    refs=list(p.references); id=parts{1};
    k=find(cellfun(@(x)strcmp(x.id,id),refs),1);
    need(~isempty(k) && isequal(field(refs{k},'verified',false),true),[src ' 未通过引文核验']);
    n=bma.util.readJson(fullfile(runDir,'blind','notes',[id '.json']));
    need(strcmp(n.reference.id,id) && strcmp(n.verification.status,'verified'),[src ' 证据不一致']);
    claims=list(n.note.claims); idx=str2double(parts{2});
    need(idx<=numel(claims),[src ' 无此条证据']);
    original=claims{idx}.quote;
end
need(contains(regexprep(original,'\s+',' '),regexprep(anchor,'\s+',' ')),[src ' 证据原句无法定位']);
end

function expr=expand(q)
expr=txt(q,'premise');
need(isfield(q,'substitutions') && isstruct(q.substitutions) && isscalar(q.substitutions),'缺少 substitutions 对象');
sub=q.substitutions;
names=fieldnames(sub);
if ~isempty(names)
    need(~isempty(regexp(expr,'[+*/^(-]','once')),'原始关系不能只回填一个完整公式');
end
used={};
for depth=1:numel(names)+1
    tokens=regexp(expr,'@[A-Za-z]\w*','match');
    if isempty(tokens), break; end
    need(depth<=numel(names),'中间量循环引用');
    chunks=regexp(expr,'@[A-Za-z]\w*','split');
    expr=chunks{1};
    for k=1:numel(tokens)
        name=tokens{k}(2:end);
        value=txt(sub,name);
        if ~atom(value),value=['(' value ')'];end
        expr=[expr value chunks{k+1}]; %#ok<AGROW>
        need(numel(expr)<=16000,'代入展开过大，请用独立代数变量拆分');
        used{end+1}=name; %#ok<AGROW>
    end
end
need(isempty(setdiff(names,used)),'存在没有进入方程的中间量');
end

function probes(q,expr)
% Only the restricted bma expression compiler can emit executable text.
tests=list(field(q,'tests',{}));
need(~isempty(tests),[q.target ' 缺少数值检验']);
seen={};
for j=1:numel(tests)
    t=tests{j}; txt(t,'why');
    vals=t.inputs; names=sort(fieldnames(vals)); x=zeros(numel(names),1);
    refs=containers.Map('KeyType','char','ValueType','char');
    for k=1:numel(names)
        v=vals.(names{k});
        need(number(v),'输入必须为有限数值');
        refs(names{k})=sprintf('x(%d)',k); x(k)=v;
    end
    [code,info]=bma.spec.expressionCode(expr,refs);
    need(isempty(setdiff(names,info.ids)),[q.target ' 检验点使用了无关输入']);
    fun=str2func(['@(x)' code]);
    got=fun(x);
    need(number(got) && number(t.expected) && abs(got-t.expected)<=1e-10+1e-7*abs(t.expected),...
        sprintf('%s 第 %d 个检验点不通过。请复核推导、单位和预期值。',q.target,j));
    if ismember(q.basis,{'equilibrium','reduction','thermodynamics'}) || ~isempty(field(q,'residual',''))
        need(~isKey(refs,'pred'),'pred 为原关系的保留量');
        refs('pred')='z';
        [rc,ri]=bma.spec.expressionCode(txt(q,'residual'),refs);
        need(ismember('pred',ri.ids),'原关系需要使用待求量 pred');
        residual=str2func(['@(x,z)' rc]);
        e=residual(x,got);
        shift=max(1,abs(got))*.01;
        offset=max(abs([residual(x,got+shift),residual(x,got-shift)]));
        need(number(e) && number(offset) && offset>0 && abs(e)<=1e-5*offset,...
            [q.target ' 回代原关系不成立或无法约束待求量']);
    end
    seen{end+1}=mat2str(x,17); %#ok<AGROW>
end
need(isempty(names) || numel(unique(seen))>=2,[q.target ' 至少两个不同的检验条件']);
end

function checkSpec(spec,tag,expr,q)
parts=strsplit(tag,':');
switch parts{1}
    case 'rate', family='reactions';
    case 'var', family='variables';
    otherwise, family='outputs';
end
group=list(field(spec,family,{}));
k=find(cellfun(@(x)strcmp(x.id,parts{2}),group),1);
need(~isempty(k),[tag ' 在模型中不存在']);
x=group{k};
if strcmp(family,'reactions')
    need(isequaln(x.stoichiometry,q.stoichiometry),[tag ' 收支系数与推导不一致']);
    if strcmp(x.rate.kind,'expression')
        actual=x.rate.expression;
    else
        need(ismember(x.rate.kind,{'mass_action','constant','hill','michaelis_menten'}),[tag ' 未支持的封装速率，请展开核查']);
        m=bma.spec.compile(spec);
        ix=find(strcmp({m.reactions.id},x.id),1);
        actual=m.reactions(ix).flux;
    end
else
    actual=txt(x,'expression');
end
need(strcmp(regexprep(actual,'\s+',''),regexprep(expr,'\s+','')),...
    [tag ' 实现与事先推导不一致。代入式为 ' expr '，模型为 ' actual]);
end

function x=field(s,n,default)
x=default;if isstruct(s) && isfield(s,n),x=s.(n);end
end
function x=txt(s,n)
x=field(s,n,'');need((ischar(x) || (isstring(x)&&isscalar(x))) && ~isempty(strtrim(x)),['缺少文本 ' n]);
x=strtrim(char(x));
end
function c=list(x)
c=bma.blind.internal.asStructList(x);
end
function tf=atom(s)
tf=~isempty(regexp(s,'^[a-zA-Z]\w*$','once')) || isfinite(str2double(s));
end
function tf=number(v)
tf=isnumeric(v)&&isscalar(v)&&isreal(v)&&isfinite(v);
end
function need(ok,msg)
if ~ok,error('bma:blind:derivation_invalid','BL-8 %s',msg);end
end