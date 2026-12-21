function test_blind_foundations
% BL-9 synthetic exercise. No primary paper or prior study data are used.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
work=tempname;mkdir(work);
clean=onCleanup(@() rmdir(work,'s')); %#ok<NASGU>
runDir=fullfile(work,'.bma','runs','r-foundations');mkdir(runDir);
folder=fullfile(work,'refs');mkdir(folder);
primary=fullfile(work,'primary.txt');
fixture=fullfile(work,'known.txt');
bma.util.writeTextAtomic(fixture,'abc');
assert(strcmp(bma.util.sha256File(fixture),'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'));
bma.util.writeTextAtomic(primary,['A turnover exercise' newline newline 'Abstract' newline ...
    'We ask how surface receptor abundance follows extracellular ligand over time and how loss changes after a step in occupancy.' newline]);
bma.util.writeTextAtomic(fullfile(folder,'ref.txt'),['Reference' newline newline 'Abstract' newline ...
    'We observe rapid reversible binding of the ligand to a single class of receptors. Turnover was slow compared with equilibration.' newline]);
ex=bma.util.readJson(fullfile(root,'spec','examples','physical_turnover.json'));
r=bma.blind.start(work,runDir,primary,struct('references_dir',folder,'derive_first',true,'first_principles',true));
assert(strcmp(r.rules_version,'0.22.0') && r.options.min_equivalence_modules==0);
check=@(args)bma.blind.check(work,runDir,args);
register=@(x)check(struct('action','foundations','foundations',x));
submit=@(x)check(struct('action','derivation','derivation',x));
status=@()check(struct('action','status'));
verify=@(x)bma.blind.internal.requireEquationPlan(runDir,x);
f=ex.foundations;d=ex.derivation;spec=ex.spec;
blocked(@()submit(d),'foundations_invalid');
blocked(@()register(f),'foundations_invalid');
check(struct('action','goal','goal',ex.goal));
blocked(@()register(f),'foundations_invalid');
note=struct('depth','full_text','claims',{{struct('kind','mechanism','claim','Rapid exchange permits a quasi-equilibrium test', ...
    'quote','rapid reversible binding of the ligand to a single class of receptors. Turnover was slow compared with equilibration.', ...
    'location','Abstract')}},'relevance',struct('question_link','Compare binding speed to receptor turnover.','modeling_use','constraint'));
bma.blind.note(work,runDir,'R1',note);
bad=f;bad.candidates=struct();blocked(@()register(bad),'foundations_invalid');
bad=f;bad.principles{3}.anchor='no such support';blocked(@()register(bad),'derivation_invalid');
partial=f;partial.gaps={struct('unknown','J_bound','needed','occupancy-conditioned loss')};
partialState=register(partial);
assert(partialState.foundations.valid && partialState.foundations.gaps==1 && ~partialState.can_stop);
assert(contains(fileread(fullfile(runDir,partialState.foundations.markdown_path)),'occupancy-conditioned loss'));
blocked(@()submit(d),'foundations_invalid');
blocked(@()verify(spec),'derivation_missing');
f.revision_reason='明确以条件假设处理占据相关损失，而非宣称已经证实。';
st=register(f);
assert(st.foundations.valid && st.foundations.revision==2,st.foundations.error);
blocked(@()submit(d),'derivation_invalid');
d.foundation_sha256=st.foundations.sha256;
for j=1:11
    bad=d;
    switch j
        case 1,bad.steps(2).args={'kon','unseen'};
        case 2,bad.steps(1).args={'1','balance'};
        case 3,bad.steps(1).uses={'not_declared'};
        case 4,bad.steps(2).args={'kon','L/(K+L)'};
        case 5,bad.steps(6).unit='s';
        case 6,bad.equation_derivations{1}.residual_step='occupied';
        case 7,bad.predictions.relation='equal';
        case 8,bad.predictions.factor=1;
        case 9,bad.equation_derivations{2}.tests(3).expected=-2;bad.predictions.factor=1;
        case 10,bad.steps(3).op='div';
        case 11,bad.selection=struct('chosen','guessed');
    end
    blocked(@()submit(bad),'derivation_invalid');
