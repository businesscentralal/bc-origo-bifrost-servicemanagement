namespace Origo.Bifrost.ServiceManagement.Test;

using Microsoft.Service.Document;
using Origo.Bifrost;
using Origo.Bifrost.ServiceManagement;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>Proves that Service.Order.PreviewPost shows no posting data to a caller without the rights the preview needs, and that the posting token is not one of them.</summary>
codeunit 97721 "Svc Order Preview Perm Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        PostData: Codeunit "Svc Post Data ori";
        Data: Codeunit "Svc Test Data ori";
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";

    [Test]
    procedure Scenario_78_ReadRole_PreviewRefused_ShowsNoPostingData()
    begin
        // Story #78 | Time: none | Risk: a read-only user reads the ledger amounts of an order that is not posted.
        CheckRefused(true);
    end;

    [Test]
    procedure Scenario_78_NoPermission_PreviewRefused_ShowsNoPostingData()
    begin
        // Story #78 | Time: none | Risk: a user without Bifrost or service rights reads ledger amounts.
        CheckRefused(false);
    end;

    [Test]
    procedure Scenario_78_FullRoleWithoutPostingToken_PreviewAnswers_PostsNothing()
    var
        Header: Record "Service Header";
        Token: Record "Svc Posting ori";
        Response: JsonObject;
        CanPost: Boolean;
    begin
        // Story #78, ruling 26.12.2026 | Time: none | Risk: a posting gate is added to a read type, or the preview posts.
        PostData.CreateOrder(Header);
        Commit();
        LowerPermissions.SetExactPermissionSet('BIFROST Full ori');
        AddNativePermissions();
        CanPost := Token.WritePermission();
        Response := PostData.Preview(Header."No.", 'true', '', 'true', 1033);
        LowerPermissions.SetOutsideO365Scope();
        Assert.IsFalse(CanPost, 'The caller must not hold the posting token.');
        PostData.AssertSuccess(Response);
        Assert.IsTrue(PostData.IntegerValue(Response, 'entryCount') > 0, 'The preview captures entries.');
        AssertNothingPosted(Header."No.");
    end;

    local procedure CheckRefused(ReadRole: Boolean)
    var
        Header: Record "Service Header";
        Token: Record "Svc Posting ori";
        Runner: Codeunit "Svc Doc Perm Runner ori";
        Baseline: JsonObject;
        Response: JsonObject;
        Amounts: List of [Decimal];
        Answer: Text;
        Failure: Text;
        PreviousLanguage: Integer;
        CanPost: Boolean;
        CanEdit: Boolean;
        Ran: Boolean;
    begin
        PostData.CreateOrder(Header);
        Commit();
        // The same request succeeds with full rights, so only the missing rights can explain the refusal.
        Baseline := PostData.Preview(Header."No.", 'true', '', 'true', 1033);
        PostData.AssertSuccess(Baseline);
        CollectAmounts(Baseline.AsToken(), '', Amounts);
        Assert.IsTrue(Amounts.Count() > 0, 'The full-rights preview shows ledger amounts.');
        Baseline.WriteTo(Answer);
        Assert.AreNotEqual('', FindAmount(Answer, Amounts), 'The amount search must find the amounts in the full-rights answer.');
        Commit();

        Runner.SetRequest("Message Type ori"::"Service.Order.PreviewPost", PostData.Build(Header."No.", 'true', '', 'true', 0));
        PreviousLanguage := GlobalLanguage();
        if ReadRole then begin
            LowerPermissions.SetExactPermissionSet('BIFROST Read ori');
            LowerPermissions.AddPermissionSet('D365 BASIC');
            LowerPermissions.AddPermissionSet('D365 READ');
            LowerPermissions.AddPermissionSet('Svc NoGrant Tst ori');
        end else
            LowerPermissions.SetExactPermissionSet('Svc NoGrant Tst ori');
        CanPost := Token.WritePermission();
        CanEdit := Header.WritePermission();
        ClearLastError();
        Ran := Runner.Run();
        Failure := GetLastErrorText();
        LowerPermissions.SetOutsideO365Scope();
        // A raised error leaves the dispatcher helper before it restores the language.
        GlobalLanguage(PreviousLanguage);

        Assert.IsFalse(CanPost, 'The caller must not hold the posting token.');
        Assert.IsFalse(CanEdit, 'The caller must not be able to edit service documents.');
        if Ran then begin
            Response := Runner.GetResponse();
            Response.WriteTo(Answer);
            Assert.AreEqual('Error', Data.TextValue(Response, 'status'), Answer);
            Failure := Data.TextValue(Response, 'error');
            AssertNoPostingKeys(Response);
        end else
            Answer := Failure;
        Assert.IsTrue(LowerCase(Failure).Contains('permission'), 'Expected a permission refusal: ' + Answer);
        Assert.AreEqual('', FindAmount(Answer, Amounts), 'The refusal must not show a ledger amount: ' + Answer);
        AssertNothingPosted(Header."No.");
    end;

    local procedure AssertNoPostingKeys(Response: JsonObject)
    var
        KeyName: Text;
    begin
        foreach KeyName in 'preview,totals,entryCount,glEntryCount'.Split(',') do
            Assert.IsFalse(Response.Contains(KeyName), 'The refusal must not contain ' + KeyName + '.');
    end;

    local procedure AssertNothingPosted(OrderNo: Code[20])
    begin
        Assert.AreEqual(0, PostData.PostedShipments(OrderNo), 'No posted shipment.');
        Assert.AreEqual(0, PostData.PostedInvoices(OrderNo), 'No posted invoice.');
    end;

    /// <summary>Collects every non-zero amount, cost, price, debit, credit and base value, without its sign.</summary>
    local procedure CollectAmounts(Token: JsonToken; KeyName: Text; var Amounts: List of [Decimal])
    var
        Child: JsonToken;
        ChildName: Text;
        Amount: Decimal;
    begin
        if Token.IsObject() then
            foreach ChildName in Token.AsObject().Keys() do begin
                Token.AsObject().Get(ChildName, Child);
                CollectAmounts(Child, ChildName, Amounts);
            end;
        if Token.IsArray() then
            foreach Child in Token.AsArray() do
                CollectAmounts(Child, KeyName, Amounts);
        if not Token.IsValue() then
            exit;
        if Token.AsValue().IsNull() or not IsAmountName(LowerCase(KeyName)) then
            exit;
        if Evaluate(Amount, Token.AsValue().AsText(), 9) then
            if (Amount <> 0) and not Amounts.Contains(Abs(Amount)) then
                Amounts.Add(Abs(Amount));
    end;

    local procedure IsAmountName(KeyName: Text): Boolean
    var
        Part: Text;
    begin
        foreach Part in 'amount,cost,price,debit,credit,base'.Split(',') do
            if KeyName.Contains(Part) then
                exit(true);
    end;

    /// <summary>Returns the first whole number in the text that equals one of the amounts, or an empty text. A number inside a document number or identifier is not a whole number.</summary>
    local procedure FindAmount(Content: Text; Amounts: List of [Decimal]): Text
    var
        Word: Text;
        Position: Integer;
        Amount: Decimal;
    begin
        for Position := 1 to StrLen(Content) + 1 do
            if IsWordCharacter(Content, Position) then
                Word += Content[Position]
            else begin
                Word := Word.TrimEnd('.,-').Replace(',', '');
                if Word <> '' then
                    if Evaluate(Amount, Word, 9) then
                        if Amounts.Contains(Abs(Amount)) then
                            exit(Word);
                Word := '';
            end;
        exit('');
    end;

    local procedure IsWordCharacter(Content: Text; Position: Integer): Boolean
    begin
        if Position > StrLen(Content) then
            exit(false);
        exit(LowerCase(Content[Position]) in ['a' .. 'z', '0' .. '9', '.', ',', '-', '_', '/']);
    end;

    local procedure AddNativePermissions()
    begin
        LowerPermissions.AddPermissionSet('D365 BASIC');
        LowerPermissions.AddPermissionSet('D365PREM SMG, EDIT');
        LowerPermissions.AddPermissionSet('D365 READ');
        LowerPermissions.AddPermissionSet('D365 SALES DOC, POST');
        LowerPermissions.AddPermissionSet('D365 INV DOC, POST');
        LowerPermissions.AddPermissionSet('D365 JOURNALS, POST');
        LowerPermissions.AddPermissionSet('Svc NoGrant Tst ori');
    end;
}
