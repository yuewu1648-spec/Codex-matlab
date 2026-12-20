function test_blind_equations_derived
% Clean synthetic fixture, no original research files.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
work=tempname; mkdir(work);
runDir=fullfile(work,'.bma','runs','r-test');mkdir(runDir);
folder=fullfile(work,'refs');mkdir(folder);
primary=fullfile(work,'primary.txt');
bma.util.writeTextAtomic(primary,['A turnover study' newline newline 'Abstract' newline ...
    'We ask how surface receptor abundance follows extracellular ligand over time and how loss changes after a step in occupancy.' newline]);
bma.util.writeTextAtomic(fullfile(folder,'ref.txt'),['Experimental note' newline newline 'Abstract' newline ...
    'We observe rapid reversible binding of the ligand to a single class of receptors. Turnover was slow compared with equilibration.' newline]);
r=bma.blind.start(work,runDir,primary,struct('references_dir',folder,'derive_first',true,'min_equivalence_modules',0));
assert(strcmp(r.rules_version,'0.21.0'));
other=fullfile(work,'.bma','runs','r-other');mkdir(other);
nested=fullfile(other,'nested','.bma','runs','r-more');mkdir(nested);
blocked(@() bma.blind.enforceSeal(other,primary),'sealed');
blocked(@() bma.blind.enforceSeal(nested,primary),'sealed');
blocked(@() bma.blind.internal.requireEquationPlan(runDir),'derivation_missing');
note=struct('depth','full_text','claims',{{struct('kind','mechanism','claim','Rapid exchange permits a quasi-equilibrium test',...
    'quote','rapid reversible binding','location','Abstract')}},'relevance',struct('question_link','Compare binding speed to receptor turnover.','modeling_use','constraint'));
bma.blind.note(work,runDir,'R1',note);
d=bma.util.readJson(fullfile(root,'spec','examples','mechanism_derivation.json'));
raw=bma.util.readJson(fullfile(root,'spec','examples','equation_derivations.json'));
submit=@(x)bma.blind.check(work,runDir,struct('action','derivation','derivation',x));
blocked(@()submit(d),'derivation_invalid');
q=bma.blind.internal.asStructList(raw.equation_derivations);
for j=1:7
    z=q;
    switch j
        case 1,z{1}.anchor='unsupported claim';
        case 2,z{1}.basis='phenomenological';
        case 3,z{1}.tests(2).expected=1;
        case 4,z{1}.residual='K*pred-L';
        case 5,z{1}.premise='L/(K+L)';z{1}.substitutions=struct();
        case 6,z{1}.source='R404#1';
        case 7,z{1}.substitutions.boundWeight='@boundWeight';
    end
    d.equation_derivations=z;
    blocked(@()submit(d),'derivation_invalid');
end
d.equation_derivations=q;
bad=d;bad.candidates(1).process_laws(1).basis='phenomenological';
blocked(@()submit(bad),'derivation_invalid');
st=submit(d);assert(st.derivation.valid,'%s',st.derivation.error);
bma.blind.internal.requireEquationPlan(runDir);
entry=struct('id','theta','definition','L/(K+L)','unit','1','basis','fast_equilibrium',...
    'identifiability_scope','combination_only','appears_in',{{'turn'}});
bma.blind.check(work,runDir,struct('action','coupled_species','coupled_species',{{entry}}));
p=bma.blind.internal.loadProtocol(runDir,true);
spec=bma.util.readJson(fullfile(root,'spec','examples','turnover_derived.json'));
verify=@(obj)bma.blind.internal.auditEquations(p,runDir,d,obj);
assert(verify(spec)==3);
wrong=spec;wrong.reactions.rate.expression='ks-kd*R';
blocked(@()verify(wrong),'derivation_invalid');
wrong=spec;wrong.reactions.stoichiometry.R=-1;
blocked(@()verify(wrong),'derivation_invalid');
wrong=spec;wrong.outputs(2)=wrong.outputs(1);wrong.outputs(2).id='extra';
blocked(@()verify(wrong),'derivation_invalid');
path=fullfile(runDir,'fixture.json');
bma.util.ensureDir(fullfile(runDir,'artifacts'));
bma.util.writeJsonAtomic(fullfile(runDir,'artifacts','identifiability_actions.json'),struct('actions',{{}}));
model=struct('name','turnover','spec_path',path,'role','primary');
freeze=@()bma.blind.check(work,runDir,struct('action','freeze','models',{{model}}));
bma.util.writeJsonAtomic(path,wrong);
blocked(freeze,'derivation_invalid');
bma.util.writeJsonAtomic(path,spec);
st=freeze();assert(st.freeze.version==1);
assert(~any(contains(st.stop_reasons,'BL-8')));
bma.util.writeJsonAtomic(path,wrong);
st=bma.blind.check(work,runDir,struct('action','status'));
assert(any(contains(st.stop_reasons,'BL-8')));
bma.util.writeJsonAtomic(path,spec);
npath=fullfile(runDir,'blind','notes','R1.json');n=bma.util.readJson(npath);
n.note.claims.quote='a changed quotation';bma.util.writeJsonAtomic(npath,n);
st=bma.blind.check(work,runDir,struct('action','status'));assert(~st.derivation.valid);
fprintf('PASS BL-8: verified evidence, residuals, derivation, coverage, freeze, evidence change\n');
end
function blocked(f,expected)
try
    f();
catch err
    if contains(err.identifier,expected),return;end
    fprintf('Unexpected %s\n',err.identifier); rethrow(err)
end
error('Expected failure was accepted: %s',expected)
end