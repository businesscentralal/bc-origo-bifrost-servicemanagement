namespace Origo.Bifrost.ServiceManagement.Test;

using Microsoft.Service.Document;
using Origo.Bifrost;
using System.Security.User;
using System.TestLibraries.Utilities;

/// <summary>Proves both posting previews name the parameter and a next step for a Business Central refusal.</summary>
codeunit 97723 "Svc Preview Next Step Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        PreviousUserSetup: Record "User Setup";
        Data: Codeunit "Svc Test Data ori";
        PostData: Codeunit "Svc Post Data ori";
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        HadUserSetup: Boolean;
        OrderDate1033Tok: Label 'Change Posting Date on the service order, or the allowed posting dates in User Setup or General Ledger Setup, and preview again.', Locked = true;
        OrderDate1039Tok: Label 'Breyttu Bókunardags. á þjónustupöntuninni, eða leyfðum bókunardagsetningum í Notandagrunni eða Fjárhagsgrunni, og forskoðaðu aftur.', Locked = true;
        DocumentDate1033Tok: Label 'Change Posting Date on the service document, or the allowed posting dates in User Setup or General Ledger Setup, and preview again.', Locked = true;
        DocumentDate1039Tok: Label 'Breyttu Bókunardags. á þjónustuskjalinu, eða leyfðum bókunardagsetningum í Notandagrunni eða Fjárhagsgrunni, og forskoðaðu aftur.', Locked = true;
        Other1033Tok: Label 'Correct the setup or document named by Business Central and preview again. Nothing was posted.', Locked = true;
        Other1039Tok: Label 'Leiðréttu grunninn eða skjalið sem Business Central nefnir og forskoðaðu aftur. Ekkert var bókað.', Locked = true;

    [Test]
    procedure Scenario_84_OrderPreview_DateNotAllowed_NamesDateAndSetup()
    begin
        // Issue #84 AC1, AC2, AC4 | Time: WorkDate | Risk: the preview gives no next step for the mistake it should find.
        CheckOrderDateNotAllowed(OrderDate1033Tok, 1033);
        CheckOrderDateNotAllowed(OrderDate1039Tok, 1039);
    end;

    [Test]
    procedure Scenario_84_OrderPreview_OnlyOneLineDateNotAllowed_NamesDateAndSetup()
    var
        Header: Record "Service Header";
        Line: Record "Service Line";
        Response: JsonObject;
    begin
        // Issue #84 AC2 | Time: WorkDate | Risk: only the header date is checked, not the line dates the posting checks.
        PostData.CreateOrder(Header);
        Line.Get(Header."Document Type", Header."No.", 10000);
        Line."Posting Date" := CalcDate('<-1Y>', WorkDate());
        Line.Modify();
        AllowPostingDates(CalcDate('<-1M>', WorkDate()), CalcDate('<1M>', WorkDate()));
        Response := PostData.Preview(Header."No.", 'true', '', 'true', 1033);
        RestoreUserSetup();
        AssertRefusedWith(Response, Header."No.", OrderDate1033Tok);
    end;

    [Test]
    procedure Scenario_84_OrderPreview_OtherError_GeneralNextStep()
    begin
        // Issue #84 AC1, AC4 | Time: WorkDate | Risk: every refusal is reported as a date, or a comment line counts as one.
        CheckOrderOtherError(Other1033Tok, 1033);
        CheckOrderOtherError(Other1039Tok, 1039);
    end;

    [Test]
    procedure Scenario_84_DocumentPreview_DateNotAllowed_NamesDateAndSetup()
    begin
        // Issue #84 AC3, AC4 | Time: WorkDate | Risk: the document preview keeps the fault.
        CheckDocument(true, DocumentDate1033Tok, 1033);
        CheckDocument(true, DocumentDate1039Tok, 1039);
    end;

    [Test]
    procedure Scenario_84_DocumentPreview_OtherError_GeneralNextStep()
    begin
        // Issue #84 AC3, AC4 | Time: WorkDate | Risk: the document preview gives no next step for other refusals.
        CheckDocument(false, Other1033Tok, 1033);
        CheckDocument(false, Other1039Tok, 1039);
    end;

    [Test]
    procedure Scenario_84_RestrictedRole_DateNotAllowed_NamesDateAndSetup()
    var
        Header: Record "Service Header";
        Response: JsonObject;
    begin
        // Issue #84 AC2 | Time: WorkDate | Risk: the date check needs rights the preview caller does not hold.
        PostData.CreateOrder(Header);
        AllowPostingDates(CalcDate('<1M>', WorkDate()), CalcDate('<2M>', WorkDate()));
        LowerPermissions.SetExactPermissionSet('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('D365 BASIC');
        LowerPermissions.AddPermissionSet('D365PREM SMG, EDIT');
        LowerPermissions.AddPermissionSet('D365 READ');
        LowerPermissions.AddPermissionSet('D365 SALES DOC, POST');
        LowerPermissions.AddPermissionSet('D365 INV DOC, POST');
        LowerPermissions.AddPermissionSet('D365 JOURNALS, POST');
        LowerPermissions.AddPermissionSet('Svc NoGrant Tst ori');
        Response := PostData.Preview(Header."No.", 'true', '', 'true', 1033);
        LowerPermissions.SetOutsideO365Scope();
        RestoreUserSetup();
        AssertRefusedWith(Response, Header."No.", OrderDate1033Tok);
    end;

    local procedure CheckOrderDateNotAllowed(NextStep: Text; LanguageId: Integer)
    var
        Header: Record "Service Header";
        Response: JsonObject;
    begin
        PostData.CreateOrder(Header);
        AllowPostingDates(CalcDate('<1M>', WorkDate()), CalcDate('<2M>', WorkDate()));
        Response := PostData.Preview(Header."No.", 'true', '', 'true', LanguageId);
        RestoreUserSetup();
        AssertRefusedWith(Response, Header."No.", NextStep);
    end;

    local procedure CheckOrderOtherError(NextStep: Text; LanguageId: Integer)
    var
        Header: Record "Service Header";
        Line: Record "Service Line";
        Comment: Record "Service Line";
        Response: JsonObject;
    begin
        PostData.CreateOrder(Header);
        Line.SetRange("Document Type", Header."Document Type");
        Line.SetRange("Document No.", Header."No.");
        Line.ModifyAll("Gen. Prod. Posting Group", '');
        Comment."Document Type" := Header."Document Type";
        Comment."Document No." := Header."No.";
        Comment."Line No." := 90000;
        Comment.Description := 'Comment';
        Comment."Posting Date" := CalcDate('<-1Y>', WorkDate());
        Comment.Insert(false);
        AllowPostingDates(CalcDate('<-1M>', WorkDate()), CalcDate('<1M>', WorkDate()));
        Response := PostData.Preview(Header."No.", 'true', '', 'true', LanguageId);
        RestoreUserSetup();
        AssertRefusedWith(Response, Header."No.", NextStep);
    end;

    local procedure CheckDocument(BadDate: Boolean; NextStep: Text; LanguageId: Integer)
    var
        Header: Record "Service Header";
        Line: Record "Service Line";
        Fixture: Codeunit "Svc Doc Fixture ori";
        CustomerNo: Code[20];
        ResourceNo: Code[20];
        Response: JsonObject;
    begin
        Fixture.Create(CustomerNo, ResourceNo);
        Fixture.Document(Header, Header."Document Type"::"Credit Memo", CustomerNo, ResourceNo);
        if BadDate then
            AllowPostingDates(CalcDate('<1M>', WorkDate()), CalcDate('<2M>', WorkDate()))
        else begin
            Line.Get(Header."Document Type", Header."No.", 10000);
            Line."Gen. Prod. Posting Group" := '';
            Line.Modify();
            AllowPostingDates(CalcDate('<-1M>', WorkDate()), CalcDate('<1M>', WorkDate()));
        end;
        Response := Data.Invoke("Message Type ori"::"Service.Document.PreviewPost", Fixture.Request(Header, 0), '', LanguageId, false);
        RestoreUserSetup();
        Fixture.Cleanup();
        AssertRefusedWith(Response, Header."No.", NextStep);
    end;

    local procedure AssertRefusedWith(Response: JsonObject; DocumentNo: Code[20]; NextStep: Text)
    begin
        Data.AssertRefusal(Response, 'BusinessCentralError');
        Assert.AreEqual('no', Data.TextValue(Response, 'parameter'), 'The refusal names the parameter.');
        Assert.AreEqual(DocumentNo, Data.TextValue(Response, 'received'), 'The refusal names the document.');
        Assert.AreEqual(NextStep, Data.TextValue(Response, 'nextStep'), 'The next step fits the refusal.');
    end;

    local procedure AllowPostingDates(FromDate: Date; ToDate: Date)
    var
        UserSetup: Record "User Setup";
    begin
        HadUserSetup := UserSetup.Get(UserId());
        if HadUserSetup then
            PreviousUserSetup := UserSetup
        else begin
            UserSetup.Init();
            UserSetup."User ID" := CopyStr(UserId(), 1, MaxStrLen(UserSetup."User ID"));
            UserSetup.Insert();
        end;
        UserSetup."Allow Posting From" := FromDate;
        UserSetup."Allow Posting To" := ToDate;
        UserSetup.Modify();
        Commit();
    end;

    local procedure RestoreUserSetup()
    var
        UserSetup: Record "User Setup";
    begin
        UserSetup.Get(UserId());
        if HadUserSetup then begin
            UserSetup.TransferFields(PreviousUserSetup, false);
            UserSetup.Modify();
        end else
            UserSetup.Delete();
        Commit();
    end;
}
