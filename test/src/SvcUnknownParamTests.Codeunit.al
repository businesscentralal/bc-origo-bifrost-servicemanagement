namespace Origo.Bifrost.ServiceManagement.Test;

using Microsoft.Projects.Resources.Resource;
using Microsoft.Service.Document;
using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>Every message type of the app refuses a key its help does not declare, and accepts every key it does declare (#85).</summary>
codeunit 97722 "Svc Unknown Param Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Data: Codeunit "Svc Test Data ori";
        PostData: Codeunit "Svc Post Data ori";
        Assert: Codeunit "Library Assert";

    [Test]
    procedure Scenario_EveryType_Queued_UnknownParameter()
    begin
        CheckEveryType(1033, false);
        CheckEveryType(1039, false);
    end;

    [Test]
    procedure Scenario_EveryType_Direct_UnknownParameter()
    begin
        CheckEveryType(1033, true);
        CheckEveryType(1039, true);
    end;

    [Test]
    procedure Scenario_Preview_MisspelledShip_RefusedNothingPreviewed()
    var
        Header: Record "Service Header";
        Request: JsonObject;
        Response: JsonObject;
    begin
        // [GIVEN] An order that can be previewed
        PostData.CreateOrder(Header);
        Commit();
        // [WHEN] ship is misspelled
        Request.Add('no', Header."No.");
        Request.Add('shp', true);
        Response := Preview(Request, 1033);
        // [THEN] The key is named with the accepted parameters, and no preview is returned
        AssertUnknown(Response, 'shp');
        Assert.AreEqual('shp is not a parameter here.', Data.TextValue(Response, 'error'), 'English refusal.');
        Assert.AreEqual('Remove shp. The parameters are no, systemId, ship, consume and invoice.', Data.TextValue(Response, 'nextStep'), 'English next step.');
        Assert.IsFalse(Response.Contains('preview'), 'No preview is returned.');
        Response := Preview(Request, 1039);
        AssertUnknown(Response, 'shp');
        Assert.AreEqual('shp er ekki færibreyta hér.', Data.TextValue(Response, 'error'), 'Icelandic refusal.');
        Assert.AreEqual('Fjarlægðu shp. Færibreyturnar eru no, systemId, ship, consume og invoice.', Data.TextValue(Response, 'nextStep'), 'Icelandic next step.');
    end;

    [Test]
    procedure Scenario_Preview_FirstUnknownKey_BeforeOrderLookup()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // The order does not exist and a flag is not a boolean; the first unknown key is still the answer
        Request.Add('no', 'X-NOT-FOUND');
        Request.Add('ship', 'yes');
        Request.Add('expectedCount', 1);
        Request.Add('zzUnknown', 'x');
        Response := Preview(Request, 1033);
        AssertUnknown(Response, 'expectedCount');
        // Names are exact: another letter case is another key
        Clear(Request);
        Request.Add('No', 'X-NOT-FOUND');
        AssertUnknown(Preview(Request, 1033), 'No');
        // Without an unknown key the same order number is looked up
        Clear(Request);
        Request.Add('no', 'X-NOT-FOUND');
        Data.AssertRefusal(Preview(Request, 1033), 'RecordNotFound');
    end;

    [Test]
    procedure Scenario_Preview_EveryDeclaredKey_Accepted()
    var
        Header: Record "Service Header";
        Request: JsonObject;
        Response: JsonObject;
    begin
        PostData.CreateOrder(Header);
        Commit();
        Request.Add('no', Header."No.");
        Request.Add('systemId', Format(Header.SystemId, 0, 4));
        Request.Add('ship', true);
        Request.Add('consume', false);
        Request.Add('invoice', true);
        AssertDeclaredKeys('Service.Order.PreviewPost', Request);
        Response := Preview(Request, 1033);
        Assert.AreEqual('Success', Data.TextValue(Response, 'status'), 'Every declared key is accepted: ' + Format(Response));
    end;

    [Test]
    procedure Scenario_Suggest_MisspelledDate_Refused()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request := SuggestRequest();
        Commit();
        Request.Add('dateform', '2027-01-01');
        Response := Suggest(Request, 1033);
        AssertUnknown(Response, 'dateform');
        Assert.AreEqual('dateform is not a parameter here.', Data.TextValue(Response, 'error'), 'English refusal.');
        Assert.AreEqual('Remove dateform. The parameters are documentNo, serviceItemLineNo, systemId, resourceGroupNo, dateFrom, dateTo, includeUnqualified and top.', Data.TextValue(Response, 'nextStep'), 'English next step.');
        Assert.IsFalse(Response.Contains('resources'), 'No ranking is returned.');
        Response := Suggest(Request, 1039);
        AssertUnknown(Response, 'dateform');
        Assert.AreEqual('dateform er ekki færibreyta hér.', Data.TextValue(Response, 'error'), 'Icelandic refusal.');
        Assert.AreEqual('Fjarlægðu dateform. Færibreyturnar eru documentNo, serviceItemLineNo, systemId, resourceGroupNo, dateFrom, dateTo, includeUnqualified og top.', Data.TextValue(Response, 'nextStep'), 'Icelandic next step.');
    end;

    [Test]
    procedure Scenario_Suggest_UnknownKeysJoinCollectedErrors()
    var
        Request: JsonObject;
        Response: JsonObject;
        Serialized: Text;
    begin
        // Two unknown keys and a value out of range: all three are returned
        Request := SuggestRequest();
        Commit();
        Request.Add('dateform', '2027-01-01');
        Request.Add('zzUnknown', 'x');
        Request.Add('top', 101);
        Response := Suggest(Request, 1033);
        Data.AssertRefusal(Response, 'MultipleErrors');
        Response.WriteTo(Serialized);
        Assert.IsTrue(Serialized.Contains('"parameter":"dateform"'), 'The first unknown key is listed.');
        Assert.IsTrue(Serialized.Contains('"parameter":"zzUnknown"'), 'The second unknown key is listed.');
        Assert.IsTrue(Serialized.Contains('"parameter":"top"'), 'The value out of range is listed.');
    end;

    [Test]
    procedure Scenario_Suggest_EveryDeclaredKey_Accepted()
    var
        ItemLine: Record "Service Item Line";
        ResourceGroup: Record "Resource Group";
        Resources: Codeunit "Library - Resource";
        Request: JsonObject;
        Response: JsonObject;
        LineNo: JsonToken;
    begin
        Request := SuggestRequest();
        Request.Get('serviceItemLineNo', LineNo);
        ItemLine.Get(ItemLine."Document Type"::Order, Data.TextValue(Request, 'documentNo'), LineNo.AsValue().AsInteger());
        Resources.CreateResourceGroup(ResourceGroup);
        Commit();
        Request.Add('systemId', Format(ItemLine.SystemId, 0, 4));
        Request.Add('resourceGroupNo', ResourceGroup."No.");
        Request.Add('dateFrom', '2026-03-02');
        Request.Add('dateTo', '2026-03-03');
        Request.Add('includeUnqualified', true);
        Request.Add('top', 5);
        AssertDeclaredKeys('Service.Resource.Suggest', Request);
        Response := Suggest(Request, 1033);
        Assert.AreEqual('Success', Data.TextValue(Response, 'status'), 'Every declared key is accepted: ' + Format(Response));
    end;

    local procedure CheckEveryType(LanguageId: Integer; Direct: Boolean)
    var
        MessageType: Enum "Message Type ori";
        Request: JsonObject;
        Response: JsonObject;
        Ordinal: Integer;
        Checked: Integer;
    begin
        Request.Add('zzUnknown', 'x');
        foreach Ordinal in "Message Type ori".Ordinals() do
            // The object ID range of this app: a type added later is checked too
            if Ordinal in [10076035 .. 10076184] then begin
                MessageType := "Message Type ori".FromInteger(Ordinal);
                Response := Data.Invoke(MessageType, Request, '', LanguageId, Direct);
                if Direct and (MessageType = MessageType::"Service.Document.PreviewPost") then
                    // This preview refuses Omit Commit before it reads the request
                    Data.AssertRefusal(Response, 'PreconditionFailed')
                else
                    Assert.IsTrue(NamesUnknownKey(Response, 'zzUnknown'), Format(MessageType) + ' must refuse an unknown key: ' + Format(Response));
                Checked += 1;
            end;
        Assert.IsTrue(Checked >= 23, 'All message types of the app are checked.');
    end;

    local procedure NamesUnknownKey(Response: JsonObject; KeyName: Text): Boolean
    var
        Errors: JsonToken;
        Entry: JsonToken;
    begin
        Assert.AreEqual('Error', Data.TextValue(Response, 'status'), 'Expected a refusal.');
        if Data.TextValue(Response, 'code') = 'UnknownParameter' then
            exit(Data.TextValue(Response, 'parameter') = KeyName);
        // A type that collects its errors answers the unknown key together with the missing identifiers
        if Response.Get('errors', Errors) then
            foreach Entry in Errors.AsArray() do
                if Data.TextValue(Entry.AsObject(), 'code') = 'UnknownParameter' then
                    exit(Data.TextValue(Entry.AsObject(), 'parameter') = KeyName);
        exit(false);
    end;

    local procedure AssertUnknown(Response: JsonObject; KeyName: Text)
    begin
        Data.AssertRefusal(Response, 'UnknownParameter');
        Assert.AreEqual(KeyName, Data.TextValue(Response, 'parameter'), 'The unknown key is named.');
    end;

    local procedure AssertDeclaredKeys(TypeName: Text; Request: JsonObject)
    var
        Parameters: JsonToken;
        Parameter: JsonToken;
    begin
        Assert.IsTrue(Data.HelpRow(false, TypeName, 1033).Get('parameters', Parameters), 'Missing parameters chapter.');
        foreach Parameter in Parameters.AsArray() do
            Assert.IsTrue(Request.Contains(Data.TextValue(Parameter.AsObject(), 'name')), 'The request must send every key the help declares.');
        Assert.AreEqual(Request.Keys().Count(), Parameters.AsArray().Count(), 'The help declares every key sent.');
    end;

    local procedure SuggestRequest() Request: JsonObject
    var
        Header: Record "Service Header";
        ItemLine: Record "Service Item Line";
    begin
        Data.CreateDocument(Header, Header."Document Type"::Order);
        ItemLine.SetRange("Document Type", Header."Document Type");
        ItemLine.SetRange("Document No.", Header."No.");
        ItemLine.FindFirst();
        Request.Add('documentNo', Header."No.");
        Request.Add('serviceItemLineNo', ItemLine."Line No.");
    end;

    local procedure Suggest(Request: JsonObject; LanguageId: Integer): JsonObject
    begin
        exit(Data.Invoke("Message Type ori"::"Service.Resource.Suggest", Request, '', LanguageId, false));
    end;

    local procedure Preview(Request: JsonObject; LanguageId: Integer): JsonObject
    begin
        exit(Data.Invoke("Message Type ori"::"Service.Order.PreviewPost", Request, '', LanguageId, false));
    end;
}
