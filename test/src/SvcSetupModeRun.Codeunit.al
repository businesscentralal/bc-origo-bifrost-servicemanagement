namespace Origo.Bifrost.ServiceManagement.Test;

using Microsoft.Projects.Resources.Resource;
using Microsoft.Service.Contract;
using Microsoft.Service.Document;
using Microsoft.Service.Loaner;
using Microsoft.Service.Maintenance;
using Microsoft.Service.Test;
using Origo.Bifrost;
using Origo.Bifrost.ServiceManagement;
using System.TestLibraries.Utilities;

/// <summary>
/// Scenarios of "Svc Setup Mode Tests ori". They run through Codeunit.Run so the test can restore the setup rows after a
/// failed scenario too. Foundation's setup state has no public writer, so it is set through RecordRef.
/// </summary>
codeunit 97795 "Svc Setup Mode Run ori"
{
    trigger OnRun()
    begin
        case Scenario of
            'Allocation':
                RunAllocationFields();
            'ActiveAllocation':
                RunActiveAllocation();
            'Loaner':
                RunLoaner();
            'Refused':
                RunRefused();
            'FieldAccess':
                RunFieldAccess();
            'ContractClosed':
                RunContractClosed();
            'ReleaseClosed':
                RunReleaseClosed();
            'PostClosed':
                RunPostClosed();
        end;
    end;

    var
        Data: Codeunit "Svc Test Data ori";
        LoanerData: Codeunit "Svc Loaner Data ori";
        PostData: Codeunit "Svc Post Data ori";
        Assert: Codeunit "Library Assert";
        Scenario: Text;
        SetupState: Option Off,Active,Expired,Unapproved;
        SavedSetupMode: Boolean;
        SavedStartedAt: DateTime;
        SavedUntil: DateTime;
        SavedZones: Option "Code Shown","Warning Displayed","Not Used";
        SavedSkills: Option "Code Shown","Warning Displayed","Not Used";
        SourceTok: Label 'XSM94', Locked = true;
        AllocationTableTok: Label 'Service Order Allocation', Locked = true;
        ItemLineTableTok: Label 'Service Item Line', Locked = true;
        AllocateHintTok: Label 'Service.Allocation.Allocate', Locked = true;
        LoanerHintTok: Label 'Service.Loaner.Lend', Locked = true;
        DeniedTok: Label 'PermissionDenied', Locked = true;

    /// <summary>Selects the scenario that OnRun performs on this instance.</summary>
    procedure Prepare(ScenarioName: Text)
    begin
        Scenario := ScenarioName;
    end;

    local procedure RunAllocationFields()
    var
        Header: Record "Service Header";
        Alloc: Record "Service Order Allocation";
        First: Record Resource;
        Second: Record Resource;
        Fields: JsonObject;
        Response: JsonObject;
    begin
        CreateAllocation(Header, Alloc);
        CreateGroupedResource(Header, First);
        CreateGroupedResource(Header, Second);
        Commit();
        SetState(SetupState::Active);

        Response := SetField(AllocationTableTok, Alloc.SystemId, 'ResourceNo_', First."No.");
        AssertWritten(Response);
        Alloc.Get(Alloc."Entry No.");
        Assert.AreEqual(First."No.", Alloc."Resource No.", 'The resource is written.');
        Assert.AreEqual(First."Resource Group No.", Alloc."Resource Group No.", 'Business Central sets the group of the resource.');

        // Another group alone: Business Central removes the resource that does not belong to it.
        Response := SetField(AllocationTableTok, Alloc.SystemId, 'ResourceGroupNo_', Second."Resource Group No.");
        AssertWritten(Response);
        Alloc.Get(Alloc."Entry No.");
        Assert.AreEqual(Second."Resource Group No.", Alloc."Resource Group No.", 'The group is written.');
        Assert.AreEqual('', Alloc."Resource No.", 'A resource of another group does not stay on the row.');

        // A new resource sent together with the row's old group.
        AssertWritten(SetField(AllocationTableTok, Alloc.SystemId, 'ResourceNo_', First."No."));
        Fields.Add('ResourceNo_', Second."No.");
        Fields.Add('ResourceGroupNo_', First."Resource Group No.");
        AssertWritten(SetFields(AllocationTableTok, Alloc.SystemId, Fields));
        Alloc.Get(Alloc."Entry No.");
        Assert.AreNotEqual(Second."No.", Alloc."Resource No.", 'The resource of the other group does not remain.');
        Assert.AreEqual(First."Resource Group No.", Alloc."Resource Group No.", 'The sent group is stored.');

        Response := SetField(AllocationTableTok, Alloc.SystemId, 'Status', 'Canceled');
        AssertWritten(Response);
        Alloc.Get(Alloc."Entry No.");
        Assert.AreEqual(Alloc.Status::Canceled, Alloc.Status, 'Status is written.');

        // Business Central makes a row with a date and a resource Active, whatever the caller sent.
        Clear(Fields);
        Fields.Add('ResourceNo_', First."No.");
        Fields.Add('AllocationDate', Format(WorkDate(), 0, 9));
        Fields.Add('Status', 'Nonactive');
        Response := SetFields(AllocationTableTok, Alloc.SystemId, Fields);
        AssertWritten(Response);
        Alloc.Get(Alloc."Entry No.");
        Assert.AreEqual(Alloc.Status::Active, Alloc.Status, 'The row is Active.');
        Assert.IsTrue(AsText(Response).Contains('FieldChangedByBC'), AsText(Response));
    end;

    local procedure RunActiveAllocation()
    var
        Header: Record "Service Header";
        Alloc: Record "Service Order Allocation";
        Before: Record "Service Order Allocation";
        First: Record Resource;
        Second: Record Resource;
        Fields: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        RowCount: Integer;
    begin
        CreateAllocation(Header, Alloc);
        CreateGroupedResource(Header, First);
        CreateGroupedResource(Header, Second);
        SetNeutralRepairStatus(Header);
        Commit();
        SetState(SetupState::Active);
        Fields.Add('ResourceNo_', First."No.");
        Fields.Add('AllocationDate', Format(WorkDate(), 0, 9));
        AssertWritten(SetFields(AllocationTableTok, Alloc.SystemId, Fields));
        Alloc.Get(Alloc."Entry No.");
        Assert.AreEqual(Alloc.Status::Active, Alloc.Status, 'Fixture: the row is Active.');
        Before := Alloc;
        RowCount := CountAllocations(Header, false);

        Response := SetField(AllocationTableTok, Alloc.SystemId, 'ResourceGroupNo_', Second."Resource Group No.");
        AssertReallocationRefused(Response);
        Response := SetField(AllocationTableTok, Alloc.SystemId, 'ResourceNo_', Second."No.");
        AssertReallocationRefused(Response);
        Alloc.Get(Alloc."Entry No.");
        Assert.AreEqual(Before."Resource No.", Alloc."Resource No.", 'Resource unchanged.');
        Assert.AreEqual(Before."Resource Group No.", Alloc."Resource Group No.", 'Group unchanged.');
        Assert.AreEqual(RowCount, CountAllocations(Header, false), 'No new entry.');

        // The dedicated type reallocates once in the same setup session.
        Request.Add('documentNo', Header."No.");
        Request.Add('entryNo', Alloc."Entry No.");
        Request.Add('resourceNo', Second."No.");
        Request.Add('resourceGroupNo', Second."Resource Group No.");
        Request.Add('allocatedHours', 1);
        Response := Invoke("Message Type ori"::"Service.Allocation.Allocate", Request);
        Assert.AreEqual('Success', Data.TextValue(Response, 'status'), AsText(Response));
        Assert.AreEqual(1, CountAllocations(Header, true), 'Exactly one cancelled or reallocation-needed entry.');
        Assert.AreEqual(RowCount + 1, CountAllocations(Header, false), 'Exactly one new entry.');

        // Status is open on any row.
        Alloc.Get(Before."Entry No.");
        AssertWritten(SetField(AllocationTableTok, Alloc.SystemId, 'Status', 'Finished'));
        Alloc.Get(Before."Entry No.");
        Assert.AreEqual(Alloc.Status::Finished, Alloc.Status, 'Status is written.');
    end;

    local procedure RunLoaner()
    var
        Line: Record "Service Item Line";
        OtherLine: Record "Service Item Line";
        Loaner: Record Loaner;
        Blocked: Record Loaner;
        Other: Record Loaner;
        Response: JsonObject;
    begin
        LoanerData.Create(Line, Loaner);
        LoanerData.Create(OtherLine, Other);
        Blocked.Init();
        Blocked."No." := CopyStr('X26Z' + CopyStr(Loaner."No.", 5), 1, 20);
        Blocked.Description := 'Owned loaner test';
        Blocked.Blocked := true;
        Blocked.Insert();
        Commit();
        SetState(SetupState::Active);

        Response := SetField(ItemLineTableTok, Line.SystemId, 'LoanerNo_', Blocked."No.");
        AssertFailed(Response);
        Response := SetField(ItemLineTableTok, Line.SystemId, 'LoanerNo_', Loaner."No.");
        AssertWritten(Response);
        Assert.IsFalse(AsText(Response).Contains(LoanerHintTok), 'A success carries no dedicated-type hint.');
        AssertLoan(Line, Loaner."No.", 1);
        AssertWritten(SetField(ItemLineTableTok, Line.SystemId, 'LoanerNo_', Loaner."No."));
        AssertLoan(Line, Loaner."No.", 1);
        AssertFailed(SetField(ItemLineTableTok, OtherLine.SystemId, 'LoanerNo_', Loaner."No."));
        AssertFailed(SetField(ItemLineTableTok, Line.SystemId, 'LoanerNo_', Other."No."));
        AssertFailed(SetField(ItemLineTableTok, Line.SystemId, 'LoanerNo_', ''));
        AssertLoan(Line, Loaner."No.", 1);
        OtherLine.Get(OtherLine."Document Type", OtherLine."Document No.", OtherLine."Line No.");
        Assert.AreEqual('', OtherLine."Loaner No.", 'The lent loaner is not on another line.');
        LoanerData.Cleanup();
    end;

    local procedure RunRefused()
    var
        Header: Record "Service Header";
        Alloc: Record "Service Order Allocation";
        Line: Record "Service Item Line";
        Loaner: Record Loaner;
        Response: JsonObject;
        TestState: Integer;
        FieldName: Text;
    begin
        CreateAllocation(Header, Alloc);
        LoanerData.Create(Line, Loaner);
        Data.ConfigureMcpWriteLogging();
        Commit();
        foreach TestState in ClosedStates() do begin
            SetState(TestState);
            foreach FieldName in 'Status,ResourceNo_,ResourceGroupNo_'.Split(',') do begin
                Response := SetField(AllocationTableTok, Alloc.SystemId, FieldName, 'Active');
                AssertDenied(Response, AllocateHintTok);
            end;
            Response := SetField(ItemLineTableTok, Line.SystemId, 'LoanerNo_', Loaner."No.");
            AssertDenied(Response, LoanerHintTok);
        end;
        Alloc.Get(Alloc."Entry No.");
        Assert.AreEqual(Alloc.Status::Nonactive, Alloc.Status, 'Unchanged status.');
        Assert.AreEqual('', Alloc."Resource No.", 'Unchanged resource.');
        Assert.AreEqual('', Alloc."Resource Group No.", 'Unchanged group.');
        Line.Get(Line."Document Type", Line."Document No.", Line."Line No.");
        Assert.AreEqual('', Line."Loaner No.", 'Unchanged loaner.');
        LoanerData.Cleanup();
    end;

    local procedure ClosedStates() States: List of [Integer]
    begin
        States.Add(SetupState::Off);
        States.Add(SetupState::Expired);
        States.Add(SetupState::Unapproved);
    end;

    local procedure RunFieldAccess()
    var
        Header: Record "Service Header";
        Alloc: Record "Service Order Allocation";
        Line: Record "Service Item Line";
        Loaner: Record Loaner;
        Response: JsonObject;
    begin
        CreateAllocation(Header, Alloc);
        LoanerData.Create(Line, Loaner);
        Commit();
        SetState(SetupState::Active);
        // 2 = Write on one field, 0 = Both on the whole table.
        AddFieldAccess(Database::"Service Item Line", Line.FieldNo("Loaner No."), 2);
        AddFieldAccess(Database::"Service Order Allocation", 0, 0);
        Commit();
        Response := SetField(ItemLineTableTok, Line.SystemId, 'LoanerNo_', Loaner."No.");
        AssertFailed(Response);
        Response := SetField(AllocationTableTok, Alloc.SystemId, 'Status', 'Canceled');
        AssertFailed(Response);
        RemoveFieldAccess(Database::"Service Item Line", Line.FieldNo("Loaner No."));
        RemoveFieldAccess(Database::"Service Order Allocation", 0);
        Alloc.Get(Alloc."Entry No.");
        Assert.AreEqual(Alloc.Status::Nonactive, Alloc.Status, 'Unchanged status.');
        Line.Get(Line."Document Type", Line."Document No.", Line."Line No.");
        Assert.AreEqual('', Line."Loaner No.", 'Unchanged loaner.');
        LoanerData.Cleanup();
    end;

    local procedure RunContractClosed()
    var
        Contract: Record "Service Contract Header";
        Response: JsonObject;
    begin
        Contract."Contract Type" := Contract."Contract Type"::Contract;
        Contract."Contract No." := 'XSM94-CONTRACT';
        Contract.Insert();
        Commit();
        SetState(SetupState::Active);
        Response := SetField('Service Contract Header', Contract.SystemId, 'ChangeStatus', 'Locked');
        Data.AssertRefusal(Response, DeniedTok);
        Contract.Get(Contract."Contract Type", Contract."Contract No.");
        Assert.AreEqual(Contract."Change Status"::Open, Contract."Change Status", 'Change Status unchanged.');
        Contract.Delete();
    end;

    local procedure RunReleaseClosed()
    var
        Header: Record "Service Header";
        Response: JsonObject;
    begin
        Data.CreateDocument(Header, Header."Document Type"::Order);
        Commit();
        SetState(SetupState::Active);
        Response := SetField('Service Header', Header.SystemId, 'ReleaseStatus', 'Released to Ship');
        Data.AssertRefusal(Response, DeniedTok);
        Header.Get(Header."Document Type", Header."No.");
        Assert.AreEqual(Header."Release Status"::Open, Header."Release Status", 'Release Status unchanged.');
    end;

    local procedure RunPostClosed()
    var
        Header: Record "Service Header";
        Line: Record "Service Line";
        Response: JsonObject;
        Fields: JsonObject;
        PrimaryKey: JsonObject;
        Entry: JsonObject;
        Request: JsonObject;
        Entries: JsonArray;
        FieldName: Text;
    begin
        PostData.CreateOrder(Header);
        Line.SetRange("Document Type", Header."Document Type");
        Line.SetRange("Document No.", Header."No.");
        Line.FindFirst();
        Commit();
        SetState(SetupState::Active);
        foreach FieldName in 'QuantityShipped,QuantityInvoiced,QuantityConsumed,Qty_ShippedBase,Qty_InvoicedBase,Qty_ConsumedBase'.Split(',') do begin
            Response := SetField('Service Line', Line.SystemId, FieldName, '1');
            Data.AssertRefusal(Response, DeniedTok);
        end;
        Line.Get(Line."Document Type", Line."Document No.", Line."Line No.");
        Assert.AreEqual(0, Line."Quantity Shipped" + Line."Quantity Invoiced" + Line."Quantity Consumed", 'Posted quantities unchanged.');

        PrimaryKey.Add('PrimaryKey', 'XSM94');
        Entry.Add('primaryKey', PrimaryKey);
        Entry.Add('fields', Fields);
        Entries.Add(Entry);
        Request.Add('tableName', 'Svc Posting ori');
        Request.Add('data', Entries);
        Response := Invoke("Message Type ori"::"Data.Records.Set", Request);
        Data.AssertRefusal(Response, DeniedTok);
    end;

    local procedure CreateAllocation(var Header: Record "Service Header"; var Alloc: Record "Service Order Allocation")
    begin
        Data.CreateDocument(Header, Header."Document Type"::Order);
        Data.FindAllocation(Header, Alloc);
    end;

    local procedure CreateGroupedResource(Header: Record "Service Header"; var Resource: Record Resource)
    var
        Group: Record "Resource Group";
    begin
        Data.CreateResourceFor(Header."Customer No.", Resource);
        Group."No." := Resource."No.";
        Group.Insert();
        Resource."Resource Group No." := Group."No.";
        Resource.Modify();
    end;

    local procedure SetNeutralRepairStatus(Header: Record "Service Header")
    var
        ItemLine: Record "Service Item Line";
        RepairStatus: Record "Repair Status";
        Service: Codeunit "Library - Service";
    begin
        Service.CreateRepairStatus(RepairStatus);
        ItemLine.SetRange("Document Type", Header."Document Type");
        ItemLine.SetRange("Document No.", Header."No.");
        ItemLine.FindFirst();
        ItemLine."Repair Status Code" := RepairStatus.Code;
        ItemLine.Modify();
    end;

    local procedure CountAllocations(Header: Record "Service Header"; ReplacedOnly: Boolean): Integer
    var
        Alloc: Record "Service Order Allocation";
    begin
        Alloc.SetRange("Document Type", Header."Document Type");
        Alloc.SetRange("Document No.", Header."No.");
        if ReplacedOnly then
            Alloc.SetFilter(Status, '%1|%2', Alloc.Status::Canceled, Alloc.Status::"Reallocation Needed");
        exit(Alloc.Count());
    end;

    local procedure AssertLoan(var Line: Record "Service Item Line"; LoanerNo: Code[20]; Expected: Integer)
    var
        Entry: Record "Loaner Entry";
    begin
        Line.Get(Line."Document Type", Line."Document No.", Line."Line No.");
        Assert.AreEqual(LoanerNo, Line."Loaner No.", 'The loaner is on the line.');
        Entry.SetRange("Loaner No.", LoanerNo);
        Entry.SetRange(Lent, true);
        Assert.AreEqual(Expected, Entry.Count(), 'Open loaner entries.');
    end;

    local procedure AssertWritten(Response: JsonObject)
    begin
        Assert.AreEqual('Success', Data.TextValue(Response, 'status'), AsText(Response));
        Assert.IsFalse(AsText(Response).Contains(AllocateHintTok), AsText(Response));
    end;

    local procedure AssertFailed(Response: JsonObject)
    begin
        Assert.AreEqual('Error', Data.TextValue(Response, 'status'), AsText(Response));
    end;

    local procedure AssertDenied(Response: JsonObject; Hint: Text)
    begin
        Data.AssertRefusal(Response, DeniedTok);
        Assert.IsTrue(AsText(Response).Contains(Hint), AsText(Response));
    end;

    local procedure AssertReallocationRefused(Response: JsonObject)
    begin
        AssertFailed(Response);
        if GlobalLanguage() = 1039 then
            Assert.IsTrue(AsText(Response).Contains('þegar virk eða þarfnast endurúthlutunar'), AsText(Response))
        else
            Assert.IsTrue(AsText(Response).Contains('already active or needs reallocation'), AsText(Response));
        Assert.IsTrue(AsText(Response).Contains(AllocateHintTok), AsText(Response));
    end;

    local procedure AsText(Response: JsonObject) Result: Text
    begin
        Response.WriteTo(Result);
    end;

    local procedure SetField(TableName: Text; Id: Guid; FieldName: Text; Value: Text): JsonObject
    var
        Fields: JsonObject;
    begin
        Fields.Add(FieldName, Value);
        exit(SetFields(TableName, Id, Fields));
    end;

    local procedure SetFields(TableName: Text; Id: Guid; Fields: JsonObject): JsonObject
    var
        Request: JsonObject;
        Entry: JsonObject;
        Entries: JsonArray;
    begin
        Entry.Add('id', Format(Id, 0, 4));
        Entry.Add('fields', Fields);
        Entries.Add(Entry);
        Request.Add('tableName', TableName);
        Request.Add('data', Entries);
        exit(Invoke("Message Type ori"::"Data.Records.Set", Request));
    end;

    /// <summary>Invokes through the public dispatcher with this test's own session source, then commits the result.</summary>
    local procedure Invoke(MessageType: Enum "Message Type ori"; Request: JsonObject): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Input: BigText;
        Output: BigText;
        RequestText: Text;
        ResponseText: Text;
        ContentType: Text[100];
        TaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        Response: JsonObject;
    begin
        Commit();
        Request.WriteTo(RequestText);
        Input.AddText(RequestText);
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", '', SourceTok, 'text/json', Input, TaskId, GlobalLanguage(), MessageId, Output, ContentType, ResponseTime);
        Output.GetSubText(ResponseText, 1);
        if not Response.ReadFrom(ResponseText) then
            Error('Dispatcher must return JSON.');
        Commit();
        exit(Response);
    end;

    /// <summary>Remembers the company setup window before a scenario changes it.</summary>
    procedure SaveSetup()
    var
        Setup: RecordRef;
    begin
        OpenSetup(Setup);
        SavedSetupMode := Setup.Field(39).Value();
        SavedStartedAt := Setup.Field(40).Value();
        SavedUntil := Setup.Field(41).Value();
        Data.SilenceServiceRules(SavedZones, SavedSkills);
    end;

    /// <summary>Puts the setup window back and removes the source and field access rows of the scenario.</summary>
    procedure RestoreSetup()
    var
        Setup: RecordRef;
    begin
        OpenSetup(Setup);
        Setup.Field(39).Value := SavedSetupMode;
        Setup.Field(40).Value := SavedStartedAt;
        Setup.Field(41).Value := SavedUntil;
        Setup.Modify();
        Data.RestoreServiceRules(SavedZones, SavedSkills);
        DeleteSource();
        RemoveFieldAccess(Database::"Service Item Line", 28);
        RemoveFieldAccess(Database::"Service Order Allocation", 0);
    end;

    local procedure OpenSetup(var Setup: RecordRef)
    begin
        // Foundation's internal "Setup ori".
        Setup.Open(10077901);
        if not Setup.FindFirst() then begin
            Setup.Init();
            Setup.Insert();
        end;
    end;

    local procedure SetState(NewState: Integer)
    var
        Setup: RecordRef;
        Source: RecordRef;
        EndTime: DateTime;
    begin
        DeleteSource();
        OpenSetup(Setup);
        EndTime := CurrentDateTime() + 600000;
        if NewState = SetupState::Expired then
            EndTime := CurrentDateTime() - 60000;
        Setup.Field(39).Value := NewState <> SetupState::Off;
        Setup.Field(40).Value := CurrentDateTime() - 120000;
        Setup.Field(41).Value := EndTime;
        Setup.Modify();
        Setup.Close();
        OpenSetup(Setup);
        EndTime := Setup.Field(41).Value();
        // Foundation's internal "Approved Session Source ori": 3 Approved At, 8 Setup Mode, 9 Setup Mode Until.
        Source.Open(10078327);
        Source.Init();
        Source.Field(1).Value := UserSecurityId();
        Source.Field(2).Value := SourceTok;
        if NewState = SetupState::Unapproved then
            Source.Field(3).Value := CurrentDateTime() - 86400000
        else begin
            Source.Field(3).Value := CurrentDateTime();
            Source.Field(8).Value := true;
            Source.Field(9).Value := EndTime;
        end;
        Source.Insert();
        Commit();
    end;

    local procedure DeleteSource()
    var
        Source: RecordRef;
    begin
        Source.Open(10078327);
        Source.Field(1).SetRange(UserSecurityId());
        Source.Field(2).SetRange(SourceTok);
        Source.DeleteAll();
    end;

    local procedure AddFieldAccess(TableNo: Integer; FieldNo: Integer; RestrictionType: Integer)
    var
        Access: RecordRef;
    begin
        // Foundation's "Field Access ori": 1 user, 2 table, 3 field, 10 restriction type.
        Access.Open(10077889);
        Access.Init();
        Access.Field(1).Value := UserSecurityId();
        Access.Field(2).Value := TableNo;
        Access.Field(3).Value := FieldNo;
        Access.Field(10).Value := RestrictionType;
        Access.Insert();
    end;

    local procedure RemoveFieldAccess(TableNo: Integer; FieldNo: Integer)
    var
        Access: RecordRef;
    begin
        Access.Open(10077889);
        Access.Field(1).SetRange(UserSecurityId());
        Access.Field(2).SetRange(TableNo);
        Access.Field(3).SetRange(FieldNo);
        Access.DeleteAll();
    end;
}
