% test_blind_mechanism_derivation.m — BLIND-LIT 0.20.0 / BL-7（B3.5 机制推导门）
%
% 覆盖：
%   1) 新协议默认 rules_version=0.20.0；未提交推导档案时首轮 round 和 freeze 被拒；
%   2) derivation 的字段/枚举/内部一致性校验（≥2 候选、≥2 尺度、≥1 守恒/约束、≥3 红队）；
%   3) 合法档案落盘 JSON + Markdown，并计入 status；
%   4) 每个大自检必须含 mechanism_audit；
%   5) 修订会递增 revision、归档旧版本并改变 hash；
%   6) 磁盘文件被篡改时状态无效并使 stop 不可通过；
%   7) 校验是结构性完整度门，不绑定具体学科/文献。
here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(here));
addpath(fullfile(root, 'matlab'));

base = tempname;
mkdir(base);
cleaner = onCleanup(@() rmdir(base, 's')); %#ok<NASGU>
work = fullfile(base, 'work');
bma.util.ensureDir(work);
runDir = fullfile(work, '.bma', 'runs', 'r-derivation');
bma.util.ensureDir(runDir);
primary = fullfile(work, 'primary.txt');
writeText(primary, ['A generic receptor-turnover abstract' newline newline 'Abstract' newline ...
    'We ask how surface receptor abundance follows extracellular ligand concentration ' ...
    'as a function of time and whether occupancy-gated loss explains the response.' newline]);
bma.blind.start(work, runDir, primary, struct());
prot = bma.util.readJson(fullfile(runDir, 'blind', 'protocol.json'));
assert(strcmp(prot.rules_version, '0.20.0'), '新 blind run 应使用 rules_version=0.20.0');

st0 = bma.blind.check(work, runDir, struct('action', 'status'));
assert(~st0.derivation.exists && ~st0.derivation.valid, '初始推导档案状态应为缺失');
assert(any(contains(st0.stop_reasons, '机制推导')), '未登记推导档案时 stop 原因未指出 BL-7');

dossier = bma.util.readJson(fullfile(root, 'spec', 'examples', 'mechanism_derivation.json'));
simpleChecks = { ...
    struct('name', 'alignment', 'result', 'pass', 'evidence', 'model target matches the abstract question'), ...
    struct('name', 'evidence', 'result', 'pass', 'evidence', 'reference evidence is identified'), ...
    struct('name', 'integrity', 'result', 'pass', 'evidence', 'no primary full text was used')};
rd = struct('scope', 'small', ...
    'summary', ['BL-7 gate test: before submitting the mechanism derivation dossier, a clean self-check ' ...
        'must be rejected rather than silently counted; this summary is long enough for protocol validation.'], ...
    'checks', {simpleChecks});
expectError(@() bma.blind.check(work, runDir, struct('action', 'round', 'round', rd)), ...
    'derivation_missing', '未提交 BL-7 推导档案时首轮 self-check 未被拒绝');

specSrc = fullfile(root, 'spec', 'examples', 'enzyme_mm.json');
modelSpec = struct('name', 'm1', 'spec_path', specSrc, 'role', 'primary');
expectError(@() bma.blind.check(work, runDir, struct('action', 'freeze', 'models', {modelSpec})), ...
    'derivation_missing', '未提交 BL-7 推导档案时 freeze 未被拒绝');

% 一个结构上不完整的档案必须被拒绝，且不能写入成功状态
bad = dossier;
bad.candidates = bad.candidates(1);
expectError(@() bma.blind.check(work, runDir, struct('action', 'derivation', 'derivation', bad)), ...
    'derivation_invalid', '只有 1 个候选机制时 BL-7 档案未被拒绝');
stBad = bma.blind.check(work, runDir, struct('action', 'status'));
assert(~stBad.derivation.exists, '非法档案不应被登记为有效推导');

r1 = bma.blind.check(work, runDir, struct('action', 'derivation', 'derivation', dossier));
assert(r1.derivation.valid && r1.derivation.exists && r1.derivation.revision == 1, '合法档案 rev1 未生效');
assert(r1.derivation.selected == "M1" && r1.derivation.model_class == "ode", '推导档案 selected/model_class 摘要错误');
assert(r1.derivation_result.stats.targets == 2 && r1.derivation_result.stats.scales == 3 && ...
    r1.derivation_result.stats.balances == 1 && r1.derivation_result.stats.candidates == 2, ...
    '推导档案统计错误');
