namespace Origo.Bifrost.ServiceManagement.Test;

/// <summary>Grants test infrastructure only, with no service lifecycle implementation rights.</summary>
permissionset 97710 "Svc NoGrant Tst ori"
{
    Assignable = true;
    Caption = 'Service permission test', Locked = true;
    IncludedPermissionSets = "Svc Platform Tst ori";
    Permissions = codeunit "Svc Test Data ori" = X,
                  codeunit "Svc Release Perm Tests ori" = X,
                  codeunit "Svc Alloc Perm Tests ori" = X,
                  codeunit "Svc Undo Perm Tests ori" = X,
                  codeunit "Svc Undo Data ori" = X,
                  codeunit "Svc Undo Perm Runner ori" = X,
                  codeunit "Svc Post Data ori" = X,
                  codeunit "Svc Fault Perm Tests ori" = X,
                  codeunit "Svc Fault Suggest Tests ori" = X,
                  codeunit "Svc Suggest Perm Tests ori" = X,
                  codeunit "Svc Suggest Data ori" = X,
                  table "Svc Licence Result Tst ori" = X,
                  tabledata "Svc Licence Result Tst ori" = RIMD,
                  codeunit "Svc Doc Perm Tests ori" = X,
                  codeunit "Svc Doc Perm Runner ori" = X,
                  codeunit "Svc Price Adjust Tests ori" = X,
                  codeunit "Svc Price Perm Tests ori" = X,
                  codeunit "Svc Price Perm Runner ori" = X,
                  codeunit "Svc Loaner Data ori" = X,
                  codeunit "Svc Loaner Perm Tests ori" = X,
                  codeunit "Svc Contract Perm Tests ori" = X,
                  codeunit "Svc Order Preview Perm Tst ori" = X,
                  codeunit "Svc Preview Next Step Tst ori" = X;
}