end
st=submit(d);
assert(st.derivation.valid,st.derivation.error);
assert(st.derivation.stats.steps==12 && st.derivation.stats.predictions==1);
assert(strcmp(st.derivation_result.expanded{2}.expression,spec.reactions.rate.expression));
assert(contains(fileread(fullfile(runDir,'blind','mechanism_derivation.md')),'kon*L'));
verify(spec);
wrong=spec;wrong.reactions.rate.expression='ks-kd*R';
blocked(@()verify(wrong),'derivation_invalid');
wrong=spec;wrong.parameters(1).unit='s';blocked(@()verify(wrong),'derivation_invalid');
wrong=spec;wrong.outputs.unit='s';blocked(@()verify(wrong),'derivation_invalid');
check(struct('action','coupled_species','coupled_species',{{spec.metadata.coupled_species}}));
bma.util.writeJsonAtomic(fullfile(runDir,'artifacts','identifiability_actions.json'),struct('actions',{{}}));
path=fullfile(runDir,'model.json');bma.util.writeJsonAtomic(path,spec);
model=struct('name','turnover','spec_path',path,'role','primary');
freeze=@()check(struct('action','freeze','models',{{model}}));
st=freeze();assert(st.model.frozen && ~st.can_stop);
checks={struct('name','alignment','result','pass','evidence','T1 T2'), ...
    struct('name','numerics','result','pass','evidence','rate:turn tests 2 and 3'), ...
    struct('name','mechanism_audit','result','pass','step','net','evidence','step net, rate:turn signed slopes -2 and -1')};
rd=struct('scope','small','summary',repmat('BL-9 synthetic test verifies the paired slope prediction. ',1,2), ...
    'checks',{checks},'model_specs',{{model}});
s=check(struct('action','round','round',rd));assert(s.round.counted);
d.revision_reason='Re-evaluate the validity range after checking the short-time limit.';
s=submit(d);assert(~s.model.frozen && s.small_rounds_completed==0);
assert(isfile(fullfile(runDir,'blind','derivations','reviews_rev1.json')));
prior=d.foundation_sha256;
s=register(f);assert(s.foundations.valid,s.foundations.error);
assert(~strcmp(s.foundations.sha256,prior),'Updated file checksum must reflect the revision number');
assert(~s.derivation.valid,'Old equations must be invalidated');
blocked(@()submit(d),'derivation_invalid');
d.foundation_sha256=s.foundations.sha256;
s=submit(d);assert(s.derivation.valid,s.derivation.error);
% Real validation and simulation on the derived synthetic ODE.
req=struct('work_dir',work);
params=struct('work_dir',work,'run_dir',runDir,'spec',spec);
call=@(key,q)bma.server.dispatch(key,q,req);
wrong=params;wrong.spec.reactions.rate.expression='ks-kd*R';
blocked(@()call('model.simulate',wrong),'derivation_invalid');
valid=call('spec.validate',params);assert(valid.valid);
sim=call('model.simulate',params);
assert(abs(sim.final.R-(1+exp(-20)))<1e-4);
audits={'balance','occupied','extra','net'};
evidence={'At L=0 binding vanishes, theta=0','At kon*L=koff the two fluxes balance at theta=1/2', ...
    'At R=2 and theta=0.5 the extra loss is kl','Slope for kl=2 is -2 and for kl=1 is -1'};
for i=1:4
    for j=1:5
        small=rd;
        small.summary=[small.summary sprintf(' Synthetic ledger exercise %d, item %d.',i,j)];
        s=check(struct('action','round','round',small));assert(s.round.counted);
    end
    large=rd;large.scope='large';
    large.checks{3}.step=audits{i};
    large.checks{3}.evidence=evidence{i};
    if i==1
        invalid=large;invalid.checks{3}.result='skipped';
        blocked(@()check(struct('action','round','round',invalid)),'mechanism_audit_invalid');
    end
    s=check(struct('action','round','round',large));assert(s.round.counted);
    blocked(@()check(struct('action','round','round',large)),'mechanism_audit_invalid');
end
s=freeze();assert(s.can_stop,strjoin(s.stop_reasons,' / '));
s=check(struct('action','stop'));assert(s.stop.met && s.sealed);
assert(contains(fileread(fullfile(runDir,'blind','blind_summary.md')),'BL-9'));
fn=fullfile(runDir,'blind','notes','R1.json');
bma.util.writeTextAtomic(fn,strrep(fileread(fn),'Rapid exchange','Other exchange'));
st=status();assert(~st.foundations.valid && ~st.derivation.valid && ~st.can_stop);
blocked(@()verify(spec),'derivation_missing');
blocked(@()bma.blind.enforceSeal(runDir,primary),'sealed');
fprintf('PASS BL-9 foundations, graph, residuals, controlled predictions, revision and seal\n');
end

function blocked(fn,id)
try
    fn();
catch err
    if contains(err.identifier,id),return;end
    rethrow(err)
end
error('Expected rejection %s',id);
end
