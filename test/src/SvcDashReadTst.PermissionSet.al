namespace Origo.Bifrost.ServiceManagement.Test;

using Microsoft.Sales.Customer;

/// <summary>
/// #83: a user who reads Customer and has no object of the Service Management app.
/// Used on top of Foundation's BIFROST DashView ori and BIFROST Read ori.
/// </summary>
permissionset 97731 "Svc DashRead Tst ori"
{
    Assignable = true;
    Access = Internal;
    Caption = 'Svc dashboard read test', Locked = true;

    Permissions =
        // Execute on table objects only, for Foundation's and Business Central's own triggers. It gives no data and no codeunit.
        table * = X,
        tabledata Customer = R,
        codeunit "Library - Lower Permissions" = X,
        codeunit System.TestLibraries.Utilities."Library Assert" = X,
        codeunit System.TestLibraries.Security.AccessControl."Permissions Mock" = X;
}
