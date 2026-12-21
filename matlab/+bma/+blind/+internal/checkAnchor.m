function isRef=checkAnchor(p,runDir,q)
need(isfield(q,'source') && ischar(q.source) && isfield(q,'anchor') && ischar(q.anchor),'缺少来源或可核对的原句');
src=strtrim(q.source); anchor=strtrim(q.anchor);
need(numel(anchor)>=6,'证据片段过短');
isRef=~strcmp(src,'abstract');
if ~isRef
    original=p.primary.abstract.text;
else
    parts=regexp(src,'^([A-Za-z][A-Za-z0-9_-]*)#([1-9][0-9]*)$','tokens','once');
    need(~isempty(parts),'引用格式须为 abstract 或 R1#1 等已核验笔记编号');
    refs=bma.blind.internal.asStructList(p.references); id=parts{1};
    k=find(cellfun(@(x)strcmp(x.id,id),refs),1);
    need(~isempty(k) && isfield(refs{k},'verified') && isequal(refs{k}.verified,true),[src ' 未通过引文核验']);
    n=bma.util.readJson(fullfile(runDir,'blind','notes',[id '.json']));
    need(strcmp(n.reference.id,id) && strcmp(n.verification.status,'verified'),[src ' 证据不一致']);
    claims=bma.blind.internal.asStructList(n.note.claims); idx=str2double(parts{2});
    need(idx<=numel(claims),[src ' 无此条证据']);
    original=claims{idx}.quote;
end
need(contains(regexprep(original,'\s+',' '),regexprep(anchor,'\s+',' ')),[src ' 证据原句无法定位']);
end
function need(ok,msg)
if ~ok,error('bma:blind:derivation_invalid','%s',msg);end
end
