function requireEquationPlan(runDir)
% BL-8 is scoped to the current sealed run. No effect on old protocols.
p=bma.blind.internal.loadProtocol(runDir,false);
if isempty(p) || ~bma.blind.internal.rulesAtLeast(p,'0.21.0') || ~p.guard.sealed, return; end
ds=bma.blind.internal.derivationStatus(p,runDir);
if ~ds.valid
    error('bma:blind:derivation_missing','BL-8 先推导后建模。%s',ds.error);
end
end