function [s,f]=foundations(p,runDir,draft)
%FOUNDATIONS Store an immutable pre-model record or recheck its evidence.
% A submitted revision with open gaps is useful, but cannot support a spec.
record=nargin==3;
s=struct('valid',false,'revision',0,'sha256','','gaps',0,'path','','error','');
f=struct();
if isfield(p,'foundations')
    s=p.foundations;
    s.valid=false;
end
try
    if record
        require(p.guard.sealed,'已解封的运行不能重写盲建前提。');
        rev=s.revision+1;
        f=draft;
        if rev>1, textField(f,'revision_reason'); end
    else
        require(s.revision>0,'请先提交 action="foundations"。');
        rev=s.revision;
    end
    require(~isempty(p.question.question),'请先登记摘要问题。');
    cov=bma.blind.internal.computeCoverage(p.references);
    require(cov.total>0 && cov.pending==0,'须先完成全部参考笔记，缺失全文须登记 limited。');
    refs=bma.blind.internal.asStructList(p.references);
    notes=cell(1,numel(refs));
    for k=1:numel(refs)
        id=refs{k}.id;
        hash=bma.util.sha256File(fullfile(runDir,'blind','notes',[id '.json']));
        require(~isempty(hash),['缺少已登记笔记 ' id]);
        notes{k}=[id '/' hash];
    end
    folder=fullfile(runDir,'blind','foundations');
    file=fullfile(folder,sprintf('rev%d.json',rev));
    if ~record
        require(~isempty(s.sha256) && strcmp(bma.util.sha256File(file),s.sha256),'前提快照缺失或已变化。');
        snap=bma.util.readJson(file);
        require(isequal(snap.notes(:),notes(:)) && isequaln(snap.question,jsondecode(jsonencode(p.question))) && ...
            strcmp(snap.abstract,p.primary.abstract.text),'问题、摘要或参考笔记已变化，请复核并重新登记前提。');
        f=snap.data;
    end
    require(isstruct(f) && isscalar(f),'前提须为一个对象。');
    require(~any(isfield(f,{'selection','candidates','steps','equation_derivations','spec','model_class'})), ...
        '先登记基础定律、已知结论与未闭合收支，不能预选模型或提交最终方程。');
    v=bma.blind.internal.validateMechanismDerivation(f,'foundations');
    require(v.valid,strjoin(v.errors,'；'));
    require(all(isfield(f,{'principles','symbols','gaps'})),'需要 principles、symbols 和 gaps。');
    rules=bma.blind.internal.asStructList(f.principles);
    symbols=bma.blind.internal.asStructList(f.symbols);
    require(~isempty(rules) && ~isempty(symbols),'需要基本前提及变量表。');
    ids={'pred'};
    hasLaw=false;
    for k=1:numel(rules)
        r=rules{k};
        ids=addId(ids,r);
        kind=textField(r,'kind');
        textField(r,'statement'); textField(r,'domain');
        switch kind
            case {'law','result'}
                textField(r,'name'); textField(r,'applies');
                if strcmp(kind,'result'), textField(r,'source'); end
                if isfield(r,'anchor') || (isfield(r,'source') && ~isempty(regexp(r.source,'^(abstract$|R\d+#)','once')))
                    bma.blind.internal.checkAnchor(p,runDir,r);
                end
                hasLaw=hasLaw || strcmp(kind,'law');
            case 'evidence'
                bma.blind.internal.checkAnchor(p,runDir,r);
            case 'assumption'
                textField(r,'falsifier');
            otherwise
                require(false,'前提类别限 law / result / evidence / assumption。');
        end
    end
    require(hasLaw,'至少给出一条基础定律及适用性论证。');
    for k=1:numel(symbols)
        x=symbols{k};
        ids=addId(ids,x);
        textField(x,'unit'); textField(x,'meaning');
        require(ismember(textField(x,'role'),{'state','parameter','input','algebraic','time','coordinate'}), ...
            ['未识别的量类型 ' x.id]);
    end
    gaps=bma.blind.internal.asStructList(f.gaps);
    for k=1:numel(gaps)
        textField(gaps{k},'unknown'); textField(gaps{k},'needed');
    end
    s.gaps=numel(gaps);
    if record
        snap=struct('data',f,'question',p.question,'notes',{notes},'abstract',p.primary.abstract.text, ...
            'revision',rev,'submitted_at',bma.util.nowIso());
        while isfile(file) || isfile(fullfile(folder,sprintf('rev%d.md',rev)))
            rev=rev+1;
            file=fullfile(folder,sprintf('rev%d.json',rev));
            snap.revision=rev;
        end
        bma.util.writeJsonAtomic(file,snap);
        s.revision=rev;
        s.path=sprintf('blind/foundations/rev%d.json',rev);
        s.markdown_path=sprintf('blind/foundations/rev%d.md',rev);
        s.sha256=bma.util.sha256File(file);
        require(~isempty(s.sha256),'无法核验前提快照。');
        writeBasis(fullfile(folder,sprintf('rev%d.md',rev)),snap);
    end
    s.valid=true;
    s.error='';
catch err
    if record, rethrow(err); end
    s.error=err.message;
end
end

function writeBasis(file,snap)
f=snap.data;
lines={sprintf('# 基本关系与证据（第 %d 版）',snap.revision),'',snap.question.question,'', ...
    '## 边界与未闭合收支','',f.boundary,''};
if isfield(f,'revision_reason'),lines{end+1}=['修订依据为' f.revision_reason];end
balances=bma.blind.internal.asStructList(f.balances);
for k=1:numel(balances)
    b=balances{k};
    lines{end+1}=sprintf('- %s [%s] %s %s',b.quantity,b.unit,b.statement,b.consequence);
end
lines=[lines {'','## 定律、结论、证据与假设',''}];
items=bma.blind.internal.asStructList(f.principles);
for k=1:numel(items)
    r=items{k};
    lines{end+1}=sprintf('- **%s** (%s) %s。适用条件为 %s。',r.id,r.kind,r.statement,r.domain);
    for key={'name','source','anchor','applies','falsifier'}
        if isfield(r,key{1}),lines{end+1}=['  - ' key{1} '  ' r.(key{1})];end
    end
end
gaps=bma.blind.internal.asStructList(f.gaps);
if ~isempty(gaps)
    lines=[lines {'','## 尚不能确定的关系','','保留未闭合形式和主文献封印。以下缺口仍待解决。',''}];
    for k=1:numel(gaps)
        lines{end+1}=sprintf('- %s。需要 %s。',gaps{k}.unknown,gaps{k}.needed);
    end
end
bma.util.writeTextAtomic(file,strjoin(lines,newline));
end

function ids=addId(ids,x)
id=textField(x,'id');
require(isvarname(id) && ~ismember(id,ids),['标识符重复、非法或保留 ' id]);
ids{end+1}=id;
end
function out=textField(s,k)
require(isstruct(s) && isscalar(s) && isfield(s,k) && ischar(s.(k)) && ~isempty(strtrim(s.(k))),['缺少 ' k]);
out=s.(k);
end
function require(ok,msg)
if ~ok, error('bma:blind:foundations_invalid','BL-9 %s',msg); end
end
