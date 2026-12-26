namespace Origo.Bifrost.ServiceManagement.Test;

using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>Verifies issue 24 contract help, localized discovery and refusal guidance.</summary>
codeunit 97778 "Svc Contract Help Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Data: Codeunit "Svc Test Data ori";
        Assert: Codeunit "Library Assert";

    [Test]
    procedure Scenario_AC07_AllContractsInBothLanguages()
    var
        Types: List of [Enum "Message Type ori"];
        TypeValue: Enum "Message Type ori";
        Contract: Interface "Msg Contract ori";
        Discovery: Interface "Msg Discovery ori";
        Effect: JsonObject;
        Parameters: JsonArray;
        Errors: JsonArray;
        Examples: JsonArray;
        Notes: Text;
        Overview: Text;
        Serialized: Text;
        English: Text;
        PreviousLanguage: Integer;
        LanguageId: Integer;
        Pass: Integer;
    begin
        // Story #24 AC07 | Risk: public help leaks implementation names or omits localized discovery.
        Types.Add("Message Type ori"::"Service.ContractQuote.MakeContract");
        Types.Add("Message Type ori"::"Service.Contract.Sign");
        Types.Add("Message Type ori"::"Service.Contract.Lock");
        Types.Add("Message Type ori"::"Service.Contract.Unlock");
        PreviousLanguage := GlobalLanguage();
        foreach TypeValue in Types do begin
            Contract := TypeValue;
            Discovery := TypeValue;
            for Pass := 1 to 2 do begin
                LanguageId := 1033;
                if Pass = 2 then
                    LanguageId := 1039;
                GlobalLanguage(LanguageId);
                Clear(Effect);
                Clear(Parameters);
                Clear(Errors);
                Clear(Examples);
                Assert.IsTrue(Contract.GetEffect(Effect), 'Effect chapter.');
                Assert.AreEqual('write', Data.TextValue(Effect, 'effect'), 'Only posting is irreversible (#43).');
                Assert.IsTrue(Contract.GetParameters(Parameters), 'Parameters chapter.');
                Assert.IsTrue(Contract.GetErrors(Errors), 'Errors chapter.');
                Assert.IsTrue(Contract.GetExamples(Examples), 'Examples chapter.');
                Assert.IsTrue(Contract.GetNotes(Notes), 'Notes chapter.');
                Assert.IsTrue(Contract.GetOverview(Overview), 'Overview chapter.');
                Errors.WriteTo(Serialized);
                Serialized := LowerCase(Serialized + Notes + Overview);
                Assert.IsFalse(Serialized.Contains('codeunit') or Serialized.Contains('message type') or Serialized.Contains('signservcontractdoc'), 'No implementation names in public help.');
                if Pass = 1 then
                    English := Discovery.GetSelectionDescription()
                else
                    Assert.AreNotEqual(English, Discovery.GetSelectionDescription(), 'Icelandic discovery translated.');
            end;
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    [Test]
    procedure Scenario_AC07_RefusalsAreLocalized()
    var
        Request: JsonObject;
        English: JsonObject;
        Icelandic: JsonObject;
    begin
        // Story #24 AC07 | Risk: GlobalLanguage is ignored by new refusal labels.
        English := Data.Invoke("Message Type ori"::"Service.Contract.Sign", Request, '', 1033, false);
        Icelandic := Data.Invoke("Message Type ori"::"Service.Contract.Sign", Request, '', 1039, false);
        Data.AssertRefusal(English, 'MissingParameter');
        Data.AssertRefusal(Icelandic, 'MissingParameter');
        Assert.AreNotEqual(Data.TextValue(English, 'error'), Data.TextValue(Icelandic, 'error'), 'Localized error.');
        Assert.AreNotEqual(Data.TextValue(English, 'nextStep'), Data.TextValue(Icelandic, 'nextStep'), 'Localized recovery.');
    end;

    [Test]
    procedure Scenario_79_AC1_SignHelpExplainsRepeatedSign()
    var
        Contract: Interface "Msg Contract ori";
        Effect: JsonObject;
        Notes: Text;
        PreconditionText: Text;
        StatusText: Text;
    begin
        // Story #79 AC1 | Risk: a caller takes Success as proof that this call signed the contract.
        Contract := "Message Type ori"::"Service.Contract.Sign";
        Contract.GetNotes(Notes);
        Assert.IsTrue(Notes.Contains('A repeated call on a signed, locked contract is accepted: it answers Success and changes nothing.'), 'Repeated Sign.');
        Assert.IsTrue(Notes.Contains('no new filed contract, ledger entry or invoice, also with createInvoice: true'), 'Nothing is created.');
        Assert.IsTrue(Notes.Contains('does not prove that this call signed the contract'), 'Success is no proof.');
        Assert.IsTrue(Notes.Contains('read the contract status before the call'), 'How to know.');
        Assert.IsTrue(Notes.Contains('the call locks the contract and signs nothing. Service.Contract.Lock is the normal way to finish an edit.'), 'Signed and open.');
        Assert.IsTrue(Notes.Contains('a contract with new lines is refused'), 'New lines.');

        PreconditionText := PreconditionEntry(Contract);
        Assert.IsTrue(PreconditionText.Contains('A date choice was refused, or a signed contract has new lines.'), 'The two real cases.');
        Assert.IsFalse(PreconditionText.Contains('already set'), 'Sign never refuses a change status that is already set.');

        StatusText := ContractStatusEntry(Contract);
        Assert.IsTrue(StatusText.Contains('not proof that this call signed the contract'), 'Response chapter.');

        Contract.GetEffect(Effect);
        Assert.IsTrue(Data.TextValue(Effect, 'changes').Contains('already signed and locked answers Success and changes nothing'), 'Effect chapter.');
    end;

    [Test]
    procedure Scenario_79_AC1_OtherContractHelpIsUnchanged()
    var
        Types: List of [Enum "Message Type ori"];
        TypeValue: Enum "Message Type ori";
        Contract: Interface "Msg Contract ori";
        Effect: JsonObject;
        Notes: Text;
        PreconditionText: Text;
        StatusText: Text;
    begin
        // Story #79 AC1 | Risk: the Sign texts leak into conversion, locking or unlocking.
        Types.Add("Message Type ori"::"Service.ContractQuote.MakeContract");
        Types.Add("Message Type ori"::"Service.Contract.Lock");
        Types.Add("Message Type ori"::"Service.Contract.Unlock");
        foreach TypeValue in Types do begin
            Contract := TypeValue;
            Clear(Effect);
            Contract.GetNotes(Notes);
            Assert.IsFalse(Notes.Contains('A repeated call on a signed, locked contract'), 'Notes.');
            PreconditionText := PreconditionEntry(Contract);
            Assert.IsTrue(PreconditionText.Contains('The requested change status is already set, a date choice was refused, or a signed contract has new lines.'), 'Errors.');
            StatusText := ContractStatusEntry(Contract);
            Assert.IsTrue(StatusText.Contains('Persisted contract state, ISO date'), 'Response.');
            Contract.GetEffect(Effect);
            Assert.IsTrue(Data.TextValue(Effect, 'changes').EndsWith('no invoice is posted.'), 'Effect.');
        end;
    end;

    local procedure PreconditionEntry(Contract: Interface "Msg Contract ori"): Text
    var
        Errors: JsonArray;
    begin
        Contract.GetErrors(Errors);
        exit(SingleEntry(Errors, 'PreconditionFailed'));
    end;

    local procedure ContractStatusEntry(Contract: Interface "Msg Contract ori"): Text
    var
        Response: JsonObject;
        Fields: JsonToken;
    begin
        Contract.GetResponse(Response);
        Response.Get('fields', Fields);
        exit(SingleEntry(Fields.AsArray(), 'contractStatus'));
    end;

    local procedure SingleEntry(Entries: JsonArray; Name: Text) Result: Text
    var
        Entry: JsonToken;
        EntryText: Text;
        Found: Integer;
    begin
        foreach Entry in Entries do begin
            Entry.WriteTo(EntryText);
            if EntryText.Contains('"' + Name + '"') then begin
                Result := EntryText;
                Found += 1;
            end;
        end;
        Assert.AreEqual(1, Found, Name + ' is listed once.');
    end;
}
