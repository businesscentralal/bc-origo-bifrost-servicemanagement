namespace Origo.Bifrost.ServiceManagement.Test;

using Microsoft.Sales.Customer;
using Microsoft.Service.Contract;
using Microsoft.Service.Document;
using Origo.Bifrost;
using Origo.Bifrost.ServiceManagement;
using System.Environment;
using System.Reflection;
using System.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// #83: Foundation raises the data guard events in the caller's session. A user without any permission set of this app
/// must read unrelated tables, and the guards must still protect their tables and fields for that user.
/// Run this codeunit alone in a fresh session to see a missing right: Business Central does not check execute again
/// on a codeunit the session has already loaded.
/// </summary>
codeunit 97730 "Svc Guard Rights Tests ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        DashboardViewerRoleTok: Label 'BIFROST DashView ori', Locked = true;
        ReadRoleTok: Label 'BIFROST Read ori', Locked = true;
        CustomerRoleTok: Label 'Svc DashRead Tst ori', Locked = true;
        CustomerViewTok: Label 'WHERE(No.=CONST(%1))', Comment = '%1 = customer number', Locked = true;
        CustomerNameTok: Label 'Guard rights 83', Locked = true;
        FieldClosedTok: Label 'Table %1 field %2 must stay write restricted.', Comment = '%1 = table number, %2 = field number', Locked = true;
        MissingPropertyTok: Label '%1 %2: InherentPermissions "%3", InherentEntitlements "%4"', Comment = '%1 = codeunit ID, %2 = codeunit name, %3 = inherent permissions, %4 = inherent entitlements', Locked = true;

    [Test]
    procedure DataRecordsGet_Customer_DashboardViewer_English()
    begin
        // Issue #83 | Time: independent of Today/WorkDate | Risk: permissions
        AssertCustomerIsRead(false, 1033);
    end;

    [Test]
    procedure DataRecordsGet_Customer_DashboardViewer_Icelandic()
    begin
        // Issue #83 | Time: independent of Today/WorkDate | Risk: permissions
        AssertCustomerIsRead(false, 1039);
    end;

    [Test]
    procedure DataRecordsGet_Customer_ReadRoleAndDashboardViewer_English()
    begin
        // Issue #83 | Time: independent of Today/WorkDate | Risk: permissions
        AssertCustomerIsRead(true, 1033);
    end;

    [Test]
    procedure DataRecordsGet_Customer_ReadRoleAndDashboardViewer_Icelandic()
    begin
        // Issue #83 | Time: independent of Today/WorkDate | Risk: permissions
        AssertCustomerIsRead(true, 1039);
    end;

    [Test]
    procedure Guards_DashboardViewer_SameTablesAndFields()
    var
        Alloc: Record "Service Order Allocation";
        ContractHeader: Record "Service Contract Header";
        ItemLine: Record "Service Item Line";
        Header: Record "Service Header";
        Line: Record "Service Line";
        TempArgument: Record "Message Argument ori" temporary;
        WritePolicy: Codeunit "Write Policy ori";
    begin
        // Issue #83 | Time: independent of Today/WorkDate | Risk: a fix that opens guarded data
        LoadFoundationSession();
        LowerTo(false);

        AssertFieldClosed(Database::"Service Line", Line.FieldNo("Quantity Shipped"));
        AssertFieldClosed(Database::"Service Line", Line.FieldNo("Quantity Invoiced"));
        AssertFieldClosed(Database::"Service Line", Line.FieldNo("Quantity Consumed"));
        AssertFieldClosed(Database::"Service Line", Line.FieldNo("Qty. Shipped (Base)"));
        AssertFieldClosed(Database::"Service Line", Line.FieldNo("Qty. Invoiced (Base)"));
        AssertFieldClosed(Database::"Service Line", Line.FieldNo("Qty. Consumed (Base)"));
        AssertFieldClosed(Database::"Service Order Allocation", Alloc.FieldNo(Status));
        AssertFieldClosed(Database::"Service Order Allocation", Alloc.FieldNo("Resource No."));
        AssertFieldClosed(Database::"Service Order Allocation", Alloc.FieldNo("Resource Group No."));
        AssertFieldClosed(Database::"Service Item Line", ItemLine.FieldNo("Loaner No."));
        AssertFieldClosed(Database::"Service Contract Header", ContractHeader.FieldNo("Change Status"));
        AssertFieldClosed(Database::"Service Header", Header.FieldNo("Release Status"));
        LibraryAssert.IsTrue(TempArgument.IsTableReadRestrictedForDataRecords(Database::"Svc Posting ori"), 'The posting token must stay read restricted.');
        LibraryAssert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Svc Posting ori", false), 'The posting token must stay write restricted.');
        LibraryAssert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Svc Posting ori", true), 'Force must not open the posting token.');

        // The boundary: an open field next to the guarded ones, and an unrelated table.
        LibraryAssert.IsFalse(WritePolicy.IsFieldWriteRestrictedForDataRecords(Database::"Service Line", Line.FieldNo("Qty. to Ship")), 'Qty. to Ship stays writable.');
        LibraryAssert.IsFalse(TempArgument.IsTableReadRestrictedForDataRecords(Database::Customer), 'Customer is not read restricted.');
        LibraryAssert.IsFalse(TempArgument.IsTableWriteRestrictedForDataRecords(Database::Customer, false), 'Customer is not write restricted.');
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    /// <summary>
    /// Fails when a codeunit of this app with an automatic subscriber on Message Argument ori lacks InherentPermissions = X or
    /// InherentEntitlements = X. A new subscriber codeunit is covered without a change here.
    /// </summary>
    [Test]
    procedure MessageArgumentSubscribers_HaveInherentExecute()
    var
        CodeUnitMetadata: Record "CodeUnit Metadata";
        EventSubscription: Record "Event Subscription";
        ServiceApp: ModuleInfo;
        Checked: List of [Integer];
        Missing: TextBuilder;
    begin
        // Issue #83 | Time: independent of Today/WorkDate | Risk: permissions
        NavApp.GetModuleInfo(ServiceAppId(), ServiceApp);
        EventSubscription.SetRange("Publisher Object Type", EventSubscription."Publisher Object Type"::Table);
        EventSubscription.SetRange("Publisher Object ID", Database::"Message Argument ori");
        EventSubscription.SetFilter("Subscriber Instance", '<>%1', 'Manual');
        if EventSubscription.FindSet() then
            repeat
                if not Checked.Contains(EventSubscription."Subscriber Codeunit ID") then
                    if CodeUnitMetadata.Get(EventSubscription."Subscriber Codeunit ID") then
                        if CodeUnitMetadata."App ID" = ServiceApp.Id() then begin
                            Checked.Add(EventSubscription."Subscriber Codeunit ID");
                            if (CodeUnitMetadata.InherentPermissions <> 'X') or (CodeUnitMetadata.InherentEntitlements <> 'X') then
                                Missing.AppendLine(StrSubstNo(MissingPropertyTok, CodeUnitMetadata.ID, CodeUnitMetadata.Name, CodeUnitMetadata.InherentPermissions, CodeUnitMetadata.InherentEntitlements));
                        end;
            until EventSubscription.Next() = 0;
        LibraryAssert.IsTrue(Checked.Contains(Codeunit::"Svc Release Restrict ori"), 'The scan must find Svc Release Restrict ori.');
        LibraryAssert.IsTrue(Checked.Contains(Codeunit::"Svc Alloc Restrict ori"), 'The scan must find Svc Alloc Restrict ori.');
        LibraryAssert.IsTrue(Checked.Contains(Codeunit::"Svc Post Restrict ori"), 'The scan must find Svc Post Restrict ori.');
        LibraryAssert.IsTrue(Checked.Contains(Codeunit::"Svc Loaner Restrict ori"), 'The scan must find Svc Loaner Restrict ori.');
        LibraryAssert.IsTrue(Checked.Contains(Codeunit::"Svc Contract Restrict ori"), 'The scan must find Svc Contract Restrict ori.');
        LibraryAssert.AreEqual('', Missing.ToText(), 'Codeunits with automatic subscribers on Message Argument ori need both properties set to X.');
    end;

    local procedure AssertFieldClosed(TableNo: Integer; FieldNo: Integer)
    var
        WritePolicy: Codeunit "Write Policy ori";
    begin
        LibraryAssert.IsTrue(WritePolicy.IsFieldWriteRestrictedForDataRecords(TableNo, FieldNo), StrSubstNo(FieldClosedTok, TableNo, FieldNo));
    end;

    local procedure AssertCustomerIsRead(WithReadRole: Boolean; LanguageId: Integer)
    var
        Customer: Record Customer;
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
    begin
        // [GIVEN] A customer of this test and a user without any permission set of this app.
        LoadFoundationSession();
        Customer.Init();
        Customer."No." := CopyStr('X83' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Customer."No."));
        Customer.Name := CustomerNameTok;
        Customer.Insert();
        Commit();
        Request.Add('tableId', Database::Customer);
        Request.Add('tableView', StrSubstNo(CustomerViewTok, Customer."No."));
        LowerTo(WithReadRole);
        // [WHEN] The user reads that customer with the generic data type.
        Response := Send("Message Type ori"::"Data.Records.Get", Request, LanguageId);
        LowerPermissions.StopLoggingNAVPermissions();
        Customer.Delete();
        Commit();
        // [THEN] The customer is returned.
        Response.WriteTo(ResponseText);
        LibraryAssert.IsTrue(ResponseText.Contains('"status":"Success"'), 'The read must succeed: ' + CopyStr(ResponseText, 1, 1000));
        LibraryAssert.IsTrue(ResponseText.Contains(Customer."No."), 'The customer must be returned: ' + CopyStr(ResponseText, 1, 1000));
        LibraryAssert.IsTrue(ResponseText.Contains(CustomerNameTok), 'The customer name must be returned: ' + CopyStr(ResponseText, 1, 1000));
    end;

    local procedure Send(MessageType: Enum "Message Type ori"; Request: JsonObject; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseTime: Duration;
        EmptyTaskId: Guid;
        MessageId: Guid;
        RequestText: Text;
        ResponseText: Text;
        ResponseContentType: Text[100];
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", '', '', 'application/json', RequestContent, EmptyTaskId, LanguageId, MessageId, ResponseContent, ResponseContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        LibraryAssert.IsTrue(Response.ReadFrom(ResponseText), 'Foundation must return a JSON response: ' + CopyStr(ResponseText, 1, 1000));
    end;

    /// <summary>
    /// Foundation's internal codeunit Line Error Context ori is not in BIFROST DashView ori, so a user with that role must
    /// use it first in the session. Send Help.Implementation.Get for itself only: a data read, or Help.MessageTypes.Get,
    /// loads the guard codeunits and hides a missing right.
    /// </summary>
    local procedure LoadFoundationSession()
    var
        Request: JsonObject;
        Names: JsonArray;
    begin
        LowerPermissions.StopLoggingNAVPermissions();
        Names.Add('Help.Implementation.Get');
        Request.Add('messageTypes', Names);
        Send("Message Type ori"::"Help.Implementation.Get", Request, 1033);
        Commit();
    end;

    local procedure LowerTo(WithReadRole: Boolean)
    var
        ContractHeader: Record "Service Contract Header";
    begin
        AssertNoRestrictGrant(DashboardViewerRoleTok);
        AssertNoRestrictGrant(CustomerRoleTok);
        if WithReadRole then
            AssertNoRestrictGrant(ReadRoleTok);
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet(CustomerRoleTok);
        LowerPermissions.AddPermissionSet(DashboardViewerRoleTok);
        if WithReadRole then
            LowerPermissions.AddPermissionSet(ReadRoleTok);
        LibraryAssert.IsFalse(ContractHeader.WritePermission(), 'Restricted permissions must be active.');
    end;

    /// <summary>The role grants execute on none of the five codeunits and has no wildcard for codeunits.</summary>
    local procedure AssertNoRestrictGrant(RoleId: Code[20])
    var
        ExpandedPermission: Record "Expanded Permission";
    begin
        ExpandedPermission.SetRange("Role ID", RoleId);
        LibraryAssert.IsFalse(ExpandedPermission.IsEmpty(), RoleId + ' must exist.');
        ExpandedPermission.SetRange("Object Type", ExpandedPermission."Object Type"::Codeunit);
        ExpandedPermission.SetFilter("Object ID", '0|%1|%2|%3|%4|%5', Codeunit::"Svc Release Restrict ori", Codeunit::"Svc Alloc Restrict ori", Codeunit::"Svc Post Restrict ori", Codeunit::"Svc Loaner Restrict ori", Codeunit::"Svc Contract Restrict ori");
        LibraryAssert.IsTrue(ExpandedPermission.IsEmpty(), RoleId + ' must not grant execute on a restrict codeunit.');
    end;

    local procedure ServiceAppId(): Guid
    begin
        exit('f74e6852-7965-4c14-afb7-1102e080cda7');
    end;
}
