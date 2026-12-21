function requireEquationPlan(runDir,spec)
% BL-8 is scoped to the current sealed run. No effect on old protocols.
if isempty(runDir),return;end
p=bma.blind.internal.loadProtocol(runDir,false);
if isempty(p) || ~bma.blind.internal.rulesAtLeast(p,'0.21.0') || ~p.guard.sealed, return; end
physical=bma.blind.internal.rulesAtLeast(p,'0.22.0');
if nargin>1 && ~physical,return;end
ds=bma.blind.internal.derivationStatus(p,runDir);
if ~ds.valid
    error('bma:blind:derivation_missing','先推导后建模。%s',ds.error);
end
if physical && nargin>1
    bma.blind.internal.auditEquations(p,runDir,p.derivation.data,spec);
end
end
