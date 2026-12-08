namespace Origo.Bifrost.ServiceManagement;

using Origo.Bifrost;

/// <summary>
/// Answers Foundation's Help.Apps.Get status event for Bifrost Service Management only (#59).
/// Foundation raises the event once for every installed Bifrost app; this subscriber returns at once for
/// any other app id and leaves the answer to "Svc App Status ori".
/// </summary>
codeunit 10076175 "Svc App Status Subs ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Help Apps Events ori", OnGetAppStatus, '', false, false)]
    local procedure OnGetAppStatus(AppId: Guid; Detail: Boolean; var AppStatus: Codeunit "Help App Status ori")
    var
        SvcAppStatus: Codeunit "Svc App Status ori";
    begin
        if not SvcAppStatus.IsOwnApp(AppId) then
            exit;
        SvcAppStatus.AddStatus(Detail, AppStatus);
    end;
}
