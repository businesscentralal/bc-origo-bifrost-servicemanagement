namespace Origo.Bifrost.ServiceManagement;

using Microsoft.Service.Document;
using Origo.Bifrost;

/// <summary>
/// Keeps loaner state changes on the dedicated lending and receipt operations, even with force, except while setup mode is
/// active for the calling, approved session source: then Data.Records.Set writes Loaner No. and Business Central lends it.
/// </summary>
codeunit 10076109 "Svc Loaner Restrict ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnAfterIsFieldWriteRestrictedForDataRecords, '', false, false)]
    local procedure RestrictLoaner(TableNo: Integer; FieldNo: Integer; Force: Boolean; var IsRestricted: Boolean)
    var
        Line: Record "Service Item Line";
    begin
        if (TableNo = Database::"Service Item Line") and (FieldNo = Line.FieldNo("Loaner No.")) then
            if not SetupMode.IsActive() then
                IsRestricted := true;
    end;

    /// <summary>
    /// Data.Records.Set assigns a value before it validates it, so Business Central's Loaner No. trigger sees no change and
    /// would neither check nor lend the loaner. In setup mode this gives xRec the stored number.
    /// </summary>
    [EventSubscriber(ObjectType::Table, Database::"Service Item Line", OnBeforeValidateEvent, "Loaner No.", false, false)]
    local procedure CorrectPreviousLoaner(var Rec: Record "Service Item Line"; var xRec: Record "Service Item Line"; CurrFieldNo: Integer)
    var
        Stored: Record "Service Item Line";
    begin
        if Rec.IsTemporary() then
            exit;
        if xRec."Loaner No." <> Rec."Loaner No." then
            exit;
        if not SetupMode.IsActive() then
            exit;
        Stored.SetLoadFields("Loaner No.");
        if Stored.Get(Rec."Document Type", Rec."Document No.", Rec."Line No.") then
            xRec."Loaner No." := Stored."Loaner No.";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnGetDedicatedMessageTypeHintForField, '', false, false)]
    local procedure LoanerHint(TableNo: Integer; FieldNo: Integer; var Hint: Text)
    var
        Line: Record "Service Item Line";
        HintLbl: Label 'Use Service.Loaner.Lend / Service.Loaner.Receive', Comment = 'is-IS=Notaðu Service.Loaner.Lend / Service.Loaner.Receive';
    begin
        if (TableNo = Database::"Service Item Line") and (FieldNo = Line.FieldNo("Loaner No.")) then
            Hint := HintLbl;
    end;

    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
}
