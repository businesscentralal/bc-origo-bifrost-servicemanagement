namespace Origo.Bifrost.ServiceManagement.Test;

using Microsoft.Foundation.NoSeries;
using Microsoft.Inventory.Item;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Sales.Customer;
using Microsoft.Service.Document;
using Microsoft.Service.Item;
using Microsoft.Service.Setup;
using Microsoft.Service.Test;
using Origo.Bifrost;
using System.Diagnostics;
using System.TestLibraries.Utilities;

/// <summary>Creates isolated service lifecycle fixtures and invokes Foundation's public dispatcher.</summary>
codeunit 97704 "Svc Test Data ori"
{
    var
        Assert: Codeunit "Library Assert";

    /// <summary>Configures fresh service number series inside the caller's test transaction, without changing licence or consent state.</summary>
    procedure SetupNumbering()
    var
        Setup: Record "Service Mgt. Setup";
        Series: Record "No. Series";
        SeriesLine: Record "No. Series Line";
        Utility: Codeunit "Library - Utility";
    begin
        Utility.CreateNoSeries(Series, true, true, false);
        Series.Rename(NewCode());
        Utility.CreateNoSeriesLine(SeriesLine, Series.Code, CopyStr(Series.Code, 1, 12) + '000001', CopyStr(Series.Code, 1, 12) + '999999');
        if not Setup.Get() then begin
            Setup.Init();
            Setup.Insert(true);
        end;
        Setup.Validate("Service Order Nos.", Series.Code);
        Setup.Validate("Service Quote Nos.", Series.Code);
        Setup.Validate("Service Invoice Nos.", Series.Code);
        Setup.Validate("Service Credit Memo Nos.", Series.Code);
        Setup.Validate("Service Item Nos.", Series.Code);
        Setup.Modify(true);
    end;

    /// <summary>Creates a document with its own customer, service item, service item line, item line and resource line.</summary>
    procedure CreateDocument(var ServiceHeader: Record "Service Header"; DocumentType: Enum "Service Document Type")
    var
        Customer: Record Customer;
        Item: Record Item;
        Resource: Record Resource;
        ServiceItem: Record "Service Item";
        ServiceItemLine: Record "Service Item Line";
        ServiceLine: Record "Service Line";
        Sales: Codeunit "Library - Sales";
        Inventory: Codeunit "Library - Inventory";
        Resources: Codeunit "Library - Resource";
        Service: Codeunit "Library - Service";
    begin
        SetupNumbering();
        Sales.CreateCustomer(Customer);
        Customer.Rename(NewCode());
        Service.CreateServiceHeader(ServiceHeader, DocumentType, Customer."No.");
        Service.CreateServiceItem(ServiceItem, Customer."No.");
        Service.CreateServiceItemLine(ServiceItemLine, ServiceHeader, ServiceItem."No.");
        Inventory.CreateItem(Item);
        Item.Rename(NewCode());
        Service.CreateServiceLineWithQuantity(ServiceLine, ServiceHeader, ServiceLine.Type::Item, Item."No.", 2);
        ServiceLine.Validate("Service Item Line No.", ServiceItemLine."Line No.");
        ServiceLine.Validate("Unit Price", 10);
        ServiceLine.Modify(true);
        Resources.CreateResource(Resource, Customer."VAT Bus. Posting Group");
        Resource.Rename(NewCode());
        Service.CreateServiceLineWithQuantity(ServiceLine, ServiceHeader, ServiceLine.Type::Resource, Resource."No.", 3);
        ServiceLine.Validate("Service Item Line No.", ServiceItemLine."Line No.");
        ServiceLine.Validate("Unit Price", 10);
        ServiceLine.Modify(true);
    end;

    /// <summary>Creates only the header needed for wrong-document-type rejection, without unsupported credit-memo service item lines.</summary>
    procedure CreateHeader(var Header: Record "Service Header"; DocumentType: Enum "Service Document Type")
    var
        Customer: Record Customer;
        Sales: Codeunit "Library - Sales";
        Service: Codeunit "Library - Service";
    begin
        SetupNumbering();
        Sales.CreateCustomer(Customer);
        Customer.Rename(NewCode());
        Service.CreateServiceHeader(Header, DocumentType, Customer."No.");
    end;

    /// <summary>Deletes only a marked, empty temporary quote used to seed a service item line through generic primary-key validation.</summary>
    procedure DeleteMcpSetupQuote(DocumentNo: Text)
    var
        Header: Record "Service Header";
        Line: Record "Service Line";
        ItemLine: Record "Service Item Line";
    begin
        Assert.IsTrue((DocumentNo <> '') and (StrLen(DocumentNo) <= MaxStrLen(Header."No.")), 'An exact fixture number is required.');
        Header.Get(Header."Document Type"::Quote, DocumentNo);
        Header.TestField(Description, 'Owned temporary generic-PK validation context');
        Line.SetRange("Document Type", Header."Document Type");
        Line.SetRange("Document No.", Header."No.");
        Assert.IsTrue(Line.IsEmpty(), 'Cleanup only accepts an empty setup quote.');
        ItemLine.SetRange("Document Type", Header."Document Type");
        ItemLine.SetRange("Document No.", Header."No.");
        Assert.IsTrue(ItemLine.IsEmpty(), 'Cleanup only accepts an empty setup quote.');
        Header.Delete(true);
    end;

    /// <summary>Returns result[0] of Help.MessageTypes.Get (subject = type name) or Help.Implementation.Get ({"messageTypes":[name]}) through the queued path in the given language.</summary>
    procedure HelpRow(Catalogue: Boolean; TypeName: Text; LanguageId: Integer): JsonObject
    var
        Request: JsonObject;
        Names: JsonArray;
        Response: JsonObject;
        Token: JsonToken;
    begin
        if Catalogue then
            Response := Invoke("Message Type ori"::"Help.MessageTypes.Get", Request, TypeName, LanguageId, false)
        else begin
            Names.Add(TypeName);
            Request.Add('messageTypes', Names);
            Response := Invoke("Message Type ori"::"Help.Implementation.Get", Request, '', LanguageId, false);
        end;
        Response.Get('result', Token);
        Token.AsArray().Get(0, Token);
        exit(Token.AsObject());
    end;

    /// <summary>Counts the entries of the errors help chapter that carry the code and whose cause contains the text.</summary>
    procedure HelpErrorCount(TypeName: Text; Code: Text; CauseText: Text; LanguageId: Integer) Result: Integer
    var
        Errors: JsonToken;
        Entry: JsonToken;
        Serialized: Text;
    begin
        Assert.IsTrue(HelpRow(false, TypeName, LanguageId).Get('errors', Errors), 'Missing errors chapter: ' + TypeName);
        foreach Entry in Errors.AsArray() do
            if TextValue(Entry.AsObject(), 'code') = Code then begin
                Entry.WriteTo(Serialized);
                if (CauseText = '') or Serialized.Contains(CauseText) then
                    Result += 1;
            end;
    end;

    /// <summary>Invokes a message through the public dispatcher with explicit language, subject and transaction mode.</summary>
    procedure Invoke(MessageType: Enum "Message Type ori"; Request: JsonObject; Subject: Text; LanguageId: Integer; OmitCommit: Boolean): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Input: BigText;
        Output: BigText;
        RequestText: Text;
        ResponseText: Text;
        ContentType: Text[100];
        PreviousLanguage: Integer;
        TaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        Response: JsonObject;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Request.WriteTo(RequestText);
        Input.AddText(RequestText);
        if OmitCommit then
            Dispatcher.Execute(MessageType, "Message Version ori"::"1.0", CopyStr(Subject, 1, 250), '', 'text/json', Input, Output, ContentType, true)
        else
            Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", CopyStr(Subject, 1, 250), '', 'text/json', Input, TaskId, LanguageId, MessageId, Output, ContentType, ResponseTime);
        GlobalLanguage(PreviousLanguage);
        Output.GetSubText(ResponseText, 1);
        if not Response.ReadFrom(ResponseText) then
            Error('Dispatcher must return JSON.');
        exit(Response);
    end;

    /// <summary>Reads a required JSON string for assertions.</summary>
    procedure TextValue(Response: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.Get(Name, Token), 'Missing response key: ' + Name);
        exit(Token.AsValue().AsText());
    end;

    /// <summary>Asserts a structured refusal and useful recovery guidance.</summary>
    procedure AssertRefusal(Response: JsonObject; Code: Text)
    begin
        Assert.AreEqual('Error', TextValue(Response, 'status'), 'Expected a refusal.');
        Assert.AreEqual(Code, TextValue(Response, 'code'), 'Unexpected error code.');
        Assert.AreNotEqual('', TextValue(Response, 'error'), 'Refusal must explain the problem.');
        if Code <> 'MultipleErrors' then
            Assert.AreNotEqual('', TextValue(Response, 'nextStep'), 'Refusal must offer recovery guidance.');
    end;

    /// <summary>Remembers service zone and skill options, then turns both off so allocation tests do not depend on company defaults.</summary>
    procedure SilenceServiceRules(var Zones: Option "Code Shown","Warning Displayed","Not Used"; var Skills: Option "Code Shown","Warning Displayed","Not Used")
    var
        Setup: Record "Service Mgt. Setup";
    begin
        Setup.Get();
        Zones := Setup."Service Zones Option";
        Skills := Setup."Resource Skills Option";
        Setup."Service Zones Option" := Setup."Service Zones Option"::"Not Used";
        Setup."Resource Skills Option" := Setup."Resource Skills Option"::"Not Used";
        Setup.Modify();
    end;

    /// <summary>Restores service zone and skill options changed by SilenceServiceRules.</summary>
    procedure RestoreServiceRules(Zones: Option "Code Shown","Warning Displayed","Not Used"; Skills: Option "Code Shown","Warning Displayed","Not Used")
    var
        Setup: Record "Service Mgt. Setup";
    begin
        Setup.Get();
        Setup."Service Zones Option" := Zones;
        Setup."Resource Skills Option" := Skills;
        Setup.Modify();
    end;

    /// <summary>Creates another resource for the order customer.</summary>
    procedure CreateResourceFor(CustomerNo: Code[20]; var Resource: Record Resource)
    var
        Customer: Record Customer;
        Resources: Codeunit "Library - Resource";
    begin
        Customer.Get(CustomerNo);
        Resources.CreateResource(Resource, Customer."VAT Bus. Posting Group");
    end;

    /// <summary>Returns the first allocation entry of a service document.</summary>
    procedure FindAllocation(Header: Record "Service Header"; var Alloc: Record "Service Order Allocation")
    begin
        Alloc.SetRange("Document Type", Header."Document Type");
        Alloc.SetRange("Document No.", Header."No.");
        Alloc.FindFirst();
    end;
    /// <summary>Enables actual Change Log coverage for owned MCP fixture writes without disabling Foundation's write guard.</summary>
    procedure ConfigureMcpWriteLogging()
    var
        ChangeLog: Record "Change Log Setup";
        ChangeLogTable: Record "Change Log Setup (Table)";
        TableId: Integer;
        TableIds: List of [Integer];
    begin
        if not ChangeLog.Get() then begin
            ChangeLog.Init();
            ChangeLog.Insert();
        end;
        ChangeLog."Change Log Activated" := true;
        ChangeLog.Modify();
        // Only service fixtures and their numbering/unit setup in this disposable development company.
        TableIds.Add(156);
        TableIds.Add(204);
        TableIds.Add(308);
        TableIds.Add(309);
        TableIds.Add(5900);
        TableIds.Add(5901);
        TableIds.Add(5902);
        TableIds.Add(5911);
        TableIds.Add(5940);
        foreach TableId in TableIds do begin
            if not ChangeLogTable.Get(TableId) then begin
                ChangeLogTable.Init();
                ChangeLogTable."Table No." := TableId;
                ChangeLogTable.Insert();
            end;
            ChangeLogTable."Log Insertion" := ChangeLogTable."Log Insertion"::"All Fields";
            ChangeLogTable."Log Modification" := ChangeLogTable."Log Modification"::"All Fields";
            ChangeLogTable."Log Deletion" := ChangeLogTable."Log Deletion"::"All Fields";
            ChangeLogTable.Modify();
        end;
    end;

    local procedure NewCode(): Code[20]
    begin
        exit(CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '-{}'), 1, 20));
    end;

}
