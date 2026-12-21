function test_blind_legacy_snapshots
% Replay unmarked pre-2.4 records without altering or unsealing real runs.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
work=tempname;mkdir(work);clean=onCleanup(@()rmdir(work,'s')); %#ok<NASGU>
runDir=fullfile(work,'.bma','runs','legacy');mkdir(runDir);
primary=fullfile(work,'synthetic.txt');
bma.util.writeTextAtomic(primary,['Synthetic exercise' newline newline 'Abstract' newline ...
    'We ask whether a synthetic surface pool obeys a measured exchange curve over time under a fixed input.' newline]);
bma.blind.start(work,runDir,primary,struct('abstract_fallback',false));
d=bma.util.readJson(fullfile(root,'spec','examples','mechanism_derivation.json'));
bma.blind.check(work,runDir,struct('action','derivation','derivation',d));
p=bma.blind.internal.loadProtocol(runDir,true);
p.primary=rmfield(p.primary,'digest_mode');
p.primary.sha256=bma.util.sha256File(primary,true);
p.derivation=rmfield(p.derivation,'digest_mode');
p.derivation.sha256=bma.util.sha256File(fullfile(runDir,'blind','derivation.json'),true);
bma.blind.internal.saveProtocol(runDir,p);
bma.blind.internal.updateSealRegistry(work,struct('run_id',p.run_id,'primary_path',primary, ...
    'primary_sha256',p.primary.sha256,'sealed',true));
s=bma.blind.check(work,runDir,struct('action','status'));
assert(strcmp(s.rules_version,'0.20.0') && s.derivation.valid && s.sealed);
copy=fullfile(work,'copy.txt');copyfile(primary,copy);
for path={runDir,fullfile(work,'.bma','runs','fresh')}
    refused=false;
    try
        bma.blind.enforceSeal(path{1},copy);
    catch err
        refused=strcmp(err.identifier,'bma:blind:sealed');
    end
    assert(refused,'Older active seals must remain in force');
end
fprintf('PASS legacy dossier and existing seal registry\n');
end