jsonPath = fullfile(runDir, 'blind', 'derivation.json');
mdPath = fullfile(runDir, 'blind', 'mechanism_derivation.md');
assert(isfile(jsonPath) && isfile(mdPath), 'derivation.json 或 mechanism_derivation.md 未生成');
md = fileread(mdPath);
assert(contains(md, '机制推导档案') && contains(md, 'M1') && contains(md, '红队审查'), ...
    '机制推导 Markdown 内容不完整');
sha1 = r1.derivation.sha256;

% 首轮小自检现在允许
r = round(work, runDir, 'small', simpleChecks, 'first clean small round after BL-7').round;
assert(r.counted, '提交合法 BL-7 档案后立即小自检应通过');
for k = 1:4
    r = round(work, runDir, 'small', simpleChecks, sprintf('clean small round %d for BL-7 audit', k + 1)).round;
    assert(r.counted, '小自检补齐未计数');
end

% 大自检缺少 mechanism_audit 必须被拒
expectError(@() round(work, runDir, 'large', simpleChecks, 'large round without mechanism audit'), ...
    'mechanism_audit_missing', '大自检缺少 mechanism_audit 时未被拒绝');
largeChecks = [simpleChecks, {struct('name', 'mechanism_audit', 'result', 'pass', ...
    'evidence', 'challenge of the single-state choice was recorded in red-team T1; no new evidence overturns it')}];
rL = round(work, runDir, 'large', largeChecks, 'large round with mechanism audit');
assert(rL.round.counted && rL.large_rounds_completed == 1, '含 mechanism_audit 的干净大自检应计数');

% 修订：revision 递增、归档上一版、hash 更新
d2 = dossier;
d2.boundary = [dossier.boundary ' This revision adds the washout lag as a new target for model discrimination.'];
targets2 = bma.blind.internal.asStructList(d2.targets);
targets2{end + 1} = struct('id', 'O3', 'kind', 'dynamics', ...
    'statement', 'After ligand washout, surface receptor recovery may lag behind the disappearance of ligand.', ...
    'source', 'R2 follow-up', 'why', 'This separates occupancy-gated loss from a hidden internalized receptor pool.');
d2.targets = targets2;
r2 = bma.blind.check(work, runDir, struct('action', 'derivation', 'derivation', d2));
assert(r2.derivation.valid && r2.derivation.revision == 2, '修订后应为 rev2');
assert(~strcmp(sha1, r2.derivation.sha256), '修订后的档案 hash 应变化');
assert(isfile(fullfile(runDir, 'blind', 'derivations', 'derivation_rev1.json')), '修订未归档旧版 JSON');
assert(isfile(fullfile(runDir, 'blind', 'derivations', 'mechanism_derivation_rev1.md')), '修订未归档旧版 Markdown');

% 手工改 disk JSON 必须被状态校验识别
txt = fileread(jsonPath);
bma.util.writeTextAtomic(jsonPath, [txt ' ']);
stTamper = bma.blind.check(work, runDir, struct('action', 'status'));
assert(stTamper.derivation.exists && ~stTamper.derivation.valid, '被篡改的推导 JSON 应判无效');
assert(any(contains(stTamper.stop_reasons, '推导档案无效')), '篡改后 stop_reasons 未报告推导档案无效');
% 重新提交合法修订即可恢复（新的 revision=3）
r3 = bma.blind.check(work, runDir, struct('action', 'derivation', 'derivation', d2));
assert(r3.derivation.valid && r3.derivation.revision == 3, '重新提交后应恢复为有效 rev3');

fprintf('[PASS] BLIND-LIT BL-7 mechanism derivation gate\n');

function r = round(work, runDir, scope, checks, summary)
rd = struct('scope', scope, 'summary', [summary ' ' repmat('This summary records what was checked and that no open issue remains. ', 1, 2)], ...
    'checks', {checks});
r = bma.blind.check(work, runDir, struct('action', 'round', 'round', rd));
end

function writeText(path, txt)
fid = fopen(path, 'w', 'n', 'UTF-8');
assert(fid > 0, '无法写测试文件：%s', path);
fwrite(fid, txt, 'char');
fclose(fid);
end

function expectError(fn, needle, msg)
threw = false;
try
    fn();
catch err
    threw = true;
    assert(contains(lower(err.identifier), lower(needle)) || ...
        contains(lower(err.message), lower(needle)), ...
        '%s：错误码/消息不含 "%s"（实际 %s: %s）', msg, needle, ...
        err.identifier, err.message);
end
assert(threw, '%s：没有抛出错误', msg);
end
